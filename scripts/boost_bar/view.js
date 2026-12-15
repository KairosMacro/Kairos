const BOOST_SCRUBBY_CONFIG = {
	ms: { step: 1, decimals: 0, sensitivity: 18 },
	sec: { step: 0.01, decimals: 2, sensitivity: 16 },
	min: { step: 0.01, decimals: 2, sensitivity: 16 },
};

const BoostBarFeature = {
	unsubscribers: [],
	container: null,
	bridge: null,
	currentState: null,
	selectedSlot: null,
	passiveSubMode: "active",

	passives: [
		{
			id: "scorch_star",
			name: "Scorch Star",
			activeKey: "On Scorch Star",
			inactiveKey: "Not On Scorch Star",
			icon: "../assets/packs/default/buff_icons/scorching_star.png",
		},
		{
			id: "pop_star",
			name: "Pop Star",
			activeKey: "On Pop Star",
			inactiveKey: "Not On Pop Star",
			icon: "../assets/packs/default/buff_icons/pop_star.png",
		},
		{
			id: "gummy_star",
			name: "Gummy Star",
			activeKey: "On Gummy Star",
			inactiveKey: "Not On Gummy Star",
			icon: "../assets/packs/default/buff_icons/gummy_star.png",
		},
		{
			id: "star_shower",
			name: "Star Shower",
			activeKey: "On Star Shower",
			inactiveKey: "Not On Star Shower",
			icon: "../assets/packs/default/buff_icons/star_shower.png",
		},
		{
			id: "x_flame",
			name: "X-Flame",
			activeKey: "On X-Flame",
			inactiveKey: "Not On X-Flame",
			icon: "../assets/packs/default/buff_icons/x_flame.png",
		},
		{
			id: "coconut_combo",
			name: "Coconut Combo",
			activeKey: "On Coconut Combo",
			inactiveKey: "Not On Coconut Combo",
			icon: "../assets/packs/default/buff_icons/coconut_combo.png",
		},
		{
			id: "gummy_baller",
			name: "Gummyballer",
			activeKey: "On Gummyballer",
			inactiveKey: "Not On Gummyballer",
			icon: "../assets/packs/default/buff_icons/gummy_baller.png",
		},
		{
			id: "gummy_morph",
			name: "Gummy Morph",
			activeKey: "On Gummy Morph",
			inactiveKey: "Not On Gummy Morph",
			icon: "../assets/packs/default/buff_icons/gummy_morph.png",
		},
	],

	refreshModes: [
		{
			id: "re_smoothie",
			name: "Re-Smoothie",
			modeKey: "Re-Smoothie",
			icon: "../assets/packs/default/buff_icons/super_smoothie.png",
		},
		{
			id: "re_glitter",
			name: "Re-Glitter",
			modeKey: "Re-Glitter",
			icon: "../assets/packs/default/buff_icons/glitter.png",
		},
	],

	networkModes: [
		{
			id: "network_queue",
			name: "Network Queue",
			modeKey: "Network Queue",
			svg: '<svg class="trigger-tile-icon svg-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M23 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/></svg>',
		},
		{
			id: "network_sync",
			name: "Main Detection Sync",
			modeKey: "Main Detection Sync",
			legacyKey: "Network Sync",
			altOnly: true,
			svg: '<svg class="trigger-tile-icon svg-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M 7.8 4.6 A 8.5 8.5 0 0 1 18.5 6.5"/><polyline points="18.4,2.5 18.5,6.5 14.5,5.7"/><path d="M 20.5 12.0 A 8.5 8.5 0 0 1 13.5 20.4"/><polyline points="17.1,22.3 13.5,20.4 16.2,17.4"/><path d="M 7.7 19.4 A 8.5 8.5 0 0 1 4.0 9.1"/><polyline points="0.6,11.2 4.0,9.1 5.3,13.0"/></svg>',
		},
	],

	safetyModes: [
		{
			id: "pattern_safe",
			name: "Safe in Pattern",
			modeKey: "Safe in Pattern",
			legacyKey: "Pattern Safe Only",
			altOnly: true,
			svg: '<svg class="trigger-tile-icon svg-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/><polyline points="9 12 11 14 15 10"/></svg>',
		},
		{
			id: "require_shiftlock",
			name: "Require Shiftlock",
			modeKey: "Require Shiftlock",
			legacyKey: "Require Shift Lock",
			altOnly: true,
			svg: '<svg class="trigger-tile-icon svg-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect x="3" y="11" width="18" height="11" rx="2" ry="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/></svg>',
		},
		{
			id: "require_main_running",
			name: "Require Main Running",
			modeKey: "Require Main Running",
			legacyKey: "Main Started",
			altOnly: true,
			svg: '<svg class="trigger-tile-icon svg-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><polygon points="5 3 19 12 5 21 5 3"/></svg>',
		},
	],

	formatUnitValue(ms, unit) {
		if (unit === "sec" || unit === "s") {
			const val = ms / 1000;
			return val.toFixed(2);
		} else if (unit === "min" || unit === "m") {
			const val = ms / 60000;
			return val.toFixed(2);
		} else {
			return Math.round(ms);
		}
	},

	unitToMs(val, unit) {
		const num = Math.max(0, parseFloat(val) || 0);
		if (unit === "sec" || unit === "s") return Math.round(num * 1000);
		if (unit === "min" || unit === "m") return Math.round(num * 60000);
		return Math.round(num);
	},

	isAltAccount() {
		const accountType =
			this.bridge?.getState("home", "account_type", "Main") ||
			this.bridge?.getState("app", "account_type", "Main") ||
			"Main";
		return accountType !== "Main";
	},

	isCommsEnabled() {
		const commsState = this.bridge?.getState("communicator");
		if (!commsState) return false;
		return (
			commsState.communication_enabled == 1 ||
			commsState.communication_enabled === true
		);
	},

	updateNetworkSectionVisibility() {
		if (!this.container) return;
		const netSec = this.container.querySelector("#trigger-section-network");
		const hint = this.container.querySelector("#net-disabled-hint");
		if (!netSec) return;
		const enabled = this.isCommsEnabled();
		if (!enabled) {
			netSec.classList.add("comms-disabled");
			netSec.title =
				"Enable Communication in the Comms tab to configure Network triggers";
			if (hint) hint.style.display = "inline-block";
		} else {
			netSec.classList.remove("comms-disabled");
			netSec.removeAttribute("title");
			if (hint) hint.style.display = "none";
		}
	},

	async mount(container, bridge) {
		this.container = container;
		this.bridge = bridge;
		this.unsubscribers = [];
		this.unitDropdowns = {};
		this.currentState = bridge.getState("boost_bar") || {};

		const slotsContainer = container.querySelector("#boost-slots-list");
		if (slotsContainer) {
			let html = "";
			for (let i = 1; i <= 7; i++) {
				html += `
                    <div class="slot-item ${this.selectedSlot && i === this.selectedSlot ? "selected" : ""}" id="slot-row-${i}" data-slot="${i}">
                        <div class="slot-left-group">
                            <input type="checkbox" id="chk-slot-${i}" class="boost-checkbox">
                            <span class="slot-title">Slot ${i}</span>
                            <span class="slot-queue-tag" id="slot-queue-tag-${i}"></span>
                        </div>
                        <div class="slot-timer-group">
                            <input type="text" id="num-timer-${i}" class="slot-timer-input" value="5000">
                            <div class="custom-select-wrap custom-select-compact" id="wrap-timer-unit-${i}">
                                <div class="custom-select-trigger" id="trigger-timer-unit-${i}" tabindex="0">
                                    <span class="custom-select-text" id="text-timer-unit-${i}">ms</span>
                                    <span class="custom-select-arrow">▾</span>
                                </div>
                                <div class="custom-select-menu hidden" id="menu-timer-unit-${i}">
                                    <div class="custom-select-option selected" data-value="ms"><span class="custom-select-option-text">ms</span></div>
                                    <div class="custom-select-option" data-value="sec"><span class="custom-select-option-text">sec</span></div>
                                    <div class="custom-select-option" data-value="min"><span class="custom-select-option-text">min</span></div>
                                </div>
                            </div>
                            <select id="sel-timer-unit-${i}" class="slot-timer-unit-select" style="display: none;">
                                <option value="ms">ms</option>
                                <option value="sec">sec</option>
                                <option value="min">min</option>
                            </select>
                        </div>
                    </div>
                `;
			}
			slotsContainer.innerHTML = html;
		}

		this.renderTriggerStudio();

		for (let i = 1; i <= 7; i++) {
			const row = container.querySelector(`#slot-row-${i}`);
			const chk = container.querySelector(`#chk-slot-${i}`);
			const num = container.querySelector(`#num-timer-${i}`);
			const selUnit = container.querySelector(`#sel-timer-unit-${i}`);

			if (row) {
				row.addEventListener("click", (e) => {
					if (
						e.target !== chk &&
						e.target !== num &&
						e.target !== selUnit
					) {
						this.selectSlot(i);
					}
				});
				row.addEventListener("focusin", () => this.selectSlot(i));
			}

			if (chk) {
				chk.addEventListener("click", () => this.selectSlot(i));
				chk.addEventListener("change", async () => {
					const val = chk.checked ? 1 : 0;
					await bridge
						.send("boost_bar:update_setting", {
							key: `slot_active_${i}`,
							value: val,
						})
						.catch((e) => bridge.toast(e.message, "error"));
				});
			}

			if (num) {
				const onTimer = bridge.debounce(async () => {
					const unit = selUnit ? selUnit.value : "ms";
					const v = Math.max(0, parseFloat(num.value) || 0);
					const ms = this.unitToMs(v, unit);
					if (this.currentState) {
						this.currentState[`slot_timer_${i}`] = ms;
					}
					await bridge
						.send("boost_bar:update_setting", {
							key: `slot_timer_${i}`,
							value: ms,
						})
						.catch((e) => bridge.toast(e.message, "error"));
				}, 300);
				num.addEventListener("input", onTimer);

				if (typeof bridge.attachScrubby === "function") {
					bridge.attachScrubby(num, null, {
						min: 0,
						step: () => {
							const u = selUnit?.value || "ms";
							return BOOST_SCRUBBY_CONFIG[u]?.step ?? 1;
						},
						decimals: () => {
							const u = selUnit?.value || "ms";
							return BOOST_SCRUBBY_CONFIG[u]?.decimals ?? 0;
						},
						sensitivity: () => {
							const u = selUnit?.value || "ms";
							return BOOST_SCRUBBY_CONFIG[u]?.sensitivity ?? 18;
						},
					});
				}
			}

			if (selUnit) {
				selUnit.dataset.prevUnit = selUnit.value || "ms";
				selUnit.addEventListener("change", async () => {
					const newUnit = selUnit.value;
					const prevUnit = selUnit.dataset.prevUnit || "ms";
					selUnit.dataset.prevUnit = newUnit;

					const curVal = Math.max(0, parseFloat(num.value) || 0);
					const ms = this.unitToMs(curVal, prevUnit);
					num.value = this.formatUnitValue(ms, newUnit);
					if (typeof num._autoScaleAdjust === "function") {
						num._autoScaleAdjust();
					}

					const stepVal = BOOST_SCRUBBY_CONFIG[newUnit]?.step ?? 1;
					num.setAttribute("step", stepVal.toString());

					if (this.currentState) {
						this.currentState[`slot_timer_${i}`] = ms;
						this.currentState[`slot_timer_unit_${i}`] = newUnit;
						this.currentState.slot_unit_timer = newUnit;
					}
					await bridge
						.send("boost_bar:update_setting", {
							key: `slot_timer_unit_${i}`,
							value: newUnit,
						})
						.catch(() => {});
					await bridge
						.send("boost_bar:update_setting", {
							key: "slot_unit_timer",
							value: newUnit,
						})
						.catch(() => {});
					await bridge
						.send("boost_bar:update_setting", {
							key: `slot_timer_${i}`,
							value: ms,
						})
						.catch(() => {});
				});
			}

			const wrapUnit = container.querySelector(`#wrap-timer-unit-${i}`);
			if (
				wrapUnit &&
				selUnit &&
				typeof bridge.setupCustomDropdown === "function"
			) {
				this.unitDropdowns[i] = bridge.setupCustomDropdown(
					wrapUnit,
					selUnit,
					{ syncOnInit: true },
				);
			}
		}

		const chkShowActive = container.querySelector("#chk-show-when-active");
		if (chkShowActive) {
			chkShowActive.addEventListener("change", async () => {
				const val = chkShowActive.checked ? 1 : 0;
				await bridge
					.send("boost_bar:update_setting", {
						key: "show_when_active",
						value: val,
					})
					.catch((e) => bridge.toast(e.message, "error"));
			});
		}

		const chkHideRunning = container.querySelector("#chk-hide-when-running");
		if (chkHideRunning) {
			chkHideRunning.addEventListener("change", async () => {
				const val = chkHideRunning.checked ? 1 : 0;
				await bridge
					.send("boost_bar:update_setting", {
						key: "hide_when_running",
						value: val,
					})
					.catch((e) => bridge.toast(e.message, "error"));
			});
		}

		const numSyncTimeout = container.querySelector("#num-boost-pattern-sync-timeout");
		if (numSyncTimeout) {
			numSyncTimeout.addEventListener("change", async () => {
				const val = Math.max(1, Math.min(120, parseInt(numSyncTimeout.value, 10) || 10));
				numSyncTimeout.value = val;
				await bridge
					.send("boost_bar:update_setting", {
						key: "pattern_sync_timeout",
						value: val,
					})
					.catch((e) => bridge.toast(e.message, "error"));
			});
		}

		const chkDelayMain = container.querySelector("#chk-boost-delay-main-start");
		if (chkDelayMain) {
			chkDelayMain.addEventListener("change", async () => {
				const val = chkDelayMain.checked ? 1 : 0;
				await bridge
					.send("boost_bar:update_setting", {
						key: "delay_main_start_until_alts",
						value: val,
					})
					.catch((e) => bridge.toast(e.message, "error"));
			});
		}

		const btnCopySlot = container.querySelector("#btn-copy-slot");
		if (btnCopySlot) {
			btnCopySlot.addEventListener("click", async () => {
				if (!this.currentState) return;
				if (!this.selectedSlot) {
					bridge.toast("Select a slot to copy first", "warning");
					return;
				}
				const slot = this.selectedSlot;
				const slotData = {
					slot,
					active: this.currentState[`slot_active_${slot}`] ?? 0,
					timer: this.currentState[`slot_timer_${slot}`] ?? 5000,
					timer_unit: this.currentState[`slot_timer_unit_${slot}`] ?? "ms",
					mode: this.currentState[`slot_mode_${slot}`] ?? "",
					network_handle:
						this.currentState[`slot_network_handle_${slot}`] ??
						this.currentState[`slot_queue_id_${slot}`] ??
						"jellybeans",
				};
				await bridge.writeClipboard(JSON.stringify(slotData, null, 2));
				bridge.toast(`Copied Slot ${slot} settings`, "info");
			});
		}

		const btnPasteSlot = container.querySelector("#btn-paste-slot");
		if (btnPasteSlot) {
			btnPasteSlot.addEventListener("click", async () => {
				try {
					if (!this.selectedSlot) {
						bridge.toast("Select a slot to paste into first", "warning");
						return;
					}
					const text = await bridge.readClipboard();
					const parsed = JSON.parse(text);
					const slot = this.selectedSlot;
					if (parsed.timer !== undefined)
						await bridge.send("boost_bar:update_setting", {
							key: `slot_timer_${slot}`,
							value: parsed.timer,
						});
					if (parsed.timer_unit !== undefined)
						await bridge.send("boost_bar:update_setting", {
							key: `slot_timer_unit_${slot}`,
							value: parsed.timer_unit,
						});
					if (parsed.active !== undefined)
						await bridge.send("boost_bar:update_setting", {
							key: `slot_active_${slot}`,
							value: parsed.active,
						});
					if (parsed.mode !== undefined)
						await bridge.send("boost_bar:set_slot_mode", {
							slot,
							mode: parsed.mode,
						});
					const handleVal =
						parsed.network_handle ?? parsed.queue_id ?? "jellybeans";
					await bridge.send("boost_bar:update_setting", {
						key: `slot_network_handle_${slot}`,
						value: handleVal,
					});
					await bridge.send("boost_bar:update_setting", {
						key: `slot_queue_id_${slot}`,
						value: handleVal,
					});
					bridge.toast(`Pasted into Slot ${slot}`, "info");
				} catch (e) {
					bridge.toast(
						"Clipboard does not contain valid slot settings",
						"error",
					);
				}
			});
		}

		const btnCopyAll = container.querySelector("#btn-copy-all-boost");
		if (btnCopyAll) {
			btnCopyAll.addEventListener("click", async () => {
				if (!this.currentState) return;
				const allData = {
					type: "boost_bar_settings",
					slots: {},
					global: {},
				};
				for (let i = 1; i <= 7; i++) {
					allData.slots[`slot_${i}`] = {
						active: this.currentState[`slot_active_${i}`] ?? 0,
						timer: this.currentState[`slot_timer_${i}`] ?? 5000,
						timer_unit: this.currentState[`slot_timer_unit_${i}`] ?? "ms",
						mode: this.currentState[`slot_mode_${i}`] ?? "",
						network_handle:
							this.currentState[`slot_network_handle_${i}`] ??
							this.currentState[`slot_queue_id_${i}`] ??
							"jellybeans",
					};
				}
				allData.global = {
					show_when_active: this.currentState.show_when_active ?? 1,
					hide_when_running: this.currentState.hide_when_running ?? 0,
				};
				await bridge.writeClipboard(JSON.stringify(allData, null, 2));
				bridge.toast("All Boost Bar settings copied to clipboard", "info");
			});
		}

		const btnPasteAll = container.querySelector("#btn-paste-all-boost");
		if (btnPasteAll) {
			btnPasteAll.addEventListener("click", async () => {
				try {
					const text = await bridge.readClipboard();
					const parsed = JSON.parse(text);
					if (parsed.slots) {
						for (let i = 1; i <= 7; i++) {
							const s = parsed.slots[`slot_${i}`];
							if (s) {
								if (s.active !== undefined)
									await bridge.send("boost_bar:update_setting", {
										key: `slot_active_${i}`,
										value: s.active,
									});
								if (s.timer !== undefined)
									await bridge.send("boost_bar:update_setting", {
										key: `slot_timer_${i}`,
										value: s.timer,
									});
								if (s.timer_unit !== undefined)
									await bridge.send("boost_bar:update_setting", {
										key: `slot_timer_unit_${i}`,
										value: s.timer_unit,
									});
								if (s.mode !== undefined)
									await bridge.send("boost_bar:set_slot_mode", {
										slot: i,
										mode: s.mode,
									});
								const h =
									s.network_handle ?? s.queue_id ?? "jellybeans";
								await bridge.send("boost_bar:update_setting", {
									key: `slot_network_handle_${i}`,
									value: h,
								});
								await bridge.send("boost_bar:update_setting", {
									key: `slot_queue_id_${i}`,
									value: h,
								});
							}
						}
						bridge.toast(
							"All Boost Bar settings applied from clipboard",
							"info",
						);
					} else {
						bridge.toast("Invalid Boost Bar data in clipboard", "error");
					}
				} catch (e) {
					bridge.toast("Error pasting settings: " + e.message, "error");
				}
			});
		}

		const passiveModeBtns = container.querySelectorAll(
			"#passive-mode-switch .segment-btn",
		);
		passiveModeBtns.forEach((btn) => {
			btn.addEventListener("click", () => {
				passiveModeBtns.forEach((b) => b.classList.remove("active"));
				btn.classList.add("active");
				this.passiveSubMode = btn.dataset.submode || "active";
			});
		});

		const txtQueueTag = container.querySelector("#txt-queue-tag");
		if (txtQueueTag) {
			const syncQueueTag = () => {
				if (!this.selectedSlot) return;
				const val = txtQueueTag.value.trim() || "jellybeans";
				if (this.currentState) {
					this.currentState[`slot_network_handle_${this.selectedSlot}`] =
						val;
					this.currentState[`slot_queue_id_${this.selectedSlot}`] = val;
				}
				this.updateSlotQueueTags();
			};
			txtQueueTag.addEventListener("input", syncQueueTag);
			txtQueueTag.addEventListener("change", async () => {
				syncQueueTag();
				if (!this.selectedSlot) return;
				const val = txtQueueTag.value.trim() || "jellybeans";
				await bridge
					.send("boost_bar:update_setting", {
						key: `slot_network_handle_${this.selectedSlot}`,
						value: val,
					})
					.catch(() => {});
				await bridge
					.send("boost_bar:update_setting", {
						key: `slot_queue_id_${this.selectedSlot}`,
						value: val,
					})
					.catch(() => {});
			});
		}

		const unsub = bridge.onState("boost_bar", (state) => {
			this.currentState = state;
			this.renderState(container, state);
		});
		this.unsubscribers.push(unsub);

		const unsubHome = bridge.onState("home", (state) => {
			if (state && state.account_type) {
				this.renderTriggerStudio();
				this.refreshTriggerStates();
			}
		});
		this.unsubscribers.push(unsubHome);

		const unsubComms = bridge.onState("communicator", () => {
			this.updateNetworkSectionVisibility();
		});
		this.unsubscribers.push(unsubComms);

		this.updateNetworkSectionVisibility();
		this.selectSlot(1);
	},

	renderTriggerStudio() {
		if (!this.container) return;
		const isAlt = this.isAltAccount();

		const pGrid = this.container.querySelector("#passives-grid");
		if (pGrid) {
			let pHtml = "";
			this.passives.forEach((p) => {
				pHtml += `
                    <div class="trigger-tile" id="tile-passive-${p.id}" data-id="${p.id}" title="${p.name}">
                        <img class="trigger-tile-icon" src="${p.icon}" onerror="this.src='../assets/packs/default/buff_icons/warning.png'" alt="" />
                        <span class="trigger-tile-name">${p.name}</span>
                        <span class="trigger-badge badge-active" style="display: none;">Active</span>
                        <span class="trigger-badge badge-inactive" style="display: none;">Inactive</span>
                    </div>
                `;
			});
			pGrid.innerHTML = pHtml;

			this.passives.forEach((p) => {
				const el = pGrid.querySelector(`#tile-passive-${p.id}`);
				if (el) {
					el.addEventListener("click", () => this.togglePassive(p));
				}
			});
		}

		const rGrid = this.container.querySelector("#refresh-grid");
		if (rGrid) {
			let rHtml = "";
			this.refreshModes.forEach((r) => {
				rHtml += `
                    <div class="trigger-tile" id="tile-refresh-${r.id}" data-id="${r.id}" title="${r.name}">
                        <img class="trigger-tile-icon" src="${r.icon}" onerror="this.src='../assets/packs/default/buff_icons/warning.png'" alt="" />
                        <span class="trigger-tile-name">${r.name}</span>
                        <span class="trigger-badge badge-active" style="display: none;">On</span>
                        <span class="trigger-badge badge-off" style="display: none;">Off</span>
                    </div>
                `;
			});
			rGrid.innerHTML = rHtml;

			this.refreshModes.forEach((r) => {
				const el = rGrid.querySelector(`#tile-refresh-${r.id}`);
				if (el) {
					el.addEventListener("click", () =>
						this.toggleSingleMode(r.modeKey),
					);
				}
			});
		}

		const nGrid = this.container.querySelector("#network-grid");
		if (nGrid) {
			let nHtml = "";
			this.networkModes.forEach((n) => {
				if (n.altOnly && !isAlt) return;
				const iconHtml = n.svg
					? n.svg
					: n.icon
						? `<img src="${n.icon}" class="trigger-tile-icon img-icon" alt="${n.name}" />`
						: "";
				nHtml += `
                    <div class="trigger-tile" id="tile-net-${n.id}" data-id="${n.id}" title="${n.name}">
                        ${iconHtml}
                        <span class="trigger-tile-name">${n.name}</span>
                        <span class="trigger-badge badge-active" style="display: none;">On</span>
                        <span class="trigger-badge badge-off" style="display: none;">Off</span>
                    </div>
                `;
			});
			nGrid.innerHTML = nHtml;

			this.networkModes.forEach((n) => {
				const el = nGrid.querySelector(`#tile-net-${n.id}`);
				if (el) {
					el.addEventListener("click", () =>
						this.toggleSingleMode(n.modeKey, n.legacyKey),
					);
				}
			});
		}

		const sGrid = this.container.querySelector("#safety-grid");
		const sSec = this.container
			.querySelector(".safety-grid")
			?.closest(".trigger-section");
		if (sSec) {
			sSec.style.display = isAlt ? "flex" : "none";
		}
		if (sGrid && isAlt) {
			let sHtml = "";
			this.safetyModes.forEach((s) => {
				const iconHtml = s.svg
					? s.svg
					: s.icon
						? `<img src="${s.icon}" class="trigger-tile-icon img-icon" alt="${s.name}" />`
						: "";
				sHtml += `
                    <div class="trigger-tile" id="tile-safe-${s.id}" data-id="${s.id}" title="${s.name}">
                        ${iconHtml}
                        <span class="trigger-tile-name">${s.name}</span>
                        <span class="trigger-badge badge-active" style="display: none;">On</span>
                        <span class="trigger-badge badge-off" style="display: none;">Off</span>
                    </div>
                `;
			});
			sGrid.innerHTML = sHtml;

			this.safetyModes.forEach((s) => {
				const el = sGrid.querySelector(`#tile-safe-${s.id}`);
				if (el) {
					el.addEventListener("click", () =>
						this.toggleSingleMode(s.modeKey, s.legacyKey),
					);
				}
			});
		}

		this.updateNetworkSectionVisibility();
	},

	selectSlot(slotNum) {
		this.selectedSlot = slotNum;
		if (!this.container) return;

		for (let i = 1; i <= 7; i++) {
			const row = this.container.querySelector(`#slot-row-${i}`);
			if (row)
				row.classList.toggle("selected", slotNum !== null && i === slotNum);
		}

		const tag = this.container.querySelector("#lbl-editing-slot");
		const studioCard = this.container.querySelector("#trigger-studio-card");
		const txtQueueTag = this.container.querySelector("#txt-queue-tag");

		if (slotNum === null) {
			if (tag) {
				tag.innerText = "Editing: None";
				tag.classList.add("none");
			}
			if (studioCard) studioCard.classList.add("modes-disabled");
			if (txtQueueTag) txtQueueTag.disabled = true;
			this.refreshTriggerStates();
			return;
		}

		if (tag) {
			tag.innerText = `Editing Slot ${slotNum}`;
			tag.classList.remove("none");
		}
		if (studioCard) studioCard.classList.remove("modes-disabled");
		if (txtQueueTag) {
			const currentModeStr =
				(this.currentState && this.currentState[`slot_mode_${slotNum}`]) ||
				"";
			const modes = currentModeStr
				? currentModeStr
						.split("|")
						.map((s) => s.trim())
						.filter(Boolean)
				: [];
			const hasQueue = modes.includes("Network Queue");
			txtQueueTag.disabled = !hasQueue;
			txtQueueTag.style.opacity = hasQueue ? "1" : "0.45";
			txtQueueTag.style.pointerEvents = hasQueue ? "auto" : "none";
			if (this.currentState) {
				txtQueueTag.value =
					this.currentState[`slot_network_handle_${slotNum}`] ||
					this.currentState[`slot_queue_id_${slotNum}`] ||
					"jellybeans";
			}
		}

		this.refreshTriggerStates();
		this.updateSlotQueueTags();
	},

	updateSlotQueueTags() {
		if (!this.container) return;
		for (let i = 1; i <= 7; i++) {
			const tagEl = this.container.querySelector(`#slot-queue-tag-${i}`);
			if (!tagEl) continue;
			const modeStr =
				(this.currentState && this.currentState[`slot_mode_${i}`]) || "";
			const modes = modeStr
				? modeStr
						.split("|")
						.map((s) => s.trim())
						.filter(Boolean)
				: [];
			const hasQueue = modes.includes("Network Queue");
			if (hasQueue) {
				const handle =
					(this.currentState &&
						(this.currentState[`slot_network_handle_${i}`] ||
							this.currentState[`slot_queue_id_${i}`])) ||
					"jellybeans";
				tagEl.textContent = handle;
				tagEl.title = `Queue Tag: ${handle}`;
				tagEl.style.display = "inline-block";
			} else {
				tagEl.textContent = "";
				tagEl.style.display = "none";
			}
		}
	},

	async togglePassive(passive) {
		if (!this.currentState) {
			this.currentState = this.bridge?.getState("boost_bar") || {};
		}
		if (!this.selectedSlot) {
			this.selectSlot(1);
		}
		if (!this.selectedSlot) return;

		const currentModeStr =
			this.currentState[`slot_mode_${this.selectedSlot}`] || "";
		let modes = currentModeStr
			? currentModeStr
					.split("|")
					.map((s) => s.trim())
					.filter(Boolean)
			: [];
		modes = modes.filter((m) => m !== "Timer");

		const actKey = passive.activeKey;
		const inactKey = passive.inactiveKey;

		if (this.passiveSubMode === "active") {
			if (modes.includes(actKey)) {
				modes = modes.filter((m) => m !== actKey);
			} else {
				modes = modes.filter((m) => m !== inactKey && m !== actKey);
				modes.push(actKey);
			}
		} else {
			if (modes.includes(inactKey)) {
				modes = modes.filter((m) => m !== inactKey);
			} else {
				modes = modes.filter((m) => m !== actKey && m !== inactKey);
				modes.push(inactKey);
			}
		}

		const newModeStr = modes.length > 0 ? modes.join("|") : "Timer";
		this.currentState[`slot_mode_${this.selectedSlot}`] = newModeStr;

		this.refreshTriggerStates();
		this.updateSlotQueueTags();

		try {
			await this.bridge.send("boost_bar:set_slot_mode", {
				slot: this.selectedSlot,
				mode: newModeStr,
			});
		} catch (e) {
			this.bridge.toast(e.message, "error");
			this.refreshTriggerStates();
			this.updateSlotQueueTags();
		}
	},

	async toggleSingleMode(modeKey, legacyKey) {
		if (
			this.networkModes.some(
				(n) =>
					n.modeKey === modeKey ||
					(n.legacyKey && n.legacyKey === legacyKey),
			)
		) {
			if (!this.isCommsEnabled()) {
				this.bridge?.toast?.(
					"Enable Communication in the Comms tab first",
					"warning",
				);
				return;
			}
		}

		if (!this.currentState) {
			this.currentState = this.bridge?.getState("boost_bar") || {};
		}
		if (!this.selectedSlot) {
			this.selectSlot(1);
		}
		if (!this.selectedSlot) return;

		const currentModeStr =
			this.currentState[`slot_mode_${this.selectedSlot}`] || "";
		let modes = currentModeStr
			? currentModeStr
					.split("|")
					.map((s) => s.trim())
					.filter(Boolean)
			: [];
		modes = modes.filter((m) => m !== "Timer");

		const targetKeys = [modeKey, legacyKey].filter(Boolean);
		const isCurrentlyActive = modes.some((m) => targetKeys.includes(m));

		if (isCurrentlyActive) {
			modes = modes.filter((m) => !targetKeys.includes(m));
		} else {
			modes.push(modeKey);
		}

		const newModeStr = modes.length > 0 ? modes.join("|") : "Timer";
		this.currentState[`slot_mode_${this.selectedSlot}`] = newModeStr;

		this.refreshTriggerStates();
		this.updateSlotQueueTags();

		try {
			await this.bridge.send("boost_bar:set_slot_mode", {
				slot: this.selectedSlot,
				mode: newModeStr,
			});
		} catch (e) {
			this.bridge.toast(e.message, "error");
			this.refreshTriggerStates();
			this.updateSlotQueueTags();
		}
	},

	refreshTriggerStates() {
		if (!this.container || !this.currentState) return;
		if (!this.selectedSlot) {
			this.container.querySelectorAll(".trigger-tile").forEach((tile) => {
				tile.classList.remove("trigger-active", "trigger-inactive");
				tile.querySelectorAll(".trigger-badge").forEach((b) => {
					b.style.display = "none";
				});
			});
			const txtQueueTag = this.container.querySelector("#txt-queue-tag");
			if (txtQueueTag) {
				txtQueueTag.disabled = true;
				txtQueueTag.style.opacity = "0.45";
				txtQueueTag.style.pointerEvents = "none";
			}
			this.updateSlotQueueTags();
			return;
		}

		const currentModeStr =
			this.currentState[`slot_mode_${this.selectedSlot}`] || "";
		const modes = currentModeStr
			? currentModeStr
					.split("|")
					.map((s) => s.trim())
					.filter(Boolean)
			: [];

		this.passives.forEach((p) => {
			const el = this.container.querySelector(`#tile-passive-${p.id}`);
			if (!el) return;

			const isAct = modes.includes(p.activeKey);
			const isInact = modes.includes(p.inactiveKey);

			el.classList.toggle("trigger-active", isAct);
			el.classList.toggle("trigger-inactive", isInact);

			const bAct = el.querySelector(".badge-active");
			if (bAct) bAct.style.display = isAct ? "inline-block" : "none";
			const bInact = el.querySelector(".badge-inactive");
			if (bInact) bInact.style.display = isInact ? "inline-block" : "none";
		});

		this.refreshModes.forEach((r) => {
			const el = this.container.querySelector(`#tile-refresh-${r.id}`);
			if (!el) return;
			const isAct = modes.includes(r.modeKey);
			if (isAct) {
				el.classList.add("trigger-active");
				el.classList.remove("trigger-inactive");
			} else {
				el.classList.remove("trigger-active", "trigger-inactive");
			}
			const bAct = el.querySelector(".badge-active");
			const bOff = el.querySelector(".badge-off");
			if (bAct) bAct.style.display = isAct ? "inline-block" : "none";
			if (bOff) bOff.style.display = isAct ? "none" : "inline-block";
		});

		this.networkModes.forEach((n) => {
			const el = this.container.querySelector(`#tile-net-${n.id}`);
			if (!el) return;
			const isAct =
				modes.includes(n.modeKey) ||
				(n.legacyKey && modes.includes(n.legacyKey));
			if (isAct) {
				el.classList.add("trigger-active");
				el.classList.remove("trigger-inactive");
			} else {
				el.classList.remove("trigger-active", "trigger-inactive");
			}
			const bAct = el.querySelector(".badge-active");
			const bOff = el.querySelector(".badge-off");
			if (bAct) bAct.style.display = isAct ? "inline-block" : "none";
			if (bOff) bOff.style.display = isAct ? "none" : "inline-block";
		});

		this.safetyModes.forEach((s) => {
			const el = this.container.querySelector(`#tile-safe-${s.id}`);
			if (!el) return;
			const isAct =
				modes.includes(s.modeKey) ||
				(s.legacyKey && modes.includes(s.legacyKey));
			if (isAct) {
				el.classList.add("trigger-active");
				el.classList.remove("trigger-inactive");
			} else {
				el.classList.remove("trigger-active", "trigger-inactive");
			}
			const bAct = el.querySelector(".badge-active");
			const bOff = el.querySelector(".badge-off");
			if (bAct) bAct.style.display = isAct ? "inline-block" : "none";
			if (bOff) bOff.style.display = isAct ? "none" : "inline-block";
		});

		const txtQueueTag = this.container.querySelector("#txt-queue-tag");
		if (txtQueueTag) {
			const hasQueue = modes.includes("Network Queue");
			txtQueueTag.disabled = !hasQueue;
			txtQueueTag.style.opacity = hasQueue ? "1" : "0.45";
			txtQueueTag.style.pointerEvents = hasQueue ? "auto" : "none";
		}

		this.updateSlotQueueTags();

		this.updateNetworkSectionVisibility();
	},

	renderState(container, state) {
		if (!state) return;

		for (let i = 1; i <= 7; i++) {
			const chk = container.querySelector(`#chk-slot-${i}`);
			const num = container.querySelector(`#num-timer-${i}`);
			const selUnit = container.querySelector(`#sel-timer-unit-${i}`);

			if (chk && state[`slot_active_${i}`] !== undefined) {
				chk.checked =
					state[`slot_active_${i}`] === 1 ||
					state[`slot_active_${i}`] === true;
			}
			if (selUnit) {
				let u =
					state[`slot_timer_unit_${i}`] || state.slot_unit_timer || "ms";
				if (u === "s") u = "sec";
				if (u === "m") u = "min";
				selUnit.value = u;
				selUnit.dataset.prevUnit = selUnit.value;
				if (this.unitDropdowns && this.unitDropdowns[i]) {
					this.unitDropdowns[i].syncSelection();
				}
			}
			if (num && state[`slot_timer_${i}`] !== undefined) {
				if (document.activeElement !== num) {
					const unit = selUnit
						? selUnit.value
						: state[`slot_timer_unit_${i}`] || "ms";
					const ms = parseInt(state[`slot_timer_${i}`]) || 0;
					num.value = this.formatUnitValue(ms, unit);
					if (typeof num._autoScaleAdjust === "function") {
						num._autoScaleAdjust();
					}
					const stepVal = BOOST_SCRUBBY_CONFIG[unit]?.step ?? 1;
					num.setAttribute("step", stepVal.toString());
				}
			}
		}

		const txtQueueTag = container.querySelector("#txt-queue-tag");
		if (
			txtQueueTag &&
			this.selectedSlot &&
			document.activeElement !== txtQueueTag
		) {
			const handleVal =
				state[`slot_network_handle_${this.selectedSlot}`] ||
				state[`slot_queue_id_${this.selectedSlot}`] ||
				"jellybeans";
			txtQueueTag.value = handleVal;
		}

		this.refreshTriggerStates();
		this.updateSlotQueueTags();

		const chkShowActive = container.querySelector("#chk-show-when-active");
		if (chkShowActive && state.show_when_active !== undefined) {
			chkShowActive.checked =
				state.show_when_active === 1 || state.show_when_active === true;
		}

		const chkHideRunning = container.querySelector("#chk-hide-when-running");
		if (chkHideRunning && state.hide_when_running !== undefined) {
			chkHideRunning.checked =
				state.hide_when_running === 1 || state.hide_when_running === true;
		}
		const numSyncTimeout = container.querySelector("#num-boost-pattern-sync-timeout");
		if (numSyncTimeout && state.pattern_sync_timeout !== undefined && document.activeElement !== numSyncTimeout) {
			numSyncTimeout.value = state.pattern_sync_timeout;
		}
		const chkDelayMain = container.querySelector("#chk-boost-delay-main-start");
		if (chkDelayMain && state.delay_main_start_until_alts !== undefined) {
			chkDelayMain.checked =
				state.delay_main_start_until_alts === 1 || state.delay_main_start_until_alts === true;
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

window.Bridge.registerFeature("boost_bar", BoostBarFeature);
