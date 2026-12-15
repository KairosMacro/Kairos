const WarnsFeature = {
	unsubscribers: [],
	container: null,
	bridge: null,
	currentState: null,
	selectedKey: null,
	draggedKey: null,

	items: [
		{ key: "precise", name: "Precision", max: 60, unit: "s" },
		{ key: "smoothie", name: "Super Smoothie", max: 1200, unit: "s" },
		{ key: "gummy", name: "Gummy Star", max: 75, unit: "x" },
		{ key: "pop", name: "Pop Star", max: 30, unit: "x" },
		{ key: "scorch", name: "Scorch Star", max: 30, unit: "x" },
		{ key: "shower", name: "Star Shower", max: 40, unit: "x" },
		{ key: "morph", name: "Gummy Morph", max: 30, unit: "x" },
		{ key: "baller", name: "Gummyballer", max: 1000, unit: "x" },
		{ key: "combo", name: "Coco Combo", max: 40, unit: "x" },
		{ key: "combo_buff", name: "Combo Buff", max: 30, unit: "s" },
		{ key: "x_flame", name: "X-Flame", max: 25, unit: "x" },
	],

	getIcon(key) {
		const iconKeyMap = {
			precise: "precision",
			smoothie: "super_smoothie",
			gummy: "gummy_star",
			pop: "pop_star",
			scorch: "scorching_star",
			shower: "star_shower",
			morph: "gummy_morph",
			baller: "gummy_baller",
			combo: "coconut_combo",
			combo_buff: "combo_buff",
			x_flame: "x_flame",
		};
		const resolved = iconKeyMap[key] || key;
		return `../assets/packs/default/buff_icons/${resolved}.png`;
	},

	defaultAudioMap: {
		precise: "assets/audio/precision.mp3",
		smoothie: "assets/audio/smoothie.mp3",
		gummy: "assets/audio/gummy_star.mp3",
		pop: "assets/audio/pop_star.mp3",
		scorch: "assets/audio/scorch_star.mp3",
		shower: "assets/audio/shower.mp3",
		morph: "assets/audio/gummy_morph.mp3",
		baller: "assets/audio/baller.mp3",
		combo: "assets/audio/coco_combo.mp3",
		combo_buff: "assets/audio/fred.mp3",
		x_flame: "assets/audio/x_flame.mp3",
	},

	async mount(container, bridge) {
		this.container = container;
		this.bridge = bridge;
		this.unsubscribers = [];

		window.WarnsFeature = this;

		this.attachInspectorEvents();

		const unsub = bridge.onState("warns", (state) => {
			this.currentState = state;
			this.renderLists();
		});
		this.unsubscribers.push(unsub);

		const initState = bridge.getState("warns");
		if (initState) {
			this.currentState = initState;
			this.renderLists();
		} else {
			const resp = await bridge
				.send("warns:get_state", {})
				.catch(() => null);
			if (resp) {
				this.currentState = resp;
				this.renderLists();
			}
		}

		this.selectEvent(null);
	},

	getOrderedKeys() {
		const orderStr = this.currentState?.order || "";
		const savedKeys = orderStr
			.split("|")
			.map((s) => s.trim())
			.filter(Boolean);
		const allItemKeys = this.items.map((i) => i.key);
		const ordered = [];
		savedKeys.forEach((k) => {
			if (allItemKeys.includes(k) && !ordered.includes(k)) ordered.push(k);
		});
		allItemKeys.forEach((k) => {
			if (!ordered.includes(k)) ordered.push(k);
		});
		return ordered;
	},

	getEnabledKeys() {
		if (!this.currentState) return ["precise", "scorch", "pop"];
		const ordered = this.getOrderedKeys();
		return ordered.filter((key) => this.currentState[`${key}_enabled`] == 1);
	},

	renderLists() {
		if (!this.container) return;

		const enabledContainer = this.container.querySelector(
			"#warns-enabled-list",
		);
		const disabledContainer = this.container.querySelector(
			"#warns-disabled-list",
		);

		if (!enabledContainer || !disabledContainer) return;

		const enabledKeys = this.getEnabledKeys();

		if (enabledKeys.length === 0) {
			enabledContainer.innerHTML =
				'<div class="empty-list-placeholder">No warnings enabled. Click any below to enable.</div>';
		} else {
			let enabledHtml = "";
			enabledKeys.forEach((key, index) => {
				const item = this.items.find((i) => i.key === key) || {
					key,
					name: key,
					max: 100,
				};
				const orderNum = index + 1;
				const isSelected = key === this.selectedKey;
				const threshVal = this.currentState
					? (this.currentState[`${key}_threshold`] ?? 25)
					: 25;

				enabledHtml += `
                    <div class="warn-item-card ${isSelected ? "selected" : ""}" draggable="true" data-key="${item.key}" id="warn-row-${item.key}">
                        <div class="item-drag-box" draggable="true">⋮⋮</div>
                        <span class="item-order-badge">#${orderNum}</span>
                        <img class="warn-item-icon" src="${this.getIcon(item.key)}" onerror="this.style.display='none'" alt="" />
                        <span class="item-name">${item.name}</span>
                        <span class="event-thresh-badge">${threshVal} / ${item.max}</span>
                        <button class="btn-item-minus" data-key="${item.key}">−</button>
                    </div>
                `;
			});
			enabledContainer.innerHTML = enabledHtml;

			enabledContainer
				.querySelectorAll(".warn-item-card")
				.forEach((card) => {
					card.addEventListener("click", () => {
						this.selectEvent(card.dataset.key);
					});
				});

			enabledContainer.querySelectorAll(".btn-item-minus").forEach((btn) => {
				btn.addEventListener("click", async (e) => {
					e.stopPropagation();
					const key = btn.dataset.key;
					await this.bridge.send("warns:update_setting", {
						key: `${key}_enabled`,
						value: 0,
					});
					if (this.selectedKey === key) {
						const remaining = this.getEnabledKeys().filter(
							(k) => k !== key,
						);
						if (remaining.length > 0) this.selectEvent(remaining[0]);
					}
				});
			});
		}

		const disabledItems = this.items.filter(
			(item) => !enabledKeys.includes(item.key),
		);
		if (disabledItems.length === 0) {
			disabledContainer.innerHTML =
				'<div class="empty-list-placeholder" style="grid-column: 1 / -1;">All warn options enabled.</div>';
		} else {
			let disabledHtml = "";
			disabledItems.forEach((item) => {
				disabledHtml += `
                    <button class="disabled-chip" data-key="${item.key}" title="Click to enable ${item.name}">
                        <span class="chip-plus">+</span>
                        <img class="warn-chip-icon" src="${this.getIcon(item.key)}" onerror="this.style.display='none'" alt="" />
                        <span class="chip-label">${item.name}</span>
                    </button>
                `;
			});
			disabledContainer.innerHTML = disabledHtml;

			disabledContainer.querySelectorAll(".disabled-chip").forEach((btn) => {
				btn.addEventListener("click", async () => {
					const key = btn.dataset.key;
					await this.bridge.send("warns:update_setting", {
						key: `${key}_enabled`,
						value: 1,
					});
					this.selectEvent(key);
				});
			});
		}

		this.attachCardDragEvents(enabledContainer);
		this.attachDisabledDragEvents(disabledContainer, enabledContainer);
		this.refreshInspectorFromState();
	},

	selectEvent(key) {
		this.selectedKey = key;

		this.container?.querySelectorAll(".warn-item-card").forEach((card) => {
			card.classList.toggle("selected", key && card.dataset.key === key);
		});

		const lblTag = this.container?.querySelector("#inspector-selected-tag");
		const lblMax = this.container?.querySelector("#insp-lbl-max");
		const numThresh = this.container?.querySelector("#insp-num-threshold");
		const volSlider = this.container?.querySelector("#insp-vol-slider");
		const chkOnce = this.container?.querySelector("#insp-chk-playonce");
		const txtSound = this.container?.querySelector("#insp-txt-sound");
		const btnBrowse = this.container?.querySelector("#insp-btn-browse");
		const btnTest = this.container?.querySelector("#insp-btn-test");
		const inspectorCol = this.container?.querySelector(".inspector-col");

		if (!key) {
			if (lblTag) {
				lblTag.innerText = "None Selected";
				lblTag.classList.add("none");
			}
			if (lblMax) lblMax.innerText = "/ --";
			if (numThresh) {
				numThresh.value = "";
				numThresh.disabled = true;
			}
			if (volSlider) {
				volSlider.value = 0;
				volSlider.disabled = true;
			}
			if (chkOnce) {
				chkOnce.checked = false;
				chkOnce.disabled = true;
			}
			if (txtSound) txtSound.value = "";
			if (btnBrowse) btnBrowse.disabled = true;
			if (btnTest) btnTest.disabled = true;
			this.updateVolMeter(0);
			inspectorCol?.classList.add("inspector-disabled");
			return;
		}

		const item = this.items.find((i) => i.key === key) || this.items[0];
		inspectorCol?.classList.remove("inspector-disabled");

		if (lblTag) {
			lblTag.innerHTML = `
                <img class="inspector-tag-icon" src="${this.getIcon(item.key)}" onerror="this.style.display='none'" alt="" />
                <span>${item.name}</span>
            `;
			lblTag.classList.remove("none");
		}
		if (lblMax) lblMax.innerText = `/ ${item.max} ${item.unit}`;
		if (numThresh) {
			numThresh.max = item.max;
			numThresh.disabled = false;
		}
		if (volSlider) volSlider.disabled = false;
		if (chkOnce) chkOnce.disabled = false;
		if (btnBrowse) btnBrowse.disabled = false;
		if (btnTest) btnTest.disabled = false;

		this.refreshInspectorFromState();
	},

	updateVolMeter(val) {
		if (!this.container) return;
		const volSlider = this.container.querySelector("#insp-vol-slider");
		const lblVol = this.container.querySelector("#insp-lbl-vol");
		const pct = Math.max(0, Math.min(100, parseInt(val) || 0));
		if (volSlider) {
			volSlider.value = pct;
			volSlider.style.setProperty("--vol-percent", `${pct}%`);
		}
		if (lblVol) lblVol.innerText = `${pct}%`;
	},

	attachInspectorEvents() {
		const numThresh = this.container.querySelector("#insp-num-threshold");
		const volSlider = this.container.querySelector("#insp-vol-slider");
		const chkOnce = this.container.querySelector("#insp-chk-playonce");
		const btnBrowse = this.container.querySelector("#insp-btn-browse");
		const btnTest = this.container.querySelector("#insp-btn-test");

		if (numThresh) {
			numThresh.addEventListener(
				"input",
				this.bridge.debounce(async () => {
					if (!this.selectedKey) return;
					let val = parseInt(numThresh.value);
					if (isNaN(val)) return;
					const currentItem = this.items.find(
						(i) => i.key === this.selectedKey,
					);
					if (currentItem && val > currentItem.max) {
						val = currentItem.max;
						numThresh.value = val;
					} else if (val < 0) {
						val = 0;
						numThresh.value = val;
					}
					await this.bridge
						.send("warns:update_setting", {
							key: `${this.selectedKey}_threshold`,
							value: val,
						})
						.catch((e) => this.bridge.toast(e.message, "error"));
				}, 300),
			);

			if (typeof this.bridge.attachScrubby === "function") {
				const labelThresh = this.container.querySelector(
					'label[for="insp-num-threshold"]',
				);
				this.bridge.attachScrubby(numThresh, labelThresh, {
					min: 0,
					step: 1,
					decimals: 0,
				});
			}
		}

		if (volSlider) {
			volSlider.addEventListener("input", () => {
				if (!this.selectedKey) return;
				this.updateVolMeter(volSlider.value);
			});
			volSlider.addEventListener("change", async () => {
				if (!this.selectedKey) return;
				const val = parseInt(volSlider.value) || 0;
				this.updateVolMeter(val);
				if (this.currentState && this.selectedKey) {
					this.currentState[`${this.selectedKey}_volume`] = val;
				}
				await this.bridge
					.send("warns:update_setting", {
						key: `${this.selectedKey}_volume`,
						value: val,
					})
					.catch((e) => this.bridge.toast(e.message, "error"));
			});
		}

		if (chkOnce) {
			chkOnce.addEventListener("change", async () => {
				if (!this.selectedKey) return;
				const val = chkOnce.checked ? 1 : 0;
				await this.bridge
					.send("warns:update_setting", {
						key: `${this.selectedKey}_play_once`,
						value: val,
					})
					.catch((e) => this.bridge.toast(e.message, "error"));
			});
		}

		if (btnBrowse) {
			btnBrowse.addEventListener("click", async () => {
				try {
					const res = await this.bridge.send("warns:browse_sound", {
						key: this.selectedKey,
					});
					if (res && res.path) {
						const txtSound =
							this.container.querySelector("#insp-txt-sound");
						if (txtSound) txtSound.value = res.path;
					}
				} catch (e) {
					this.bridge.toast(e.message, "error");
				}
			});
		}

		if (btnTest) {
			btnTest.addEventListener("click", async () => {
				try {
					const vol =
						volSlider && !isNaN(parseInt(volSlider.value, 10))
							? parseInt(volSlider.value, 10)
							: 25;
					await this.bridge.send("warns:test_sound", {
						key: this.selectedKey,
						volume: vol,
					});
				} catch (e) {
					this.bridge.toast(e.message, "error");
				}
			});
		}
	},

	refreshInspectorFromState() {
		if (!this.currentState || !this.selectedKey || !this.container) return;
		const key = this.selectedKey;

		const threshold = this.currentState[`${key}_threshold`] ?? 25;
		const volume = this.currentState[`${key}_volume`] ?? 25;
		const playOnce = this.currentState[`${key}_play_once`] == 1;
		const soundFile =
			this.currentState[`${key}_sound_file`] ||
			this.currentState[`${key}_sound`] ||
			"";

		const numThresh = this.container.querySelector("#insp-num-threshold");
		const chkOnce = this.container.querySelector("#insp-chk-playonce");
		const txtSound = this.container.querySelector("#insp-txt-sound");

		if (numThresh) numThresh.value = threshold;
		this.updateVolMeter(volume);
		if (chkOnce) chkOnce.checked = playOnce;
		if (txtSound) txtSound.value = soundFile || "Default Sound";
	},

	attachCardDragEvents(container) {
		const cards = container.querySelectorAll(".warn-item-card");
		const disabledContainer = this.container?.querySelector(
			"#warns-disabled-list",
		);

		const placeholder = document.createElement("div");

		cards.forEach((card) => {
			const handle = card.querySelector(".item-drag-box");

			if (handle) {
				handle.addEventListener("pointerdown", (e) => {
					if (e.button !== 0) return;
					e.preventDefault();
					e.stopPropagation();

					handle.setPointerCapture(e.pointerId);
					this.draggedKey = card.dataset.key;

					const item = this.items.find(
						(i) => i.key === this.draggedKey,
					) || { key: this.draggedKey, name: this.draggedKey, max: 100 };
					const threshVal = this.currentState
						? (this.currentState[`${this.draggedKey}_threshold`] ?? 25)
						: 25;

					card.style.display = "none";

					placeholder.className = "warn-item-card held-drag-card";
					placeholder.innerHTML = `
                        <div class="item-drag-box" style="background: rgba(151, 78, 194, 0.35); color: #fff;">⋮⋮</div>
                        <span class="item-name" style="color: #fff; font-weight: 600;">${item.name}</span>
                        <span class="event-thresh-badge">${threshVal} / ${item.max}</span>
                    `;
					card.after(placeholder);

					let isOverDisabledZone = false;

					const onPointerMove = (moveEvt) => {
						const elUnder = document.elementFromPoint(
							moveEvt.clientX,
							moveEvt.clientY,
						);
						const overDisabled = elUnder?.closest(
							"#warns-disabled-list, .disabled-section",
						);

						isOverDisabledZone = !!overDisabled;

						if (isOverDisabledZone) {
							placeholder.className = "warn-item-card disabled-drop";
							placeholder.innerHTML = `<span style="margin: auto; font-size: 10px; color: #ef4444; font-weight: 700;">− DISABLE ${item.name.toUpperCase()}</span>`;
							if (
								disabledContainer &&
								placeholder.parentNode !== disabledContainer
							) {
								disabledContainer.appendChild(placeholder);
							}
						} else {
							placeholder.className = "warn-item-card held-drag-card";
							placeholder.innerHTML = `
                                <div class="item-drag-box" style="background: rgba(151, 78, 194, 0.35); color: #fff;">⋮⋮</div>
                                <span class="item-name" style="color: #fff; font-weight: 600;">${item.name}</span>
                                <span class="event-thresh-badge">${threshVal} / ${item.max}</span>
                            `;

							const otherCards = Array.from(container.children).filter(
								(el) =>
									el.classList.contains("warn-item-card") &&
									el !== card,
							);
							if (otherCards.length === 0) {
								container.appendChild(placeholder);
							} else {
								let inserted = false;
								for (let i = 0; i < otherCards.length; i++) {
									const rect = otherCards[i].getBoundingClientRect();
									const midY = rect.top + rect.height / 2;
									if (moveEvt.clientY < midY) {
										otherCards[i].before(placeholder);
										inserted = true;
										break;
									}
								}
								if (!inserted) {
									container.appendChild(placeholder);
								}
							}
						}
					};

					const onPointerUp = async (upEvt) => {
						handle.removeEventListener("pointermove", onPointerMove);
						handle.removeEventListener("pointerup", onPointerUp);
						handle.removeEventListener("pointercancel", onPointerUp);
						try {
							handle.releasePointerCapture(upEvt.pointerId);
						} catch (_) {}

						if (isOverDisabledZone && this.draggedKey) {
							placeholder.remove();
							card.style.display = "";
							const keyToDisable = this.draggedKey;
							await this.bridge.send("warns:update_setting", {
								key: `${keyToDisable}_enabled`,
								value: 0,
							});
							if (this.selectedKey === keyToDisable) {
								const remaining = this.getEnabledKeys().filter(
									(k) => k !== keyToDisable,
								);
								if (remaining.length > 0)
									this.selectEvent(remaining[0]);
							}
						} else if (
							placeholder.parentNode === container &&
							this.draggedKey
						) {
							const otherCards = Array.from(container.children).filter(
								(el) =>
									el.classList.contains("warn-item-card") &&
									el !== card,
							);
							const itemsInOrder = Array.from(container.children).filter(
								(el) => otherCards.includes(el) || el === placeholder,
							);
							const targetIdx = itemsInOrder.indexOf(placeholder);

							placeholder.remove();
							card.style.display = "";

							const enabledKeys = this.getEnabledKeys();
							const fromIdx = enabledKeys.indexOf(this.draggedKey);

							if (
								fromIdx !== -1 &&
								targetIdx !== -1 &&
								fromIdx !== targetIdx
							) {
								enabledKeys.splice(fromIdx, 1);
								enabledKeys.splice(targetIdx, 0, this.draggedKey);

								const allKeys = this.getOrderedKeys();
								const disabledKeys = allKeys.filter(
									(k) => !enabledKeys.includes(k),
								);
								const newFullOrder = [...enabledKeys, ...disabledKeys];

								await this.bridge.send("warns:save_order", {
									order: newFullOrder.join("|"),
								});
								if (this.currentState)
									this.currentState.order = newFullOrder.join("|");
								this.renderLists();
							} else {
								this.renderLists();
							}
						} else {
							placeholder.remove();
							card.style.display = "";
						}
						this.draggedKey = null;
					};

					handle.addEventListener("pointermove", onPointerMove);
					handle.addEventListener("pointerup", onPointerUp);
					handle.addEventListener("pointercancel", onPointerUp);
				});
			}
		});
	},

	attachDisabledDragEvents(disabledContainer, enabledContainer) {
		if (!disabledContainer || !enabledContainer) return;
		const chips = disabledContainer.querySelectorAll(".disabled-chip");

		chips.forEach((chip) => {
			const key = chip.dataset.key;
			const item = this.items.find((i) => i.key === key) || {
				key,
				name: key,
				max: 100,
			};
			const threshVal = this.currentState
				? (this.currentState[`${key}_threshold`] ?? 25)
				: 25;

			let isDragging = false;
			let startX = 0,
				startY = 0;
			const placeholder = document.createElement("div");

			chip.addEventListener("pointerdown", (e) => {
				if (e.button !== 0) return;
				startX = e.clientX;
				startY = e.clientY;
				isDragging = false;

				const onMove = (moveEvt) => {
					const dist = Math.hypot(
						moveEvt.clientX - startX,
						moveEvt.clientY - startY,
					);
					if (!isDragging && dist > 5) {
						isDragging = true;
						chip.setPointerCapture(e.pointerId);
						chip.classList.add("dragging");
						placeholder.className = "warn-item-card held-drag-card";
						placeholder.innerHTML = `
                            <div class="item-drag-box" style="background: rgba(151, 78, 194, 0.35); color: #fff;">⋮⋮</div>
                            <span class="item-name" style="color: #fff; font-weight: 600;">${item.name}</span>
                            <span class="event-thresh-badge">${threshVal} / ${item.max}</span>
                        `;
					}

					if (isDragging) {
						const elUnder = document.elementFromPoint(
							moveEvt.clientX,
							moveEvt.clientY,
						);
						const overEnabled = elUnder?.closest(
							"#warns-enabled-list, .enabled-section",
						);

						if (overEnabled) {
							const cards = Array.from(enabledContainer.children).filter(
								(el) => el.classList.contains("warn-item-card"),
							);
							let inserted = false;
							for (let i = 0; i < cards.length; i++) {
								const rect = cards[i].getBoundingClientRect();
								const midY = rect.top + rect.height / 2;
								if (moveEvt.clientY < midY) {
									cards[i].before(placeholder);
									inserted = true;
									break;
								}
							}
							if (!inserted) {
								enabledContainer.appendChild(placeholder);
							}
						} else {
							placeholder.remove();
						}
					}
				};

				const onUp = async (upEvt) => {
					chip.removeEventListener("pointermove", onMove);
					chip.removeEventListener("pointerup", onUp);
					chip.removeEventListener("pointercancel", onUp);
					try {
						chip.releasePointerCapture(upEvt.pointerId);
					} catch (_) {}
					chip.classList.remove("dragging");

					if (isDragging) {
						if (placeholder.parentNode === enabledContainer) {
							const children = Array.from(
								enabledContainer.children,
							).filter(
								(el) =>
									el.classList.contains("warn-item-card") ||
									el === placeholder,
							);
							const targetIdx = children.indexOf(placeholder);
							placeholder.remove();

							const enabledKeys = this.getEnabledKeys();
							if (targetIdx !== -1) {
								enabledKeys.splice(targetIdx, 0, key);
							} else {
								enabledKeys.push(key);
							}

							const allKeys = this.getOrderedKeys();
							const disabledKeys = allKeys.filter(
								(k) => !enabledKeys.includes(k),
							);
							const newFullOrder = [...enabledKeys, ...disabledKeys];

							await this.bridge.send("warns:save_order", {
								order: newFullOrder.join("|"),
							});
							await this.bridge.send("warns:update_setting", {
								key: `${key}_enabled`,
								value: 1,
							});
							if (this.currentState)
								this.currentState.order = newFullOrder.join("|");
							this.selectEvent(key);
						} else {
							placeholder.remove();
						}
					}
				};

				chip.addEventListener("pointermove", onMove);
				chip.addEventListener("pointerup", onUp);
				chip.addEventListener("pointercancel", onUp);
			});
		});
	},

	unmount() {
		this.unsubscribers.forEach((u) => {
			try {
				u();
			} catch (e) {}
		});
		this.unsubscribers = [];
		this.container = null;
		this.bridge = null;
	},
};

window.Bridge.registerFeature("warns", WarnsFeature);
window.WarnsFeature = WarnsFeature;
