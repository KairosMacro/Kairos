const TrackerFeature = {
	unsubscribers: [],
	container: null,
	bridge: null,
	draggedKey: null,

	catalog: [
		{ key: "scorching_star", name: "Scorching Star" },
		{ key: "pop_star", name: "Pop Star" },
		{ key: "gummy_star", name: "Gummy Star" },
		{ key: "super_smoothie", name: "Super Smoothie" },
		{ key: "precision", name: "Precision" },
		{ key: "coconut_combo", name: "Coconut Combo" },
		{ key: "x_flame", name: "X-Flame" },
		{ key: "gummy_morph", name: "Gummy Morph" },
		{ key: "gummy_baller", name: "Gummy Baller" },
		{ key: "star_shower", name: "Star Shower" },
		{ key: "inspire_coconut", name: "Coconut Inspire" },
		{ key: "combo_buff", name: "Combo Buff" },
	],

	enabledKeys: [],

	getIcon(key) {
		return `../assets/packs/default/buff_icons/${key}.png`;
	},

	async mount(container, bridge) {
		this.container = container;
		this.bridge = bridge;
		this.unsubscribers = [];

		window.TrackerFeature = this;

		const unsub = bridge.onState("tracker", (state) => {
			this.handleStateUpdate(state);
		});
		this.unsubscribers.push(unsub);

		const initState = bridge.getState("tracker");
		if (initState) {
			this.handleStateUpdate(initState);
		} else {
			const resp = await bridge
				.send("tracker:get_state", {})
				.catch(() => null);
			if (resp) this.handleStateUpdate(resp);
		}
	},

	handleStateUpdate(state) {
		if (!state) return;
		const passivesStr =
			state.passives !== undefined && state.passives !== null
				? state.passives
				: "";
		const legacyMap = {
			scorch: "scorching_star",
			scorch_star: "scorching_star",
			popstar: "pop_star",
			gummystar: "gummy_star",
			supersmoothie: "super_smoothie",
			precise: "precision",
			combo: "coconut_combo",
			"x-flame": "x_flame",
			gummymorph: "gummy_morph",
			gummyballer: "gummy_baller",
			shower: "star_shower",
			cocoinspire: "inspire_coconut",
			coco_inspire: "inspire_coconut",
		};
		const rawKeys = passivesStr
			.split("|")
			.map((s) => s.trim())
			.filter(Boolean);
		const keys = rawKeys.map((k) => legacyMap[k] || k);

		const validKeys = [];
		keys.forEach((k) => {
			if (
				this.catalog.some((item) => item.key === k) &&
				!validKeys.includes(k)
			) {
				validKeys.push(k);
			}
		});

		this.enabledKeys = validKeys;
		this.renderLists();
	},

	renderLists() {
		if (!this.container) return;

		const enabledContainer = this.container.querySelector(
			"#tracker-enabled-list",
		);
		const disabledContainer = this.container.querySelector(
			"#tracker-disabled-list",
		);

		if (!enabledContainer || !disabledContainer) return;

		if (this.enabledKeys.length === 0) {
			enabledContainer.innerHTML =
				'<div class="empty-list-placeholder">No options enabled. Click any option on the right to enable.</div>';
		} else {
			let enabledHtml = "";
			this.enabledKeys.forEach((key, index) => {
				const item = this.catalog.find((c) => c.key === key) || {
					key,
					name: key,
				};
				const orderNum = index + 1;
				const isFirst = index === 0;
				const isLast = index === this.enabledKeys.length - 1;

				enabledHtml += `
                    <div class="tracker-item-card" draggable="true" data-key="${item.key}" data-index="${index}">
                        <div class="item-drag-box" draggable="true">⋮⋮</div>
                        <span class="item-order-badge">#${orderNum}</span>
                        <img class="tracker-item-icon" src="${this.getIcon(item.key)}" onerror="this.style.display='none'" alt="" />
                        <span class="item-name">${item.name}</span>
                        <div class="item-actions">
                            <button class="btn-item-minus" data-key="${item.key}">−</button>
                        </div>
                    </div>
                `;
			});
			enabledContainer.innerHTML = enabledHtml;

			enabledContainer.querySelectorAll(".btn-item-minus").forEach((btn) => {
				btn.addEventListener("click", (e) => {
					e.stopPropagation();
					this.disableItem(btn.dataset.key);
				});
			});
		}

		const disabledItems = this.catalog.filter(
			(c) => !this.enabledKeys.includes(c.key),
		);
		if (disabledItems.length === 0) {
			disabledContainer.innerHTML =
				'<div class="empty-list-placeholder">All tracker options enabled.</div>';
		} else {
			let disabledHtml = "";
			disabledItems.forEach((item) => {
				disabledHtml += `
                    <button class="disabled-chip" data-key="${item.key}" title="Click to enable ${item.name}">
                        <span class="chip-plus">+</span>
                        <img class="tracker-chip-icon" src="${this.getIcon(item.key)}" onerror="this.style.display='none'" alt="" />
                        <span class="chip-label">${item.name}</span>
                    </button>
                `;
			});
			disabledContainer.innerHTML = disabledHtml;

			disabledContainer.querySelectorAll(".disabled-chip").forEach((btn) => {
				btn.addEventListener("click", (e) => {
					e.stopPropagation();
					this.enableItem(btn.dataset.key);
				});
			});
		}

		this.attachCardDragEvents(enabledContainer);
		this.attachDisabledDragEvents(disabledContainer, enabledContainer);
	},

	attachCardDragEvents(container) {
		const cards = container.querySelectorAll(".tracker-item-card");
		const disabledContainer = this.container.querySelector(
			"#tracker-disabled-list",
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

					const item = this.catalog.find(
						(c) => c.key === this.draggedKey,
					) || { key: this.draggedKey, name: this.draggedKey };

					card.style.display = "none";

					placeholder.className =
						"tracker-drag-placeholder held-drag-card";
					placeholder.innerHTML = `
                        <div class="item-drag-box" style="background: rgba(151, 78, 194, 0.35); color: #fff;">⋮⋮</div>
                        <img class="tracker-item-icon" src="${this.getIcon(item.key)}" onerror="this.style.display='none'" alt="" />
                        <span class="item-name" style="color: #fff; font-weight: 600;">${item.name}</span>
                    `;
					card.after(placeholder);

					let isOverDisabledZone = false;

					const onPointerMove = (moveEvt) => {
						const elUnder = document.elementFromPoint(
							moveEvt.clientX,
							moveEvt.clientY,
						);
						const overDisabled = elUnder?.closest(
							"#tracker-disabled-list, .disabled-col",
						);

						isOverDisabledZone = !!overDisabled;

						if (isOverDisabledZone) {
							placeholder.className =
								"tracker-drag-placeholder disabled-drop";
							placeholder.innerHTML = `<span style="margin: auto; font-size: 10px; color: #ef4444; font-weight: 700;">− DISABLE ${item.name.toUpperCase()}</span>`;
							if (
								disabledContainer &&
								placeholder.parentNode !== disabledContainer
							) {
								disabledContainer.appendChild(placeholder);
							}
						} else {
							placeholder.className =
								"tracker-drag-placeholder held-drag-card";
							placeholder.innerHTML = `
                                <div class="item-drag-box" style="background: rgba(151, 78, 194, 0.35); color: #fff;">⋮⋮</div>
                                <img class="tracker-item-icon" src="${this.getIcon(item.key)}" onerror="this.style.display='none'" alt="" />
                                <span class="item-name" style="color: #fff; font-weight: 600;">${item.name}</span>
                            `;

							const otherCards = Array.from(container.children).filter(
								(el) =>
									el.classList.contains("tracker-item-card") &&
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

					const onPointerUp = (upEvt) => {
						handle.removeEventListener("pointermove", onPointerMove);
						handle.removeEventListener("pointerup", onPointerUp);
						handle.removeEventListener("pointercancel", onPointerUp);
						try {
							handle.releasePointerCapture(upEvt.pointerId);
						} catch (_) {}

						if (isOverDisabledZone && this.draggedKey) {
							placeholder.remove();
							card.style.display = "";
							this.disableItem(this.draggedKey);
						} else if (
							placeholder.parentNode === container &&
							this.draggedKey
						) {
							const otherCards = Array.from(container.children).filter(
								(el) =>
									el.classList.contains("tracker-item-card") &&
									el !== card,
							);
							const itemsInOrder = Array.from(container.children).filter(
								(el) => otherCards.includes(el) || el === placeholder,
							);
							const targetIdx = itemsInOrder.indexOf(placeholder);
							const fromIdx = this.enabledKeys.indexOf(this.draggedKey);

							placeholder.remove();
							card.style.display = "";

							if (
								fromIdx !== -1 &&
								targetIdx !== -1 &&
								fromIdx !== targetIdx
							) {
								this.enabledKeys.splice(fromIdx, 1);
								this.enabledKeys.splice(targetIdx, 0, this.draggedKey);
								this.saveOrder();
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
			const item = this.catalog.find((c) => c.key === key) || {
				key,
				name: key,
			};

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
						placeholder.className =
							"tracker-drag-placeholder held-drag-card";
						placeholder.innerHTML = `
                            <div class="item-drag-box" style="background: rgba(151, 78, 194, 0.35); color: #fff;">⋮⋮</div>
                            <span class="item-name" style="color: #fff; font-weight: 600;">${item.name}</span>
                        `;
					}

					if (isDragging) {
						const elUnder = document.elementFromPoint(
							moveEvt.clientX,
							moveEvt.clientY,
						);
						const overEnabled = elUnder?.closest(
							"#tracker-enabled-list, .enabled-col",
						);

						if (overEnabled) {
							const cards = Array.from(enabledContainer.children).filter(
								(el) => el.classList.contains("tracker-item-card"),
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

				const onUp = (upEvt) => {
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
									el.classList.contains("tracker-item-card") ||
									el === placeholder,
							);
							const targetIdx = children.indexOf(placeholder);
							placeholder.remove();

							if (targetIdx !== -1) {
								this.enabledKeys.splice(targetIdx, 0, key);
								this.saveOrder();
							}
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

	async moveItem(key, delta) {
		const idx = this.enabledKeys.indexOf(key);
		if (idx === -1) return;
		const newIdx = idx + delta;
		if (newIdx < 0 || newIdx >= this.enabledKeys.length) return;

		this.enabledKeys.splice(idx, 1);
		this.enabledKeys.splice(newIdx, 0, key);
		await this.saveOrder();
	},

	async enableItem(key) {
		if (!this.enabledKeys.includes(key)) {
			this.enabledKeys.push(key);
			await this.saveOrder();
		}
	},

	async disableItem(key) {
		const idx = this.enabledKeys.indexOf(key);
		if (idx !== -1) {
			this.enabledKeys.splice(idx, 1);
			await this.saveOrder();
		}
	},

	async saveOrder() {
		this.renderLists();
		const passivesStr = this.enabledKeys.join("|");
		try {
			await this.bridge.send("tracker:save_order", {
				keys: this.enabledKeys,
				passives: passivesStr,
			});
		} catch (err) {
			this.bridge.toast(err.message, "error");
		}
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

window.Bridge.registerFeature("tracker", TrackerFeature);
window.TrackerFeature = TrackerFeature;
