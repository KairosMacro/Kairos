const CommsFeature = {
	unsubscribers: [],
	container: null,
	bridge: null,
	currentState: null,

	async mount(container, bridge) {
		this.container = container;
		this.bridge = bridge;
		this.unsubscribers = [];

		const chkEnable = container.querySelector("#chk-comms-enable");
		const chkIpc = container.querySelector("#chk-style-ipc");
		const chkLan = container.querySelector("#chk-style-lan");
		const chkWan = container.querySelector("#chk-style-wan");
		const txtLanPort = container.querySelector("#txt-lan-port");
		const txtLanToken = container.querySelector("#txt-lan-token");
		const selBroker = container.querySelector("#sel-wan-broker");
		const txtWanPort = container.querySelector("#txt-wan-port");
		const txtWanTopic = container.querySelector("#txt-wan-topic");

		const bindToggle = (chkEl, key) => {
			if (!chkEl) return;
			chkEl.addEventListener("change", async () => {
				const val = chkEl.checked ? 1 : 0;
				await bridge
					.send("comms:update_setting", { key, value: val })
					.catch((e) => bridge.toast(e.message, "error"));
			});
		};

		const bindInput = (inputEl, key) => {
			if (!inputEl) return;
			if (inputEl.tagName === "SELECT") {
				inputEl.addEventListener("change", async () => {
					await bridge
						.send("comms:update_setting", { key, value: inputEl.value })
						.catch((e) => bridge.toast(e.message, "error"));
				});
			} else {
				const onInput = bridge.debounce(async () => {
					await bridge
						.send("comms:update_setting", { key, value: inputEl.value })
						.catch((e) => bridge.toast(e.message, "error"));
				}, 350);
				inputEl.addEventListener("input", onInput);
			}
		};

		bindToggle(chkEnable, "communication_enabled");
		bindToggle(chkIpc, "main_ipc");
		bindToggle(chkLan, "main_lan");
		bindToggle(chkWan, "main_wan");
		bindInput(txtLanPort, "lan_port");
		bindInput(txtLanToken, "lan_token");
		bindInput(selBroker, "broker_address");
		bindInput(txtWanPort, "wan_port");
		bindInput(txtWanTopic, "wan_topic");

		const btnCopyIpc = container.querySelector("#btn-copy-ipc");
		if (btnCopyIpc) {
			btnCopyIpc.addEventListener("click", () => {
				bridge.writeClipboard(JSON.stringify({ v: 1, ipc: "kairos_main" }));
				bridge.toast("IPC config copied for Alt", "info");
			});
		}

		const btnCopyLan = container.querySelector("#btn-copy-lan");
		if (btnCopyLan) {
			btnCopyLan.addEventListener("click", () => {
				const ip =
					container.querySelector("#txt-lan-ip")?.value || "127.0.0.1";
				const port = txtLanPort?.value || "8765";
				const pw = txtLanToken?.value || "";
				bridge.writeClipboard(
					`{"v":1,"lan":{"ip":"${ip}","port":${port},"pw":"${pw}"}}`,
				);
				bridge.toast("LAN config copied for Alt", "info");
			});
		}

		const btnCopyLanIp = container.querySelector("#btn-copy-lan-ip");
		if (btnCopyLanIp) {
			btnCopyLanIp.addEventListener("click", () => {
				const ip =
					container.querySelector("#txt-lan-ip")?.value || "127.0.0.1";
				bridge.writeClipboard(ip);
				bridge.toast("Copied LAN IP", "info");
			});
		}

		const btnGenLan = container.querySelector("#btn-gen-lan-token");
		if (btnGenLan) {
			btnGenLan.addEventListener("click", async () => {
				try {
					const res = await bridge.send("comms:generate_lan_token", {});
					if (res && res.token && txtLanToken) {
						txtLanToken.value = res.token;
						await bridge.send("comms:update_setting", {
							key: "lan_token",
							value: res.token,
						});
						bridge.toast("Generated new LAN token", "info");
					}
				} catch (e) {
					bridge.toast(e.message, "error");
				}
			});
		}

		const btnCopyLanToken = container.querySelector("#btn-copy-lan-token");
		if (btnCopyLanToken) {
			btnCopyLanToken.addEventListener("click", () => {
				const pw = txtLanToken?.value || "";
				bridge.writeClipboard(pw);
				bridge.toast("Copied LAN token", "info");
			});
		}

		const btnGenWan = container.querySelector("#btn-gen-wan-topic");
		if (btnGenWan) {
			btnGenWan.addEventListener("click", async () => {
				try {
					const res = await bridge.send("comms:generate_token", {});
					if (res && res.token && txtWanTopic) {
						txtWanTopic.value = res.token;
						await bridge.send("comms:update_setting", {
							key: "wan_topic",
							value: res.token,
						});
						bridge.toast("Generated new WAN channel", "info");
					}
				} catch (e) {
					bridge.toast(e.message, "error");
				}
			});
		}

		const btnCopyWanTopic = container.querySelector("#btn-copy-wan-topic");
		if (btnCopyWanTopic) {
			btnCopyWanTopic.addEventListener("click", () => {
				const topic = txtWanTopic?.value || "";
				bridge.writeClipboard(topic);
				bridge.toast("Copied WAN channel", "info");
			});
		}

		const btnCopyWan = container.querySelector("#btn-copy-wan");
		if (btnCopyWan) {
			btnCopyWan.addEventListener("click", async () => {
				try {
					await bridge.send("comms:get_wan_export", {});
					bridge.toast("WAN settings copied for Alt", "info");
				} catch (e) {
					bridge.toast(
						"Failed to generate WAN config: " + e.message,
						"error",
					);
				}
			});
		}

		const btnRegenRsa = container.querySelector("#btn-regen-rsa");
		if (btnRegenRsa) {
			btnRegenRsa.addEventListener("click", () => {
				bridge.toast("Resetting RSA Encryption keys...", "warn");
			});
		}

		const txtMainId = container.querySelector("#txt-main-id");
		bindInput(txtMainId, "main_id");

		const txtAltId = container.querySelector("#txt-alt-id");
		const selAltTargetMode = container.querySelector("#sel-alt-target-mode");
		const chkAltAllowRemote = container.querySelector(
			"#chk-alt-allow-remote",
		);
		const chkAltRemoteStart = container.querySelector(
			"#chk-alt-remote-start",
		);
		const chkAltRemotePause = container.querySelector(
			"#chk-alt-remote-pause",
		);
		const chkAltRemoteStop = container.querySelector("#chk-alt-remote-stop");
		const chkAltCloseRoblox = container.querySelector(
			"#chk-alt-close-roblox",
		);

		const txtAltPipeTx = container.querySelector("#txt-alt-pipe-tx");
		const txtAltLanIp = container.querySelector("#txt-alt-lan-ip");
		const txtAltLanPort = container.querySelector("#txt-alt-lan-port");
		const txtAltLanToken = container.querySelector("#txt-alt-lan-token");
		const selAltWanBroker = container.querySelector("#sel-alt-wan-broker");
		const txtAltWanPort = container.querySelector("#txt-alt-wan-port");
		const txtAltWanTopic = container.querySelector("#txt-alt-wan-topic");
		const txtAltWanRsa = container.querySelector("#txt-alt-wan-rsa");

		bindInput(txtAltId, "alt_id");
		bindToggle(chkAltAllowRemote, "allow_remote_control");
		bindToggle(chkAltRemoteStart, "allow_remote_start");
		bindToggle(chkAltRemotePause, "allow_remote_pause");
		bindToggle(chkAltRemoteStop, "allow_remote_stop");
		bindToggle(chkAltCloseRoblox, "close_roblox_on_remote_stop");

		bindInput(txtAltPipeTx, "alt_pipe_tx");
		bindInput(txtAltLanIp, "alt_ip");
		bindInput(txtAltLanPort, "alt_port");
		bindInput(txtAltLanToken, "alt_token");
		bindInput(selAltWanBroker, "alt_wan_broker");
		bindInput(txtAltWanPort, "alt_wan_port");
		bindInput(txtAltWanTopic, "alt_wan_topic");
		bindInput(txtAltWanRsa, "alt_wan_rsa");

		const updateAltTargetFields = (mode) => {
			const grpIpc = container.querySelector("#group-alt-target-ipc");
			const grpLan = container.querySelector("#group-alt-target-lan");
			const grpWan = container.querySelector("#group-alt-target-wan");

			const m = parseInt(mode) || 1;
			if (grpIpc) grpIpc.style.display = m === 1 ? "flex" : "none";
			if (grpLan) grpLan.style.display = m === 2 ? "flex" : "none";
			if (grpWan) grpWan.style.display = m === 3 ? "flex" : "none";
		};

		if (selAltTargetMode) {
			selAltTargetMode.addEventListener("change", async () => {
				const m = parseInt(selAltTargetMode.value) || 1;
				updateAltTargetFields(m);
				await bridge.send("comms:update_setting", {
					key: "alt_mode",
					value: m,
				});
			});
		}

		const initialAltMode = bridge.getState("communicator", "alt_mode", 1);
		if (selAltTargetMode) selAltTargetMode.value = String(initialAltMode);
		updateAltTargetFields(initialAltMode);

		if (typeof bridge.setupCustomDropdown === "function") {
			const wrapWanBroker = container.querySelector("#wrap-wan-broker");
			const wrapAltTargetMode = container.querySelector(
				"#wrap-alt-target-mode",
			);
			const wrapAltWanBroker = container.querySelector(
				"#wrap-alt-wan-broker",
			);

			if (wrapWanBroker && selBroker) {
				this.wanBrokerDropdown = bridge.setupCustomDropdown(
					wrapWanBroker,
					selBroker,
					{ syncOnInit: true },
				);
			}
			if (wrapAltTargetMode && selAltTargetMode) {
				this.altTargetModeDropdown = bridge.setupCustomDropdown(
					wrapAltTargetMode,
					selAltTargetMode,
					{ syncOnInit: true },
				);
			}
			if (wrapAltWanBroker && selAltWanBroker) {
				this.altWanBrokerDropdown = bridge.setupCustomDropdown(
					wrapAltWanBroker,
					selAltWanBroker,
					{ syncOnInit: true },
				);
			}
		}

		const btnAltCopySettings = container.querySelector("#btn-alt-copy-settings");
		if (btnAltCopySettings) {
			btnAltCopySettings.addEventListener("click", () => {
				const mode = parseInt(selAltTargetMode?.value, 10) || 1;
				if (mode === 1) {
					bridge.writeClipboard(JSON.stringify({ v: 1, ipc: "kairos_main" }));
					bridge.toast("IPC config copied for Alt", "info");
					return;
				}
				if (mode === 2) {
					const ip = txtAltLanIp?.value?.trim() || "127.0.0.1";
					const port = parseInt(txtAltLanPort?.value, 10) || 8765;
					const pw = txtAltLanToken?.value || "";
					bridge.writeClipboard(
						JSON.stringify({ v: 1, lan: { ip, port, pw } }),
					);
					bridge.toast("LAN config copied for Alt", "info");
					return;
				}
				const broker = selAltWanBroker?.value || "broker.hivemq.com";
				const port = parseInt(txtAltWanPort?.value, 10) || 1883;
				const topic = txtAltWanTopic?.value || "";
				const rsa = txtAltWanRsa?.value || "";
				bridge.writeClipboard(
					JSON.stringify({ v: 1, wan: { broker, port, topic, rsa } }),
				);
				bridge.toast("WAN config copied for Alt", "info");
			});
		}

		const btnAltPasteApply = container.querySelector("#btn-alt-paste-apply");
		if (btnAltPasteApply) {
			btnAltPasteApply.addEventListener("click", async () => {
				try {
					const raw = (await bridge.readClipboard()).trim();
					if (
						!raw ||
						(!raw.includes('"v":1') && !raw.includes('"v": 1'))
					) {
						bridge.toast(
							"Clipboard does not contain a valid Kairos connection string",
							"error",
						);
						return;
					}

					let parsed = null;
					try {
						parsed = JSON.parse(raw);
					} catch (e) {
						try {
							const sanitized = raw.replace(/\\+/g, "/");
							parsed = JSON.parse(sanitized);
						} catch (e2) {
							try {
								const sanitized2 = raw.replace(/\\/g, "\\\\");
								parsed = JSON.parse(sanitized2);
							} catch (e3) {
								bridge.toast(
									"Failed to parse connection string: " + e.message,
									"error",
								);
								return;
							}
						}
					}
					if (!parsed) return;

					if (parsed.ipc) {
						if (txtAltPipeTx) txtAltPipeTx.value = "Same Computer (IPC)";
						if (selAltTargetMode) selAltTargetMode.value = "1";
						updateAltTargetFields(1);
						await bridge.send("comms:update_setting", {
							key: "alt_mode",
							value: 1,
						});
						bridge.toast("IPC connection applied from Main", "info");
					} else if (parsed.lan) {
						const lan = parsed.lan;
						if (txtAltLanIp && lan.ip) txtAltLanIp.value = lan.ip;
						if (txtAltLanPort && lan.port) txtAltLanPort.value = lan.port;
						if (txtAltLanToken && lan.pw) txtAltLanToken.value = lan.pw;

						if (selAltTargetMode) selAltTargetMode.value = "2";
						updateAltTargetFields(2);

						if (lan.ip)
							await bridge.send("comms:update_setting", {
								key: "alt_ip",
								value: lan.ip,
							});
						if (lan.port)
							await bridge.send("comms:update_setting", {
								key: "alt_port",
								value: lan.port,
							});
						if (lan.pw)
							await bridge.send("comms:update_setting", {
								key: "alt_token",
								value: lan.pw,
							});
						await bridge.send("comms:update_setting", {
							key: "alt_mode",
							value: 2,
						});

						bridge.toast("LAN connection applied from Main", "info");
					} else if (parsed.wan) {
						const wan = parsed.wan;
						if (selAltWanBroker && wan.broker)
							selAltWanBroker.value = wan.broker;
						if (txtAltWanPort && wan.port) txtAltWanPort.value = wan.port;
						if (txtAltWanTopic && wan.topic)
							txtAltWanTopic.value = wan.topic;
						if (txtAltWanRsa && wan.rsa) txtAltWanRsa.value = wan.rsa;

						if (selAltTargetMode) selAltTargetMode.value = "3";
						updateAltTargetFields(3);

						if (wan.broker)
							await bridge.send("comms:update_setting", {
								key: "alt_wan_broker",
								value: wan.broker,
							});
						if (wan.port)
							await bridge.send("comms:update_setting", {
								key: "alt_wan_port",
								value: wan.port,
							});
						if (wan.topic)
							await bridge.send("comms:update_setting", {
								key: "alt_wan_topic",
								value: wan.topic,
							});
						if (wan.rsa)
							await bridge.send("comms:update_setting", {
								key: "alt_wan_rsa",
								value: wan.rsa,
							});
						await bridge.send("comms:update_setting", {
							key: "alt_mode",
							value: 3,
						});

						bridge.toast("WAN connection applied from Main", "info");
					}
				} catch (e) {
					bridge.toast(
						"Error reading connection string: " + e.message,
						"error",
					);
				}
			});
		}

		const consoleEl = container.querySelector("#comms-log-console");
		const altConsoleEl = container.querySelector("#comms-alt-log-console");
		const modalExpanded = container.querySelector("#modal-logs-expanded");
		const expandedConsoleEl = container.querySelector(
			"#comms-expanded-console",
		);

		const appendLog = (text) => {
			const entry = document.createElement("div");
			entry.className = "log-entry";
			entry.innerText = text;

			[consoleEl, altConsoleEl, expandedConsoleEl].forEach((c) => {
				if (!c) return;
				const placeholder = c.querySelector(".log-placeholder");
				if (placeholder) placeholder.remove();
				c.appendChild(entry.cloneNode(true));
				c.scrollTop = c.scrollHeight;
			});
		};

		const clearLogs = async () => {
			await bridge.send("comms:clear_logs", {}).catch(() => {});
			[consoleEl, altConsoleEl, expandedConsoleEl].forEach((c) => {
				if (c)
					c.innerHTML =
						'<div class="log-placeholder">No logs to be shown...</div>';
			});
			bridge.toast("Logs cleared", "info");
		};

		const btnLaunchAlts = container.querySelector("#btn-launch-alts");
		if (btnLaunchAlts) {
			btnLaunchAlts.addEventListener("click", async () => {
				await bridge.send("comms:launch_alts", {}).catch(() => null);
				bridge.toast("Sent launch signal to connected alts", "info");
			});
		}

		const btnPauseAlts = container.querySelector("#btn-pause-alts");
		if (btnPauseAlts) {
			btnPauseAlts.addEventListener("click", async () => {
				await bridge.send("comms:pause_alts", {}).catch(() => null);
				bridge.toast("Sent pause signal to connected alts", "info");
			});
		}

		const btnStopAlts = container.querySelector("#btn-stop-alts");
		if (btnStopAlts) {
			btnStopAlts.addEventListener("click", async () => {
				await bridge.send("comms:stop_alts", {}).catch(() => null);
				bridge.toast("Sent stop signal to connected alts", "warn");
			});
		}

		const triggerTestComms = async () => {
			bridge.toast("Running comms ping test...", "info");
			await bridge.send("comms:test_comms", {}).catch(() => null);
		};

		const triggerTestBuffs = async () => {
			bridge.toast("Broadcasting test buff packet...", "info");
			await bridge.send("comms:test_buffs", {}).catch(() => null);
		};

		const triggerInspectBuffs = async () => {
			bridge.toast("Inspecting active buff sync table", "info");
			const res = await bridge
				.send("comms:inspect_buffs", {})
				.catch(() => null);
			if (!res)
				appendLog("[INSPECT] Buff sync table: 0 remote peers synced.");
		};

		container
			.querySelector("#btn-test-comms")
			?.addEventListener("click", triggerTestComms);
		container
			.querySelector("#btn-alt-test-comms")
			?.addEventListener("click", triggerTestComms);
		container
			.querySelector("#btn-test-buffs")
			?.addEventListener("click", triggerTestBuffs);
		container
			.querySelector("#btn-alt-test-buffs")
			?.addEventListener("click", triggerTestBuffs);
		container
			.querySelector("#btn-inspect-buffs")
			?.addEventListener("click", triggerInspectBuffs);
		container
			.querySelector("#btn-alt-inspect-buffs")
			?.addEventListener("click", triggerInspectBuffs);

		container
			.querySelector("#btn-clear-logs")
			?.addEventListener("click", (e) => {
				e.stopPropagation();
				clearLogs();
			});
		container
			.querySelector("#btn-alt-clear-logs")
			?.addEventListener("click", (e) => {
				e.stopPropagation();
				clearLogs();
			});
		container
			.querySelector("#btn-clear-expanded-logs")
			?.addEventListener("click", clearLogs);

		const updateAdvancedButtons = () => {
			const isTestingEnabled =
				bridge.getState("settings", "advanced_mode", 0) == 1;
			[
				"#btn-test-comms",
				"#btn-test-buffs",
				"#btn-inspect-buffs",
				"#btn-alt-test-comms",
				"#btn-alt-test-buffs",
				"#btn-alt-inspect-buffs",
			].forEach((id) => {
				const el = container.querySelector(id);
				if (el)
					el.style.display = isTestingEnabled ? "inline-block" : "none";
			});
		};
		updateAdvancedButtons();
		const unsubSettings = bridge.onState("settings", () =>
			updateAdvancedButtons(),
		);
		this.unsubscribers.push(unsubSettings);

		const openExpandedLogs = () => {
			if (modalExpanded) {
				modalExpanded.classList.remove("hidden");
				modalExpanded.style.display = "flex";
				if (expandedConsoleEl)
					expandedConsoleEl.scrollTop = expandedConsoleEl.scrollHeight;
			}
		};

		const closeExpandedLogs = () => {
			if (modalExpanded) {
				modalExpanded.classList.add("hidden");
				modalExpanded.style.display = "none";
			}
		};

		container
			.querySelector("#btn-expand-logs")
			?.addEventListener("click", (e) => {
				e.stopPropagation();
				openExpandedLogs();
			});
		container
			.querySelector("#btn-alt-expand-logs")
			?.addEventListener("click", (e) => {
				e.stopPropagation();
				openExpandedLogs();
			});
		container
			.querySelector("#btn-close-expanded-logs")
			?.addEventListener("click", closeExpandedLogs);

		if (consoleEl) consoleEl.addEventListener("click", openExpandedLogs);
		if (altConsoleEl)
			altConsoleEl.addEventListener("click", openExpandedLogs);

		if (modalExpanded) {
			modalExpanded.addEventListener("click", (e) => {
				if (e.target === modalExpanded) closeExpandedLogs();
			});
		}

		const keyHandler = (e) => {
			if (
				e.key === "Escape" &&
				modalExpanded &&
				modalExpanded.style.display !== "none"
			) {
				closeExpandedLogs();
			}
		};
		window.addEventListener("keydown", keyHandler);
		this.unsubscribers.push(() =>
			window.removeEventListener("keydown", keyHandler),
		);

		const updateAccountView = (accountType) => {
			const isAlt = accountType === "Alt";
			const mainView = container.querySelector("#comms-main-view");
			const altView = container.querySelector("#comms-alt-view");
			const selRole = container.querySelector("#sel-comms-role");

			if (selRole) selRole.value = isAlt ? "Alt" : "Main";

			if (mainView && altView) {
				if (isAlt) {
					mainView.style.display = "none";
					altView.style.display = "grid";
					altView.classList.remove("hidden");
				} else {
					mainView.style.display = "grid";
					altView.style.display = "none";
					altView.classList.add("hidden");
				}
			}
		};

		const currentAccount = bridge.getState("home", "account_type", "Main");
		updateAccountView(currentAccount);

		const unsubHome = bridge.onState("home", (hState) => {
			if (hState && hState.account_type) {
				updateAccountView(hState.account_type);
			}
		});
		this.unsubscribers.push(unsubHome);

		bridge
			.send("comms:get_logs", {})
			.then((res) => {
				if (res && Array.isArray(res.logs) && res.logs.length > 0) {
					res.logs.forEach((log) => appendLog(log));
				}
			})
			.catch(() => {});

		const unsubLog = bridge.on("comms:log", (data) => {
			if (data && data.entry) appendLog(data.entry);
		});
		this.unsubscribers.push(unsubLog);

		const unsub = bridge.onState("communicator", (state) => {
			this.currentState = state;
			this.renderState(container, state);
		});
		this.unsubscribers.push(unsub);

		const initState = bridge.getState("communicator");
		if (initState) {
			this.renderState(container, initState);
		} else {
			const resp = await bridge
				.send("comms:get_state", {})
				.catch(() => null);
			if (resp) this.renderState(container, resp);
		}
	},

	renderState(container, state) {
		if (!state) return;

		const setChk = (id, val) => {
			const el = container.querySelector(id);
			if (el && val !== undefined) el.checked = val == 1 || val === true;
		};

		const setVal = (id, val) => {
			const el = container.querySelector(id);
			if (el && val !== undefined && document.activeElement !== el)
				el.value = val;
		};

		setChk("#chk-comms-enable", state.communication_enabled);
		setChk("#chk-style-ipc", state.main_ipc);
		setChk("#chk-style-lan", state.main_lan);
		setChk("#chk-style-wan", state.main_wan);

		setVal("#txt-lan-port", state.lan_port);
		setVal("#txt-lan-token", state.lan_token);
		setVal("#txt-lan-ip", state.local_ip || "127.0.0.1");
		setVal("#sel-wan-broker", state.wan_broker);
		setVal("#txt-wan-port", state.wan_port);
		setVal("#txt-wan-topic", state.wan_topic);
		setVal("#txt-main-id", state.main_id || "Main");

		setVal("#txt-alt-id", state.alt_id);
		setVal("#sel-alt-target-mode", state.alt_mode || 1);
		setChk("#chk-alt-allow-remote", state.allow_remote_control);
		setChk("#chk-alt-remote-start", state.allow_remote_start);
		setChk("#chk-alt-remote-pause", state.allow_remote_pause);
		setChk("#chk-alt-remote-stop", state.allow_remote_stop);
		setChk("#chk-alt-close-roblox", state.close_roblox_on_remote_stop);

		setVal(
			"#txt-alt-pipe-tx",
			state.alt_pipe_tx || "\\\\.\\pipe\\kairos_main_rx",
		);
		setVal("#txt-alt-lan-ip", state.alt_ip);
		setVal("#txt-alt-lan-port", state.alt_port || "8765");
		setVal("#txt-alt-lan-token", state.alt_token);
		setVal("#sel-alt-wan-broker", state.alt_wan_broker);
		setVal("#txt-alt-wan-port", state.alt_wan_port || "1883");
		setVal("#txt-alt-wan-topic", state.alt_wan_topic);
		setVal("#txt-alt-wan-rsa", state.alt_wan_rsa);

		const m = parseInt(state.alt_mode) || 1;
		const grpIpc = container.querySelector("#group-alt-target-ipc");
		const grpLan = container.querySelector("#group-alt-target-lan");
		const grpWan = container.querySelector("#group-alt-target-wan");
		if (grpIpc) grpIpc.style.display = m === 1 ? "flex" : "none";
		if (grpLan) grpLan.style.display = m === 2 ? "flex" : "none";
		if (grpWan) grpWan.style.display = m === 3 ? "flex" : "none";

		if (this.wanBrokerDropdown) this.wanBrokerDropdown.syncSelection();
		if (this.altTargetModeDropdown)
			this.altTargetModeDropdown.syncSelection();
		if (this.altWanBrokerDropdown) this.altWanBrokerDropdown.syncSelection();

		const lblStatus = container.querySelector("#lbl-comms-status");
		if (lblStatus) {
			const isMain =
				state.role == 1 ||
				(state.role_name && state.role_name.includes("Main")) ||
				(this.bridge &&
					this.bridge.getState("home", "account_type", "Main") ===
						"Main") ||
				(window.Bridge &&
					window.Bridge.getState("home", "account_type", "Main") ===
						"Main");
			const isEnabled =
				state.communication_enabled == 1 ||
				state.communication_enabled === true;

			if (!isEnabled) {
				lblStatus.innerText = "Disconnected";
				lblStatus.style.color = "#6b7280";
				lblStatus.className = "status-val disconnected";
			} else {
				lblStatus.className =
					"status-val " + (isMain ? "running" : "connected");
				let displayStatus = state.status_text;
				if (isMain && displayStatus === "Connecting...") {
					displayStatus = state.is_running ? "Running" : "Launching...";
				}

				if (
					displayStatus &&
					displayStatus !== "Standby" &&
					displayStatus !== "Disconnected"
				) {
					lblStatus.innerText = displayStatus;
					if (state.status_color) {
						lblStatus.style.color = state.status_color.startsWith("#")
							? state.status_color
							: "#" + state.status_color;
					} else if (
						displayStatus.startsWith("Running") ||
						displayStatus === "Connected"
					) {
						lblStatus.style.color = "var(--btn-start-hover)";
					} else if (displayStatus.startsWith("Error")) {
						lblStatus.style.color = "#ef4444";
					} else {
						lblStatus.style.color = "#f59e0b";
					}
				} else if (isMain) {
					if (state.is_running || state.status_text === "Running") {
						lblStatus.innerText = "Running";
						lblStatus.style.color = "var(--btn-start-hover)";
					} else {
						lblStatus.innerText = "Launching...";
						lblStatus.style.color = "#f59e0b";
					}
				} else {
					if (state.is_connected || state.status_text === "Connected") {
						lblStatus.innerText = "Connected";
						lblStatus.style.color = "var(--btn-start-hover)";
					} else {
						lblStatus.innerText = "Connecting...";
						lblStatus.style.color = "#f59e0b";
					}
				}
			}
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

window.Bridge.registerFeature("comms", CommsFeature);
