const AltFeature = {
	unsubscribers: [],
	container: null,
	bridge: null,
	currentState: null,

	rotTicks: [
		{
			idx: 0,
			amt: 0,
			dir: "Right",
			angleDeg: 90,
			label: "0",
			fullLabel: "0 (Forward)",
		},
		{
			idx: 1,
			amt: 1,
			dir: "Right",
			angleDeg: 135,
			label: "1R",
			fullLabel: "1 Right",
		},
		{
			idx: 2,
			amt: 2,
			dir: "Right",
			angleDeg: 180,
			label: "2R",
			fullLabel: "2 Right",
		},
		{
			idx: 3,
			amt: 3,
			dir: "Right",
			angleDeg: 225,
			label: "3R",
			fullLabel: "3 Right",
		},
		{
			idx: 4,
			amt: 4,
			dir: "Right",
			angleDeg: 270,
			label: "4",
			fullLabel: "4 (Backward)",
		},
		{
			idx: 5,
			amt: 3,
			dir: "Left",
			angleDeg: 315,
			label: "3L",
			fullLabel: "3 Left",
		},
		{
			idx: 6,
			amt: 2,
			dir: "Left",
			angleDeg: 0,
			label: "2L",
			fullLabel: "2 Left",
		},
		{
			idx: 7,
			amt: 1,
			dir: "Left",
			angleDeg: 45,
			label: "1L",
			fullLabel: "1 Left",
		},
	],

	fieldBindings: [
		{ id: "num-alt-movespeed", key: "move_speed", type: "movespeed" },
		{ id: "num-alt-hive-slot", key: "hive_slot", type: "int" },
		{ id: "num-alt-number", key: "alt_number", type: "int" },
		{ id: "chk-alt-shift-lock", key: "shift_lock", type: "bool" },
		{ id: "chk-alt-drift-comp", key: "field_drift_comp", type: "bool" },
		{ id: "chk-alt-claim-hive", key: "claim_hive", type: "bool" },
		{
			id: "chk-alt-ignore-inactive",
			key: "ignore_inactive_honey",
			type: "bool",
		},
		{ id: "chk-alt-use-tool", key: "use_tool", type: "bool" },
		{ id: "txt-alt-priv-server", key: "priv_server", type: "text" },
		{ id: "sel-alt-field", key: "default_field", type: "text" },
		{ id: "sel-alt-pattern", key: "pattern", type: "text" },
		{ id: "num-alt-size", key: "pattern_size", type: "int" },
		{ id: "num-alt-width", key: "pattern_width", type: "int" },
		{ id: "chk-alt-pattern-run-sync", key: "pattern_run_sync", type: "bool" },
		{ id: "num-alt-sprinkler-y", key: "sprinkler_y", type: "float" },
		{ id: "num-alt-sprinkler-x", key: "sprinkler_x", type: "float" },
		{ id: "num-alt-rot-amount", key: "rot_lr_amount", type: "int" },
		{ id: "sel-alt-rot-dir", key: "rot_lr_dir", type: "text" },
		{ id: "num-alt-pitch", key: "camera_pitch", type: "int" },
	],

	fieldSizes: {
		sunflower: { name: "Sunflower Field", width: 33, height: 20 },
		dandelion: { name: "Dandelion Field", width: 36, height: 18 },
		mushroom: { name: "Mushroom Field", width: 32, height: 23 },
		blueflower: { name: "Blue Flower Field", width: 43, height: 17 },
		clover: { name: "Clover Field", width: 29, height: 26 },
		strawberry: { name: "Strawberry Field", width: 22, height: 26 },
		spider: { name: "Spider Field", width: 28, height: 26 },
		bamboo: { name: "Bamboo Field", width: 39, height: 18 },
		pineapple: { name: "Pineapple Patch", width: 33, height: 23 },
		stump: { name: "Stump Field", width: 11, height: 9 },
		cactus: { name: "Cactus Field", width: 33, height: 18 },
		pumpkin: { name: "Pumpkin Patch", width: 33, height: 17 },
		pinetree: { name: "Pine Tree Forest", width: 31, height: 23 },
		rose: { name: "Rose Field", width: 31, height: 20 },
		mountaintop: { name: "Mountain Top Field", width: 24, height: 28 },
		pepper: { name: "Pepper Patch", width: 27, height: 21 },
		coconut: { name: "Coconut Field", width: 30, height: 21 },
	},

	getFieldIcon(key) {
		const fieldIconMap = {
			sunflower: "sunflower.png",
			dandelion: "dandelion.png",
			mushroom: "mushroom.png",
			blueflower: "blue_flower.png",
			clover: "clover.png",
			strawberry: "strawberry.png",
			spider: "spider.png",
			bamboo: "bamboo.png",
			rose: "rose.png",
			pinetree: "pine_tree.png",
			pine_tree: "pine_tree.png",
			cactus: "cactus.png",
			pumpkin: "pumpkin.png",
			mountaintop: "mountain_top.png",
			mountain_top: "mountain_top.png",
			pineapple: "pineapple.png",
			stump: "stump.png",
			coconut: "coconut.png",
			pepper: "pepper.png",
		};
		const file = fieldIconMap[key] || `${key}.png`;
		return `../assets/packs/default/buff_icons/${file}`;
	},

	currentLookAngle: 0,
	sprinklerY: 0,
	sprinklerX: 0,

	formatMoveSpeed(val) {
		if (val === undefined || val === null || val === "") return "29";
		const num = parseFloat(val);
		if (isNaN(num)) return String(val);
		return parseFloat(num.toFixed(4)).toString();
	},

	async mount(container, bridge) {
		this.container = container;
		this.bridge = bridge;
		this.unsubscribers = [];

		this.fieldBindings.forEach((b) => {
			const el = container.querySelector(`#${b.id}`);
			if (!el) return;

			if (b.type === "bool") {
				el.addEventListener("change", async () => {
					const val = el.checked ? 1 : 0;
					await bridge
						.send("alt:update_setting", { key: b.key, value: val })
						.catch((e) => bridge.toast(e.message, "error"));
				});
			} else if (b.type === "text") {
				if (el.tagName === "SELECT") {
					el.addEventListener("change", async () => {
						await bridge
							.send("alt:update_setting", {
								key: b.key,
								value: el.value,
							})
							.catch((e) => bridge.toast(e.message, "error"));
						if (
							b.key === "default_field" &&
							typeof this.updateSprinklerCoords === "function"
						) {
							this.updateSprinklerCoords(
								this.sprinklerY,
								this.sprinklerX,
								true,
							);
						}
					});
				} else {
					const onInput = bridge.debounce(async () => {
						await bridge
							.send("alt:update_setting", {
								key: b.key,
								value: el.value,
							})
							.catch((e) => bridge.toast(e.message, "error"));
					}, 350);
					el.addEventListener("input", onInput);
				}
			} else if (b.type === "movespeed") {
				const onSpeedChange = async () => {
					const parsed = parseFloat(el.value);
					if (!isNaN(parsed)) {
						el.value = this.formatMoveSpeed(parsed);
						await bridge
							.send("alt:update_setting", { key: b.key, value: parsed })
							.catch((e) => bridge.toast(e.message, "error"));
					}
				};
				el.addEventListener("blur", onSpeedChange);
				el.addEventListener("change", onSpeedChange);
			} else if (b.type === "int") {
				const onNum = bridge.debounce(async () => {
					const val = parseInt(el.value) || 0;
					await bridge
						.send("alt:update_setting", { key: b.key, value: val })
						.catch((e) => bridge.toast(e.message, "error"));
				}, 300);
				el.addEventListener("input", onNum);
			}
		});

		const btnTestJoin = container.querySelector("#btn-alt-test-join");
		if (btnTestJoin) {
			btnTestJoin.addEventListener("click", async () => {
				try {
					const res = await bridge.send(
						"alt:test_join_private_server",
						{},
					);
					if (res && res.status === "ok") {
						bridge.toast(
							"Launching Roblox with Private Server...",
							"info",
						);
					}
				} catch (e) {
					bridge.toast(
						e.message || "Failed to launch Private Server",
						"error",
					);
				}
			});
		}

		const btnPatternConfig = container.querySelector("#btn-pattern-config");
		const modalPattern = container.querySelector("#modal-pattern-config");
		const btnClosePattern = container.querySelector(
			"#btn-close-pattern-modal",
		);
		const btnCancelPattern = container.querySelector(
			"#btn-cancel-pattern-modal",
		);
		const btnSavePattern = container.querySelector("#btn-save-pattern-modal");
		const formPattern = container.querySelector("#pattern-settings-form");
		const titlePattern = container.querySelector(
			"#lbl-pattern-settings-title",
		);

		const closePatternModal = () => {
			if (modalPattern) {
				modalPattern.classList.add("hidden");
				modalPattern.style.display = "none";
			}
		};

		if (btnClosePattern)
			btnClosePattern.addEventListener("click", closePatternModal);
		if (btnCancelPattern)
			btnCancelPattern.addEventListener("click", closePatternModal);

		if (btnPatternConfig && modalPattern && formPattern) {
			btnPatternConfig.addEventListener("click", async () => {
				const pat =
					this.currentState?.pattern ||
					selPattern?.value ||
					"general_booster";
				try {
					const res = await bridge.send("alt:get_pattern_settings", {
						pattern: pat,
					});
					const settings = res?.settings || [];
					if (titlePattern)
						titlePattern.innerText = `Custom Settings: ${pat}`;

					if (settings.length === 0) {
						formPattern.innerHTML = `
                            <div style="color: var(--text-dim); font-size: 11px; text-align: center; padding: 20px 0;">
                                Pattern "<strong>${pat}</strong>" has no configurable custom settings.
                            </div>
                        `;
					} else {
						let html = "";
						settings.forEach((s) => {
							html += `
                                <div class="form-row" style="display: flex; justify-content: space-between; align-items: center;">
                                    <label class="form-label" style="font-size: 11px; color: var(--text-main); font-weight: 500;" for="pattern-cfg-${s.key}">
                                        ${s.desc || s.key} (${s.key}):
                                    </label>
                                    <input type="text" id="pattern-cfg-${s.key}" data-key="${s.key}" class="alt-input-sm" style="width: 110px;" value="${s.value ?? s.default ?? ""}" />
                                </div>
                            `;
						});
						formPattern.innerHTML = html;
					}

					modalPattern.classList.remove("hidden");
					modalPattern.style.display = "flex";
				} catch (err) {
					bridge.toast(
						"Failed to load pattern settings: " + err.message,
						"error",
					);
				}
			});
		}

		if (btnSavePattern && formPattern) {
			btnSavePattern.addEventListener("click", async () => {
				const pat =
					this.currentState?.pattern ||
					selPattern?.value ||
					"general_booster";
				const inputs = formPattern.querySelectorAll("input[data-key]");
				const settingsToSave = {};
				inputs.forEach((inp) => {
					settingsToSave[inp.dataset.key] = inp.value;
				});

				try {
					await bridge.send("alt:save_pattern_settings", {
						pattern: pat,
						settings: settingsToSave,
					});
					bridge.toast(`Saved custom settings for ${pat}`, "info");
					closePatternModal();
				} catch (err) {
					bridge.toast(
						"Failed to save pattern settings: " + err.message,
						"error",
					);
				}
			});
		}

		const btnCopyField = container.querySelector("#btn-copy-field");
		if (btnCopyField) {
			btnCopyField.addEventListener("click", async () => {
				if (!this.currentState) return;
				const patternName =
					this.currentState.pattern ||
					selPattern?.value ||
					"general_booster";
				let customSettings = {};
				try {
					const res = await bridge.send("alt:get_pattern_settings", {
						pattern: patternName,
					});
					if (res && Array.isArray(res.settings)) {
						for (const s of res.settings) {
							if (s && s.key) {
								customSettings[s.key] =
									s.value !== undefined ? s.value : s.default;
							}
						}
					}
				} catch (e) {
					console.warn(
						"Failed to fetch pattern custom settings for copying:",
						e,
					);
				}

				const payload = {
					type: "field_settings",
					version: 1,
					default_field: this.currentState.default_field || "pepper",
					pattern: patternName,
					pattern_size: this.currentState.pattern_size ?? 1,
					pattern_width: this.currentState.pattern_width ?? 1,
					sprinkler_y: this.sprinklerY ?? 0,
					sprinkler_x: this.sprinklerX ?? 0,
					rot_lr_amount: this.currentState.rot_lr_amount ?? 0,
					rot_lr_dir: this.currentState.rot_lr_dir || "Right",
					camera_pitch: this.currentState.camera_pitch ?? 4,
					custom_settings: customSettings,
				};
				await bridge.writeClipboard(JSON.stringify(payload, null, 2));
				bridge.toast("Field settings copied to clipboard (JSON)", "info");
			});
		}

		const btnPasteField = container.querySelector("#btn-paste-field");
		if (btnPasteField) {
			btnPasteField.addEventListener("click", async () => {
				try {
					const raw = (await bridge.readClipboard()).trim();
					if (!raw) {
						bridge.toast("Clipboard is empty", "error");
						return;
					}

					let parsed = null;
					if (raw.startsWith("{")) {
						parsed = JSON.parse(raw);
					} else {
						const parts = raw.split("|");
						if (parts.length === 8) {
							parsed = {
								default_field: parts[0],
								pattern: parts[1],
								pattern_size: parseInt(parts[2]) || 1,
								pattern_width: parseInt(parts[3]) || 1,
								sprinkler_location: parts[4],
								sprinkler_distance: parseInt(parts[5]) || 1,
								rot_lr_amount: parseInt(parts[6]) || 0,
								rot_lr_dir: parts[7],
							};
						}
					}

					if (!parsed) {
						bridge.toast("Invalid field settings format", "error");
						return;
					}

					const updates = [
						{ key: "default_field", val: parsed.default_field },
						{ key: "pattern", val: parsed.pattern },
						{ key: "pattern_size", val: parsed.pattern_size },
						{ key: "pattern_width", val: parsed.pattern_width },
						{ key: "sprinkler_y", val: parsed.sprinkler_y },
						{ key: "sprinkler_x", val: parsed.sprinkler_x },
						{ key: "rot_lr_amount", val: parsed.rot_lr_amount },
						{ key: "rot_lr_dir", val: parsed.rot_lr_dir },
						{ key: "camera_pitch", val: parsed.camera_pitch },
					];

					for (const u of updates) {
						if (u.val !== undefined) {
							await bridge.send("alt:update_setting", {
								key: u.key,
								value: u.val,
							});
						}
					}

					if (
						parsed.custom_settings &&
						typeof parsed.custom_settings === "object"
					) {
						const targetPattern =
							parsed.pattern ||
							this.currentState?.pattern ||
							"general_booster";
						try {
							await bridge.send("alt:save_pattern_settings", {
								pattern: targetPattern,
								settings: parsed.custom_settings,
							});
						} catch (err) {
							console.warn(
								"Failed to save pattern custom settings:",
								err,
							);
						}
					}

					bridge.toast("Field settings applied from clipboard!", "info");
				} catch (e) {
					bridge.toast(
						"Error pasting field settings: " + e.message,
						"error",
					);
				}
			});
		}

		this.initSliders(container, bridge);
		this.initSprinklerSteppers(container, bridge);
		this.initFieldPreview(container, bridge);
		this.initRotationDial(container, bridge);
		this.initPitchArc(container, bridge);

		this.fieldDropdown = this.setupDropdown({
			wrapId: "wrap-alt-field",
			triggerId: "trigger-alt-field",
			menuId: "menu-alt-field",
			textId: "text-alt-field",
			iconId: "icon-alt-field",
			selId: "sel-alt-field",
			withIcons: true,
		});

		this.patternDropdown = this.setupDropdown({
			wrapId: "wrap-alt-pattern",
			triggerId: "trigger-alt-pattern",
			menuId: "menu-alt-pattern",
			textId: "text-alt-pattern",
			iconId: null,
			selId: "sel-alt-pattern",
			withIcons: false,
		});

		const unsub = bridge.onState("alt", (state) => {
			this.currentState = state;
			this.renderState(container, state);
		});
		this.unsubscribers.push(unsub);

		const inputMoveSpeed = container.querySelector("#num-alt-movespeed");
		if (inputMoveSpeed && typeof bridge.autoScaleInput === "function") {
			bridge.autoScaleInput(inputMoveSpeed, {
				minWidth: 40,
				maxWidth: 65,
				padding: 12,
			});
		}

		if (typeof bridge.attachScrubby === "function") {
			const inputSize = container.querySelector("#num-alt-size");
			const labelSize = inputSize?.previousElementSibling;
			bridge.attachScrubby(inputSize, labelSize, {
				min: 1,
				max: 10,
				step: 1,
				decimals: 0,
			});

			const inputWidth = container.querySelector("#num-alt-width");
			const labelWidth = inputWidth?.previousElementSibling;
			bridge.attachScrubby(inputWidth, labelWidth, {
				min: 1,
				max: 10,
				step: 1,
				decimals: 0,
			});
		}
	},

	setupDropdown({
		wrapId,
		triggerId,
		menuId,
		textId,
		iconId,
		selId,
		withIcons,
	}) {
		const wrap = this.container.querySelector(`#${wrapId}`);
		const trigger = this.container.querySelector(`#${triggerId}`);
		const menu = this.container.querySelector(`#${menuId}`);
		const text = this.container.querySelector(`#${textId}`);
		const icon = iconId ? this.container.querySelector(`#${iconId}`) : null;
		const sel = this.container.querySelector(`#${selId}`);

		if (!wrap || !trigger || !menu || !sel) return null;

		const syncOptions = () => {
			menu.innerHTML = "";
			Array.from(sel.options).forEach((opt) => {
				const item = document.createElement("div");
				item.className = "custom-select-option";
				item.dataset.value = opt.value;

				if (withIcons) {
					const img = document.createElement("img");
					img.className = "custom-select-option-icon";
					img.src = this.getFieldIcon(opt.value);
					img.onerror = () => {
						img.style.display = "none";
					};
					img.alt = "";
					item.appendChild(img);
				}

				const label = document.createElement("span");
				label.className = "custom-select-option-text";
				label.textContent = opt.textContent;
				item.appendChild(label);

				if (opt.value === sel.value) {
					item.classList.add("selected");
				}

				item.addEventListener("click", (e) => {
					e.stopPropagation();
					if (sel.value !== opt.value) {
						sel.value = opt.value;
						sel.dispatchEvent(new Event("change", { bubbles: true }));
					}
					syncSelection();
					closeMenu();
				});

				menu.appendChild(item);
			});
			syncSelection();
		};

		const syncSelection = () => {
			const curVal = sel.value;
			const opt =
				sel.querySelector(`option[value="${curVal}"]`) || sel.options[0];
			if (opt) {
				if (text) text.textContent = opt.textContent;
				if (icon && withIcons) icon.src = this.getFieldIcon(opt.value);
			} else if (text) {
				text.textContent = curVal || "";
			}

			menu.querySelectorAll(".custom-select-option").forEach((el) => {
				el.classList.toggle("selected", el.dataset.value === curVal);
			});
		};

		const openMenu = () => {
			menu.classList.remove("hidden");
			wrap.classList.add("open");
			const curSelected = menu.querySelector(
				".custom-select-option.selected",
			);
			if (curSelected) curSelected.scrollIntoView({ block: "nearest" });
		};

		const closeMenu = () => {
			menu.classList.add("hidden");
			wrap.classList.remove("open");
		};

		trigger.addEventListener("click", (e) => {
			e.stopPropagation();
			const isOpen = wrap.classList.contains("open");
			if (isOpen) {
				closeMenu();
			} else {
				this.container
					.querySelectorAll(".custom-select-wrap.open")
					.forEach((w) => {
						if (w !== wrap) {
							w.classList.remove("open");
							w.querySelector(".custom-select-menu")?.classList.add(
								"hidden",
							);
						}
					});
				openMenu();
			}
		});

		trigger.addEventListener("keydown", (e) => {
			if (e.key === "Enter" || e.key === " ") {
				e.preventDefault();
				trigger.click();
			} else if (e.key === "Escape") {
				closeMenu();
			}
		});

		sel.addEventListener("change", syncSelection);

		const onDocClick = (e) => {
			if (!wrap.contains(e.target)) {
				closeMenu();
			}
		};
		document.addEventListener("click", onDocClick);
		this.unsubscribers.push(() =>
			document.removeEventListener("click", onDocClick),
		);

		syncOptions();
		return { syncOptions, syncSelection };
	},

	initSliders(container, bridge) {
		const trackHive = container.querySelector("#hive-slot-track");
		const dotHive = container.querySelector("#hive-slot-dot");
		const lblHive = container.querySelector("#lbl-alt-hive-slot");
		const hiddenHive = container.querySelector("#num-alt-hive-slot");

		const rangeAlt = container.querySelector("#range-alt-number");
		const lblAlt = container.querySelector("#lbl-alt-number");
		const hiddenAlt = container.querySelector("#num-alt-number");

		const updateSliderStyle = (slider, min, max) => {
			if (!slider) return;
			const pct = Math.max(
				0,
				Math.min(100, ((slider.value - min) / (max - min)) * 100),
			);
			slider.style.setProperty("--slider-percent", `${pct}%`);
		};

		const setHiveSlot = async (slot, save = true) => {
			slot = Math.max(1, Math.min(6, parseInt(slot) || 1));
			const pct = ((6 - slot) / 5) * 100;
			if (dotHive) {
				dotHive.style.left = `${pct}%`;
			}
			if (trackHive) {
				trackHive.querySelectorAll(".hive-slot-notch").forEach((el) => {
					el.classList.toggle(
						"active",
						parseInt(el.dataset.slot) === slot,
					);
				});
			}
			if (lblHive) lblHive.textContent = `Slot ${slot}`;
			if (hiddenHive) hiddenHive.value = slot;

			if (save) {
				await bridge
					.send("alt:update_setting", { key: "hive_slot", value: slot })
					.catch((e) => bridge.toast(e.message, "error"));
			}
		};

		if (trackHive) {
			trackHive.querySelectorAll(".hive-slot-notch").forEach((notch) => {
				notch.addEventListener("click", (e) => {
					e.stopPropagation();
					const slot = parseInt(notch.dataset.slot) || 1;
					setHiveSlot(slot, true);
				});
			});

			const getSlotFromEvent = (e) => {
				const notches = Array.from(
					trackHive.querySelectorAll(".hive-slot-notch"),
				);
				if (!notches.length) return 1;
				let closestSlot = 1;
				let minDistance = Infinity;
				notches.forEach((n) => {
					const rect = n.getBoundingClientRect();
					const centerX = rect.left + rect.width / 2;
					const dist = Math.abs(e.clientX - centerX);
					if (dist < minDistance) {
						minDistance = dist;
						closestSlot = parseInt(n.dataset.slot) || 1;
					}
				});
				return closestSlot;
			};

			let isDraggingHive = false;

			trackHive.addEventListener("mousedown", (e) => {
				isDraggingHive = true;
				const slot = getSlotFromEvent(e);
				setHiveSlot(slot, true);
			});

			window.addEventListener("mousemove", (e) => {
				if (!isDraggingHive) return;
				const slot = getSlotFromEvent(e);
				setHiveSlot(slot, false);
			});

			window.addEventListener("mouseup", (e) => {
				if (!isDraggingHive) return;
				isDraggingHive = false;
				const slot = getSlotFromEvent(e);
				setHiveSlot(slot, true);
			});
		}
		this.setHiveSlot = setHiveSlot;
		setHiveSlot(1, false);

		if (rangeAlt) {
			rangeAlt.addEventListener("input", () => {
				const val = parseInt(rangeAlt.value) || 1;
				if (lblAlt) lblAlt.textContent = `Alt ${val}`;
				if (hiddenAlt) hiddenAlt.value = val;
				updateSliderStyle(rangeAlt, 1, 10);
			});
			rangeAlt.addEventListener("change", async () => {
				const val = parseInt(rangeAlt.value) || 1;
				await bridge
					.send("alt:update_setting", { key: "alt_number", value: val })
					.catch((e) => bridge.toast(e.message, "error"));
			});
			updateSliderStyle(rangeAlt, 1, 10);
		}
	},

	formatAxisY(y) {
		y = parseFloat(y) || 0;
		if (y > 0) return `↑ ${y}`;
		if (y < 0) return `↓ ${Math.abs(y)}`;
		return "— 0";
	},

	formatAxisX(x) {
		x = parseFloat(x) || 0;
		if (x > 0) return `→ ${x}`;
		if (x < 0) return `← ${Math.abs(x)}`;
		return "— 0";
	},

	attachHoldStepper(btn, onStep, onRelease) {
		if (!btn) return;
		let holdTimer = null;
		let repeatTimer = null;
		let didRepeat = false;

		const stop = (shouldNotify) => {
			if (holdTimer) {
				clearTimeout(holdTimer);
				holdTimer = null;
			}
			if (repeatTimer) {
				clearInterval(repeatTimer);
				repeatTimer = null;
			}
			if (shouldNotify && didRepeat && typeof onRelease === "function") {
				onRelease();
			}
			didRepeat = false;
		};

		btn.addEventListener("mousedown", (e) => {
			if (e.button !== 0) return;
			stop(false);
			onStep(false);
			holdTimer = setTimeout(() => {
				didRepeat = true;
				onStep(true);
				repeatTimer = setInterval(() => onStep(true), 80);
			}, 350);
		});

		btn.addEventListener("mouseup", () => stop(true));
		btn.addEventListener("mouseleave", () => stop(true));
		window.addEventListener("blur", () => stop(false));
	},

	initSprinklerSteppers(container, bridge) {
		const lblY = container.querySelector("#lbl-sprinkler-y");
		const lblX = container.querySelector("#lbl-sprinkler-x");
		const hiddenY = container.querySelector("#num-alt-sprinkler-y");
		const hiddenX = container.querySelector("#num-alt-sprinkler-x");

		const btnYUp = container.querySelector("#btn-step-y-up");
		const btnYDown = container.querySelector("#btn-step-y-down");
		const btnXRight = container.querySelector("#btn-step-x-right");
		const btnXLeft = container.querySelector("#btn-step-x-left");

		const updateSprinkler = async (newY, newX, save = true) => {
			const curField =
				this.currentState?.default_field ||
				container.querySelector("#sel-alt-field")?.value ||
				"pepper";
			const dims = this.fieldSizes[curField] || { width: 30, height: 20 };
			const maxY = (dims.height - 1) / 2;
			const maxX = (dims.width - 1) / 2;

			newY = Math.round(Math.max(-maxY, Math.min(maxY, newY)) * 10) / 10;
			newX = Math.round(Math.max(-maxX, Math.min(maxX, newX)) * 10) / 10;

			this.sprinklerY = newY;
			this.sprinklerX = newX;

			if (lblY) lblY.textContent = this.formatAxisY(newY);
			if (lblX) lblX.textContent = this.formatAxisX(newX);
			if (hiddenY) hiddenY.value = newY;
			if (hiddenX) hiddenX.value = newX;

			if (save) {
				await bridge
					.send("alt:update_setting", { key: "sprinkler_y", value: newY })
					.catch(() => {});
				await bridge
					.send("alt:update_setting", { key: "sprinkler_x", value: newX })
					.catch(() => {});
			}
		};

		this.attachHoldStepper(
			btnYUp,
			(rep) => updateSprinkler(this.sprinklerY + 0.5, this.sprinklerX, !rep),
			() => updateSprinkler(this.sprinklerY, this.sprinklerX, true),
		);
		this.attachHoldStepper(
			btnYDown,
			(rep) => updateSprinkler(this.sprinklerY - 0.5, this.sprinklerX, !rep),
			() => updateSprinkler(this.sprinklerY, this.sprinklerX, true),
		);
		this.attachHoldStepper(
			btnXRight,
			(rep) => updateSprinkler(this.sprinklerY, this.sprinklerX + 0.5, !rep),
			() => updateSprinkler(this.sprinklerY, this.sprinklerX, true),
		);
		this.attachHoldStepper(
			btnXLeft,
			(rep) => updateSprinkler(this.sprinklerY, this.sprinklerX - 0.5, !rep),
			() => updateSprinkler(this.sprinklerY, this.sprinklerX, true),
		);

		this.updateSprinklerCoords = updateSprinkler;
	},

	initFieldPreview(container, bridge) {
		const btnOpen = container.querySelector("#btn-open-field-preview");
		const modal = container.querySelector("#modal-field-preview");
		const btnClose = container.querySelector("#btn-close-field-preview");
		const btnCancel = container.querySelector("#btn-cancel-field-preview");
		const btnApply = container.querySelector("#btn-apply-field-preview");
		const btnResetCenter = container.querySelector(
			"#btn-preview-reset-center",
		);
		const btnReplay = container.querySelector("#btn-preview-replay");

		const titleDims = container.querySelector("#lbl-field-preview-dims");
		const svg = container.querySelector("#preview-field-svg");
		const gridGroup = container.querySelector("#preview-grid-group");
		const trail = container.querySelector("#preview-walk-trail");
		const pin = container.querySelector("#preview-sprinkler-pin");
		const playerArrow = container.querySelector("#preview-player-arrow");

		const modalLblY = container.querySelector("#modal-lbl-sprinkler-y");
		const modalLblX = container.querySelector("#modal-lbl-sprinkler-x");
		const modalBtnYUp = container.querySelector("#modal-btn-step-y-up");
		const modalBtnYDown = container.querySelector("#modal-btn-step-y-down");
		const modalBtnXRight = container.querySelector("#modal-btn-step-x-right");
		const modalBtnXLeft = container.querySelector("#modal-btn-step-x-left");

		if (!btnOpen || !modal || !svg) return;

		let tempY = 0;
		let tempX = 0;
		let stepUnit = 0.5;
		let isDraggingPin = false;
		let animTimeouts = [];
		let animGeneration = 0;

		const stepUnitBtns = container.querySelectorAll(
			"#preview-step-units .step-unit-btn",
		);
		stepUnitBtns.forEach((btn) => {
			btn.addEventListener("click", () => {
				stepUnitBtns.forEach((b) => b.classList.remove("active"));
				btn.classList.add("active");
				stepUnit = parseFloat(btn.dataset.step) || 0.5;
			});
		});

		const clearAnimTimeouts = () => {
			animGeneration++;
			animTimeouts.forEach((t) => clearTimeout(t));
			animTimeouts = [];
		};

		const closeModal = () => {
			modal.classList.add("hidden");
			modal.style.display = "none";
			clearAnimTimeouts();
		};

		if (btnClose) btnClose.addEventListener("click", closeModal);
		if (btnCancel) btnCancel.addEventListener("click", closeModal);

		const cx = 270,
			cy = 170;

		const renderFieldGrid = (fieldName) => {
			const dims = this.fieldSizes[fieldName] || {
				name: "Field",
				width: 30,
				height: 20,
			};
			const titleDims =
				container.querySelector("#lbl-field-preview-text") ||
				container.querySelector("#lbl-field-preview-dims");
			const sizeDims = container.querySelector("#lbl-field-preview-size");
			const iconDims = container.querySelector("#lbl-field-preview-icon");
			if (titleDims) titleDims.textContent = dims.name;
			if (sizeDims)
				sizeDims.textContent = `(${dims.width} × ${dims.height})`;
			if (iconDims) iconDims.src = this.getFieldIcon(fieldName);

			const maxW = 510,
				maxH = 310;
			const cellSize = Math.min(maxW / dims.width, maxH / dims.height);
			const totalW = dims.width * cellSize;
			const totalH = dims.height * cellSize;
			const originX = cx - totalW / 2;
			const originY = cy - totalH / 2;

			let gridHtml = "";
			gridHtml += `<rect x="${originX.toFixed(1)}" y="${originY.toFixed(1)}" width="${totalW.toFixed(1)}" height="${totalH.toFixed(1)}" fill="rgba(255,255,255,0.015)" stroke="rgba(255,255,255,0.12)" stroke-width="1.2" rx="4" />`;

			for (let r = 0; r < dims.height; r++) {
				for (let c = 0; c < dims.width; c++) {
					const gx = originX + c * cellSize;
					const gy = originY + r * cellSize;
					gridHtml += `<rect x="${gx.toFixed(1)}" y="${gy.toFixed(1)}" width="${cellSize.toFixed(1)}" height="${cellSize.toFixed(1)}" class="preview-flower-tile" />`;
				}
			}
			gridGroup.innerHTML = gridHtml;

			return { dims, cellSize, originX, originY, totalW, totalH };
		};

		let currentGeom = renderFieldGrid("pepper");

		const coordsToPixels = (y, x) => {
			const dy = -y * currentGeom.cellSize;
			const dx = x * currentGeom.cellSize;
			return { px: cx + dx, py: cy + dy };
		};

		const snapToStep = (val, maxLimit) => {
			const maxStep = Math.floor((maxLimit + 1e-9) / stepUnit) * stepUnit;
			const clamped = Math.max(-maxStep, Math.min(maxStep, val));
			const snapped = Math.round(clamped / stepUnit) * stepUnit;
			return (
				Math.round(Math.max(-maxStep, Math.min(maxStep, snapped)) * 10) / 10
			);
		};

		const stepAxis = (cur, delta, maxLimit) => {
			const next = Math.round((cur + delta) * 10) / 10;
			if (Math.abs(next) <= maxLimit + 1e-9) return next;
			return cur;
		};

		const eventToCoords = (e) => {
			const rect = svg.getBoundingClientRect();
			const scaleX = 540 / (rect.width || 540);
			const scaleY = 340 / (rect.height || 340);

			const mx = (e.clientX - rect.left) * scaleX - cx;
			const my = (e.clientY - rect.top) * scaleY - cy;

			let y = -my / (currentGeom.cellSize || 1);
			let x = mx / (currentGeom.cellSize || 1);

			const maxY = (currentGeom.dims.height - 1) / 2;
			const maxX = (currentGeom.dims.width - 1) / 2;

			y = snapToStep(y, maxY);
			x = snapToStep(x, maxX);

			return { y, x };
		};

		const updateTempPosition = (y, x, animate = true) => {
			const maxY = (currentGeom.dims.height - 1) / 2;
			const maxX = (currentGeom.dims.width - 1) / 2;

			tempY = Math.round(Math.max(-maxY, Math.min(maxY, y)) * 10) / 10;
			tempX = Math.round(Math.max(-maxX, Math.min(maxX, x)) * 10) / 10;

			if (modalLblY) modalLblY.textContent = this.formatAxisY(tempY);
			if (modalLblX) modalLblX.textContent = this.formatAxisX(tempX);

			const { px, py } = coordsToPixels(tempY, tempX);

			if (pin)
				pin.setAttribute(
					"transform",
					`translate(${px.toFixed(1)}, ${py.toFixed(1)})`,
				);
			if (trail) {
				if (Math.abs(tempY) > 0.01 && Math.abs(tempX) > 0.01) {
					trail.setAttribute(
						"points",
						`${cx},${cy} ${cx},${py.toFixed(1)} ${px.toFixed(1)},${py.toFixed(1)}`,
					);
				} else {
					trail.setAttribute(
						"points",
						`${cx},${cy} ${px.toFixed(1)},${py.toFixed(1)}`,
					);
				}
			}

			if (animate) playArrivalSequence(tempY, tempX);
		};

		const shortestDelta = (fromDeg, toDeg) => {
			let diff = (toDeg - fromDeg) % 360;
			if (diff > 180) diff -= 360;
			if (diff < -180) diff += 360;
			return diff;
		};

		const playArrivalSequence = async (y, x) => {
			clearAnimTimeouts();
			if (!playerArrow) return;

			const gen = animGeneration;
			const isCancelled = () => gen !== animGeneration;

			const { px, py } = coordsToPixels(y, x);
			const targetRot = (((this.currentLookAngle || 0) % 360) + 360) % 360;

			const hasY = Math.abs(y) > 0.01;
			const hasX = Math.abs(x) > 0.01;

			let curAngle = 0;

			playerArrow.style.transition = "none";
			playerArrow.setAttribute(
				"transform",
				`translate(${cx}, ${cy}) rotate(0)`,
			);

			const sleep = (ms) =>
				new Promise((res) => {
					const t = setTimeout(res, ms);
					animTimeouts.push(t);
				});

			await sleep(60);
			if (isCancelled()) return;

			const rotateTo = async (posX, posY, targetAngle) => {
				const delta = shortestDelta(curAngle, targetAngle);
				if (Math.abs(delta) >= 1) {
					curAngle += delta;
					playerArrow.style.transition =
						"transform 0.22s cubic-bezier(0.2, 0, 0, 1)";
					playerArrow.setAttribute(
						"transform",
						`translate(${posX.toFixed(1)}, ${posY.toFixed(1)}) rotate(${curAngle})`,
					);
					await sleep(220 + 120);
				} else {
					await sleep(60);
				}
			};

			const walkTo = async (targetX, targetY) => {
				playerArrow.style.transition =
					"transform 0.35s cubic-bezier(0.25, 1, 0.5, 1)";
				playerArrow.setAttribute(
					"transform",
					`translate(${targetX.toFixed(1)}, ${targetY.toFixed(1)}) rotate(${curAngle})`,
				);
				await sleep(350 + 130);
			};

			if (hasY) {
				const angleY = y > 0 ? 0 : 180;
				await rotateTo(cx, cy, angleY);
				if (isCancelled()) return;

				await walkTo(cx, py);
				if (isCancelled()) return;

				if (hasX) {
					const angleX = x > 0 ? 90 : 270;
					await rotateTo(cx, py, angleX);
					if (isCancelled()) return;

					await walkTo(px, py);
					if (isCancelled()) return;

					await rotateTo(px, py, targetRot);
				} else {
					await rotateTo(cx, py, targetRot);
				}
			} else if (hasX) {
				const angleX = x > 0 ? 90 : 270;
				await rotateTo(cx, cy, angleX);
				if (isCancelled()) return;

				await walkTo(px, cy);
				if (isCancelled()) return;

				await rotateTo(px, cy, targetRot);
			} else {
				await sleep(80);
				if (isCancelled()) return;
				await rotateTo(cx, cy, targetRot);
			}
		};

		btnOpen.addEventListener("click", () => {
			const curField =
				this.currentState?.default_field ||
				container.querySelector("#sel-alt-field")?.value ||
				"pepper";
			currentGeom = renderFieldGrid(curField);

			tempY = this.sprinklerY;
			tempX = this.sprinklerX;

			updateTempPosition(tempY, tempX, false);

			modal.classList.remove("hidden");
			modal.style.display = "flex";

			playArrivalSequence(tempY, tempX);
		});

		svg.addEventListener("mousedown", (e) => {
			isDraggingPin = true;
			const { y, x } = eventToCoords(e);
			updateTempPosition(y, x, false);
		});

		window.addEventListener("mousemove", (e) => {
			if (!isDraggingPin) return;
			const { y, x } = eventToCoords(e);
			updateTempPosition(y, x, false);
		});

		window.addEventListener("mouseup", (e) => {
			if (!isDraggingPin) return;
			isDraggingPin = false;
			const { y, x } = eventToCoords(e);
			updateTempPosition(y, x, true);
		});

		this.attachHoldStepper(
			modalBtnYUp,
			(rep) =>
				updateTempPosition(
					stepAxis(tempY, stepUnit, (currentGeom.dims.height - 1) / 2),
					tempX,
					!rep,
				),
			() => playArrivalSequence(tempY, tempX),
		);
		this.attachHoldStepper(
			modalBtnYDown,
			(rep) =>
				updateTempPosition(
					stepAxis(tempY, -stepUnit, (currentGeom.dims.height - 1) / 2),
					tempX,
					!rep,
				),
			() => playArrivalSequence(tempY, tempX),
		);
		this.attachHoldStepper(
			modalBtnXRight,
			(rep) =>
				updateTempPosition(
					tempY,
					stepAxis(tempX, stepUnit, (currentGeom.dims.width - 1) / 2),
					!rep,
				),
			() => playArrivalSequence(tempY, tempX),
		);
		this.attachHoldStepper(
			modalBtnXLeft,
			(rep) =>
				updateTempPosition(
					tempY,
					stepAxis(tempX, -stepUnit, (currentGeom.dims.width - 1) / 2),
					!rep,
				),
			() => playArrivalSequence(tempY, tempX),
		);

		if (btnResetCenter)
			btnResetCenter.addEventListener("click", () =>
				updateTempPosition(0, 0, true),
			);
		if (btnReplay)
			btnReplay.addEventListener("click", () =>
				playArrivalSequence(tempY, tempX),
			);

		if (btnApply) {
			btnApply.addEventListener("click", async () => {
				if (typeof this.updateSprinklerCoords === "function") {
					await this.updateSprinklerCoords(tempY, tempX, true);
				}
				bridge.toast("Sprinkler position applied", "info");
				closeModal();
			});
		}
	},

	initRotationDial(container, bridge) {
		const svg = container.querySelector("#rot-dial-svg");
		const ticksGroup = container.querySelector("#rot-ticks-group");
		const handle = container.querySelector("#rot-camera-handle");
		const playerIcon = container.querySelector("#rot-player-icon");
		const sightLine = container.querySelector("#rot-sight-line");
		const lblVal = container.querySelector("#lbl-rot-value");
		const hiddenAmt = container.querySelector("#num-alt-rot-amount");
		const hiddenDir = container.querySelector("#sel-alt-rot-dir");

		if (!svg || !ticksGroup) return;

		const cx = 50,
			cy = 50,
			R = 30;

		let ticksHtml = "";
		this.rotTicks.forEach((t, i) => {
			const rad = (t.angleDeg * Math.PI) / 180;
			const x1 = cx + (R - 3) * Math.cos(rad);
			const y1 = cy + (R - 3) * Math.sin(rad);
			const x2 = cx + (R + 3) * Math.cos(rad);
			const y2 = cy + (R + 3) * Math.sin(rad);
			const lx = cx + (R + 7.5) * Math.cos(rad);
			const ly = cy + (R + 7.5) * Math.sin(rad);
			ticksHtml += `
                <line x1="${x1.toFixed(1)}" y1="${y1.toFixed(1)}" x2="${x2.toFixed(1)}" y2="${y2.toFixed(1)}" class="dial-tick" data-tick="${i}" />
                ${t.label ? `<text x="${lx.toFixed(1)}" y="${ly.toFixed(1)}" class="dial-tick-label" data-tick="${i}">${t.label}</text>` : ""}
            `;
		});
		ticksGroup.innerHTML = ticksHtml;

		let isDraggingRot = false;

		const setRotationByIndex = async (idx, save = true) => {
			const t = this.rotTicks[idx];
			if (!t) return;

			const rad = (t.angleDeg * Math.PI) / 180;
			const hx = cx + R * Math.cos(rad);
			const hy = cy + R * Math.sin(rad);

			const lookAngle = (t.angleDeg - 90 + 360) % 360;
			this.currentLookAngle = lookAngle;

			if (handle) {
				handle.setAttribute(
					"transform",
					`translate(${hx.toFixed(1)}, ${hy.toFixed(1)}) rotate(${lookAngle})`,
				);
			}

			if (sightLine) {
				sightLine.setAttribute("x1", hx.toFixed(1));
				sightLine.setAttribute("y1", hy.toFixed(1));
				sightLine.setAttribute("x2", cx);
				sightLine.setAttribute("y2", cy);
			}

			if (playerIcon) {
				playerIcon.setAttribute(
					"transform",
					`translate(${cx}, ${cy}) rotate(${lookAngle})`,
				);
			}

			if (lblVal) lblVal.textContent = t.fullLabel;
			if (hiddenAmt) hiddenAmt.value = t.amt;
			if (hiddenDir) hiddenDir.value = t.dir;

			if (save) {
				await bridge
					.send("alt:update_setting", {
						key: "rot_lr_amount",
						value: t.amt,
					})
					.catch(() => {});
				await bridge
					.send("alt:update_setting", { key: "rot_lr_dir", value: t.dir })
					.catch(() => {});
			}
		};

		const getNearestIndexFromEvent = (e) => {
			const rect = svg.getBoundingClientRect();
			const scaleX = 100 / (rect.width || 100);
			const scaleY = 100 / (rect.height || 100);
			const mx = (e.clientX - rect.left) * scaleX - cx;
			const my = (e.clientY - rect.top) * scaleY - cy;
			let deg = (Math.atan2(my, mx) * 180) / Math.PI;
			if (deg < 0) deg += 360;

			let closestIdx = 0;
			let minDiff = 999;
			this.rotTicks.forEach((t, i) => {
				let diff = Math.abs(deg - t.angleDeg);
				if (diff > 180) diff = 360 - diff;
				if (diff < minDiff) {
					minDiff = diff;
					closestIdx = i;
				}
			});
			return closestIdx;
		};

		ticksGroup
			.querySelectorAll(".dial-tick, .dial-tick-label")
			.forEach((el) => {
				const handleDirectSelect = (e) => {
					e.stopPropagation();
					const idx = parseInt(el.dataset.tick);
					if (!isNaN(idx)) setRotationByIndex(idx, true);
				};
				el.addEventListener("mousedown", handleDirectSelect);
				el.addEventListener("click", handleDirectSelect);
			});

		svg.addEventListener("mousedown", (e) => {
			isDraggingRot = true;
			const idx = getNearestIndexFromEvent(e);
			setRotationByIndex(idx, true);
		});

		window.addEventListener("mousemove", (e) => {
			if (!isDraggingRot) return;
			const idx = getNearestIndexFromEvent(e);
			setRotationByIndex(idx, false);
		});

		window.addEventListener("mouseup", (e) => {
			if (!isDraggingRot) return;
			isDraggingRot = false;
			const idx = getNearestIndexFromEvent(e);
			setRotationByIndex(idx, true);
		});

		this.setRotationByIndex = setRotationByIndex;
		setRotationByIndex(0, false);
	},

	formatPitchLabel(pitch) {
		if (pitch === 4) return "0 (Default)";
		if (pitch < 4) {
			const up = 4 - pitch;
			return up === 4 ? "4 Up (Top)" : `${up} Up`;
		}
		const down = pitch - 4;
		return down === 8 ? "8 Down (Bottom)" : `${down} Down`;
	},

	initPitchArc(container, bridge) {
		const svg = container.querySelector("#pitch-dial-svg");
		const arcTrack = container.querySelector("#pitch-arc-track");
		const ticksGroup = container.querySelector("#pitch-ticks-group");
		const handle = container.querySelector("#pitch-camera-handle");
		const sightLine = container.querySelector("#pitch-sight-line");
		const lblVal = container.querySelector("#lbl-pitch-value");
		const hiddenPitch = container.querySelector("#num-alt-pitch");

		if (!svg || !ticksGroup || !handle) return;

		const hx = 34,
			hy = 50,
			R = 36;
		const startDeg = -70;
		const endDeg = 70;
		const totalSteps = 12;

		const startRad = (startDeg * Math.PI) / 180;
		const endRad = (endDeg * Math.PI) / 180;
		const sx = hx + R * Math.cos(startRad);
		const sy = hy + R * Math.sin(startRad);
		const ex = hx + R * Math.cos(endRad);
		const ey = hy + R * Math.sin(endRad);

		if (arcTrack) {
			arcTrack.setAttribute(
				"d",
				`M ${sx.toFixed(1)} ${sy.toFixed(1)} A ${R} ${R} 0 0 1 ${ex.toFixed(1)} ${ey.toFixed(1)}`,
			);
		}

		let ticksHtml = "";
		for (let p = 0; p <= totalSteps; p++) {
			const frac = p / totalSteps;
			const deg = startDeg + frac * (endDeg - startDeg);
			const rad = (deg * Math.PI) / 180;
			const isDefault = p === 4;
			const tickLen = 3;
			const x1 = hx + (R - tickLen) * Math.cos(rad);
			const y1 = hy + (R - tickLen) * Math.sin(rad);
			const x2 = hx + (R + tickLen) * Math.cos(rad);
			const y2 = hy + (R + tickLen) * Math.sin(rad);

			let labelHtml = "";
			if (p === 0) {
				const lx = hx + (R + 8.5) * Math.cos(rad);
				const ly = hy + (R + 8.5) * Math.sin(rad);
				labelHtml = `<text x="${lx.toFixed(1)}" y="${ly.toFixed(1)}" class="dial-tick-label" data-pitch="0">4U</text>`;
			} else if (p === 12) {
				const lx = hx + (R + 8.5) * Math.cos(rad);
				const ly = hy + (R + 8.5) * Math.sin(rad);
				labelHtml = `<text x="${lx.toFixed(1)}" y="${ly.toFixed(1)}" class="dial-tick-label" data-pitch="12">8D</text>`;
			}

			ticksHtml += `
                <line x1="${x1.toFixed(1)}" y1="${y1.toFixed(1)}" x2="${x2.toFixed(1)}" y2="${y2.toFixed(1)}" class="dial-tick ${isDefault ? "tick-default-highlight" : ""}" data-pitch="${p}" />
                ${labelHtml}
            `;
		}
		ticksGroup.innerHTML = ticksHtml;

		ticksGroup
			.querySelectorAll(".dial-tick, .dial-tick-label")
			.forEach((el) => {
				el.addEventListener("click", (e) => {
					e.stopPropagation();
					const p = parseInt(el.dataset.pitch);
					if (!isNaN(p)) setPitch(p, true);
				});
			});

		const setPitch = async (pitch, save = true) => {
			pitch = Math.max(0, Math.min(12, Math.round(pitch)));
			const frac = pitch / totalSteps;
			const deg = startDeg + frac * (endDeg - startDeg);
			const rad = (deg * Math.PI) / 180;

			const px = hx + R * Math.cos(rad);
			const py = hy + R * Math.sin(rad);

			const camRot = deg - 90;
			handle.setAttribute(
				"transform",
				`translate(${px.toFixed(1)}, ${py.toFixed(1)}) rotate(${camRot})`,
			);
			if (sightLine) {
				sightLine.setAttribute("x1", px.toFixed(1));
				sightLine.setAttribute("y1", py.toFixed(1));
				sightLine.setAttribute("x2", hx);
				sightLine.setAttribute("y2", hy);
			}

			ticksGroup
				.querySelectorAll(".dial-tick, .dial-tick-label")
				.forEach((el) => {
					el.classList.toggle(
						"active",
						parseInt(el.dataset.pitch) === pitch,
					);
				});

			if (lblVal) {
				lblVal.textContent = this.formatPitchLabel(pitch);
			}
			if (hiddenPitch) hiddenPitch.value = pitch;

			if (save) {
				await bridge
					.send("alt:update_setting", {
						key: "camera_pitch",
						value: pitch,
					})
					.catch(() => {});
			}
		};

		const getNearestPitchFromEvent = (e) => {
			const rect = svg.getBoundingClientRect();
			const scaleX = 100 / (rect.width || 100);
			const scaleY = 100 / (rect.height || 100);
			const mx = (e.clientX - rect.left) * scaleX - hx;
			const my = (e.clientY - rect.top) * scaleY - hy;
			const deg = (Math.atan2(my, mx) * 180) / Math.PI;

			const clampedDeg = Math.max(startDeg, Math.min(endDeg, deg));
			const frac = (clampedDeg - startDeg) / (endDeg - startDeg);
			return Math.round(frac * totalSteps);
		};

		let isDraggingPitch = false;
		svg.addEventListener("mousedown", (e) => {
			isDraggingPitch = true;
			const p = getNearestPitchFromEvent(e);
			setPitch(p, true);
		});

		window.addEventListener("mousemove", (e) => {
			if (!isDraggingPitch) return;
			const p = getNearestPitchFromEvent(e);
			setPitch(p, false);
		});

		window.addEventListener("mouseup", (e) => {
			if (!isDraggingPitch) return;
			isDraggingPitch = false;
			const p = getNearestPitchFromEvent(e);
			setPitch(p, true);
		});

		this.setPitch = setPitch;
		setPitch(4, false);
	},

	renderState(container, state) {
		if (!state) return;

		if (
			typeof this.setHiveSlot === "function" &&
			state.hive_slot !== undefined
		) {
			const s = parseInt(state.hive_slot);
			this.setHiveSlot(isNaN(s) ? 1 : s, false);
		}

		const rangeAlt = container.querySelector("#range-alt-number");
		const lblAlt = container.querySelector("#lbl-alt-number");
		if (rangeAlt && state.alt_number !== undefined) {
			rangeAlt.value = state.alt_number;
			if (lblAlt) lblAlt.textContent = `Alt ${state.alt_number}`;
			const pct = Math.max(
				0,
				Math.min(100, ((state.alt_number - 1) / 9) * 100),
			);
			rangeAlt.style.setProperty("--slider-percent", `${pct}%`);
		}

		if (
			typeof this.setRotationByIndex === "function" &&
			state.rot_lr_amount !== undefined
		) {
			const amt = isNaN(parseInt(state.rot_lr_amount))
				? 0
				: parseInt(state.rot_lr_amount);
			const dir = state.rot_lr_dir || "Right";
			const tick = this.rotTicks.find(
				(t) => t.amt === amt && (amt === 0 || amt === 4 || t.dir === dir),
			);
			if (tick) {
				this.setRotationByIndex(tick.idx, false);
			}
		}

		if (
			typeof this.setPitch === "function" &&
			state.camera_pitch !== undefined
		) {
			const p = parseInt(state.camera_pitch);
			this.setPitch(isNaN(p) ? 4 : p, false);
		}

		if (typeof this.updateSprinklerCoords === "function") {
			const sY = parseFloat(state.sprinkler_y) || 0;
			const sX = parseFloat(state.sprinkler_x) || 0;
			this.updateSprinklerCoords(sY, sX, false);
		}

		const selPattern = container.querySelector("#sel-alt-pattern");
		if (selPattern && state.patterns && selPattern.children.length === 0) {
			selPattern.innerHTML = "";
			state.patterns.forEach((pat) => {
				const opt = document.createElement("option");
				opt.value = pat;
				opt.innerText = pat;
				if (pat === state.pattern) opt.selected = true;
				selPattern.appendChild(opt);
			});
			if (this.patternDropdown) this.patternDropdown.syncOptions();
		}

		this.fieldBindings.forEach((b) => {
			const el = container.querySelector(`#${b.id}`);
			if (!el || state[b.key] === undefined) return;

			if (b.type === "bool") {
				el.checked = state[b.key] === 1 || state[b.key] === true;
			} else if (b.type === "movespeed") {
				if (document.activeElement !== el) {
					el.value = this.formatMoveSpeed(state[b.key]);
				}
			} else if (document.activeElement !== el) {
				el.value = state[b.key];
			}
		});

		if (this.fieldDropdown) this.fieldDropdown.syncSelection();
		if (this.patternDropdown) this.patternDropdown.syncSelection();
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

window.Bridge.registerFeature("alt", AltFeature);
