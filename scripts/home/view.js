const HomeFeature = {
	unsubscribers: [],
	container: null,
	bridge: null,
	currentState: null,

	featureMap: [
		{
			id: "chk-alt-macro",
			wrapId: "wrap-alt-macro",
			key: "alt_macro_enabled",
			label: "Alt Macro",
			mainVisible: false,
			altVisible: true,
		},
		{
			id: "chk-tracker",
			wrapId: "wrap-tracker",
			key: "tracker_enabled",
			label: "Tracker",
			mainVisible: true,
			altVisible: false,
		},
		{
			id: "chk-warns",
			wrapId: "wrap-warns",
			key: "warns_enabled",
			label: "Warns",
			mainVisible: true,
			altVisible: false,
		},
		{
			id: "chk-boost-bar",
			wrapId: "wrap-boost-bar",
			key: "boost_bar_enabled",
			label: "Boost Bar",
			mainVisible: true,
			altVisible: true,
		},
		{
			id: "chk-stat-monitor",
			wrapId: "wrap-stat-monitor",
			key: "stat_monitor_enabled",
			label: "Stat Monitor",
			mainVisible: true,
			altVisible: false,
		},
		{
			id: "chk-key-alignment",
			wrapId: "wrap-key-alignment",
			key: "key_alignment_enabled",
			label: "Key Alignment",
			mainVisible: true,
			altVisible: false,
		},
		{
			id: "chk-magnifier",
			wrapId: "wrap-magnifier",
			key: "magnifier_enabled",
			label: "Magnifier",
			mainVisible: true,
			altVisible: false,
		},
	],

	async mount(container, bridge) {
		this.container = container;
		this.bridge = bridge;
		this.unsubscribers = [];

		const ddlPresets = container.querySelector("#preset-dropdown");
		const btnNew = container.querySelector("#btn-profile-new");
		const btnDelete = container.querySelector("#btn-profile-delete");
		const btnExport = container.querySelector("#btn-profile-export");
		const btnImport = container.querySelector("#btn-profile-import");

		const overlay = container.querySelector("#home-modal-overlay");
		const modalNew = container.querySelector("#modal-new-profile");
		const inputNewName = container.querySelector("#input-new-profile-name");
		const btnCancelNew = container.querySelector("#btn-cancel-new");
		const btnConfirmNew = container.querySelector("#btn-confirm-new");

		const modalDelete = container.querySelector("#modal-delete-profile");
		const lblDeleteTarget = container.querySelector("#lbl-delete-target");
		const btnCancelDelete = container.querySelector("#btn-cancel-delete");
		const btnConfirmDelete = container.querySelector("#btn-confirm-delete");

		const unsubHomeState = bridge.onState("home", (state, delta) => {
			this.currentState = state;
			this.renderState(container, state);
		});
		this.unsubscribers.push(unsubHomeState);

		const unsubAppState = bridge.onState("app", (state, delta) => {
			if (state.account_type && this.currentState) {
				this.currentState.account_type = state.account_type;
				this.updateVisibility(container, state.account_type);
				this.updateCurrentlyToggledFooter(this.currentState);
			}
		});
		this.unsubscribers.push(unsubAppState);

		const onPresetChange = async (e) => {
			const chosen = e.target.value;
			try {
				await bridge.send("home:load_preset", { name: chosen });
				bridge.toast(`Loaded preset '${chosen}'`, "info");
			} catch (err) {
				bridge.toast(err.message, "error");
			}
		};
		ddlPresets.addEventListener("change", onPresetChange);
		this.unsubscribers.push(() =>
			ddlPresets.removeEventListener("change", onPresetChange),
		);

		const wrapPreset = container.querySelector("#wrap-preset-dropdown");
		const triggerPreset = container.querySelector("#trigger-preset-dropdown");
		const menuPreset = container.querySelector("#menu-preset-dropdown");
		const textPreset = container.querySelector("#text-preset-dropdown");

		const syncPresetDropdown = () => {
			if (!menuPreset || !ddlPresets) return;
			menuPreset.innerHTML = "";
			Array.from(ddlPresets.options).forEach((opt) => {
				const item = document.createElement("div");
				item.className = "custom-select-option";
				item.dataset.value = opt.value;
				item.innerHTML = `<span class="custom-select-option-text">${opt.textContent}</span>`;
				if (opt.value === ddlPresets.value) item.classList.add("selected");
				item.addEventListener("click", (e) => {
					e.stopPropagation();
					if (ddlPresets.value !== opt.value) {
						ddlPresets.value = opt.value;
						ddlPresets.dispatchEvent(
							new Event("change", { bubbles: true }),
						);
					}
					syncPresetSelection();
					menuPreset.classList.add("hidden");
					wrapPreset?.classList.remove("open");
				});
				menuPreset.appendChild(item);
			});
			syncPresetSelection();
		};

		const syncPresetSelection = () => {
			const opt =
				ddlPresets.querySelector(`option[value="${ddlPresets.value}"]`) ||
				ddlPresets.options[0];
			if (textPreset)
				textPreset.textContent = opt
					? opt.textContent
					: ddlPresets.value || "Default";
			menuPreset?.querySelectorAll(".custom-select-option").forEach((el) => {
				el.classList.toggle(
					"selected",
					el.dataset.value === ddlPresets.value,
				);
			});
		};

		this.syncPresetDropdown = syncPresetDropdown;
		this.syncPresetSelection = syncPresetSelection;

		if (triggerPreset && wrapPreset && menuPreset) {
			triggerPreset.addEventListener("click", (e) => {
				e.stopPropagation();
				const isOpen = wrapPreset.classList.contains("open");
				if (isOpen) {
					menuPreset.classList.add("hidden");
					wrapPreset.classList.remove("open");
				} else {
					menuPreset.classList.remove("hidden");
					wrapPreset.classList.add("open");
					const cur = menuPreset.querySelector(
						".custom-select-option.selected",
					);
					if (cur) cur.scrollIntoView({ block: "nearest" });
				}
			});

			const onDocClick = (e) => {
				if (!wrapPreset.contains(e.target)) {
					menuPreset.classList.add("hidden");
					wrapPreset.classList.remove("open");
				}
			};
			document.addEventListener("click", onDocClick);
			this.unsubscribers.push(() =>
				document.removeEventListener("click", onDocClick),
			);
		}

		syncPresetDropdown();

		this.featureMap.forEach((item) => {
			const chk = container.querySelector(`#${item.id}`);
			const wrap = container.querySelector(`#${item.wrapId}`);
			if (chk) {
				const onToggle = async () => {
					const val = chk.checked ? 1 : 0;
					if (wrap) wrap.classList.toggle("active-toggled", chk.checked);
					try {
						await bridge.send("home:toggle_feature", {
							feature: item.key,
							value: val,
						});
					} catch (err) {
						bridge.toast(err.message, "error");
						chk.checked = !chk.checked;
						if (wrap)
							wrap.classList.toggle("active-toggled", chk.checked);
					}
				};
				chk.addEventListener("change", onToggle);
				this.unsubscribers.push(() =>
					chk.removeEventListener("change", onToggle),
				);
			}
		});

		const showNewModal = () => {
			overlay.classList.remove("hidden");
			modalNew.classList.remove("hidden");
			modalDelete.classList.add("hidden");
			inputNewName.value = "";
			setTimeout(() => inputNewName.focus(), 50);
		};
		const hideModals = () => {
			overlay.classList.add("hidden");
			modalNew.classList.add("hidden");
			modalDelete.classList.add("hidden");
		};

		btnNew.addEventListener("click", showNewModal);
		this.unsubscribers.push(() =>
			btnNew.removeEventListener("click", showNewModal),
		);

		btnCancelNew.addEventListener("click", hideModals);
		this.unsubscribers.push(() =>
			btnCancelNew.removeEventListener("click", hideModals),
		);

		const submitNewProfile = async () => {
			const name = inputNewName.value.trim();
			if (!name) {
				bridge.toast("Please enter a profile name", "error");
				return;
			}
			try {
				await bridge.send("home:create_preset", { name });
				bridge.toast(`Created profile '${name}'`, "success");
				hideModals();
			} catch (err) {
				bridge.toast(err.message, "error");
			}
		};
		btnConfirmNew.addEventListener("click", submitNewProfile);
		this.unsubscribers.push(() =>
			btnConfirmNew.removeEventListener("click", submitNewProfile),
		);

		inputNewName.addEventListener("keydown", (e) => {
			if (e.key === "Enter") submitNewProfile();
			if (e.key === "Escape") hideModals();
		});

		const showDeleteModal = () => {
			const current = ddlPresets.value;
			if (
				current.toLowerCase() === "config" ||
				current.toLowerCase() === "global"
			) {
				bridge.toast("Default profile cannot be deleted", "error");
				return;
			}
			lblDeleteTarget.innerText = current;
			overlay.classList.remove("hidden");
			modalDelete.classList.remove("hidden");
			modalNew.classList.add("hidden");
		};

		btnDelete.addEventListener("click", showDeleteModal);
		this.unsubscribers.push(() =>
			btnDelete.removeEventListener("click", showDeleteModal),
		);

		btnCancelDelete.addEventListener("click", hideModals);
		this.unsubscribers.push(() =>
			btnCancelDelete.removeEventListener("click", hideModals),
		);

		const submitDeleteProfile = async () => {
			const name = lblDeleteTarget.innerText;
			try {
				await bridge.send("home:delete_preset", { name });
				bridge.toast(`Deleted profile '${name}'`, "info");
				hideModals();
			} catch (err) {
				bridge.toast(err.message, "error");
			}
		};
		btnConfirmDelete.addEventListener("click", submitDeleteProfile);
		this.unsubscribers.push(() =>
			btnConfirmDelete.removeEventListener("click", submitDeleteProfile),
		);

		const onExport = async () => {
			try {
				const res = await bridge.send("home:export_config", {});
				if (!res.cancelled) {
					bridge.toast(`Profile exported successfully`, "success");
				}
			} catch (err) {
				bridge.toast(err.message, "error");
			}
		};
		btnExport.addEventListener("click", onExport);
		this.unsubscribers.push(() =>
			btnExport.removeEventListener("click", onExport),
		);

		const onImport = async () => {
			try {
				const res = await bridge.send("home:import_config", {});
				if (!res.cancelled) {
					bridge.toast(`Profile imported and activated`, "success");
				}
			} catch (err) {
				bridge.toast(err.message, "error");
			}
		};
		btnImport.addEventListener("click", onImport);
		this.unsubscribers.push(() =>
			btnImport.removeEventListener("click", onImport),
		);

		if (!this.currentState) {
			try {
				const initRes = await bridge.send("home:get_state", {});
				if (initRes) {
					this.currentState = initRes;
					this.renderState(container, initRes);
				}
			} catch (e) {}
		}
	},

	renderState(container, state) {
		if (!state) return;

		const ddl = container.querySelector("#preset-dropdown");
		if (ddl && state.presets) {
			ddl.innerHTML = "";
			state.presets.forEach((p) => {
				const opt = document.createElement("option");
				opt.value = p;
				opt.innerText = p;
				if (p === state.current_preset) opt.selected = true;
				ddl.appendChild(opt);
			});
			if (state.current_preset) ddl.value = state.current_preset;
			if (typeof this.syncPresetDropdown === "function")
				this.syncPresetDropdown();
		}

		this.featureMap.forEach((item) => {
			const chk = container.querySelector(`#${item.id}`);
			const wrap = container.querySelector(`#${item.wrapId}`);
			if (chk && state[item.key] !== undefined) {
				const isActive = state[item.key] === 1 || state[item.key] === true;
				chk.checked = isActive;
				if (wrap) wrap.classList.toggle("active-toggled", isActive);
			}
		});

		this.updateVisibility(container, state.account_type || "Main");

		this.updateCurrentlyToggledFooter(state);
	},

	updateVisibility(container, accountType) {
		const isMain = accountType === "Main";
		this.featureMap.forEach((item) => {
			const wrap = container.querySelector(`#${item.wrapId}`);
			if (wrap) {
				const visible = isMain ? item.mainVisible : item.altVisible;
				wrap.classList.toggle("hidden", !visible);
			}
		});
	},

	updateCurrentlyToggledFooter(state) {
		const footerLabel = document.getElementById("lbl_ActiveFeatures");
		if (!footerLabel || !state) return;

		const isMain = state.account_type === "Main";
		const activeNames = [];

		this.featureMap.forEach((item) => {
			const visible = isMain ? item.mainVisible : item.altVisible;
			const isChecked = state[item.key] === 1 || state[item.key] === true;
			if (visible && isChecked) {
				activeNames.push(item.label);
			}
		});

		if (activeNames.length > 0) {
			footerLabel.innerText = activeNames.join(", ");
			footerLabel.className = "status-toggled-list active";
		} else {
			footerLabel.innerText = "None";
			footerLabel.className = "status-toggled-list empty";
		}
	},

	unmount() {
		this.unsubscribers.forEach((unsub) => {
			try {
				unsub();
			} catch (e) {}
		});
		this.unsubscribers = [];
		this.container = null;
		this.bridge = null;
	},
};

window.Bridge.registerFeature("home", HomeFeature);
