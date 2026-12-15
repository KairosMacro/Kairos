#Requires AutoHotkey v2.0
#SingleInstance Force
#MaxThreads 255
#Warn VarUnset, Off

TraySetIcon "..\assets\images\Kairos.ico"

SetWorkingDir A_ScriptDir "\.."
CoordMode "Mouse", "Screen"
CoordMode "Pixel", "Screen"
SendMode "Event"

#Include "..\lib\core\IPC.ahk"
#Include "..\lib\core\process_manager.ahk"
#Include "..\lib\utils\JSON.ahk"
#Include "..\lib\utils\config.ahk"
#Include "..\lib\utils\utility.ahk"
#Include "..\lib\utils\audio.ahk"
#Include "..\lib\utils\file_importer.ahk"

#Include "..\lib\core\logger.ahk"
#Include "..\lib\core\path_runner.ahk"
#Include "..\lib\core\roblox.ahk"
#Include "kairos_ui.ahk"

config.Load()

gpu_info := DetectGPU()
is_auto := (Config.Get("detection", "auto_gpu_offset", 1) = 1 || Config.Get("detection", "color_variance_offset", "auto") = "auto")
if (is_auto) {
	resolved_offset := (gpu_info.vendor == "AMD" || gpu_info.vendor == "Intel") ? 1 : 0
} else {
	cfg_val := Config.Get("detection", "color_variance_offset", 0)
	resolved_offset := IsNumber(cfg_val) ? Integer(cfg_val) : 0
}

StateManager.Set("detection", "color_variance_offset", resolved_offset)
Config.Set("detection", "color_variance_offset", resolved_offset)
StateManager.Set("system", "gpu_vendor", gpu_info.vendor)
StateManager.Set("system", "gpu_name", gpu_info.name)
StateManager.Set("system", "gpu_warning", (gpu_info.vendor == "AMD" || gpu_info.vendor == "Intel") ? 1 : 0)
StateManager.Set("system", "gpu_warning_dismissed", Integer(Config.Get("detection", "gpu_warning_dismissed", 0)))
screen_scale_val := Round((A_ScreenDPI / 96) * 100)
StateManager.Set("system", "screen_dpi", A_ScreenDPI)
StateManager.Set("system", "screen_scale", screen_scale_val)
StateManager.Set("system", "scale_warning", (A_ScreenDPI != 96) ? 1 : 0)

class kairos_main {
	static MACRO_VERSION := "1.0.0"
	static GUI_W := 750
	static GUI_H := 500
	static BTN_W := 85
	static BTN_H := 20
	static BTN_Y := 476
	static WM_VSCROLL := 0x0115
	static SB_BOTTOM := 7

	static expected_modules := []
	static ready_modules := Map()
	static startup_complete := false
	static modules_ready := false
	static ui_revealed := false
	static is_aborting := false
	static _force_startup_timer := ""
	static _force_ui_timer := ""
	static loading_gui := unset
	static log_edit := unset
	static is_paused := false
	static is_running := false
	static ui_controls := Map()

	static selected_warn_prefix := "scorch"
	static warn_items := [
		["precise", "Precision", 60],
		["smoothie", "Super Smoothie", 1200],
		["gummy", "Gummy Star", 75],
		["pop", "Pop Star", 30],
		["scorch", "Scorch Star", 30],
		["shower", "Star Shower", 40],
		["morph", "Gummy Morph", 30],
		["baller", "Gummyballer", 1000],
		["combo", "Coco Combo", 40],
		["combo_buff", "Combo Buff", 30],
		["x_flame", "X-Flame", 25]
	]
	static tracker_items := [
		["precision", "Precision"],
		["super_smoothie", "Super Smoothie"],
		["coconut_combo", "Coconut Combo"],
		["scorching_star", "Scorching Star"],
		["x_flame", "X-Flame"],
		["gummy_star", "Gummy Star"],
		["gummy_morph", "Gummy Morph"],
		["gummy_baller", "Gummyballer"],
		["pop_star", "Pop Star"],
		["star_shower", "Star Shower"],
		["inspire_coconut", "Coconut Inspire"]
	]

	static BTN_MOVE_W := 75
	static BTN_MOVE_H := 25

	static current_warn_key := ""
	static current_warn_max := 0
	static current_boost_slot := 0

	static boost_mode_chks := Map()

	static network_queues := Map()
	static network_locks := Map()
	static queue_coordinators := Map()
	static queue_clients := Map()
	static pattern_sync_clients := Map()
	static pattern_sync_first_arrived_tick := 0
	static pattern_sync_released := false
	static pattern_sync_hold_sent := -1
	static latest_remote_buffs := Map()
	static latest_remote_sender := ""
	static latest_remote_time := ""
	static latest_buff_data := Map()
	static passive_active_until := Map()
	static star_tracking := Map(
		"pop_star", { last_icon: 0, was_building: false },
		"scorching_star", { last_icon: 0, was_building: false },
		"scorch_star", { last_icon: 0, was_building: false },
		"gummy_star", { last_icon: 0, was_building: false },
		"star_shower", { last_icon: 0, was_building: false },
		"guiding_star", { last_icon: 0, was_building: false },
		"x_flame", { last_icon: 0, was_building: false }
	)

	static release_lock_pipe() {
		if (this.HasOwnProp("main_lock_pipe") && this.main_lock_pipe && this.main_lock_pipe != -1) {
			try DllCall("CloseHandle", "Ptr", this.main_lock_pipe)
			this.main_lock_pipe := 0
		}
	}

	static purge_unauthorized_modules(account_type) {
		try {
			main_pid := ProcessExist()
			wmi := ComObjGet("winmgmts:")
			for proc in wmi.ExecQuery("Select ProcessId, CommandLine From Win32_Process Where Name = 'AutoHotkey64.exe' or Name = 'AutoHotkey32.exe'") {
				pId := proc.ProcessId
				if (pId == main_pid)
					continue
				cmd := String(proc.CommandLine)
				if (InStr(cmd, A_WorkingDir)) {
					if (account_type == "Main") {
						if (InStr(cmd, "alt_macro.ahk"))
							try ProcessClose(pId)
					} else {
						if (InStr(cmd, "buff_tracker.ahk") || InStr(cmd, "buff_warns.ahk") || InStr(cmd, "key_alignment.ahk") || InStr(cmd, "magnification.ahk") || InStr(cmd, "stat_monitor.ahk"))
							try ProcessClose(pId)
					}
				}
			}
			for proc in wmi.ExecQuery("Select ProcessId, CommandLine, ParentProcessId From Win32_Process Where Name = 'msedgewebview2.exe'") {
				pId := proc.ProcessId
				parent_pid := proc.ParentProcessId
				cmd := String(proc.CommandLine)
				if (InStr(cmd, "AutoHotkey") || InStr(cmd, "EBWebView")) {
					if (!ProcessExist(parent_pid)) {
						try ProcessClose(pId)
					}
				}
			}
		}
	}

	static check_main_lock(account_type) {
		this.is_duplicate_main := false
		this.send_network_command("stopped")
		Sleep(50)
		this.release_lock_pipe()
		this.purge_unauthorized_modules(account_type)

		if (account_type == "Main") {
			pipe_name := "\\.\pipe\KairosGlobalMainLock"
			loop 5 {
				this.main_lock_pipe := DllCall("CreateNamedPipe", "Str", pipe_name, "UInt", 3, "UInt", 0, "UInt", 1, "UInt", 0, "UInt", 0, "UInt", 0, "Ptr", 0)
				if (this.main_lock_pipe != -1)
					break
				Sleep(100)
			}

			if (this.main_lock_pipe == -1) {
				this.is_duplicate_main := true
			}
		}
	}

	static init() {
		OnExit((*) => (kairos_main.release_lock_pipe(), process_manager.kill_all(true), kairos_main.release_all_input_keys(), (IsSet(KairosUI) ? KairosUI.Cleanup() : 0)))
		IPC.init(ObjBindMethod(this, "handle_command"))
		this.show_loading_screen()

		account_type := Config.Get("main", "account_type", "Main")
		this.check_main_lock(account_type)

		if (account_type == "Main") {
			if (this.is_duplicate_main) {
				this.expected_modules := []
			} else {
				this.expected_modules := [
					"scripts\scanner\buff_scanner.ahk",
					"scripts\home\magnification.ahk",
					"scripts\home\key_alignment.ahk",
					"scripts\boost_bar\boost_bar.ahk",
					"scripts\warns\buff_warns.ahk",
					"scripts\tracker\buff_tracker.ahk",
					"scripts\stat_monitor\stat_monitor.ahk",
					"scripts\comms\comms.ahk"
				]
			}
		} else {
			this.expected_modules := [
				"scripts\scanner\buff_scanner.ahk",
				"scripts\boost_bar\boost_bar.ahk",
				"scripts\alt\alt_macro.ahk",
				"scripts\comms\comms.ahk"
			]
		}

		if (account_type != "Main") {
			importPatterns()
		}

		for index, script_path in this.expected_modules {
			this.ready_modules[script_path] := false
			this.log_msg("Launching: " script_path)
			process_manager.launch_script(script_path, [this.MACRO_VERSION, account_type])
		}
		if (IsSet(StateManager)) {
			StateManager.Set("system", "modules_ready", this.expected_modules.Length == 0 ? 1 : 0)
			StateManager.Set("system", "modules_progress", "0/" this.expected_modules.Length)
		}
		SetTimer(ObjBindMethod(process_manager, "check_heartbeats"), 2500)
		this.init_queue_coordinator()

		KairosUI.Init(true, ObjBindMethod(this, "on_ui_ready"))
		this._force_ui_timer := ObjBindMethod(this, "force_ui_reveal")
		SetTimer(this._force_ui_timer, -2500)

		if (this.expected_modules.Length == 0) {
			this.check_startup_completion()
		} else {
			this._force_startup_timer := ObjBindMethod(this, "force_startup_completion")
			SetTimer(this._force_startup_timer, -6000)
		}
	}

	static show_loading_screen() {
		Hotkey("Escape", (*) => this.abort_startup(), "On")
	}

	static abort_startup(*) {
		if (this.is_aborting || this.ui_revealed)
			return
		this.is_aborting := true
		try Hotkey("Escape", "Off")
		if (this._force_startup_timer)
			try SetTimer(this._force_startup_timer, 0)
		if (this._force_ui_timer)
			try SetTimer(this._force_ui_timer, 0)

		this.on_exit_cleanup()
		if (IsSet(KairosUI))
			try KairosUI.Cleanup()
		ExitApp()
	}

	static on_ui_ready() {
		if (this.is_aborting || this.ui_revealed)
			return
		this.reveal_ui_now()
	}

	static force_ui_reveal() {
		if (this.is_aborting || this.ui_revealed)
			return
		this.reveal_ui_now()
	}

	static reveal_ui_now() {
		if (this.is_aborting || this.ui_revealed)
			return
		this.ui_revealed := true
		if (this._force_ui_timer)
			try SetTimer(this._force_ui_timer, 0)
		try Hotkey("Escape", "Off")

		this.build_ui()
		this.register_hotkeys()
	}

	static log_msg(msg) {
		if (!this.HasOwnProp("log_edit") || !this.log_edit) {
			return
		}

		try {
			this.log_edit.Value .= msg "`r`n"
			SendMessage(this.WM_VSCROLL, this.SB_BOTTOM, 0, this.log_edit.hwnd)
		} catch {
			this.log_edit := false
			return
		}
	}

	static force_startup_completion() {
		if (this.startup_complete)
			return

		unready := []
		for script_path, is_ready in this.ready_modules {
			if (!is_ready)
				unready.Push(script_path)
		}

		if (unready.Length > 0) {
			this.log_msg("Warning: Startup watchdog timed out waiting for: " JSON.stringify(unready))
		}
		this.check_startup_completion(true)
	}

	static check_startup_completion(forced := false) {
		if (this.startup_complete) {
			return
		}

		if (!forced) {
			for script_path, is_ready in this.ready_modules {
				if (!is_ready) {
					return
				}
			}
		}

		this.startup_complete := true
		this.modules_ready := true
		if (this._force_startup_timer)
			try SetTimer(this._force_startup_timer, 0)

		if (IsSet(StateManager)) {
			StateManager.Set("system", "modules_ready", 1)
			StateManager.Set("system", "modules_progress", this.ready_modules.Count "/" this.ready_modules.Count)
		}

		resolved_off := StateManager.Get("detection", "color_variance_offset", 0)
		try process_manager.broadcast_setting("detection", "color_variance_offset", resolved_off)

		for script_path, proc_info in process_manager.processes {
			if (InStr(script_path, "comms.ahk")) {
				SetTimer(ObjBindMethod(IPC, "send_message", "ahk_pid " proc_info.pid, 1, Map("action", "request_status")), -300)
			}
		}

		if (!this.ui_revealed && KairosUI.UiReady) {
			this.reveal_ui_now()
		}
	}

	static handle_command(data) {
		action := data["action"]

		if (action == "comms_log") {
			this.append_log(data["level"], data["source"], data["text"])
			if (data["level"] == "ERROR" || data["level"] == "FATAL" || data["level"] == "CRITICAL") {
				if (this.ui_controls.Has("comms_status")) {
					this.ui_controls["comms_status"].Value := "Error - " data["text"]
					this.ui_controls["comms_status"].Opt("cFF1E1E")
				}
				if (IsSet(StateManager)) {
					StateManager.Set("communicator", "status_text", "Error - " data["text"])
					StateManager.Set("communicator", "status_color", "FF1E1E")
				}
			}
			return
		}
		if (action == "comms_status") {
			if (this.ui_controls.Has("comms_status")) {
				this.ui_controls["comms_status"].Value := data["status"]
				if (data.Has("color")) {
					this.ui_controls["comms_status"].Opt("c" data["color"])
				}
			}
			if (IsSet(StateManager)) {
				StateManager.Set("communicator", "status_text", data["status"])
				if (data.Has("color"))
					StateManager.Set("communicator", "status_color", data["color"])
				is_run := (data["status"] == "Running" || InStr(data["status"], "Running |") == 1)
				StateManager.Set("communicator", "is_running", is_run ? 1 : 0)
				StateManager.Set("communicator", "is_connected", (data["status"] == "Connected" || is_run) ? 1 : 0)
			}
			return
		}

		if (action == "network_message_received") {
			raw := data["payload"]

			if InStr(raw, "}{") {
				raw := RegExReplace(raw, "\}\s*\{", "}`n{")
				Loop Parse raw, "`n" {
					sub_raw := Trim(A_LoopField)
					if (sub_raw != "") {
						this.handle_command(Map("action", "network_message_received", "payload", sub_raw))
					}
				}
				return
			}

			bridge_msg := ""
			try {
				bridge_msg := JSON.parse(raw)
			} catch as parse_err {
				clean_raw := RegExReplace(raw, '"token":\s*"[^"]+"', '"token": "[REDACTED]"')
				clean_raw := RegExReplace(clean_raw, 'KairosConnect://[A-Za-z0-9+/=]+', 'KairosConnect://[REDACTED]')
				clean_raw := RegExReplace(clean_raw, '"(alt_)?(wan_)?topic":\s*"[^"]+"', '"$1$2topic": "[REDACTED]"')
				clean_raw := RegExReplace(clean_raw, 'k_[A-Fa-f0-9]{16}', '[CHANNEL_REDACTED]')
				cur_topic := Config.Get("communicator", "wan_topic", "")
				if (cur_topic != "")
					clean_raw := StrReplace(clean_raw, cur_topic, "[CHANNEL_REDACTED]")
				alt_topic := Config.Get("communicator", "alt_wan_topic", "")
				if (alt_topic != "")
					clean_raw := StrReplace(clean_raw, alt_topic, "[CHANNEL_REDACTED]")
				this.append_log("ERROR", "AHK", "JSON Parse failed: " parse_err.Message " | Raw: " clean_raw)
				if RegExMatch(raw, '"sender_id":\s*"([^"]+)"', &sender_m) && RegExMatch(raw, '"text":\s*"([^"]+)"', &text_m) {
					clean_text := RegExReplace(text_m[1], 'KairosConnect://[A-Za-z0-9+/=]+', 'KairosConnect://[REDACTED]')
					clean_text := RegExReplace(clean_text, '"(alt_)?(wan_)?topic":\s*"[^"]+"', '"$1$2topic": "[REDACTED]"')
					clean_text := RegExReplace(clean_text, 'k_[A-Fa-f0-9]{16}', '[CHANNEL_REDACTED]')
					if (cur_topic != "")
						clean_text := StrReplace(clean_text, cur_topic, "[CHANNEL_REDACTED]")
					if (alt_topic != "")
						clean_text := StrReplace(clean_text, alt_topic, "[CHANNEL_REDACTED]")
					this.append_log("INBOUND", sender_m[1], clean_text)
				} else {
					this.append_log("ERROR", "AHK", "Regex also failed! Raw: " clean_raw)
				}
				return
			}

			try {
				if (bridge_msg.Has("command") && bridge_msg["command"] == "SYSTEM_STATUS") {
					has_ctrl := this.ui_controls.Has("comms_status")
					ctrl := has_ctrl ? this.ui_controls["comms_status"] : ""

					is_alt := (Config.Get("main", "account_type", "Main") == "Alt")
					if (!is_alt) {
						lan := (bridge_msg.Has("lan_count") && IsNumber(bridge_msg["lan_count"])) ? bridge_msg["lan_count"] : 0
						wan := (bridge_msg.Has("wan_count") && IsNumber(bridge_msg["wan_count"])) ? bridge_msg["wan_count"] : 0
						pipe := (bridge_msg.Has("pipe_count") && IsNumber(bridge_msg["pipe_count"])) ? bridge_msg["pipe_count"] : 0

						total_clients := lan + wan + pipe
						if (this.HasOwnProp("last_total_clients") && total_clients > this.last_total_clients) {
							sync_state := this.is_running ? (this.is_paused ? "paused" : "running") : "stopped"
							this.send_network_command(sync_state)
							this.append_log("INFO", "AHK", "New client connected (" total_clients " total) -> Auto-sync '" sync_state "' state")
						}
						this.last_total_clients := total_clients

						status_str := ""
						if (lan == 0 && wan == 0 && pipe == 0) {
							status_str := "Running | LAN: 0 | WAN: 0 | PIPE: 0"
						} else {
							status_str := "LAN: " lan " | WAN: " wan " | PIPE: " pipe
						}

						if (has_ctrl) {
							ctrl.Value := status_str
							ctrl.Opt("c28A745")
						}
						if (IsSet(StateManager)) {
							StateManager.Set("communicator", "status_text", status_str)
							StateManager.Set("communicator", "status_color", "28A745")
							StateManager.Set("communicator", "is_running", 1)
							StateManager.Set("communicator", "is_connected", 1)
						}
					} else {
						lan_state := bridge_msg.Has("lan_state") ? bridge_msg["lan_state"] : "Disconnected"
						wan_state := bridge_msg.Has("wan_state") ? bridge_msg["wan_state"] : "Disconnected"
						alt_mode := Config.Get("communicator", "alt_mode", 2)

						active_state := "Disconnected"
						if (alt_mode == 1) {
							active_state := "Connected"
						} else if (alt_mode == 2) {
							active_state := lan_state
						} else if (alt_mode == 3) {
							active_state := wan_state
						} else {
							active_state := "Connected"
						}

						if (active_state == "Connected") {
							if (has_ctrl) {
								ctrl.Value := "Connected"
								ctrl.Opt("c28A745")
							}
							if (IsSet(StateManager)) {
								StateManager.Set("communicator", "status_text", "Connected")
								StateManager.Set("communicator", "status_color", "28A745")
								StateManager.Set("communicator", "is_connected", 1)
							}
						} else {
							if (has_ctrl) {
								ctrl.Value := "Connecting..."
								ctrl.Opt("cFFC107")
							}
							if (IsSet(StateManager)) {
								StateManager.Set("communicator", "status_text", "Connecting...")
								StateManager.Set("communicator", "status_color", "FFC107")
								StateManager.Set("communicator", "is_connected", 0)
							}
						}
						static last_boost_comms_conn := -1
						is_conn_flag := (active_state == "Connected") ? 1 : 0
						if (is_conn_flag != last_boost_comms_conn) {
							last_boost_comms_conn := is_conn_flag
							for script_path, proc_info in process_manager.processes {
								if InStr(script_path, "boost_bar.ahk")
									IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, Map("action", "comms_connected_state", "connected", is_conn_flag))
							}
						}
					}
					return
				}

				if (bridge_msg.Has("type") && bridge_msg["type"] == "master_token") {
					if (bridge_msg.Get("source", "") == "system"
						&& bridge_msg.Has("router_pid") && bridge_msg.Has("topic")
						&& bridge_msg.Has("port") && bridge_msg.Has("resolved_broker")
						&& bridge_msg.Has("token")) {
						CommsFeature.WanInvite := bridge_msg
						this.update_and_broadcast("communicator", "broker_address", bridge_msg["resolved_broker"])
					}
					return
				}

				inner_text := ""
				if (bridge_msg.Has("data") && bridge_msg["data"].Has("text")) {
					inner_text := bridge_msg["data"]["text"]
				} else if (bridge_msg.Has("action")) {
					inner_text := raw
				}

				if (inner_text != "") {
					if (InStr(inner_text, "Host server disconnected")) {
						if (Config.Get("main", "account_type", "Main") == "Alt") {
							this.forward_main_state_to_boost_bar("stopped")
							this.apply_network_state("stopped")
						}
						return
					}

					parsed := ""
					try parsed := JSON.parse(inner_text)
					net_action := (IsObject(parsed) && parsed.Has("action")) ? parsed["action"] : ""

					switch net_action {
						case "sync_buff_data":
							parsed["action"] := "sync_network_buff_data"
							sender := bridge_msg.Has("sender_id") ? bridge_msg["sender_id"] : "Peer"

							if (parsed.Has("data")) {
								this.latest_remote_buffs := parsed["data"]
								this.latest_remote_sender := sender
								this.latest_remote_time := A_Hour ":" A_Min ":" A_Sec

								if (this.ui_controls.Has("debug_sync"))
									this.ui_controls["debug_sync"].Value := "Sync: " sender " @ " this.latest_remote_time
							}

							for script_path, proc_info in process_manager.processes
								IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, parsed)
							return

						case "network_sync_state":
							if (parsed.Has("session_start_unix") && parsed["session_start_unix"] > 0) {
								Config.Set("alt", "session_start_unix", parsed["session_start_unix"])
								this.update_and_broadcast("alt", "session_start_unix", parsed["session_start_unix"])
							} else if (parsed.Has("state") && parsed["state"] == "stopped") {
								Config.Set("alt", "session_start_unix", 0)
								this.update_and_broadcast("alt", "session_start_unix", 0)
							}
							if (Config.Get("main", "account_type", "Main") == "Alt") {
								this.forward_main_state_to_boost_bar(parsed.Has("state") ? parsed["state"] : "stopped")
								this.apply_network_state(parsed["state"])
							}
							return

						case "queue_identity_assign":
							for script_path, proc_info in process_manager.processes {
								if InStr(script_path, "boost_bar.ahk")
									IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, parsed)
							}
							return

						case "queue_identity_ack":
							this.handle_queue_identity_ack(parsed, bridge_msg.Has("sender_id") ? bridge_msg["sender_id"] : "Unknown")
							return

						case "queue_request", "queue_release", "queue_cancel", "queue_announce", "queue_confirm", "queue_busy":
							this.handle_network_queue_message(parsed, bridge_msg.Has("sender_id") ? bridge_msg["sender_id"] : "Unknown")
							return

						case "queue_grant", "queue_sync":
							if (this.is_queue_coordinator_host() && net_action == "queue_grant")
								return
							grantee_id := parsed.Has("grantee") ? parsed["grantee"] : ""
							q_target := parsed.Has("queue_id") ? parsed["queue_id"] : ""
							this.append_log("INFO", "QUEUE", "Inbound Network Grant for [" q_target "] -> Grantee: " grantee_id)
							for script_path, proc_info in process_manager.processes {
								if InStr(script_path, "boost_bar.ahk")
									IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, parsed)
							}
							return

						case "pattern_sync_status":
							if (this.is_queue_coordinator_host())
								this.handle_pattern_sync_status(parsed, bridge_msg.Has("sender_id") ? bridge_msg["sender_id"] : "Unknown")
							return

						case "pattern_sync_go":
							for script_path, proc_info in process_manager.processes {
								if InStr(script_path, "alt_macro.ahk")
									IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, parsed)
							}
							return

						case "network_boost_fire":
							for script_path, proc_info in process_manager.processes {
								if InStr(script_path, "boost_bar.ahk")
									IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, parsed)
							}
							return

						case "ping_test":
							sender := bridge_msg.Has("sender_id") ? bridge_msg["sender_id"] : "Peer"
							this.append_log("TEST", "PING", "Received ping test from " sender)
							alt_id_val := Config.Get("communicator", "alt_id", "Alt")
							reply_payload := JSON.stringify(Map("action", "ping_reply", "timestamp", A_TickCount, "sender", alt_id_val))
							this.send_network_custom(reply_payload)
							return

						case "ping_reply":
							sender := parsed.Has("sender") ? parsed["sender"] : (bridge_msg.Has("sender_id") ? bridge_msg["sender_id"] : "Peer")
							this.append_log("TEST", "PONG", "Received ping response from " sender)
							return
					}

					if (bridge_msg.Has("sender_id"))
						this.append_log("INBOUND", bridge_msg["sender_id"], inner_text)
				}
			} catch as e {
				this.append_log("ERROR", "AHK", "Packet handling error: " e.Message " (Line " e.Line ")")
			}
			return
		}

		if (action == "module_ready") {
			script := data["script"]
			this.log_msg("[OK] Ready: " script)

			if (this.ready_modules.Has(script)) {
				this.ready_modules[script] := true
				ready_cnt := 0
				for _, is_r in this.ready_modules {
					if (is_r)
						ready_cnt += 1
				}
				if (this.ready_modules.Count > 0) {
					if (IsSet(StateManager))
						StateManager.Set("system", "modules_progress", ready_cnt "/" this.ready_modules.Count)
				}
				if (!this.startup_complete)
					this.check_startup_completion()
			}

			reported_state := data.Has("state") ? data["state"] : ""
			if (reported_state != "" && IsSet(process_manager) && HasProp(process_manager, "module_states")) {
				process_manager.module_states[script] := reported_state
			}

			if (this.is_running) {
				is_script_enabled := true
				if InStr(script, "stat_monitor.ahk")
					is_script_enabled := Config.Get("main", "stat_monitor_enabled", 0)
				else if InStr(script, "buff_warns.ahk")
					is_script_enabled := Config.Get("main", "warns_enabled", 0)
				else if InStr(script, "buff_tracker.ahk")
					is_script_enabled := Config.Get("main", "tracker_enabled", 0)
				else if InStr(script, "key_alignment.ahk")
					is_script_enabled := Config.Get("main", "key_alignment_enabled", 0)
				else if InStr(script, "magnification.ahk")
					is_script_enabled := Config.Get("main", "magnifier_enabled", 0)
				else if InStr(script, "boost_bar.ahk")
					is_script_enabled := Config.Get("main", "boost_bar_enabled", 1)
				else if InStr(script, "alt_macro.ahk")
					is_script_enabled := Config.Get("main", "alt_macro_enabled", 0)

				if (is_script_enabled) {
					st := this.is_paused ? "paused" : "running"
					if (IsSet(process_manager) && HasProp(process_manager, "module_states"))
						process_manager.module_states[script] := st
					if (process_manager.processes.Has(script)) {
						target_pid := process_manager.processes[script].pid
						SetTimer(() => IPC.send_message("ahk_class AutoHotkey ahk_pid " target_pid, 1, Map("action", "set_state", "state", st)), -1)
					}
				} else {
					if (IsSet(process_manager) && HasProp(process_manager, "module_states"))
						process_manager.module_states[script] := "idle"
				}
			} else {
				if (IsSet(process_manager) && HasProp(process_manager, "module_states"))
					process_manager.module_states[script] := "idle"
			}
			return
		}

		if (action == "sync_buff_data" || action == "stat_monitor_update" || action == "set_run_allowed" || action == "alt_in_field" || action == "pattern_boost_gate") {
			if (action == "sync_buff_data" && data.Has("data")) {
				this.latest_buff_data := data["data"]
				if (this.latest_buff_data.Has("passives")) {
					now_t := A_TickCount
					durations := Map(
						"pop_star", 45000,
						"scorching_star", 45000,
						"scorch_star", 45000,
						"gummy_star", 45000,
						"star_shower", 45000,
						"guiding_star", 600000,
						"star_saw", 30000,
						"x_flame", 10000,
						"gummy_morph", 10000,
						"coconut_combo", 10000,
						"combo", 10000,
						"inspire_coconut", 10000
					)
					canon_map := Map(
						"popstar", "pop_star",
						"scorch", "scorching_star",
						"scorch_star", "scorching_star",
						"scorching_star", "scorching_star",
						"gummystar", "gummy_star",
						"shower", "star_shower",
						"guiding", "guiding_star",
						"saw", "star_saw",
						"x-flame", "x_flame",
						"combo", "coconut_combo",
						"combo_coconut", "coconut_combo",
						"cocoinspire", "inspire_coconut",
						"coco_inspire", "inspire_coconut",
						"morph", "gummy_morph"
					)
					for p_name, p_data in this.latest_buff_data["passives"] {
						c_name := canon_map.Has(p_name) ? canon_map[p_name] : p_name
						if (durations.Has(c_name)) {
							if (!this.star_tracking.Has(c_name))
								this.star_tracking[c_name] := { last_icon: 0, was_building: false }
							track := this.star_tracking[c_name]
							is_icon := (p_data.Has("is_active") && p_data["is_active"])
							if (is_icon) {
								track.last_icon := now_t
								track.was_building := true
							} else {
								if (track.was_building && track.last_icon > 0) {
									if (now_t - track.last_icon > durations[c_name] + 15000) {
										track.was_building := false
										track.last_icon := 0
									}
								}
							}
						}
					}
					star_list := ["pop_star", "scorching_star", "scorch_star", "gummy_star", "star_shower", "guiding_star", "star_saw", "x_flame", "coconut_combo", "combo", "inspire_coconut", "gummy_morph"]
					for p_name in star_list {
						act := this.is_passive_active_on_main(p_name)
						if (this.latest_buff_data["passives"].Has(p_name))
							this.latest_buff_data["passives"][p_name]["star_active"] := act
						for alias_name, target in canon_map {
							if (target == p_name && this.latest_buff_data["passives"].Has(alias_name))
								this.latest_buff_data["passives"][alias_name]["star_active"] := act
						}
					}
				}
			}
			sender_script := data.Has("script") ? data["script"] : ""
			for script_path, proc_info in process_manager.processes {
				if (sender_script == "" || !InStr(script_path, sender_script)) {
					IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, data)
				}
			}
			return
		}

		if (action == "send_network_message") {
			for script_path, proc_info in process_manager.processes {
				if InStr(script_path, "comms.ahk") {
					IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, data)
				}
			}
			return
		}

		if (action == "pattern_sync_status") {
			str_msg := JSON.stringify(data)
			for script_path, proc_info in process_manager.processes {
				if InStr(script_path, "comms.ahk") {
					IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, Map("action", "send_network_message", "payload", str_msg))
				}
			}
			if (this.is_queue_coordinator_host()) {
				this.handle_pattern_sync_status(data, "Main")
			}
			return
		}

		if (action == "queue_identity_ack" || action == "queue_request" || action == "queue_release" || action == "queue_cancel" || action == "queue_announce" || action == "queue_confirm" || action == "queue_busy") {
			str_msg := JSON.stringify(data)
			for script_path, proc_info in process_manager.processes {
				if InStr(script_path, "comms.ahk") {
					IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, Map("action", "send_network_message", "payload", str_msg))
				}
			}

			if (this.is_queue_coordinator_host()) {
				if (action == "queue_identity_ack")
					this.handle_queue_identity_ack(data, "Main")
				else {
					client_name := data.Has("client_id") ? data["client_id"] : "Main"
					this.handle_network_queue_message(data, client_name)
				}
			}
			return
		}

		if (action == "request_startup_settings") {
			script := data["script"]
			this.log_msg("[REQ] Settings: " script)

			payload := Map(
				"action", "apply_startup_settings"
				, "settings", Map()
			)

			if (InStr(script, "comms.ahk")) {
				payload["settings"] := Map(
					"main", Map(
						"account_type", Config.Get("main", "account_type", "Main")
					),
					"communicator", Map(
						"account_type", Config.Get("main", "account_type", "Main"),
						"communication_enabled", Config.Get("communicator", "communication_enabled", 0),
						"role", Config.Get("communicator", "role", 1),
						"main_ipc", Config.Get("communicator", "main_ipc", 1),
						"main_lan", Config.Get("communicator", "main_lan", 1),
						"main_wan", Config.Get("communicator", "main_wan", 1),
						"lan_port", Config.Get("communicator", "lan_port", "8765"),
						"broker_address", Config.Get("communicator", "broker_address", "broker.emqx.io"),
						"wan_port", Config.Get("communicator", "wan_port", "1883"),
						"wan_topic", Config.Get("communicator", "wan_topic", ""),
						"lan_token", Config.Get("communicator", "lan_token", ""),
						"alt_id", Config.Get("communicator", "alt_id", "Fuzzy_1"),
						"alt_role", Config.Get("communicator", "alt_role", 1),
						"alt_mode", Config.Get("communicator", "alt_mode", 2),
						"alt_ip", Config.Get("communicator", "alt_ip", "192.168.1.69"),
						"alt_port", Config.Get("communicator", "alt_port", "8765"),
						"alt_token", Config.Get("communicator", "alt_token", ""),
						"alt_wan_broker", Config.Get("communicator", "alt_wan_broker", "broker.emqx.io"),
						"alt_wan_port", Config.Get("communicator", "alt_wan_port", "1883"),
						"alt_wan_topic", Config.Get("communicator", "alt_wan_topic", ""),
						"alt_wan_rsa", Config.Get("communicator", "alt_wan_rsa", "")
					)
				)
			}

			if (InStr(script, "magnification.ahk")) {
				payload["settings"] := Map(
					"main", Map(
						"magnifier_enabled", Config.Get("main", "magnifier_enabled", 0)
						, "boost_bar_enabled", Config.Get("main", "boost_bar_enabled", 0)
						, "show_when_active", Config.Get("main", "show_when_active", Config.Get("boost_bar", "show_when_active", 1))
					)
					, "boost_bar", Map(
						"show_when_active", Config.Get("boost_bar", "show_when_active", 1)
						, "hide_when_running", Config.Get("boost_bar", "hide_when_running", 0)
					)
					, "magnifier", Map(
						"zoom_factor", Config.Get("magnifier", "zoom_factor", 1.3)
						, "target_offset", Config.Get("magnifier", "target_offset", -300)
						, "offset_x", Config.Get("magnifier", "offset_x", 260)
						, "offset_y", Config.Get("magnifier", "offset_y", 230)
						, "fps", Config.Get("magnifier", "fps", 30)
					)
				)
			}

			if (InStr(script, "key_alignment.ahk")) {
				payload["settings"] := Map(
					"main", Map(
						"key_alignment_enabled", Config.Get("main", "key_alignment_enabled", 0)
					)
					, "key_alignment", Map(
						"alignment_key", Config.Get("key_alignment", "alignment_key", "e")
						, "rebind_hotkey", Config.Get("key_alignment", "rebind_hotkey", "^+k")
						, "rot_right", Config.Get("key_alignment", "rot_right", ",")
						, "rot_left", Config.Get("key_alignment", "rot_left", ".")
						, "show_overlay", Config.Get("key_alignment", "show_overlay", 1)
					)
				)
			}

			if (InStr(script, "boost_bar.ahk")) {
				is_main := (Config.Get("main", "account_type", "Main") == "Main")
				alt_num := Config.Get("alt", "alt_number", 1)
				comm_id := Config.Get("communicator", "alt_id", "Alt_1")
				if (comm_id == "Alt_1" && alt_num > 1) {
					comm_id := "Alt_" alt_num
				}
				my_client_id := is_main ? "Main" : comm_id
				payload["settings"] := Map(
					"main", Map(
						"boost_bar_enabled", Config.Get("main", "boost_bar_enabled", 0)
						, "account_type", Config.Get("main", "account_type", "Main")
						, "alt_macro_enabled", Config.Get("main", "alt_macro_enabled", 0)
						, "client_id", my_client_id
					)
					, "boost_bar", Map(
						"show_when_active", Config.Get("boost_bar", "show_when_active", 1)
						, "hide_when_running", Config.Get("boost_bar", "hide_when_running", 0)
						, "slot_active_1", Config.Get("boost_bar", "slot_active_1", 0)
						, "slot_timer_1", Config.Get("boost_bar", "slot_timer_1", 100)
						, "slot_mode_1", Config.Get("boost_bar", "slot_mode_1", "Timer"), "slot_queue_id_1", Config.Get("boost_bar", "slot_queue_id_1", "jellybeans")
						, "slot_active_2", Config.Get("boost_bar", "slot_active_2", 0)
						, "slot_timer_2", Config.Get("boost_bar", "slot_timer_2", 100)
						, "slot_mode_2", Config.Get("boost_bar", "slot_mode_2", "Timer"), "slot_queue_id_2", Config.Get("boost_bar", "slot_queue_id_2", "jellybeans")
						, "slot_active_3", Config.Get("boost_bar", "slot_active_3", 0)
						, "slot_timer_3", Config.Get("boost_bar", "slot_timer_3", 100)
						, "slot_mode_3", Config.Get("boost_bar", "slot_mode_3", "Timer"), "slot_queue_id_3", Config.Get("boost_bar", "slot_queue_id_3", "jellybeans")
						, "slot_active_4", Config.Get("boost_bar", "slot_active_4", 0)
						, "slot_timer_4", Config.Get("boost_bar", "slot_timer_4", 100)
						, "slot_mode_4", Config.Get("boost_bar", "slot_mode_4", "Timer"), "slot_queue_id_4", Config.Get("boost_bar", "slot_queue_id_4", "jellybeans")
						, "slot_active_5", Config.Get("boost_bar", "slot_active_5", 0)
						, "slot_timer_5", Config.Get("boost_bar", "slot_timer_5", 100)
						, "slot_mode_5", Config.Get("boost_bar", "slot_mode_5", "Timer"), "slot_queue_id_5", Config.Get("boost_bar", "slot_queue_id_5", "jellybeans")
						, "slot_active_6", Config.Get("boost_bar", "slot_active_6", 0)
						, "slot_timer_6", Config.Get("boost_bar", "slot_timer_6", 100)
						, "slot_mode_6", Config.Get("boost_bar", "slot_mode_6", "Timer"), "slot_queue_id_6", Config.Get("boost_bar", "slot_queue_id_6", "jellybeans")
						, "slot_active_7", Config.Get("boost_bar", "slot_active_7", 0)
						, "slot_timer_7", Config.Get("boost_bar", "slot_timer_7", 100)
						, "slot_mode_7", Config.Get("boost_bar", "slot_mode_7", "Timer"), "slot_queue_id_7", Config.Get("boost_bar", "slot_queue_id_7", "jellybeans")
					)
					, "communicator", Map(
						"communication_enabled", Config.Get("communicator", "communication_enabled", 0)
						, "role", Config.Get("communicator", "role", 1)
						, "alt_mode", Config.Get("communicator", "alt_mode", 2)
						, "alt_id", Config.Get("communicator", "alt_id", "Alt_1")
					)
					, "tracker", Map(
						"passives", Config.Get("tracker", "passives", "scorch")
					)
				)
			}

			if (InStr(script, "buff_tracker.ahk")) {
				warns_map := Map()
				prefixes := ["precise", "smoothie", "gummy", "pop", "scorch", "shower", "morph", "baller", "combo", "combo_buff", "x_flame"]

				for prefix in prefixes {
					warns_map[prefix "_enabled"] := Config.Get("warns", prefix "_enabled", 0)
					warns_map[prefix "_threshold"] := Config.Get("warns", prefix "_threshold", 25)
				}

				payload["settings"] := Map(
					"main", Map(
						"tracker_enabled", Config.Get("main", "tracker_enabled", 0)
					)
					, "tracker", Map(
						"passives", Config.Get("tracker", "passives", "scorch")
						, "offset_x", Config.Get("tracker", "offset_x", 0)
						, "offset_y", Config.Get("tracker", "offset_y", 0)
						, "zoom", Config.Get("tracker", "zoom", 1.0)
					)
					, "warns", warns_map
				)
			}

			if (InStr(script, "buff_warns.ahk")) {
				warns_map := Map()
				prefixes := ["precise", "smoothie", "gummy", "pop", "scorch", "shower", "morph", "baller", "combo", "combo_buff", "x_flame"]

				for prefix in prefixes {
					warns_map[prefix "_enabled"] := Config.Get("warns", prefix "_enabled", 0)
					warns_map[prefix "_threshold"] := Config.Get("warns", prefix "_threshold", 25)
					warns_map[prefix "_volume"] := Config.Get("warns", prefix "_volume", 25)
					warns_map[prefix "_play_once"] := Config.Get("warns", prefix "_play_once", 0)
					warns_map[prefix "_sound_file"] := Config.Get("warns", prefix "_sound_file", "C:\Windows\Media\Windows Critical Stop.wav")
				}

				payload["settings"] := Map(
					"main", Map(
						"warns_enabled", Config.Get("main", "warns_enabled", 0)
					)
					, "warns", warns_map
				)
			}

			if (InStr(script, "stat_monitor.ahk")) {
				detect_map := Map()
				if (Config.Data.Has("detectable_buffs")) {
					for k, v in Config.Data["detectable_buffs"]
						detect_map[k] := Integer(v)
				}
				monitor_map := Map(
					"export_format", Config.Get("stat_monitor", "export_format", "csv")
					, "track_honey", Config.Get("stat_monitor", "track_honey", 1)
					, "track_capacity", Config.Get("stat_monitor", "track_capacity", 1)
					, "track_buffs", Config.Get("stat_monitor", "track_buffs", 1)
					, "date_format", Config.Get("stat_monitor", "date_format", "MMM d, yyyy")
					, "auto_open_graph", Config.Get("stat_monitor", "auto_open_graph", 0)
					, "ocr_language", Config.Get("stat_monitor", "ocr_language", "en-US")
					, "generate_all_buffs", Config.Get("stat_monitor", "generate_all_buffs", 0)
				)
				payload["settings"] := Map(
					"main", Map(
						"stat_monitor_enabled", Config.Get("main", "stat_monitor_enabled", 0),
						"account_type", Config.Get("main", "account_type", "Main")
					)
					, "monitor", monitor_map
					, "stat_monitor", monitor_map
					, "detectable_buffs", detect_map
				)
			}

			if (InStr(script, "alt_macro.ahk")) {
				payload["settings"] := Map(
					"main", Map(
						"alt_macro_enabled", Config.Get("main", "alt_macro_enabled", 0)
					),
					"communicator", Map(
						"communication_enabled", Config.Get("communicator", "communication_enabled", 0)
					),
					"alt", Map(
						"default_field", Config.Get("alt", "default_field", "pepper"),
						"pattern", Config.Get("alt", "pattern", "general_booster"),
						"move_speed", Config.Get("alt", "move_speed", 29),
						"hive_slot", Config.Get("alt", "hive_slot", 1),
						"claim_hive", Config.Get("alt", "claim_hive", 1),
						"coco_catch", Config.Get("alt", "coco_catch", 0),
						"field_drift_comp", Config.Get("alt", "field_drift_comp", 0),
						"sprinkler_y", Config.Get("alt", "sprinkler_y", 0),
						"sprinkler_x", Config.Get("alt", "sprinkler_x", 0),
						"shift_lock", Config.Get("alt", "shift_lock", 0),
						"pattern_run_sync", Config.Get("alt", "pattern_run_sync", 0),
						"camera_pitch", Config.Get("alt", "camera_pitch", 4),
						"alt_number", Config.Get("alt", "alt_number", 1),
						"pattern_size", Config.Get("alt", "pattern_size", 1),
						"pattern_width", Config.Get("alt", "pattern_width", 1),
						"rot_lr_amount", Config.Get("alt", "rot_lr_amount", 0),
						"rot_lr_dir", Config.Get("alt", "rot_lr_dir", "Right"),
						"use_tool", Config.Get("alt", "use_tool", 1),
						"allow_remote_control", Config.Get("alt", "allow_remote_control", 1),
						"ignore_inactive_honey", Config.Get("alt", "ignore_inactive_honey", 0),
						"priv_server", Config.Get("alt", "priv_server", ""),
						"movespeed_detect_interval", Config.Get("alt", "movespeed_detect_interval", 16)
					)
				)
			}

			current_macro_state := this.is_running ? (this.is_paused ? "paused" : "running") : "stopped"
			payload["macro_state"] := current_macro_state
			if (payload["settings"].Count > 0 && data.Has("pid")) {
				target_pid := data["pid"]
				SetTimer(() => IPC.send_message("ahk_pid " target_pid, 1, payload), -1)
			}
			return
		}

		if (action == "update_setting") {
			section := data["section"]
			key := data["key"]
			val := data["value"]
			try {
				Config.Set(section, key, val)
			} catch {
				return
			}

			if (this.HasOwnProp("ui_controls") && this.ui_controls.Has(section "_" key)) {
				this.ui_controls[section "_" key].Value := val
			}
			return
		}

		if (action == "save_setting") {
			try {
				sec := data["section"]
				k := data["key"]
				v := data["value"]
				Config.Set(sec, k, v)
				Config.WriteIni()
				if (IsSet(StateManager)) {
					StateManager.Set(sec, k, v)
				}
				if (IsSet(process_manager)) {
					try process_manager.broadcast_setting(sec, k, v)
				}
			} catch as err {
			}
			return
		}
	}

	static is_queue_coordinator_host() {
		return (Config.Get("main", "account_type", "Main") == "Main")
	}

	static init_queue_coordinator() {
		if (this.is_queue_coordinator_host()) {
			this.append_log("INFO", "QUEUE", "Initialized as Master Queue Coordinator Host")
			SetTimer(ObjBindMethod(this, "tick_queue_coordinator"), 50)
		} else {
			this.append_log("INFO", "QUEUE", "Initialized as Worker Client (Managed by Main)")
		}
	}

	static handle_network_queue_message(msg, sender_id) {
		action := msg.Has("action") ? msg["action"] : ""
		if (action == "queue_identity_ack")
			return this.handle_queue_identity_ack(msg, sender_id)

		slot := msg.Has("slot") ? Integer(msg["slot"]) : 1
		queue_id := msg.Has("queue_id") ? msg["queue_id"] : String(slot)
		client_id := msg.Has("client_id") ? msg["client_id"] : (sender_id != "Unknown" ? sender_id : "Main")
		if (this.is_queue_coordinator_host() && msg.Has("client_nonce") && msg["client_nonce"] != "") {
			client_id := this.resolve_queue_client_id(msg)
			if (client_id == "")
				return
		}

		if (!this.queue_coordinators.Has(queue_id)) {
			this.queue_coordinators[queue_id] := {
				interval: 5000,
				active_interval: 0,
				cooldown_until: 0,
				last_grantee: "",
				active_grant: "",
				active_grant_id: "",
				grant_tick: 0,
				client_order: [],
				candidates: Map(),
				usage_counts: Map(),
				last_sync_broadcast: 0
			}
		}
		coord := this.queue_coordinators[queue_id]

		if (action == "queue_announce") {
			is_ready := msg.Has("ready") ? (msg["ready"] ? 1 : 0) : 1
			int_val := msg.Has("interval") ? Integer(msg["interval"]) : 5000
			state_val := msg.Has("state") ? msg["state"] : (is_ready ? "ready" : "busy")
			if (int_val > 0 && (!coord.HasOwnProp("interval") || coord.interval <= 0))
				coord.interval := int_val
			if (msg.Has("mode") && msg["mode"] != "")
				coord.condition_mode := msg["mode"]

			if (!coord.candidates.Has(client_id)) {
				if (client_id == "Main") {
					coord.client_order.InsertAt(1, client_id)
				} else {
					coord.client_order.Push(client_id)
				}
				display_id := msg.Has("display_id") ? String(msg["display_id"]) : client_id
				identity_kind := (client_id == "Main") ? "local" : (msg.Has("client_nonce") && msg["client_nonce"] != "" ? "protocol" : "legacy")
				this.append_log("INFO", "QUEUE", "Enrolled [" display_id "] as [" client_id "] (" identity_kind ") in pool for [" queue_id "]")
			}

			old_state := coord.candidates.Has(client_id) ? coord.candidates[client_id].state : ""
			if (old_state != state_val) {
				display_id := msg.Has("display_id") ? String(msg["display_id"]) : client_id
				this.append_log("INFO", "QUEUE", "Client status: [" display_id "] [" client_id "] -> " StrUpper(state_val) " (ready=" is_ready ")")
			}

			display_id := msg.Has("display_id") ? String(msg["display_id"]) : client_id
			coord.candidates[client_id] := {
				slot: slot,
				ready: is_ready,
				state: state_val,
				last_seen: A_TickCount,
				interval: int_val,
				display_id: display_id,
				client_nonce: msg.Has("client_nonce") ? String(msg["client_nonce"]) : ""
			}
			if (!coord.usage_counts.Has(client_id))
				coord.usage_counts[client_id] := 0
		} else if (action == "queue_confirm") {
			grant_id := msg.Has("grant_id") ? String(msg["grant_id"]) : ""
			legacy_client := !coord.candidates.Has(client_id) || coord.candidates[client_id].client_nonce == ""
			if (coord.active_grant == client_id && (grant_id == coord.active_grant_id || (grant_id == "" && legacy_client))) {
				display_id := coord.candidates.Has(client_id) ? coord.candidates[client_id].display_id : client_id
				this.append_log("INFO", "QUEUE", "CONFIRM -> [" display_id "] [" client_id "] completed grant [" grant_id "] for [" queue_id "]")
				coord.active_grant := ""
				coord.active_grant_id := ""
				if (!coord.HasOwnProp("cooldown_until") || coord.cooldown_until <= 0) {
					cd := (coord.HasOwnProp("active_interval") && coord.active_interval > 0) ? coord.active_interval : coord.interval
					coord.cooldown_until := A_TickCount + cd
				}
			} else {
				this.append_log("WARN", "QUEUE", "Ignored stale CONFIRM from [" client_id "] for [" queue_id "] (grant [" grant_id "])")
			}
		} else if (action == "queue_busy") {
			grant_id := msg.Has("grant_id") ? String(msg["grant_id"]) : ""
			legacy_client := !coord.candidates.Has(client_id) || coord.candidates[client_id].client_nonce == ""
			if (coord.active_grant != client_id || (grant_id != coord.active_grant_id && !(grant_id == "" && legacy_client))) {
				this.append_log("WARN", "QUEUE", "Ignored stale BUSY from [" client_id "] for [" queue_id "] (grant [" grant_id "])")
				return
			}
			display_id := coord.candidates.Has(client_id) ? coord.candidates[client_id].display_id : client_id
			reason := msg.Has("reason") ? " (" msg["reason"] ")" : ""
			this.append_log("WARN", "QUEUE", "BUSY FAILOVER -> [" display_id "] [" client_id "] for [" queue_id "]" reason)
			if (coord.candidates.Has(client_id)) {
				coord.candidates[client_id].ready := 0
				coord.candidates[client_id].state := "busy"
			}
			if (coord.usage_counts.Has(client_id) && coord.usage_counts[client_id] > 0)
				coord.usage_counts[client_id] -= 1
			if (coord.active_grant == client_id) {
				coord.active_grant := ""
				coord.active_grant_id := ""
			}
			coord.cooldown_until := 0
		} else if (action == "queue_request") {
			if (!coord.candidates.Has(client_id)) {
				coord.client_order.Push(client_id)
			}
			display_id := msg.Has("display_id") ? String(msg["display_id"]) : client_id
			coord.candidates[client_id] := {
				slot: slot,
				ready: 1,
				state: "ready",
				last_seen: A_TickCount,
				interval: coord.interval,
				display_id: display_id,
				client_nonce: msg.Has("client_nonce") ? String(msg["client_nonce"]) : ""
			}
			if (!coord.usage_counts.Has(client_id))
				coord.usage_counts[client_id] := 0
		} else if (action == "queue_release" || action == "queue_cancel") {
			if (coord.candidates.Has(client_id)) {
				coord.candidates[client_id].ready := 0
				coord.candidates[client_id].state := "busy"
			}
			if (coord.active_grant == client_id) {
				coord.active_grant := ""
				coord.active_grant_id := ""
				coord.cooldown_until := 0
				if (coord.usage_counts.Has(client_id) && coord.usage_counts[client_id] > 0)
					coord.usage_counts[client_id] -= 1
			}
		}
	}

	static resolve_queue_client_id(msg) {
		if (IsObject(msg["client_nonce"]) || (msg.Has("display_id") && IsObject(msg["display_id"]))) {
			this.append_log("WARN", "QUEUE", "Rejected malformed connection identity.")
			return ""
		}
		nonce := String(msg["client_nonce"])
		display_id := msg.Has("display_id") ? String(msg["display_id"]) : "Alt"
		if (!RegExMatch(nonce, "i)^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$")) {
			this.append_log("WARN", "QUEUE", "Rejected invalid connection nonce from [" display_id "].")
			return ""
		}
		this.cleanup_queue_client_registry(A_TickCount)

		if (!this.queue_clients.Has(nonce)) {
			if (this.queue_clients.Count >= 256) {
				this.append_log("ERROR", "QUEUE", "Queue identity registry is full; rejecting [" display_id "].")
				return ""
			}
			protocol_id := this.generate_queue_protocol_id()
			if (protocol_id == "") {
				this.append_log("ERROR", "QUEUE", "Could not assign a unique protocol ID to [" display_id "]; client not enrolled.")
				return ""
			}
			this.queue_clients[nonce] := {
				protocol_id: protocol_id,
				display_id: display_id,
				acknowledged: false,
				pending_since: A_TickCount,
				identity_warning_logged: false,
				mismatch_warning_logged: false,
				last_assignment_tick: 0,
				last_seen: A_TickCount
			}
			this.append_log("INFO", "QUEUE", "Assigning protocol ID [" protocol_id "] to [" display_id "]")
		}

		client := this.queue_clients[nonce]
		if (client.display_id != display_id) {
			this.append_log("INFO", "QUEUE", "Updated display label for [" client.protocol_id "] from [" client.display_id "] to [" display_id "]")
			client.display_id := display_id
		}
		client.last_seen := A_TickCount

		if (!client.acknowledged) {
			if (!client.identity_warning_logged && A_TickCount - client.pending_since >= 10000) {
				client.identity_warning_logged := true
				this.append_log("WARN", "QUEUE", "No identity confirmation from [" client.display_id "] yet; retrying protocol ID assignment.")
			}
			this.send_queue_identity_assignment(nonce, client)
			return ""
		}
		if (!msg.Has("client_id") || String(msg["client_id"]) != client.protocol_id) {
			if (!client.mismatch_warning_logged) {
				client.mismatch_warning_logged := true
				this.append_log("WARN", "QUEUE", "Connection [" client.display_id "] announced an unexpected protocol ID; requesting reassignment.")
			}
			this.send_queue_identity_assignment(nonce, client)
			return ""
		}
		return client.protocol_id
	}

	static cleanup_queue_client_registry(now) {
		expired := []
		for nonce, client in this.queue_clients {
			if (now - client.last_seen > 60000)
				expired.Push(nonce)
		}
		for _, nonce in expired
			this.queue_clients.Delete(nonce)
	}

	static handle_queue_identity_ack(msg, sender_id) {
		if ((msg.Has("client_nonce") && IsObject(msg["client_nonce"])) || (msg.Has("protocol_id") && IsObject(msg["protocol_id"])) || (msg.Has("client_id") && IsObject(msg["client_id"]))) {
			this.append_log("WARN", "QUEUE", "Rejected malformed identity confirmation from [" sender_id "].")
			return false
		}
		nonce := msg.Has("client_nonce") ? String(msg["client_nonce"]) : ""
		protocol_id := msg.Has("protocol_id") ? String(msg["protocol_id"]) : ""
		if (nonce == "" || protocol_id == "" || !this.queue_clients.Has(nonce)) {
			this.append_log("WARN", "QUEUE", "Ignored identity confirmation from [" sender_id "] with unknown connection nonce.")
			return false
		}
		if (!RegExMatch(nonce, "i)^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$")) {
			this.append_log("WARN", "QUEUE", "Rejected identity confirmation with invalid connection nonce from [" sender_id "].")
			return false
		}

		client := this.queue_clients[nonce]
		if (client.protocol_id != protocol_id) {
			this.append_log("ERROR", "QUEUE", "Rejected mismatched protocol ID confirmation for [" client.display_id "]")
			return false
		}
		if (msg.Has("client_id") && String(msg["client_id"]) != protocol_id) {
			this.append_log("ERROR", "QUEUE", "Rejected inconsistent client ID confirmation for [" client.display_id "]")
			return false
		}

		if (!client.acknowledged) {
			client.acknowledged := true
			client.last_seen := A_TickCount
			this.append_log("INFO", "QUEUE", "Identity confirmed: [" client.display_id "] [" protocol_id "]")
		}
		return true
	}

	static send_queue_identity_assignment(nonce, client) {
		now := A_TickCount
		if (client.last_assignment_tick > 0 && now - client.last_assignment_tick < 1000)
			return
		client.last_assignment_tick := now
		payload := JSON.stringify(Map(
			"action", "queue_identity_assign",
			"target_nonce", nonce,
			"protocol_id", client.protocol_id,
			"display_id", client.display_id
		))
		this.send_network_custom(payload)
	}

	static generate_queue_protocol_id() {
		Loop 3 {
			guid := GenerateGuid()
			if (guid == "")
				return ""
			protocol_id := "Q_" guid
			is_used := false
			for _, client in this.queue_clients {
				if (client.protocol_id == protocol_id) {
					is_used := true
					break
				}
			}
			if (!is_used)
				return protocol_id
		}
		return ""
	}

	static is_passive_active_on_main(p_key) {
		now_t := A_TickCount
		canon_map := Map(
			"popstar", "pop_star",
			"scorch", "scorching_star",
			"scorch_star", "scorching_star",
			"scorching_star", "scorching_star",
			"gummystar", "gummy_star",
			"shower", "star_shower",
			"guiding", "guiding_star",
			"saw", "star_saw",
			"x-flame", "x_flame",
			"combo", "coconut_combo",
			"combo_coconut", "coconut_combo",
			"cocoinspire", "inspire_coconut",
			"coco_inspire", "inspire_coconut",
			"morph", "gummy_morph"
		)
		c_key := canon_map.Has(p_key) ? canon_map[p_key] : p_key
		durations := Map(
			"pop_star", 45000,
			"scorching_star", 45000,
			"scorch_star", 45000,
			"gummy_star", 45000,
			"star_shower", 45000,
			"guiding_star", 600000,
			"star_saw", 30000,
			"x_flame", 10000,
			"gummy_morph", 10000,
			"coconut_combo", 10000,
			"combo", 10000,
			"inspire_coconut", 10000
		)

		if (durations.Has(c_key)) {
			if (!this.star_tracking.Has(c_key))
				return false
			track := this.star_tracking[c_key]
			if (this.latest_buff_data.Has("passives")) {
				p_data := this.latest_buff_data["passives"].Has(p_key) ? this.latest_buff_data["passives"][p_key] : (this.latest_buff_data["passives"].Has(c_key) ? this.latest_buff_data["passives"][c_key] : 0)
				if (IsObject(p_data) && p_data.Has("is_active") && p_data["is_active"])
					return false
			}
			if (track.was_building && track.last_icon > 0) {
				elapsed := now_t - track.last_icon
				if (elapsed <= durations[c_key])
					return true
			}
			return false
		}

		if (this.latest_buff_data.Has("passives") && this.latest_buff_data["passives"].Has(p_key)) {
			p_data := this.latest_buff_data["passives"][p_key]
			if (p_data.Has("is_active") && p_data["is_active"])
				return true
		}
		if (this.latest_buff_data.Has("buffs") && this.latest_buff_data["buffs"].Has(p_key)) {
			b_data := this.latest_buff_data["buffs"][p_key]
			if (b_data.Has("is_active") && b_data["is_active"])
				return true
		}
		return false
	}

	static is_queue_condition_satisfied(queue_id, coord) {
		cond_mode := ""
		if (coord.HasOwnProp("condition_mode") && coord.condition_mode != "") {
			cond_mode := coord.condition_mode
		}

		if (cond_mode == "") {
			loop 7 {
				if (Config.Get("boost_bar", "slot_active_" A_Index, 0)) {
					if (Config.Get("boost_bar", "slot_queue_id_" A_Index, "") == queue_id) {
						cond_mode := Config.Get("boost_bar", "slot_mode_" A_Index, "")
						break
					}
				}
			}
		}

		if (cond_mode == "")
			return true

		static passive_names := Map(
			"Pop Star", "pop_star",
			"Scorch Star", "scorching_star",
			"Scorching Star", "scorching_star",
			"Gummy Star", "gummy_star",
			"Star Shower", "star_shower",
			"X-Flame", "x_flame",
			"Gummy Morph", "gummy_morph",
			"Gummyballer", "gummy_baller",
			"Coconut Combo", "coconut_combo"
		)

		has_passive_req := false
		passive_satisfied := false

		for _, raw_mode in StrSplit(cond_mode, "|") {
			mode_label := Trim(raw_mode)
			if (mode_label == "")
				continue

			is_negated := false
			base_name := ""
			if (SubStr(mode_label, 1, 7) == "Not On ") {
				is_negated := true
				base_name := SubStr(mode_label, 8)
			} else if (SubStr(mode_label, 1, 3) == "On ") {
				base_name := SubStr(mode_label, 4)
			}

			if (base_name == "" || !passive_names.Has(base_name))
				continue

			has_passive_req := true
			is_act := this.is_passive_active_on_main(passive_names[base_name])
			if (is_negated ? !is_act : is_act) {
				passive_satisfied := true
				break
			}
		}

		if (has_passive_req && !passive_satisfied)
			return false

		return true
	}

	static last_passive_sync_check := 0
	static last_passive_sync_broadcast := 0

	static sync_passives_to_network(now) {
		if (Config.Get("main", "account_type", "Main") != "Main")
			return
		if (!Config.Get("communicator", "communication_enabled", 0))
			return

		if (!this.latest_buff_data.Has("passives") || !IsObject(this.latest_buff_data["passives"]))
			return

		state_changed := false
		for p_name in ["pop_star", "scorching_star", "scorch_star", "gummy_star", "x_flame"] {
			if (this.latest_buff_data["passives"].Has(p_name)) {
				is_act := this.is_passive_active_on_main(p_name)
				old_act := this.latest_buff_data["passives"][p_name].Has("star_active") ? this.latest_buff_data["passives"][p_name]["star_active"] : false
				if (old_act != is_act) {
					this.latest_buff_data["passives"][p_name]["star_active"] := is_act
					state_changed := true
				}
			}
		}

		if (state_changed || (now - this.last_passive_sync_broadcast >= 2000)) {
			this.last_passive_sync_broadcast := now
			payload := Map(
				"action", "sync_buff_data",
				"script", "kairos_macro.ahk",
				"data", this.latest_buff_data
			)
			for script_path, proc_info in process_manager.processes {
				if InStr(script_path, "comms.ahk") {
					IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, payload)
				}
			}
		}
	}

	static tick_queue_coordinator(*) {
		if (this.is_paused || !this.is_running)
			return

		now := A_TickCount

		if (now - this.last_passive_sync_check >= 500) {
			this.last_passive_sync_check := now
			this.sync_passives_to_network(now)
		}

		static last_main_state_hb := 0
		if (now - last_main_state_hb >= 2000) {
			last_main_state_hb := now
			this.send_network_command("running")
		}

		if (this.tick_pattern_sync(now)) {
			return
		}

		for queue_id, coord in this.queue_coordinators {
			timeout_limit := 600
			if (coord.active_grant != "" && (now - coord.grant_tick > timeout_limit)) {
				timed_out := coord.active_grant
				timed_out_display := coord.candidates.Has(timed_out) ? coord.candidates[timed_out].display_id : timed_out
				this.append_log("WARN", "QUEUE", "Grant [" coord.active_grant_id "] timed out for [" timed_out_display "] [" timed_out "] in [" queue_id "]; releasing queue slot.")
				coord.active_grant := ""
				coord.active_grant_id := ""
				coord.cooldown_until := 0
				if (coord.candidates.Has(timed_out)) {
					coord.candidates[timed_out].ready := 0
					coord.candidates[timed_out].state := "busy"
				}
				if (coord.usage_counts.Has(timed_out) && coord.usage_counts[timed_out] > 0)
					coord.usage_counts[timed_out] -= 1
			}

			if (coord.active_grant != "")
				continue

			if (!this.is_queue_condition_satisfied(queue_id, coord)) {
				continue
			}

			if (now < coord.cooldown_until)
				continue

			ready_pool := Map()
			for c_id, c_info in coord.candidates {
				if (c_info.ready && (now - c_info.last_seen < 2500)) {
					ready_pool[c_id] := true
				}
			}

			if (ready_pool.Count == 0)
				continue

			best_client := ""
			total_clients := coord.client_order.Length
			if (total_clients > 0) {
				start_idx := 1
				if (coord.last_grantee != "") {
					for idx, c_name in coord.client_order {
						if (c_name == coord.last_grantee) {
							start_idx := Mod(idx, total_clients) + 1
							break
						}
					}
				}

				loop total_clients {
					check_idx := Mod(start_idx + A_Index - 2, total_clients) + 1
					candidate_id := coord.client_order[check_idx]
					if (ready_pool.Has(candidate_id)) {
						best_client := candidate_id
						break
					}
				}
			}

			if (best_client == "") {
				for c_id, _ in ready_pool {
					best_client := c_id
					break
				}
			}

			if (best_client == "")
				continue

			grant_id := GenerateGuid()
			if (grant_id == "") {
				this.append_log("ERROR", "QUEUE", "Could not generate grant ID for [" queue_id "]; no grant sent.")
				continue
			}
			grant_id := "G_" grant_id
			chosen_slot := coord.candidates[best_client].slot
			grantee_interval := (coord.candidates[best_client].HasOwnProp("interval") && coord.candidates[best_client].interval > 0) ? coord.candidates[best_client].interval : coord.interval
			coord.active_interval := grantee_interval
			coord.interval := grantee_interval
			coord.active_grant := best_client
			coord.active_grant_id := grant_id
			coord.grant_tick := now
			coord.last_grantee := best_client
			coord.cooldown_until := now + grantee_interval
			coord.candidates[best_client].ready := 0
			coord.candidates[best_client].state := "fire"

			if (!coord.usage_counts.Has(best_client))
				coord.usage_counts[best_client] := 0
			coord.usage_counts[best_client] += 1

			best_display_id := coord.candidates[best_client].display_id
			this.append_log("INFO", "QUEUE", "GRANT [" grant_id "] -> [" queue_id "] assigned to [" best_display_id "] [" best_client "] (slot " chosen_slot ", usage: " coord.usage_counts[best_client] ")")

			grant_payload := Map(
				"action", "queue_grant",
				"queue_id", queue_id,
				"grantee", best_client,
				"slot", chosen_slot,
				"grant_id", grant_id
			)
			grant_str := JSON.stringify(grant_payload)

			for script_path, proc_info in process_manager.processes {
				if InStr(script_path, "comms.ahk") {
					IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, Map("action", "send_network_message", "payload", grant_str))
				}
				if InStr(script_path, "boost_bar.ahk") {
					IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, grant_payload)
				}
			}
		}
	}

	static send_pattern_sync_hold(hold) {
		hold_val := hold ? 1 : 0
		if (this.pattern_sync_hold_sent == hold_val)
			return
		this.pattern_sync_hold_sent := hold_val
		for script_path, proc_info in process_manager.processes {
			if InStr(script_path, "boost_bar.ahk")
				IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, Map("action", "pattern_sync_hold", "hold", hold_val))
		}
	}

	static reset_pattern_sync_barrier() {
		this.pattern_sync_first_arrived_tick := 0
		this.pattern_sync_released := false
		for _, c in this.pattern_sync_clients {
			c.at_field := 0
		}
		this.send_pattern_sync_hold(0)
	}

	static handle_pattern_sync_status(msg, sender_id) {
		nonce := msg.Has("client_nonce") ? String(msg["client_nonce"]) : ""
		if (nonce == "")
			return
		enabled := msg.Has("enabled") ? (msg["enabled"] ? 1 : 0) : 0
		at_field := msg.Has("at_field") ? (msg["at_field"] ? 1 : 0) : 0
		disp := msg.Has("display_id") ? String(msg["display_id"]) : sender_id
		now := A_TickCount

		if (!this.pattern_sync_clients.Has(nonce)) {
			this.pattern_sync_clients[nonce] := { enabled: enabled, at_field: at_field, display_id: disp, last_seen: now }
		} else {
			c := this.pattern_sync_clients[nonce]
			c.enabled := enabled
			c.at_field := at_field
			c.display_id := disp
			c.last_seen := now
		}

		if (this.is_running && !this.is_paused && this.pattern_sync_released && enabled && at_field) {
			this.send_network_custom(JSON.stringify(Map("action", "pattern_sync_go")))
		}
	}

	static tick_pattern_sync(now) {
		expired := []
		for nonce, c in this.pattern_sync_clients {
			if (now - c.last_seen > 20000)
				expired.Push(nonce)
		}
		for _, nonce in expired
			this.pattern_sync_clients.Delete(nonce)

		delay_main := Integer(Config.Get("boost_bar", "delay_main_start_until_alts", Config.Get("communicator", "delay_main_start_until_alts", 0)))
		if (this.pattern_sync_released) {
			this.send_pattern_sync_hold(0)
			return false
		}

		enabled_count := 0
		arrived_count := 0
		for _, c in this.pattern_sync_clients {
			if (c.enabled) {
				enabled_count++
				if (c.at_field)
					arrived_count++
			}
		}

		expected_clients := this.HasOwnProp("last_total_clients") ? Integer(this.last_total_clients) : 0
		all_clients_reported := (expected_clients <= 0) || (this.pattern_sync_clients.Count >= expected_clients)
		timeout_s := Max(1, Integer(Config.Get("boost_bar", "pattern_sync_timeout", Config.Get("communicator", "pattern_sync_timeout", 10))))

		if (arrived_count > 0 && this.pattern_sync_first_arrived_tick == 0) {
			this.pattern_sync_first_arrived_tick := now
			this.append_log("INFO", "SYNC", "First Alt arrived at field (" arrived_count "/" enabled_count "); starting " timeout_s "s pattern sync timer.")
		}

		timeout_ms := timeout_s * 1000
		timed_out := (this.pattern_sync_first_arrived_tick > 0 && (now - this.pattern_sync_first_arrived_tick >= timeout_ms))

		should_release := false
		if (enabled_count > 0 && all_clients_reported && arrived_count >= enabled_count) {
			should_release := true
		} else if (timed_out) {
			should_release := true
		} else if (enabled_count == 0 && all_clients_reported && !delay_main) {
			should_release := true
		} else if (expected_clients == 0 && enabled_count == 0) {
			should_release := true
		}

		if (should_release) {
			this.pattern_sync_released := true
			this.send_pattern_sync_hold(0)
			if (enabled_count > 0) {
				reason := timed_out ? "timeout reached" : "all synced Alts ready"
				this.append_log("INFO", "SYNC", "Pattern Run Sync GO (" reason ": " arrived_count "/" enabled_count " at field).")
				this.send_network_custom(JSON.stringify(Map("action", "pattern_sync_go")))
			}
			return false
		}

		if (delay_main) {
			this.send_pattern_sync_hold(1)
			return true
		}
		this.send_pattern_sync_hold(0)
		return false
	}

	static build_ui() {
		if (!KairosUI.Web)
			KairosUI.Init()
		else
			KairosUI.Reveal()

		for script_path, proc_info in process_manager.processes {
			if (InStr(script_path, "comms.ahk")) {
				SetTimer(ObjBindMethod(IPC, "send_message", "ahk_pid " proc_info.pid, 1, Map("action", "request_status")), -1500)
			}
		}
	}

	static append_log(level, source, text) {
		safe_text_clean := RegExReplace(text, '"token":\s*"[^"]+"', '"token": "[REDACTED]"')
		safe_text_clean := RegExReplace(safe_text_clean, 'KairosConnect://[A-Za-z0-9+/=]+', 'KairosConnect://[REDACTED]')
		safe_text_clean := RegExReplace(safe_text_clean, '"(alt_)?(wan_)?topic":\s*"[^"]+"', '"$1$2topic": "[REDACTED]"')
		safe_text_clean := RegExReplace(safe_text_clean, 'k_[A-Fa-f0-9]{16}', '[CHANNEL_REDACTED]')

		cur_topic_clean := Config.Get("communicator", "wan_topic", "")
		if (cur_topic_clean != "")
			safe_text_clean := StrReplace(safe_text_clean, cur_topic_clean, "[CHANNEL_REDACTED]")

		alt_topic_clean := Config.Get("communicator", "alt_wan_topic", "")
		if (alt_topic_clean != "")
			safe_text_clean := StrReplace(safe_text_clean, alt_topic_clean, "[CHANNEL_REDACTED]")

		if (A_UserName != "")
			safe_text_clean := StrReplace(safe_text_clean, A_UserName, "[USER]")
		if (A_ComputerName != "")
			safe_text_clean := StrReplace(safe_text_clean, A_ComputerName, "[HOST]")
		safe_text_clean := RegExReplace(safe_text_clean, 'i)[a-zA-Z]:\\(?:Users|home)\\[^\s\\/"]+', '[USER_DIR]')
		safe_text_clean := RegExReplace(safe_text_clean, 'i)(?:Users|home)[\\/][^\s\\/"]+', '[USER_DIR]')

		if (IsSet(CommsFeature)) {
			try CommsFeature.LogMessage("[" level "] [" source "] " safe_text_clean)
		}

		if !this.ui_controls.Has("comms_log")
			return

		safe_text := RegExReplace(text, '"token":\s*"[^"]+"', '"token": "[REDACTED]"')
		safe_text := RegExReplace(safe_text, 'KairosConnect://[A-Za-z0-9+/=]+', 'KairosConnect://[REDACTED]')
		safe_text := RegExReplace(safe_text, '"(alt_)?(wan_)?topic":\s*"[^"]+"', '"$1$2topic": "[REDACTED]"')
		safe_text := RegExReplace(safe_text, 'k_[A-Fa-f0-9]{16}', '[CHANNEL_REDACTED]')

		cur_topic := Config.Get("communicator", "wan_topic", "")
		if (cur_topic != "")
			safe_text := StrReplace(safe_text, cur_topic, "[CHANNEL_REDACTED]")

		alt_topic := Config.Get("communicator", "alt_wan_topic", "")
		if (alt_topic != "")
			safe_text := StrReplace(safe_text, alt_topic, "[CHANNEL_REDACTED]")

		if (A_UserName != "")
			safe_text := StrReplace(safe_text, A_UserName, "[USER]")
		if (A_ComputerName != "")
			safe_text := StrReplace(safe_text, A_ComputerName, "[HOST]")
		safe_text := RegExReplace(safe_text, 'i)[a-zA-Z]:\\(?:Users|home)\\[^\s\\/"]+', '[USER_DIR]')
		safe_text := RegExReplace(safe_text, 'i)(?:Users|home)[\\/][^\s\\/"]+', '[USER_DIR]')

		timestamp := FormatTime(A_Now, "HH:mm:ss")
		new_line := "[" timestamp "] [" level "] [" source "] " safe_text "`r`n"

		try {
			ctrl := this.ui_controls["comms_log"]
			if (ctrl.Value == "Communication logs will appear here...")
				ctrl.Value := ""

			if (StrLen(ctrl.Value) > 25000) {
				trimmed := SubStr(ctrl.Value, -15000)
				nl_pos := InStr(trimmed, "`n")
				ctrl.Value := (nl_pos > 0) ? SubStr(trimmed, nl_pos + 1) : trimmed
			}

			ctrl.Value .= new_line
			SendMessage(0x0115, 7, 0, ctrl.Hwnd)
		}
	}

	static format_buff_summary(b_data) {
		if (!IsObject(b_data))
			return "No data"

		actives := []
		if (b_data.Has("passives") && IsObject(b_data["passives"])) {
			for name, item in b_data["passives"] {
				if (item.Has("is_active") && item["is_active"]) {
					st := item.Has("stacks") && item["stacks"] > 0 ? " (x" item["stacks"] ")" : ""
					actives.Push(name st)
				}
			}
		}
		if (b_data.Has("buffs") && IsObject(b_data["buffs"])) {
			for name, item in b_data["buffs"] {
				if (item.Has("is_active") && item["is_active"]) {
					tl := item.Has("time_left") ? " (" item["time_left"] ")" : ""
					actives.Push(name tl)
				}
			}
		}
		if (b_data.Has("field_boosts") && IsObject(b_data["field_boosts"])) {
			for name, item in b_data["field_boosts"] {
				if (item.Has("is_active") && item["is_active"]) {
					mul := item.Has("multiplier") && item["multiplier"] != "0" ? " x" item["multiplier"] : ""
					tl := item.Has("time_left") ? " (" item["time_left"] ")" : ""
					actives.Push(name mul tl)
				}
			}
		}

		if (actives.Length == 0)
			return "All buffs inactive"

		res := "Active: ["
		for i, v in actives {
			res .= (i > 1 ? ", " : "") v
		}
		res .= "]"
		return res
	}

	static update_and_broadcast(section, key, val) {
		if (Config.Get(section, key, "") = val)
			return
		Config.Set(section, key, val)
		process_manager.broadcast_setting(section, key, val)
		if (section == "main" && key == "always_on_top" && this.HasOwnProp("main_gui") && this.main_gui) {
			this.main_gui.Opt(val ? "+AlwaysOnTop" : "-AlwaysOnTop")
		}

		if (section == "main" && this.is_running) {
			feature_script_map := Map(
				"tracker_enabled", "buff_tracker.ahk",
				"warns_enabled", "buff_warns.ahk",
				"stat_monitor_enabled", "stat_monitor.ahk",
				"magnifier_enabled", "magnification.ahk",
				"key_alignment_enabled", "key_alignment.ahk",
				"boost_bar_enabled", "boost_bar.ahk"
			)
			if (feature_script_map.Has(key)) {
				target_script := feature_script_map[key]
				for script_path, proc_info in process_manager.processes {
					if InStr(script_path, target_script) {
						state_msg := val ? (this.is_paused ? "paused" : "running") : "stopped"
						IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, Map("action", "set_state", "state", state_msg))
					}
				}
			}
		}
	}

	static get_array_index(arr, search_val) {
		for index, val in arr {
			if (val == search_val) {
				return index
			}
		}
		return 1
	}

	static sync_alt_tab_to_config() => 0

	static on_start(*) {
		if (!this.modules_ready || (this.HasOwnProp("is_duplicate_main") && this.is_duplicate_main))
			return

		this.sync_alt_tab_to_config()
		this.is_paused := false
		this.is_running := true
		if (IsSet(StateManager)) {
			StateManager.Set("home", "is_running", 1)
			StateManager.Set("home", "is_paused", 0)
		}
		for queue_id, coord in this.queue_coordinators {
			coord.cooldown_until := 0
			coord.active_grant := ""
			coord.active_grant_id := ""
			coord.pause_tick := 0
		}
		this.reset_pattern_sync_barrier()
		this.session_start_unix := DateDiff(A_NowUTC, "19700101000000", "Seconds")
		process_manager.broadcast_state("running")
		this.send_network_command("running")
		if (this.HasOwnProp("btn_pause_ctrl")) {
			this.btn_pause_ctrl.Text := "Pause (" Config.Get("main", "pause_hotkey", "F2") ")"
		}
		if (Config.Get("main", "hide_on_run", 1)) {
			try this.main_gui.Minimize()
			if (IsSet(KairosUI))
				try KairosUI.Minimize()
		}
	}

	static on_pause(*) {
		if (!this.modules_ready || (this.HasOwnProp("is_duplicate_main") && this.is_duplicate_main))
			return

		if (!this.is_running && Path.IsRunning()) {
			this.on_path_runner_toggle_pause()
			return
		}

		if (!this.is_running)
			return

		this.is_paused := !this.is_paused
		state_str := this.is_paused ? "paused" : "resumed"

		if (IsSet(StateManager)) {
			StateManager.Set("home", "is_paused", this.is_paused ? 1 : 0)
		}

		if (this.is_paused) {
			this.append_log("INFO", "QUEUE", "Paused: Coordinator suspended")
			for queue_id, coord in this.queue_coordinators {
				coord.active_grant := ""
				coord.active_grant_id := ""
				coord.cooldown_until := 0
			}
		} else {
			for queue_id, coord in this.queue_coordinators {
				coord.active_grant := ""
				coord.active_grant_id := ""
				coord.cooldown_until := A_TickCount + coord.interval
				this.append_log("INFO", "QUEUE", "Unpaused: Coordinator waiting " coord.interval "ms cadence before next grant")
			}
		}

		process_manager.broadcast_state(state_str)
		this.send_network_command(state_str)

		if (this.HasOwnProp("btn_pause_ctrl")) {
			this.btn_pause_ctrl.Text := this.is_paused ? "Resume (" Config.Get("main", "pause_hotkey", "F2") ")" : "Pause (" Config.Get("main", "pause_hotkey", "F2") ")"
		}

		if (this.is_paused) {
			try {
				this.main_gui.Restore()
				this.main_gui.Show()
				WinActivate("ahk_id " this.main_gui.Hwnd)
			}
			if (IsSet(KairosUI))
				try KairosUI.Restore()
		} else {
			if (Config.Get("main", "hide_on_run", 1)) {
				try this.main_gui.Minimize()
				if (IsSet(KairosUI))
					try KairosUI.Minimize()
			}
			try {
				roblox.activate()
				roblox.update()
				win := roblox.get()
				if (IsObject(win) && win.is_ok) {
					WinActivate("ahk_id " win.hwnd)
				} else {
					WinActivate("ahk_exe RobloxPlayerBeta.exe")
				}
			}
		}
	}

	static on_stop(*) {
		this.release_all_input_keys()
		if (Path.IsRunning()) {
			this.on_path_runner_stop()
			this.release_all_input_keys()
		}

		this.send_network_command("stopped")
		process_manager.broadcast_state("stopped")
		Sleep(50)
		this.session_start_unix := 0
		Config.Set("alt", "session_start_unix", 0)
		this.is_paused := false
		this.is_running := false
		if (IsSet(StateManager)) {
			StateManager.Set("home", "is_running", 0)
			StateManager.Set("home", "is_paused", 0)
		}
		this.save_window_position()
		try Path.End()
		this.release_all_input_keys()

		if (this.HasOwnProp("btn_start_ctrl")) {
			this.btn_start_ctrl.Text := "Start (" Config.Get("main", "start_hotkey", "F1") ")"
		}
		if (this.HasOwnProp("btn_pause_ctrl")) {
			this.btn_pause_ctrl.Text := "Pause (" Config.Get("main", "pause_hotkey", "F2") ")"
		}

		if (IsSet(KairosUI)) {
			try KairosUI.SaveReloadContext()
			try KairosUI.Restore()
			try KairosUI.AnimateClose()
			KairosUI.Cleanup()
		}
		this.send_network_command("stopped")
		Sleep(50)
		this.release_lock_pipe()
		process_manager.kill_all(true)
		Reload()
		ExitApp()
	}

	static send_network_command(state_str) {
		payloadMap := Map("action", "network_sync_state", "state", state_str)
		if (state_str == "running") {
			if (!this.HasOwnProp("session_start_unix") || !this.session_start_unix) {
				this.session_start_unix := DateDiff(A_NowUTC, "19700101000000", "Seconds")
			}
			payloadMap["session_start_unix"] := this.session_start_unix
		}
		payload := JSON.stringify(payloadMap)
		for script_path, proc_info in process_manager.processes {
			if InStr(script_path, "comms.ahk") {
				IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, Map("action", "send_network_message", "payload", payload))
				return
			}
		}
	}

	static send_network_custom(payload) {
		for script_path, proc_info in process_manager.processes {
			if InStr(script_path, "comms.ahk") {
				IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, Map("action", "send_network_message", "payload", payload))
				return
			}
		}
	}

	static forward_main_state_to_boost_bar(state_str) {
		for script_path, proc_info in process_manager.processes {
			if InStr(script_path, "boost_bar.ahk")
				IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, Map("action", "main_network_state", "state", state_str))
		}
	}

	static apply_network_state(state_str) {
		if (!Config.Get("alt", "allow_remote_control", 1)) {
			this.append_log("INFO", "REMOTE", "Ignored remote state [" state_str "] (allow_remote_control=0)")
			return
		}

		if (state_str == "running" && !Config.Get("alt", "allow_remote_start", 1)) {
			this.append_log("WARN", "REMOTE", "Ignored remote start (allow_remote_start=0)")
			return
		}
		if ((state_str == "paused" || state_str == "resumed") && !Config.Get("alt", "allow_remote_pause", 1)) {
			this.append_log("WARN", "REMOTE", "Ignored remote pause/resume (allow_remote_pause=0)")
			return
		}
		if (state_str == "stopped") {
			if (!Config.Get("alt", "allow_remote_stop", 1)) {
				if (Config.Get("alt", "allow_remote_pause", 1)) {
					this.append_log("INFO", "REMOTE", "Remote stop redirected to pause (Stop disabled, Pause enabled)")
					state_str := "paused"
				} else {
					this.append_log("WARN", "REMOTE", "Ignored remote stop (allow_remote_stop=0, allow_remote_pause=0)")
					return
				}
			}
		}

		if (this.ui_controls.Has("alt_remote_state_lbl")) {
			this.ui_controls["alt_remote_state_lbl"].Value := "Remote State: " StrUpper(state_str) " @ " A_Hour ":" A_Min ":" A_Sec
			this.ui_controls["alt_remote_state_lbl"].Opt(state_str == "running" ? "c28A745" : (state_str == "paused" ? "cFFC107" : "cGray"))
		}
		if (state_str == "running") {
			this.is_paused := false
			this.is_running := true
			if (IsSet(StateManager)) {
				StateManager.Set("home", "is_running", 1)
				StateManager.Set("home", "is_paused", 0)
			}
			process_manager.broadcast_state("running")
			if (this.HasOwnProp("btn_pause_ctrl")) {
				this.btn_pause_ctrl.Text := "Pause (" Config.Get("main", "pause_hotkey", "F2") ")"
			}
			try this.main_gui.Minimize()
			if (IsSet(KairosUI))
				try KairosUI.Minimize()
			this.append_log("INFO", "REMOTE", "Macro started by remote command.")
		} else if (state_str == "paused" || state_str == "resumed") {
			if (state_str == "paused" && !this.is_running) {
				this.append_log("INFO", "REMOTE", "Ignored remote pause (macro is stopped).")
				return
			}
			this.is_paused := (state_str == "paused")
			if (IsSet(StateManager)) {
				StateManager.Set("home", "is_paused", this.is_paused ? 1 : 0)
			}
			if (this.HasOwnProp("btn_pause_ctrl")) {
				this.btn_pause_ctrl.Text := this.is_paused ? "Resume (" Config.Get("main", "pause_hotkey", "F2") ")" : "Pause (" Config.Get("main", "pause_hotkey", "F2") ")"
			}
			process_manager.broadcast_state(state_str)
			if (this.is_paused) {
				try {
					this.main_gui.Restore()
					WinActivate("ahk_id " this.main_gui.Hwnd)
				}
				if (IsSet(KairosUI))
					try KairosUI.Restore()
				this.append_log("INFO", "REMOTE", "Macro paused by remote command.")
			} else {
				try this.main_gui.Minimize()
				if (IsSet(KairosUI))
					try KairosUI.Minimize()
				try {
					roblox.activate()
					roblox.update()
					win := roblox.get()
					if (IsObject(win) && win.is_ok) {
						WinActivate("ahk_id " win.hwnd)
					} else {
						WinActivate("ahk_exe RobloxPlayerBeta.exe")
					}
				}
				this.append_log("INFO", "REMOTE", "Macro resumed by remote command.")
			}
		} else if (state_str == "stopped") {
			Config.Set("alt", "session_start_unix", 0)
			was_active := (this.is_running || this.is_paused)
			this.is_paused := false
			this.is_running := false
			if (IsSet(StateManager)) {
				StateManager.Set("home", "is_running", 0)
				StateManager.Set("home", "is_paused", 0)
			}
			if (!was_active) {
				this.append_log("INFO", "REMOTE", "Ignored remote stop/disconnect reload (macro already stopped).")
				return
			}
			SetTimer(() => kairos_main._execute_remote_stop(), -1)
		}
	}

	static _execute_remote_stop() {
		process_manager.broadcast_state("stopped")
		if (Path.IsRunning()) {
			try this.on_path_runner_stop()
		}
		try Path.End()
		this.release_all_input_keys()
		if (Config.Get("alt", "close_roblox_on_remote_stop", 0)) {
			try roblox.close()
		}
		if (this.HasOwnProp("btn_start_ctrl")) {
			this.btn_start_ctrl.Text := "Start (" Config.Get("main", "start_hotkey", "F1") ")"
		}
		this.append_log("INFO", "REMOTE", "Macro stopped by remote command -> Restarting macro.")
		if (IsSet(KairosUI)) {
			try KairosUI.Restore()
		}
		this.save_window_position()
		try this.main_gui.Hide()
		if (IsSet(KairosUI)) {
			try KairosUI.SaveReloadContext()
			try KairosUI.AnimateClose()
			KairosUI.Cleanup()
		}
		this.send_network_command("stopped")
		Sleep(50)
		this.release_lock_pipe()
		process_manager.kill_all(true)
		Reload()
		ExitApp()
	}

	static release_all_input_keys() {
		keys := ["w", "a", "s", "d", "Up", "Down", "Left", "Right", "Space", "Shift", "F15", ",", ".", "pgup", "pgdn"]
		for k in keys {
			try SendEvent("{" k " up}")
		}
		try Click("up")
	}

	static on_exit_cleanup() {
		this.sync_alt_tab_to_config()
		this.release_all_input_keys()
		if (this.is_running && Config.Get("main", "account_type", "Main") == "Main") {
			this.send_network_command("stopped")
		}
		try Path.End()
		this.release_all_input_keys()
		this.send_network_command("stopped")
		Sleep(50)
		this.release_lock_pipe()
		process_manager.kill_all(true)
	}

	static on_exit(*) {
		if (IsSet(KairosUI) && KairosUI.Web && KairosUI.Web.Gui) {
			KairosUI.OnExit()
			return
		}
		this.save_window_position()
		try this.main_gui.Hide()
		this.on_exit_cleanup()
		ExitApp()
	}

	static save_window_position() {
		try {
			hwnd := (IsSet(KairosUI) && KairosUI.Web && KairosUI.Web.Gui) ? KairosUI.Web.Gui.Hwnd : (this.HasOwnProp("main_gui") && IsObject(this.main_gui) ? this.main_gui.Hwnd : 0)
			if (!hwnd || !DllCall("IsWindowVisible", "Ptr", hwnd) || WinGetMinMax("ahk_id " hwnd) == -1)
				return
			if (IsSet(KairosUI) && KairosUI.Web && KairosUI.Web.SuppressFill)
				return
			WinGetPos(&x, &y, , , "ahk_id " hwnd)
			if (x > -10000 && y > -10000) {
				Config.Set("main", "gui_x", x)
				Config.Set("main", "gui_y", y)
				Config.WriteIni()
			}
		}
	}

	static register_hotkeys() {
		try {
			Hotkey(Config.Get("main", "start_hotkey", "F1"), ObjBindMethod(this, "on_start"), "On")
			Hotkey(Config.Get("main", "pause_hotkey", "F2"), ObjBindMethod(this, "on_pause"), "On")
			Hotkey(Config.Get("main", "stop_hotkey", "F3"), ObjBindMethod(this, "on_stop"), "On")
		} catch as err {
			MsgBox("Error registering hotkeys: " err.Message, "Kairos", 16)
		}
	}

	static path_runner_is_paused := false
	static path_runner_status_timer := 0

	static on_path_runner_toggle_pause() {
		if !Path.IsRunning()
			return
		this.path_runner_is_paused := !this.path_runner_is_paused
		if (this.path_runner_is_paused) {
			Path.Pause()
			if (IsSet(KairosUI))
				try KairosUI.Restore()
		} else {
			Path.Resume()
			if (Config.Get("main", "hide_on_run", 1) && IsSet(KairosUI))
				try KairosUI.Minimize()

			try {
				roblox.activate()
				roblox.update()
				win := roblox.get()
				if (IsObject(win) && win.is_ok) {
					WinActivate("ahk_id " win.hwnd)
				} else {
					WinActivate("ahk_exe RobloxPlayerBeta.exe")
				}
			}
		}
	}

	static on_path_runner_stop() {
		this.path_runner_is_paused := false
		if (this.HasOwnProp("path_runner_status_timer") && this.path_runner_status_timer)
			SetTimer(this.path_runner_status_timer, 0)
		if Path.IsRunning() {
			Path.End()
			try Click("up")
		} else {
			try Click("up")
		}

		if (IsSet(KairosUI))
			try KairosUI.Restore()
	}

	static restart_modules() {
		try Path.End()
		process_manager.kill_all(true)
		this.ready_modules.Clear()

		account_type := Config.Get("main", "account_type", "Main")
		this.check_main_lock(account_type)

		if (account_type == "Main") {
			if (this.is_duplicate_main) {
				this.expected_modules := []
			} else {
				this.expected_modules := [
					"scripts\scanner\buff_scanner.ahk",
					"scripts\home\magnification.ahk",
					"scripts\home\key_alignment.ahk",
					"scripts\boost_bar\boost_bar.ahk",
					"scripts\warns\buff_warns.ahk",
					"scripts\tracker\buff_tracker.ahk",
					"scripts\stat_monitor\stat_monitor.ahk",
					"scripts\comms\comms.ahk"
				]
			}
		} else {
			this.expected_modules := [
				"scripts\scanner\buff_scanner.ahk",
				"scripts\boost_bar\boost_bar.ahk",
				"scripts\alt\alt_macro.ahk",
				"scripts\comms\comms.ahk"
			]
			importPatterns()
		}

		for index, script_path in this.expected_modules {
			this.ready_modules[script_path] := false
			process_manager.launch_script(script_path, [this.MACRO_VERSION, account_type])
		}
	}

	static stop_without_reload() {
		this.release_all_input_keys()
		try Path.End()

		this.send_network_command("stopped")
		process_manager.broadcast_state("stopped")
		this.session_start_unix := 0
		Config.Set("alt", "session_start_unix", 0)
		this.is_paused := false
		this.is_running := false

		if (IsSet(StateManager)) {
			StateManager.Set("home", "is_running", 0)
			StateManager.Set("home", "is_paused", 0)
			StateManager.Set("app", "is_running", 0)
			StateManager.Set("app", "is_paused", 0)
		}
		if (IsSet(KairosUI) && KairosUI.Web && KairosUI.Web.Gui) {
			try KairosUI.SyncSlice("home")
			try KairosUI.SyncSlice("app")
		}

		if (this.HasOwnProp("btn_pause_ctrl") && this.btn_pause_ctrl) {
			this.btn_pause_ctrl.Text := "Pause (" Config.Get("main", "pause_hotkey", "F2") ")"
		}
	}

	static switch_account_mode(new_account_type) {
		if (this.is_running || this.is_paused) {
			this.stop_without_reload()
		}

		main_exclusive := [
			"scripts\home\magnification.ahk",
			"scripts\home\key_alignment.ahk",
			"scripts\warns\buff_warns.ahk",
			"scripts\tracker\buff_tracker.ahk",
			"scripts\stat_monitor\stat_monitor.ahk"
		]
		alt_exclusive := [
			"scripts\alt\alt_macro.ahk"
		]

		if (new_account_type == "Alt") {
			for script in main_exclusive {
				process_manager.stop_script(script)
				if (this.ready_modules.Has(script))
					this.ready_modules.Delete(script)
			}
			this.send_network_command("stopped")
		Sleep(50)
		this.release_lock_pipe()
			importPatterns()

			this.expected_modules := [
				"scripts\scanner\buff_scanner.ahk",
				"scripts\boost_bar\boost_bar.ahk",
				"scripts\alt\alt_macro.ahk",
				"scripts\comms\comms.ahk"
			]

			for script in this.expected_modules {
				if (!process_manager.processes.Has(script)) {
					this.ready_modules[script] := false
					new_pid := process_manager.launch_script(script, [this.MACRO_VERSION, "Alt"])
					if (new_pid > 0 && this.is_running && InStr(script, "alt_macro.ahk")) {
						if (Config.Get("main", "alt_macro_enabled", 0)) {
							st := this.is_paused ? "paused" : "running"
							SetTimer(() => IPC.send_message("ahk_class AutoHotkey ahk_pid " new_pid, 1, Map("action", "set_state", "state", st)), -300)
						}
					}
				}
			}

			process_manager.broadcast_setting("main", "account_type", "Alt")
		} else {
			for script in alt_exclusive {
				process_manager.stop_script(script)
				if (this.ready_modules.Has(script))
					this.ready_modules.Delete(script)
			}

			this.check_main_lock("Main")

			this.expected_modules := [
				"scripts\scanner\buff_scanner.ahk",
				"scripts\home\magnification.ahk",
				"scripts\home\key_alignment.ahk",
				"scripts\boost_bar\boost_bar.ahk",
				"scripts\warns\buff_warns.ahk",
				"scripts\tracker\buff_tracker.ahk",
				"scripts\stat_monitor\stat_monitor.ahk",
				"scripts\comms\comms.ahk"
			]

			for script in this.expected_modules {
				if (!process_manager.processes.Has(script)) {
					this.ready_modules[script] := false
					new_pid := process_manager.launch_script(script, [this.MACRO_VERSION, "Main"])
					if (new_pid > 0 && this.is_running) {
						is_script_enabled := true
						if InStr(script, "stat_monitor.ahk")
							is_script_enabled := Config.Get("main", "stat_monitor_enabled", 0)
						else if InStr(script, "buff_warns.ahk")
							is_script_enabled := Config.Get("main", "warns_enabled", 0)
						else if InStr(script, "buff_tracker.ahk")
							is_script_enabled := Config.Get("main", "tracker_enabled", 0)
						else if InStr(script, "key_alignment.ahk")
							is_script_enabled := Config.Get("main", "key_alignment_enabled", 0)
						else if InStr(script, "magnification.ahk")
							is_script_enabled := Config.Get("main", "magnifier_enabled", 0)

						if (is_script_enabled) {
							st := this.is_paused ? "paused" : "running"
							SetTimer(() => IPC.send_message("ahk_class AutoHotkey ahk_pid " new_pid, 1, Map("action", "set_state", "state", st)), -300)
						}
					}
				}
			}

			process_manager.broadcast_setting("main", "account_type", "Main")
		}
	}

	static smooth_reload() {
		this.restart_modules()

		account_type := Config.Get("main", "account_type", "Main")
		this.check_main_lock(account_type)

		if (IsSet(KairosUI) && KairosUI.Web && KairosUI.Web.Gui) {
			KairosUI.SyncAllSlices()
		} else {
			this.build_ui()
		}
	}
}


kairos_main.init()