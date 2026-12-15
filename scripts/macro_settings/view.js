const SettingsFeature = {
	unsubscribers: [],
	container: null,
	bridge: null,
	currentState: null,
	activeRebindAction: null,
	capturedKey: null,
	pollInterval: null,

	async mount(container, bridge) {
		this.container = container;
		this.bridge = bridge;
		this.unsubscribers = [];

		window.SettingsFeature = this;

		const chkAlwaysOnTop = container.querySelector("#chk-always-on-top");
		const chkHideOnRun = container.querySelector("#chk-hide-on-run");
		const chkAdvanced = container.querySelector("#chk-advanced-mode");

		const overlay = container.querySelector("#modal-rebind-overlay");
		const btnCancel = container.querySelector("#btn-cancel-rebind");
		const btnConfirm = container.querySelector("#btn-confirm-rebind");
		const captureDisplay = container.querySelector("#key-capture-display");

		if (overlay) {
			overlay.style.display = "none";
			overlay.classList.add("hidden");
			overlay.addEventListener("click", (e) => {
				if (e.target === overlay) this.closeRebind();
			});
		}

		container.querySelectorAll(".btn-rebind").forEach((btn) => {
			btn.addEventListener("click", (e) => {
				e.stopPropagation();
				const action = btn.dataset.action;
				const label = btn.dataset.label || "Key";
				this.promptRebind(action, label);
			});
		});

		if (chkAlwaysOnTop) {
			chkAlwaysOnTop.addEventListener("change", async () => {
				const val = chkAlwaysOnTop.checked ? 1 : 0;
				await bridge.send("settings:update_setting", {
					section: "main",
					key: "always_on_top",
					value: val,
				});
			});
		}

		if (chkHideOnRun) {
			chkHideOnRun.addEventListener("change", async () => {
				const val = chkHideOnRun.checked ? 1 : 0;
				await bridge.send("settings:update_setting", {
					section: "main",
					key: "hide_on_run",
					value: val,
				});
			});
		}

		if (chkAdvanced) {
			chkAdvanced.addEventListener("change", async () => {
				const val = chkAdvanced.checked ? 1 : 0;
				await bridge.send("settings:update_setting", {
					section: "main",
					key: "advanced_mode",
					value: val,
				});
				if (window.updateSubnavTabs) {
					window.updateSubnavTabs(
						Bridge.getState("home", "account_type", "Main"),
					);
				}
			});
		}

		const selColorOffset = container.querySelector("#sel-color-offset");
		if (selColorOffset) {
			selColorOffset.addEventListener("change", async () => {
				const val =
					selColorOffset.value === "auto"
						? "auto"
						: parseInt(selColorOffset.value, 10);
				await bridge.send("settings:update_setting", {
					section: "detection",
					key: "color_variance_offset",
					value: val,
				});
			});
		}

		const wrapColorOffset = container.querySelector("#wrap-color-offset");
		if (
			wrapColorOffset &&
			selColorOffset &&
			typeof bridge.setupCustomDropdown === "function"
		) {
			this.colorOffsetDropdown = bridge.setupCustomDropdown(
				wrapColorOffset,
				selColorOffset,
				{ syncOnInit: true },
			);
		}

		const selCaptureMode = container.querySelector("#sel-capture-mode");
		if (selCaptureMode) {
			selCaptureMode.addEventListener("change", async () => {
				const val = selCaptureMode.value || "wgc";
				const resp = await bridge.send("settings:update_setting", {
					section: "detection",
					key: "capture_mode",
					value: val,
				});
				if (resp && resp.value && resp.value !== selCaptureMode.value) {
					selCaptureMode.value = resp.value;
					if (this.captureModeDropdown)
						this.captureModeDropdown.syncSelection();
					if (resp.notice && typeof bridge.notify === "function") {
						bridge.notify(resp.notice, "warning");
					}
				}
			});
		}

		const wrapCaptureMode = container.querySelector("#wrap-capture-mode");
		if (
			wrapCaptureMode &&
			selCaptureMode &&
			typeof bridge.setupCustomDropdown === "function"
		) {
			this.captureModeDropdown = bridge.setupCustomDropdown(
				wrapCaptureMode,
				selCaptureMode,
				{ syncOnInit: true },
			);
		}

		const chkShowCaptureTooltip = container.querySelector(
			"#chk-show-capture-tooltip",
		);
		if (chkShowCaptureTooltip) {
			chkShowCaptureTooltip.addEventListener("change", async () => {
				const val = chkShowCaptureTooltip.checked ? 1 : 0;
				await bridge.send("settings:update_setting", {
					section: "detection",
					key: "show_capture_tooltip",
					value: val,
				});
			});
		}

		const rangePollingHz = container.querySelector("#range-polling-hz");
		const lblPollingHz = container.querySelector("#lbl-polling-hz");
		const badgePollingTier = container.querySelector("#badge-polling-tier");
		const descPollingHz = container.querySelector("#desc-polling-hz");

		const updatePollingUI = (val) => {
			const hz = Math.max(25, Math.min(120, parseInt(val, 10) || 60));
			if (lblPollingHz) lblPollingHz.textContent = `${hz} Hz`;
			if (rangePollingHz && parseInt(rangePollingHz.value, 10) !== hz) {
				rangePollingHz.value = hz;
			}
			if (badgePollingTier && descPollingHz) {
				if (hz <= 45) {
					badgePollingTier.textContent = "Lightweight";
					badgePollingTier.style.background = "rgba(56, 189, 248, 0.15)";
					badgePollingTier.style.color = "#38bdf8";
					badgePollingTier.style.borderColor = "rgba(56, 189, 248, 0.3)";
					descPollingHz.textContent =
						"Lightweight - Reduced CPU usage for multi-accounting";
				} else if (hz <= 75) {
					badgePollingTier.textContent = "Optimal";
					badgePollingTier.style.background = "rgba(16, 185, 129, 0.15)";
					badgePollingTier.style.color = "#10b981";
					badgePollingTier.style.borderColor = "rgba(16, 185, 129, 0.3)";
					descPollingHz.textContent =
						"Optimal - Matches standard 60 FPS gameplay (Recommended)";
				} else {
					badgePollingTier.textContent = "Overkill";
					badgePollingTier.style.background = "rgba(245, 158, 11, 0.15)";
					badgePollingTier.style.color = "#f59e0b";
					badgePollingTier.style.borderColor = "rgba(245, 158, 11, 0.3)";
					descPollingHz.textContent =
						"Overkill - High precision for unlocked FPS";
				}
			}
		};
		this.updatePollingUI = updatePollingUI;

		if (rangePollingHz) {
			rangePollingHz.addEventListener("input", () => {
				updatePollingUI(rangePollingHz.value);
			});
			rangePollingHz.addEventListener("change", async () => {
				const val = parseInt(rangePollingHz.value, 10) || 60;
				await bridge.send("settings:update_setting", {
					section: "detection",
					key: "polling_rate_hz",
					value: val,
				});
			});
		}

		const btnOpenFolder = container.querySelector("#btn-open-bitmap-folder");
		if (btnOpenFolder) {
			btnOpenFolder.addEventListener("click", async () => {
				await bridge.send("settings:open_bitmap_folder", {});
			});
		}

		const btnReloadBitmaps = container.querySelector("#btn-reload-bitmaps");
		if (btnReloadBitmaps) {
			btnReloadBitmaps.addEventListener("click", async () => {
				btnReloadBitmaps.disabled = true;
				btnReloadBitmaps.innerText = "...";
				try {
					await this.bridge.send("settings:reload_bitmaps", {});
					await this.refreshMacroImages();
				} finally {
					btnReloadBitmaps.disabled = false;
					btnReloadBitmaps.innerText = "Reload";
				}
			});
		}

		const updateAccountView = (accountType) => {
			const isAlt = accountType === "Alt";
			const divAlign = container.querySelector("#divider-align");
			const rowAlign = container.querySelector("#row-align-key");

			if (divAlign) divAlign.style.display = isAlt ? "none" : "block";
			if (rowAlign) rowAlign.style.display = isAlt ? "none" : "flex";
		};

		const currentAccount = bridge.getState("home", "account_type", "Main");
		updateAccountView(currentAccount);

		const unsubHome = bridge.onState("home", (hState) => {
			if (hState && hState.account_type) {
				updateAccountView(hState.account_type);
			}
		});
		this.unsubscribers.push(unsubHome);

		const getModifiers = (e) => {
			let mod = "";
			if (e.ctrlKey) mod += "^";
			if (e.shiftKey) mod += "+";
			if (e.altKey) mod += "!";
			return mod;
		};

		const onKeyDown = (e) => {
			if (
				!overlay ||
				overlay.classList.contains("hidden") ||
				overlay.style.display === "none"
			)
				return;
			e.preventDefault();
			e.stopPropagation();

			if (e.key === "Escape") {
				this.closeRebind();
				return;
			}

			let k = e.key;
			if (k === "Control" || k === "Shift" || k === "Alt") return;

			const keyMap = {
				" ": "Space",
				ArrowUp: "Up",
				ArrowDown: "Down",
				ArrowLeft: "Left",
				ArrowRight: "Right",
				Enter: "Enter",
				Tab: "Tab",
				Backspace: "Backspace",
				Delete: "Del",
				Insert: "Ins",
				Home: "Home",
				End: "End",
				PageUp: "PgUp",
				PageDown: "PgDn",
			};

			let keyName = keyMap[k] || k;
			if (keyName.length === 1) keyName = keyName.toLowerCase();

			const finalKey = getModifiers(e) + keyName;
			this.capturedKey = finalKey;

			if (captureDisplay) {
				captureDisplay.innerText = finalKey;
				captureDisplay.classList.add("captured");
			}
		};

		const onMouseDown = (e) => {
			if (
				!overlay ||
				overlay.classList.contains("hidden") ||
				overlay.style.display === "none"
			)
				return;
			if (e.target === btnCancel || e.target === btnConfirm) return;

			e.preventDefault();
			e.stopPropagation();

			let mouseKey = "";
			if (e.button === 0) mouseKey = "LButton";
			else if (e.button === 1) mouseKey = "MButton";
			else if (e.button === 2) mouseKey = "RButton";
			else if (e.button === 3) mouseKey = "XButton1";
			else if (e.button === 4) mouseKey = "XButton2";

			if (mouseKey) {
				const finalKey = getModifiers(e) + mouseKey;
				this.capturedKey = finalKey;
				if (captureDisplay) {
					captureDisplay.innerText = finalKey;
					captureDisplay.classList.add("captured");
				}
			}
		};

		window.addEventListener("keydown", onKeyDown, true);
		window.addEventListener("mousedown", onMouseDown, true);

		this.unsubscribers.push(() => {
			window.removeEventListener("keydown", onKeyDown, true);
			window.removeEventListener("mousedown", onMouseDown, true);
		});

		if (btnConfirm) {
			btnConfirm.addEventListener("click", async () => {
				if (!this.capturedKey || !this.activeRebindAction) {
					this.closeRebind();
					return;
				}

				try {
					const res = await bridge.send("settings:set_hotkey", {
						action: this.activeRebindAction,
						key: this.capturedKey,
					});

					if (res && res.status === "ok") {
						const stateSlice = bridge.getState("settings") || {};
						stateSlice[res.action] = res.key;
						if (typeof bridge.setState === "function") {
							bridge.setState("settings", stateSlice);
						} else if (typeof bridge.updateState === "function") {
							bridge.updateState("settings", stateSlice);
						}
						this.renderState(container, stateSlice);
					}
				} catch (err) {
					alert("Rebind Error: " + (err.message || err));
				} finally {
					this.closeRebind(true);
				}
			});
		}

		const unsubSettings = bridge.onState("settings", (state) => {
			this.renderState(container, state);
		});
		this.unsubscribers.push(unsubSettings);

		const initial = bridge.getState("settings");
		if (initial) {
			this.renderState(container, initial);
		} else {
			bridge
				.send("settings:get_state", {})
				.then((s) => {
					if (s) {
						if (typeof bridge.setState === "function") {
							bridge.setState("settings", s);
						} else if (typeof bridge.updateState === "function") {
							bridge.updateState("settings", s);
						}
						this.renderState(container, s);
					}
				})
				.catch(() => {});
		}

		this.refreshProcesses();
		this.refreshMacroImages();
		this.pollInterval = setInterval(() => {
			this.refreshProcesses();
		}, 1500);

		window.addEventListener("focus", () => {
			this.refreshMacroImages();
		});
	},

	async refreshProcesses() {
		if (!this.container || !this.bridge) return;
		const tbody = this.container.querySelector("#process-table-body");
		const lblMainPid = this.container.querySelector("#lbl-main-pid");
		if (!tbody) return;

		try {
			const res = await this.bridge.send("settings:get_processes", {});
			if (!res || !this.container) return;

			if (lblMainPid && res.main_pid) {
				lblMainPid.innerText = res.main_pid;
			}

			const modules = res.modules || [];
			if (modules.length === 0) {
				tbody.innerHTML =
					'<tr><td colspan="5" class="process-empty-cell">No background modules tracked.</td></tr>';
				return;
			}

			let html = "";
			for (const mod of modules) {
				const st = mod.status || "Not Open";
				const badgeClass =
					st === "Running"
						? "running"
						: st === "Paused"
							? "paused"
							: st === "Idle"
								? "idle"
								: st === "Closed"
									? "closed"
									: "not-open";
				const pidText = mod.pid && mod.pid > 0 ? mod.pid : "--";

				html += `
                    <tr>
                        <td>
                            <div class="proc-name">${mod.name}</div>
                            <div class="proc-path">${mod.path}</div>
                        </td>
                        <td>
                            <span class="proc-pid">${pidText}</span>
                        </td>
                        <td>
                            <span class="badge-proc-status ${badgeClass}">${st}</span>
                        </td>
                        <td>
                            <span class="proc-heartbeat">${mod.heartbeat || "N/A"}</span>
                        </td>
                        <td style="text-align: right;">
                            <button class="btn-proc-restart" data-path="${mod.path}">Restart</button>
                        </td>
                    </tr>
                `;
			}
			tbody.innerHTML = html;

			tbody.querySelectorAll(".btn-proc-restart").forEach((btn) => {
				btn.addEventListener("click", async (e) => {
					e.stopPropagation();
					const path = btn.dataset.path;
					btn.disabled = true;
					btn.innerText = "...";
					try {
						await this.bridge.send("settings:restart_process", { path });
						await this.refreshProcesses();
					} catch (err) {
					} finally {
						btn.disabled = false;
						btn.innerText = "Restart";
					}
				});
			});
		} catch (err) {}
	},

	promptRebind(action, label) {
		if (!this.container) return;
		this.activeRebindAction = action;
		this.capturedKey = null;

		const overlay = this.container.querySelector("#modal-rebind-overlay");
		const title = this.container.querySelector("#rebind-modal-title");
		const display = this.container.querySelector("#key-capture-display");

		if (title) title.innerText = "Set Hotkey: " + label;
		if (display) {
			display.innerText = "Press any key or mouse button...";
			display.classList.remove("captured");
		}

		if (overlay) {
			overlay.style.display = "flex";
			overlay.classList.remove("hidden");
		}

		this.bridge?.send("settings:rebind_start", {}).catch(() => {});
	},

	closeRebind(confirmed = false) {
		if (!this.container) return;
		const overlay = this.container.querySelector("#modal-rebind-overlay");
		if (overlay) {
			overlay.style.display = "none";
			overlay.classList.add("hidden");
		}
		if (!confirmed) {
			this.bridge?.send("settings:rebind_cancel", {}).catch(() => {});
		}
		this.activeRebindAction = null;
		this.capturedKey = null;
	},

	renderState(container, state) {
		if (!state) return;

		const setVal = (id, val) => {
			const el = container.querySelector(id);
			if (el && val !== undefined) el.innerText = val;
		};

		const setChk = (id, val) => {
			const el = container.querySelector(id);
			if (el && val !== undefined) el.checked = val == 1;
		};

		setVal("#lbl-start-hotkey", state.start_hotkey);
		setVal("#lbl-pause-hotkey", state.pause_hotkey);
		setVal("#lbl-stop-hotkey", state.stop_hotkey);
		setVal("#lbl-alignment-key", state.alignment_key);

		const hdrStart = document.getElementById("lbl_StartHotkey");
		const hdrPause = document.getElementById("lbl_PauseHotkey");
		const hdrStop = document.getElementById("lbl_StopHotkey");
		if (hdrStart && state.start_hotkey)
			hdrStart.innerText = state.start_hotkey;
		if (hdrPause && state.pause_hotkey)
			hdrPause.innerText = state.pause_hotkey;
		if (hdrStop && state.stop_hotkey) hdrStop.innerText = state.stop_hotkey;

		setChk("#chk-always-on-top", state.always_on_top);
		setChk("#chk-hide-on-run", state.hide_on_run);
		setChk("#chk-advanced-mode", state.advanced_mode);
		setChk("#chk-show-capture-tooltip", state.show_capture_tooltip);

		const rangePollingHz = container.querySelector("#range-polling-hz");
		if (rangePollingHz && state.polling_rate_hz !== undefined) {
			rangePollingHz.value = state.polling_rate_hz;
			if (this.updatePollingUI) {
				this.updatePollingUI(state.polling_rate_hz);
			}
		}

		const selCaptureMode = container.querySelector("#sel-capture-mode");
		if (selCaptureMode) {
			const capMode =
				state.capture_mode !== undefined && state.capture_mode !== ""
					? String(state.capture_mode).toLowerCase()
					: "wgc";
			selCaptureMode.value = capMode;
			if (this.captureModeDropdown) {
				this.captureModeDropdown.syncOptions();
			}
		}

		const selColorOffset = container.querySelector("#sel-color-offset");
		if (selColorOffset) {
			const offsetVal =
				state.color_variance_offset !== undefined &&
				state.color_variance_offset !== ""
					? String(state.color_variance_offset)
					: "auto";
			selColorOffset.value = offsetVal;

			const gpuVendor =
				(this.bridge || window.Bridge)?.getState(
					"system",
					"gpu_vendor",
					"",
				) || "";
			const autoOpt = selColorOffset.querySelector('option[value="auto"]');
			if (autoOpt) {
				if (gpuVendor) {
					const resolved =
						gpuVendor === "AMD" || gpuVendor === "Intel" ? "+1" : "0";
					autoOpt.textContent = `Auto (${gpuVendor}: ${resolved})`;
				} else {
					autoOpt.textContent = "Auto (Detect GPU)";
				}
			}
			if (this.colorOffsetDropdown) {
				this.colorOffsetDropdown.syncOptions();
			}
		}
	},

	macroImagesState: {
		active_layers: [],
		disabled_packs: [],
		all_packs: [],
	},

	async refreshMacroImages() {
		if (!this.bridge || !this.container) return;
		try {
			const res = await this.bridge.send("settings:get_macro_images", {});
			if (res) {
				this.macroImagesState = {
					active_layers: res.active_layers || [],
					disabled_packs: res.disabled_packs || [],
					all_packs: res.all_packs || [],
				};
				this.renderMacroImages();
			}
		} catch (e) {
			console.error("Failed to load macro images:", e);
		}
	},

	renderMacroImages() {
		if (!this.container) return;
		const enabledList = this.container.querySelector("#images-enabled-list");
		const disabledGrid = this.container.querySelector(
			"#images-disabled-list",
		);
		if (!enabledList || !disabledGrid) return;

		const allPacks = this.macroImagesState.all_packs || [];
		const allPacksLower = new Set(allPacks.map((p) => p.toLowerCase()));

		const active = (this.macroImagesState.active_layers || []).filter(
			(pack) => allPacksLower.has(pack.toLowerCase()),
		);
		const disabled = this.macroImagesState.disabled_packs || [];

		let enabledHtml = "";
		active.forEach((pack, idx) => {
			enabledHtml += `
                <div class="image-item-card" draggable="true" data-pack="${pack}" data-index="${idx}">
                    <div class="item-drag-box" draggable="true" title="Drag to reorder priority">⋮⋮</div>
                    <span class="image-order-badge">#${idx + 1}</span>
                    <span class="image-pack-name" title="${pack}">${pack}</span>
                    <div class="image-item-controls">
                        <button class="btn-layer-minus" data-pack="${pack}" title="Disable pack">−</button>
                    </div>
                </div>
            `;
		});

		enabledHtml += `
            <div class="image-item-card is-default">
                <div class="default-drag-lock" title="Base layer (cannot be moved or disabled)">🔒</div>
                <span class="image-order-badge">#${active.length + 1}</span>
                <span class="image-pack-name">default</span>
            </div>
        `;
		enabledList.innerHTML = enabledHtml;

		enabledList.querySelectorAll(".btn-layer-minus").forEach((btn) => {
			btn.addEventListener("click", (e) => {
				e.stopPropagation();
				const pack = btn.dataset.pack;
				if (pack) {
					const idx = this.macroImagesState.active_layers.indexOf(pack);
					if (idx !== -1) this.disableLayer(idx);
				}
			});
		});

		if (disabled.length === 0) {
			disabledGrid.innerHTML =
				'<div class="empty-list-placeholder">All packs enabled.</div>';
		} else {
			let disabledHtml = "";
			disabled.forEach((pack) => {
				disabledHtml += `
                    <div class="disabled-pack-chip" data-pack="${pack}" title="Click to enable ${pack}">
                        <span class="chip-plus">+</span>
                        <span>${pack}</span>
                    </div>
                `;
			});
			disabledGrid.innerHTML = disabledHtml;

			disabledGrid
				.querySelectorAll(".disabled-pack-chip")
				.forEach((chip) => {
					chip.addEventListener("click", (e) => {
						e.stopPropagation();
						const pack = chip.dataset.pack;
						if (pack) this.enableLayer(pack);
					});
				});
		}

		this.attachImageCardDragEvents(enabledList);
		this.attachImageDisabledDragEvents(disabledGrid, enabledList);
	},

	attachImageCardDragEvents(container) {
		const cards = container.querySelectorAll(
			".image-item-card:not(.is-default)",
		);
		const disabledContainer = this.container.querySelector(
			"#images-disabled-list",
		);
		const defaultCard = container.querySelector(
			".image-item-card.is-default",
		);

		const placeholder = document.createElement("div");

		cards.forEach((card) => {
			const handle = card.querySelector(".item-drag-box");
			if (!handle) return;

			handle.addEventListener("pointerdown", (e) => {
				if (e.button !== 0) return;
				e.preventDefault();
				e.stopPropagation();

				handle.setPointerCapture(e.pointerId);
				const draggedPack = card.dataset.pack;
				if (!draggedPack) return;

				card.style.display = "none";

				placeholder.className = "image-drag-placeholder held-drag-card";
				placeholder.innerHTML = `
                    <div class="item-drag-box" style="background: rgba(151, 78, 194, 0.35); color: #fff;">⋮⋮</div>
                    <span class="image-pack-name" style="color: #fff; font-weight: 600;">${draggedPack}</span>
                `;
				card.after(placeholder);

				let isOverDisabledZone = false;

				const onPointerMove = (moveEvt) => {
					const elUnder = document.elementFromPoint(
						moveEvt.clientX,
						moveEvt.clientY,
					);
					const overDisabled = elUnder?.closest(
						"#images-disabled-list, .disabled-col",
					);
					isOverDisabledZone = !!overDisabled;

					if (isOverDisabledZone) {
						placeholder.className =
							"image-drag-placeholder disabled-drop";
						placeholder.innerHTML = `<span style="margin: auto; font-size: 10px; color: #ef4444; font-weight: 700;">− DISABLE ${draggedPack.toUpperCase()}</span>`;
						if (
							disabledContainer &&
							placeholder.parentNode !== disabledContainer
						) {
							disabledContainer.appendChild(placeholder);
						}
					} else {
						placeholder.className =
							"image-drag-placeholder held-drag-card";
						placeholder.innerHTML = `
                            <div class="item-drag-box" style="background: rgba(151, 78, 194, 0.35); color: #fff;">⋮⋮</div>
                            <span class="image-pack-name" style="color: #fff; font-weight: 600;">${draggedPack}</span>
                        `;

						const otherCards = Array.from(container.children).filter(
							(el) =>
								el.classList.contains("image-item-card") &&
								el !== card &&
								!el.classList.contains("is-default"),
						);

						if (otherCards.length === 0) {
							if (defaultCard) defaultCard.before(placeholder);
							else container.appendChild(placeholder);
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
								if (defaultCard) defaultCard.before(placeholder);
								else container.appendChild(placeholder);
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

					if (isOverDisabledZone && draggedPack) {
						placeholder.remove();
						card.style.display = "";
						const idx =
							this.macroImagesState.active_layers.indexOf(draggedPack);
						if (idx !== -1) this.disableLayer(idx);
					} else if (placeholder.parentNode === container && draggedPack) {
						const otherCards = Array.from(container.children).filter(
							(el) =>
								el.classList.contains("image-item-card") &&
								el !== card &&
								!el.classList.contains("is-default"),
						);
						const itemsInOrder = Array.from(container.children).filter(
							(el) => otherCards.includes(el) || el === placeholder,
						);
						const targetIdx = itemsInOrder.indexOf(placeholder);
						const fromIdx =
							this.macroImagesState.active_layers.indexOf(draggedPack);

						placeholder.remove();
						card.style.display = "";

						if (
							fromIdx !== -1 &&
							targetIdx !== -1 &&
							fromIdx !== targetIdx
						) {
							this.macroImagesState.active_layers.splice(fromIdx, 1);
							this.macroImagesState.active_layers.splice(
								targetIdx,
								0,
								draggedPack,
							);
							this.renderMacroImages();
							this.saveMacroImages();
						} else {
							this.renderMacroImages();
						}
					} else {
						placeholder.remove();
						card.style.display = "";
					}
				};

				handle.addEventListener("pointermove", onPointerMove);
				handle.addEventListener("pointerup", onPointerUp);
				handle.addEventListener("pointercancel", onPointerUp);
			});
		});
	},

	attachImageDisabledDragEvents(disabledContainer, enabledContainer) {
		if (!disabledContainer || !enabledContainer) return;
		const chips = disabledContainer.querySelectorAll(".disabled-pack-chip");
		const defaultCard = enabledContainer.querySelector(
			".image-item-card.is-default",
		);

		chips.forEach((chip) => {
			const pack = chip.dataset.pack;
			if (!pack) return;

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
							"image-drag-placeholder held-drag-card";
						placeholder.innerHTML = `
                            <div class="item-drag-box" style="background: rgba(151, 78, 194, 0.35); color: #fff;">⋮⋮</div>
                            <span class="image-pack-name" style="color: #fff; font-weight: 600;">${pack}</span>
                        `;
					}

					if (isDragging) {
						const elUnder = document.elementFromPoint(
							moveEvt.clientX,
							moveEvt.clientY,
						);
						const overEnabled = elUnder?.closest(
							"#images-enabled-list, .enabled-col",
						);

						if (overEnabled) {
							const cards = Array.from(enabledContainer.children).filter(
								(el) =>
									el.classList.contains("image-item-card") &&
									!el.classList.contains("is-default"),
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
								if (defaultCard) defaultCard.before(placeholder);
								else enabledContainer.appendChild(placeholder);
							}
						} else {
							if (placeholder.parentNode) placeholder.remove();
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
									(el.classList.contains("image-item-card") &&
										!el.classList.contains("is-default")) ||
									el === placeholder,
							);
							const targetIdx = children.indexOf(placeholder);
							placeholder.remove();

							if (targetIdx !== -1) {
								const active = [
									...(this.macroImagesState.active_layers || []),
								];
								active.splice(targetIdx, 0, pack);
								this.macroImagesState.active_layers = active;
								this.macroImagesState.disabled_packs = (
									this.macroImagesState.disabled_packs || []
								).filter((p) => p !== pack);
								this.renderMacroImages();
								this.saveMacroImages();
							}
						} else {
							if (placeholder.parentNode) placeholder.remove();
						}
					}
				};

				chip.addEventListener("pointermove", onMove);
				chip.addEventListener("pointerup", onUp);
				chip.addEventListener("pointercancel", onUp);
			});
		});
	},

	async moveLayer(index, dir) {
		const active = [...(this.macroImagesState.active_layers || [])];
		const target = index + dir;
		if (target < 0 || target >= active.length) return;
		const temp = active[index];
		active[index] = active[target];
		active[target] = temp;
		this.macroImagesState.active_layers = active;
		this.renderMacroImages();
		await this.saveMacroImages();
	},

	async disableLayer(index) {
		const active = [...(this.macroImagesState.active_layers || [])];
		if (index < 0 || index >= active.length) return;
		const removed = active.splice(index, 1)[0];
		if (removed && !this.macroImagesState.disabled_packs.includes(removed)) {
			this.macroImagesState.disabled_packs.push(removed);
		}
		this.macroImagesState.active_layers = active;
		this.renderMacroImages();
		await this.saveMacroImages();
	},

	async enableLayer(packName) {
		if (!packName) return;
		const active = [...(this.macroImagesState.active_layers || [])];
		if (!active.includes(packName)) {
			active.push(packName);
		}
		this.macroImagesState.disabled_packs = (
			this.macroImagesState.disabled_packs || []
		).filter((p) => p !== packName);
		this.macroImagesState.active_layers = active;
		this.renderMacroImages();
		await this.saveMacroImages();
	},

	async saveMacroImages() {
		if (!this.bridge) return;
		try {
			const res = await this.bridge.send("settings:save_macro_images", {
				active_layers: this.macroImagesState.active_layers,
			});
			if (res) {
				this.macroImagesState = {
					active_layers: res.active_layers || [],
					disabled_packs: res.disabled_packs || [],
					all_packs: res.all_packs || [],
				};
				this.renderMacroImages();
			}
		} catch (e) {
			console.error("Failed to save macro images:", e);
		}
	},

	unmount() {
		if (this.pollInterval) {
			clearInterval(this.pollInterval);
			this.pollInterval = null;
		}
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

window.Bridge.registerFeature("macro_settings", SettingsFeature);
window.Bridge.registerFeature("settings", SettingsFeature);
window.SettingsFeature = SettingsFeature;
