const PathRunnerFeature = {
	unsubscribers: [],
	container: null,
	bridge: null,
	currentState: null,

	async mount(container, bridge) {
		this.container = container;
		this.bridge = bridge;
		this.unsubscribers = [];

		const selCat = container.querySelector("#sel-category");
		const selFile = container.querySelector("#sel-file");
		const selField = container.querySelector("#sel-field");
		const numSpeed = container.querySelector("#num-speed");
		const numSize = container.querySelector("#num-size");
		const numWidth = container.querySelector("#num-width");
		const selSprinkLoc = container.querySelector("#sel-sprinkler-loc");
		const numSprinkDist = container.querySelector("#num-sprinkler-dist");
		const numCamRot = container.querySelector("#num-cam-rot");
		const selCamDir = container.querySelector("#sel-cam-dir");
		const numCamPitch = container.querySelector("#num-cam-pitch");
		const chkShift = container.querySelector("#chk-shift-lock");
		const chkTool = container.querySelector("#chk-use-tool");
		const chkSetup = container.querySelector("#chk-field-setup");
		const numLoops = container.querySelector("#num-loops");

		if (selCat) {
			selCat.addEventListener("change", async () => {
				await this.refreshFileList(selCat.value);
				await bridge
					.send("path_runner:update_setting", {
						key: "category",
						value: selCat.value,
					})
					.catch((e) => bridge.toast(e.message, "error"));
			});
		}

		if (selFile) {
			selFile.addEventListener("change", async () => {
				const pathVal = `${selCat ? selCat.value : "Patterns"}\\${selFile.value}`;
				const lblPath = container.querySelector("#lbl-active-path");
				if (lblPath) lblPath.innerText = pathVal;

				await bridge
					.send("path_runner:update_setting", {
						key: "selected_file",
						value: selFile.value,
					})
					.catch((e) => bridge.toast(e.message, "error"));
				this.updateSummary();
			});
		}

		if (selField) {
			selField.addEventListener("change", async () => {
				await this.updateFieldDimensions(selField.value);
				await bridge
					.send("path_runner:update_setting", {
						key: "default_field",
						value: selField.value,
					})
					.catch((e) => bridge.toast(e.message, "error"));
				this.updateSummary();
			});
		}

		const bindNum = (inputEl, key) => {
			if (!inputEl) return;
			inputEl.addEventListener(
				"input",
				bridge.debounce(async () => {
					const val = parseFloat(inputEl.value) || 0;
					await bridge
						.send("path_runner:update_setting", { key, value: val })
						.catch((e) => bridge.toast(e.message, "error"));
					this.updateSummary();
				}, 300),
			);
		};

		const bindSelect = (selectEl, key) => {
			if (!selectEl) return;
			selectEl.addEventListener("change", async () => {
				await bridge
					.send("path_runner:update_setting", {
						key,
						value: selectEl.value,
					})
					.catch((e) => bridge.toast(e.message, "error"));
				this.updateSummary();
			});
		};

		const bindChk = (chkEl, key) => {
			if (!chkEl) return;
			chkEl.addEventListener("change", async () => {
				const val = chkEl.checked ? 1 : 0;
				await bridge
					.send("path_runner:update_setting", { key, value: val })
					.catch((e) => bridge.toast(e.message, "error"));
				this.updateSummary();
			});
		};

		bindNum(numSpeed, "move_speed");
		bindNum(numSize, "pattern_size");
		bindNum(numWidth, "pattern_width");
		bindSelect(selSprinkLoc, "sprinkler_location");
		bindNum(numSprinkDist, "sprinkler_distance");
		bindNum(numCamRot, "rot_lr_amount");
		bindSelect(selCamDir, "rot_lr_dir");
		bindNum(numCamPitch, "camera_pitch");
		bindChk(chkShift, "shift_lock");
		bindChk(chkTool, "use_tool");
		bindChk(chkSetup, "simulate_field_setup");
		bindNum(numLoops, "loops");

		const btnRun = container.querySelector("#btn-run-file");
		if (btnRun) {
			btnRun.addEventListener("click", async () => {
				try {
					const res = await bridge.send("path_runner:run_file", {});
					bridge.toast(res.message, "info");
				} catch (err) {
					bridge.toast(err.message, "error");
				}
			});
		}

		const btnPause = container.querySelector("#btn-pause-file");
		if (btnPause) {
			btnPause.addEventListener("click", async () => {
				try {
					const res = await bridge.send("path_runner:pause_file", {});
					bridge.toast(res.message, "info");
				} catch (err) {
					bridge.toast(err.message, "error");
				}
			});
		}

		const btnStop = container.querySelector("#btn-stop-file");
		if (btnStop) {
			btnStop.addEventListener("click", async () => {
				try {
					const res = await bridge.send("path_runner:stop_file", {});
					bridge.toast(res.message, "info");
				} catch (err) {
					bridge.toast(err.message, "error");
				}
			});
		}

		const btnRunnerPatternConfig = container.querySelector(
			"#btn-runner-pattern-config",
		);
		const modalRunnerPattern = container.querySelector(
			"#modal-runner-pattern-config",
		);
		const btnCloseRunnerPattern = container.querySelector(
			"#btn-close-runner-pattern-modal",
		);
		const btnCancelRunnerPattern = container.querySelector(
			"#btn-cancel-runner-pattern-modal",
		);
		const btnSaveRunnerPattern = container.querySelector(
			"#btn-save-runner-pattern-modal",
		);
		const formRunnerPattern = container.querySelector(
			"#runner-pattern-settings-form",
		);
		const titleRunnerPattern = container.querySelector(
			"#lbl-runner-pattern-settings-title",
		);

		const closeRunnerPatternModal = () => {
			if (modalRunnerPattern) {
				modalRunnerPattern.classList.add("hidden");
				modalRunnerPattern.style.display = "none";
			}
		};

		if (btnCloseRunnerPattern)
			btnCloseRunnerPattern.addEventListener(
				"click",
				closeRunnerPatternModal,
			);
		if (btnCancelRunnerPattern)
			btnCancelRunnerPattern.addEventListener(
				"click",
				closeRunnerPatternModal,
			);

		if (btnRunnerPatternConfig && modalRunnerPattern && formRunnerPattern) {
			btnRunnerPatternConfig.addEventListener("click", async () => {
				const currentFile =
					selFile?.value ||
					this.currentState?.selected_file ||
					"general_booster.ahk";
				const pat = currentFile.replace(/\.ahk$/i, "");
				try {
					const res = await bridge.send(
						"path_runner:get_pattern_settings",
						{ pattern: pat },
					);
					const settings = res?.settings || [];
					if (titleRunnerPattern)
						titleRunnerPattern.innerText = `Custom Settings: ${pat}`;

					if (settings.length === 0) {
						formRunnerPattern.innerHTML = `
                            <div style="color: var(--text-dim); font-size: 11px; text-align: center; padding: 20px 0;">
                                Pattern "<strong>${pat}</strong>" has no configurable custom settings.
                            </div>
                        `;
					} else {
						let html = "";
						settings.forEach((s) => {
							html += `
                                <div class="form-row" style="display: flex; justify-content: space-between; align-items: center;">
                                    <label class="form-label" style="font-size: 11px; color: var(--text-main); font-weight: 500;" for="runner-cfg-${s.key}">
                                        ${s.desc || s.key} (${s.key}):
                                    </label>
                                    <input type="text" id="runner-cfg-${s.key}" data-key="${s.key}" class="runner-input" style="width: 110px;" value="${s.value ?? s.default ?? ""}" />
                                </div>
                            `;
						});
						formRunnerPattern.innerHTML = html;
					}

					modalRunnerPattern.classList.remove("hidden");
					modalRunnerPattern.style.display = "flex";
				} catch (err) {
					bridge.toast(
						"Failed to load pattern settings: " + err.message,
						"error",
					);
				}
			});
		}

		if (btnSaveRunnerPattern && formRunnerPattern) {
			btnSaveRunnerPattern.addEventListener("click", async () => {
				const currentFile =
					selFile?.value ||
					this.currentState?.selected_file ||
					"general_booster.ahk";
				const pat = currentFile.replace(/\.ahk$/i, "");
				const inputs =
					formRunnerPattern.querySelectorAll("input[data-key]");
				const settingsToSave = {};
				inputs.forEach((inp) => {
					settingsToSave[inp.dataset.key] = inp.value;
				});

				try {
					await bridge.send("path_runner:save_pattern_settings", {
						pattern: pat,
						settings: settingsToSave,
					});
					bridge.toast(`Saved custom settings for ${pat}`, "info");
					closeRunnerPatternModal();
				} catch (err) {
					bridge.toast(
						"Failed to save pattern settings: " + err.message,
						"error",
					);
				}
			});
		}

		if (numSpeed && typeof bridge.autoScaleInput === "function") {
			bridge.autoScaleInput(numSpeed, {
				minWidth: 38,
				maxWidth: 65,
				padding: 12,
			});
		}

		if (typeof bridge.attachScrubby === "function") {
			bridge.attachScrubby(numSize, numSize?.previousElementSibling, {
				min: 1,
				max: 10,
				step: 1,
				decimals: 0,
			});
			bridge.attachScrubby(numWidth, numWidth?.previousElementSibling, {
				min: 1,
				max: 10,
				step: 1,
				decimals: 0,
			});
			bridge.attachScrubby(
				numSprinkDist,
				numSprinkDist?.previousElementSibling,
				{ min: 0, max: 10, step: 1, decimals: 0 },
			);
			bridge.attachScrubby(numCamRot, numCamRot?.previousElementSibling, {
				min: 0,
				max: 4,
				step: 1,
				decimals: 0,
			});
			bridge.attachScrubby(
				numCamPitch,
				numCamPitch?.previousElementSibling,
				{ min: 0, max: 8, step: 1, decimals: 0 },
			);
			bridge.attachScrubby(
				numLoops,
				container.querySelector('label[for="num-loops"]'),
				{ min: 0, max: 99999, step: 1, decimals: 0 },
			);
		}

		const unsub = bridge.onState("path_runner", (state) => {
			this.currentState = state;
			this.renderState(container, state);
		});
		this.unsubscribers.push(unsub);

		await this.refreshFileList("Patterns");
		const initState = bridge.getState("path_runner");
		if (initState) {
			this.renderState(container, initState);
		} else {
			const resp = await bridge
				.send("path_runner:get_state", {})
				.catch(() => null);
			if (resp) this.renderState(container, resp);
		}
		this.updateSummary();
	},

	async refreshFileList(category) {
		if (!this.container || !this.bridge) return;
		const selFile = this.container.querySelector("#sel-file");
		if (!selFile) return;

		try {
			const res = await this.bridge.send("path_runner:get_files", {
				category,
			});
			if (res && res.files) {
				selFile.innerHTML = res.files
					.map((f) => `<option value="${f}">${f}</option>`)
					.join("");
				if (res.files.length > 0) {
					const currentSelected = this.currentState
						? this.currentState.selected_file
						: res.files[0];
					if (res.files.includes(currentSelected)) {
						selFile.value = currentSelected;
					}
					const lblPath = this.container.querySelector("#lbl-active-path");
					if (lblPath) lblPath.innerText = `${category}\\${selFile.value}`;
				}
			}
		} catch (e) {}
	},

	async updateFieldDimensions(field) {
		if (!this.container || !this.bridge) return;
		const lblDims = this.container.querySelector("#lbl-field-dims");
		if (!lblDims) return;

		try {
			const dims = await this.bridge.send("path_runner:get_field_dims", {
				field,
			});
			if (dims && dims.width) {
				lblDims.innerText = `(${dims.width}x${dims.height})`;
			}
		} catch (e) {}
	},

	updateSummary() {
		if (!this.container) return;
		const summaryList = this.container.querySelector("#runner-summary-list");
		if (!summaryList) return;

		const selField = this.container.querySelector("#sel-field");
		const numSpeed = this.container.querySelector("#num-speed");
		const numSize = this.container.querySelector("#num-size");
		const numWidth = this.container.querySelector("#num-width");
		const selSprink = this.container.querySelector("#sel-sprinkler-loc");
		const numLoops = this.container.querySelector("#num-loops");

		summaryList.innerHTML = `
            <div class="summary-item"><span>Field:</span> <span>${selField ? selField.value : "pepper"}</span></div>
            <div class="summary-item"><span>Speed:</span> <span>${numSpeed ? numSpeed.value : "29"}</span></div>
            <div class="summary-item"><span>Size / W:</span> <span>${numSize ? numSize.value : "1"}x${numWidth ? numWidth.value : "1"}</span></div>
            <div class="summary-item"><span>Sprinkler:</span> <span>${selSprink ? selSprink.value : "Center"}</span></div>
            <div class="summary-item"><span>Loops:</span> <span>${numLoops ? numLoops.value : "1"}</span></div>
        `;
	},

	renderState(container, state) {
		if (!state) return;

		const setVal = (id, val) => {
			const el = container.querySelector(id);
			if (el && val !== undefined) el.value = val;
		};

		const setChk = (id, val) => {
			const el = container.querySelector(id);
			if (el && val !== undefined) el.checked = val == 1;
		};

		setVal("#sel-category", state.category);
		setVal("#sel-file", state.selected_file);
		setVal("#sel-field", state.default_field);
		setVal("#num-speed", state.move_speed);
		setVal("#num-size", state.pattern_size);
		setVal("#num-width", state.pattern_width);
		setVal("#sel-sprinkler-loc", state.sprinkler_location);
		setVal("#num-sprinkler-dist", state.sprinkler_distance);
		setVal("#num-cam-rot", state.rot_lr_amount);
		setVal("#sel-cam-dir", state.rot_lr_dir);
		setVal("#num-cam-pitch", state.camera_pitch);
		setVal("#num-loops", state.loops);

		setChk("#chk-shift-lock", state.shift_lock);
		setChk("#chk-use-tool", state.use_tool);
		setChk("#chk-field-setup", state.simulate_field_setup);

		const lblStatus = container.querySelector("#lbl-runner-status");
		if (lblStatus && state.runner_status) {
			lblStatus.innerText = state.runner_status;
		}

		const lblPath = container.querySelector("#lbl-active-path");
		if (lblPath && state.selected_file) {
			lblPath.innerText = `${state.category || "Patterns"}\\${state.selected_file}`;
		}

		this.updateSummary();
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

window.Bridge.registerFeature("path_runner", PathRunnerFeature);
