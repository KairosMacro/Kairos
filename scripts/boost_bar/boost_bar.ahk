#Requires AutoHotkey v2.0
#SingleInstance Force
#Include "..\..\lib\core\logger.ahk"
#MaxThreads 255
#Warn VarUnset, Off
#NoTrayIcon

SetWorkingDir A_ScriptDir "\..\.."
CoordMode "Mouse", "Screen"
CoordMode "Pixel", "Screen"
SendMode "Event"

if (A_Args.Length = 0) {
	MsgBox "This macro needs to be ran by Kairos, please do not run it directly."
	ExitApp
}

#Include "..\..\lib\core\IPC.ahk"
#Include "..\..\lib\core\roblox.ahk"
#Include "..\..\lib\core\process_manager.ahk"
#Include "..\..\lib\core\Gdip_All.ahk"
#Include "..\..\lib\core\Gdip_ImageSearch.ahk"
#Include "..\..\lib\utils\JSON.ahk"
#Include "..\..\lib\utils\config.ahk"
#Include "..\..\lib\utils\utility.ahk"

config.Load()

if !(pToken := Gdip_Startup()) {
	throw Error("GDI+ failed to start, exiting script.")
}

#Include "..\..\lib\utils\bitmap_manager.ahk"
bm.Init()

TraySetIcon "Assets\Images\Kairos.ico"

class boost_bar {
	static master_pid := ""
	static my_path := "scripts\boost_bar\boost_bar.ahk"
	static current_state := "stopped"
	static startup_timer := 0
	static timer_gui := 0
	static latest_buff_data := Map()
	static latest_network_buff_data := Map()
	static last_network_packet_tick := 0
	static alt_in_field := 0
	static boost_run_allowed := 0
	static last_fire := Map()

	static slot_w := 68
	static slot_h := 36
	static gap := 7
	static width := 537
	static height := 36
	static useless := 0

	static hud_gui := 0
	static hud_hbm := 0
	static hud_hdc := 0
	static hud_obm := 0
	static hud_G := 0
	static hud_w := 537
	static hud_h := 22
	static brush_hud_bg := 0
	static brush_hud_pill := 0

	static color_bg := 0xB31E1E1E
	static color_active := 0xFF4CAF50
	static color_inactive := 0xFFD32F2F

	static brush_bg := 0
	static brush_off := 0
	static brush_on := 0
	static brush_special := 0
	static brush_multi := 0
	static brush_timer := 0
	static brush_busy := 0
	static brush_cd := 0
	static brush_ready := 0
	static brush_fire := 0
	static brush_disc := 0
	static last_queue_announce := Map()
	static last_queue_ready := Map()

	static mode_gui := 0
	static mode_checkboxes := Map()
	static mode_queue_edit := 0

	static cooldowns := Map(
		"scorching_star", { last_not_found: 0, cooldown: 60000, duration: 45000 },
		"scorch_star", { last_not_found: 0, cooldown: 60000, duration: 45000 },
		"pop_star", { last_not_found: 0, cooldown: 60000, duration: 45000 },
		"gummy_star", { last_not_found: 0, cooldown: 60000, duration: 45000 },
		"star_shower", { last_not_found: 0, cooldown: 60000, duration: 45000 },
		"guiding_star", { last_not_found: 0, cooldown: 660000, duration: 600000 },
		"star_saw", { last_not_found: 0, cooldown: 30000, duration: 30000 },
		"x_flame", { last_not_found: 0, cooldown: 20000, duration: 10000 },
		"coconut_combo", { last_not_found: 0, cooldown: 10000, duration: 10000 },
		"combo", { last_not_found: 0, cooldown: 10000, duration: 10000 },
		"inspire_coconut", { last_not_found: 0, cooldown: 10000, duration: 10000 },
		"gummy_morph", { last_not_found: 0, cooldown: 10000, duration: 10000 }
	)

	static settings := Map(
		"main", Map(
			"boost_bar_enabled", 0
			, "account_type", "Main"
			, "alt_macro_enabled", 0
		)
		, "boost_bar", Map(
			"show_when_active", 1
			, "hide_when_running", 0
			, "slot_active_1", 0, "slot_timer_1", 100, "slot_mode_1", "Timer", "slot_queue_id_1", "jellybeans"
			, "slot_active_2", 0, "slot_timer_2", 100, "slot_mode_2", "Timer", "slot_queue_id_2", "jellybeans"
			, "slot_active_3", 0, "slot_timer_3", 100, "slot_mode_3", "Timer", "slot_queue_id_3", "jellybeans"
			, "slot_active_4", 0, "slot_timer_4", 100, "slot_mode_4", "Timer", "slot_queue_id_4", "jellybeans"
			, "slot_active_5", 0, "slot_timer_5", 100, "slot_mode_5", "Timer", "slot_queue_id_5", "jellybeans"
			, "slot_active_6", 0, "slot_timer_6", 100, "slot_mode_6", "Timer", "slot_queue_id_6", "jellybeans"
			, "slot_active_7", 0, "slot_timer_7", 100, "slot_mode_7", "Timer", "slot_queue_id_7", "jellybeans"
		)
	)

	static spam_func := ObjBindMethod(this, "spam_loop")

	static queue_status := Map()
	static queue_client_nonce := ""
	static assigned_queue_client_id := ""
	static queue_identity_error_logged := false
	static comms_status_connected := false
	static main_network_state := ""
	static last_main_running_tick := 0
	static pattern_sync_hold := false
	static queue_grant_results := Map()
	static queue_grant_result_order := []
	static pattern_boost_allowed := 0
	static last_shiftlock_check := 0
	static cached_shiftlock := false

	static available_modes := Map(
		"Network Queue", ""
		, "Network Sync", ""
		, "Main Detection Sync", ""
		, "Require Shift Lock", ""
		, "Require Shiftlock", ""
		, "Require Main Running", ""
		, "Main Started", ""
		, "Pattern Safe Only", ""
		, "Safe in Pattern", ""
		, "Re-Glitter", "glitter"
		, "On Scorch Star", "scorch_star"
		, "Not On Scorch Star", "scorch_star"
		, "Re-Smoothie", "super_smoothie"
		, "On Pop Star", "pop_star"
		, "Not On Pop Star", "pop_star"
		, "On Gummyballer", "gummy_baller"
		, "Not On Gummyballer", "gummy_baller"
		, "On Star Shower", "star_shower"
		, "Not On Star Shower", "star_shower"
		, "On Gummy Star", "gummy_star"
		, "Not On Gummy Star", "gummy_star"
		, "On Gummy Morph", "gummy_morph"
		, "Not On Gummy Morph", "gummy_morph"
		, "On Coconut Combo", "combo"
		, "Not On Coconut Combo", "combo"
		, "On X-Flame", "x_flame"
		, "Not On X-Flame", "x_flame"
	)

	static is_shiftlock_active() {
		now := QPC()
		if (now - this.last_shiftlock_check < 200)
			return this.cached_shiftlock
		this.last_shiftlock_check := now

		win := roblox.get()
		if (!IsObject(win) || !win.is_ok)
			return this.cached_shiftlock := false

		pBMScreen := Gdip_BitmapFromScreen(win.x + 5 "|" win.y + win.h - 54 "|50|50")
		if (!pBMScreen)
			return this.cached_shiftlock := false

		this.cached_shiftlock := (Gdip_ImageSearch(pBMScreen, bm["general", "shiftlock"], , , , , , 2) == 1)
		Gdip_DisposeImage(pBMScreen)
		return this.cached_shiftlock
	}

	static is_alt_client() {
		acct := this.settings["main"].Has("account_type") ? this.settings["main"]["account_type"] : Config.Get("main", "account_type", "Main")
		return (acct != "Main" && (acct == "Alt" || InStr(acct, "Alt")))
	}

	static is_alt_macro_enabled() {
		return this.settings["main"].Has("alt_macro_enabled") ? this.settings["main"]["alt_macro_enabled"] : Config.Get("main", "alt_macro_enabled", 0)
	}

	static is_in_gather_cycle() {
		if (!this.is_alt_client())
			return true
		if (this.is_alt_macro_enabled()) {
			if (!this.alt_in_field || !this.boost_run_allowed)
				return false
		}
		return true
	}

	static is_main_running_connected() {
		if (!this.is_comms_connected())
			return false
		if (this.main_network_state != "running")
			return false
		return (this.last_main_running_tick > 0 && (A_TickCount - this.last_main_running_tick <= 6000))
	}

	static is_slot_gated(slot) {
		if (!this.is_in_gather_cycle())
			return true

		mode_str := this.settings["boost_bar"]["slot_mode_" slot]
		if ((InStr("|" mode_str "|", "|Require Shift Lock|") || InStr("|" mode_str "|", "|Require Shiftlock|")) && !this.is_shiftlock_active())
			return true

		if ((InStr("|" mode_str "|", "|Pattern Safe Only|") || InStr("|" mode_str "|", "|Safe in Pattern|")) && !this.pattern_boost_allowed)
			return true

		if ((InStr("|" mode_str "|", "|Require Main Running|") || InStr("|" mode_str "|", "|Main Started|")) && !this.is_main_running_connected())
			return true

		return false
	}

	static is_slot_passive_satisfied(slot) {
		mode_str := this.settings["boost_bar"]["slot_mode_" slot]
		active_modes := (mode_str == "") ? [] : StrSplit(mode_str, "|")

		has_passive := false
		passive_ok := false

		for _, ui_mode_name in active_modes {
			if (ui_mode_name == "Require Shift Lock" || ui_mode_name == "Require Shiftlock" || ui_mode_name == "Require Main Running" || ui_mode_name == "Main Started" || ui_mode_name == "Pattern Safe Only" || ui_mode_name == "Safe in Pattern" || ui_mode_name == "Network Queue" || ui_mode_name == "Network Sync" || ui_mode_name == "Main Detection Sync" || ui_mode_name == "Timer" || ui_mode_name == "")
				continue

			scanner_key := this.available_modes.Has(ui_mode_name) ? this.available_modes[ui_mode_name] : ""
			if (scanner_key == "")
				continue

			has_passive := true
			buff_info := this.get_standard_data(scanner_key, this.latest_buff_data)
			icon_on_screen := buff_info["is_active"]
			is_star := InStr("|gummy_star|pop_star|scorch_star|scorching_star|star_shower|guiding_star|star_saw|x_flame|coconut_combo|combo|combo_coconut|inspire_coconut|gummy_morph|", "|" scanner_key "|")
			is_trigger_active := false

			if ((InStr("|" mode_str "|", "|Network Sync|") || InStr("|" mode_str "|", "|Main Detection Sync|")) && this.is_comms_connected() && this.is_alt_client()) {
				net_buff := this.get_standard_data(scanner_key, this.latest_network_buff_data)
				if (net_buff.Has("star_active")) {
					is_trigger_active := net_buff["star_active"]
				} else {
					is_trigger_active := net_buff["is_active"]
				}
			} else {
				if (is_star) {
					if (buff_info.Has("star_active")) {
						is_trigger_active := buff_info["star_active"]
					} else if (icon_on_screen) {
						if (this.cooldowns.Has(scanner_key)) {
							this.cooldowns[scanner_key].last_not_found := QPC()
							this.cooldowns[scanner_key].was_building := true
						}
						is_trigger_active := false
					} else if (this.cooldowns.Has(scanner_key)) {
						cooldown_data := this.cooldowns[scanner_key]
						was_b := cooldown_data.HasOwnProp("was_building") ? cooldown_data.was_building : (cooldown_data.last_not_found != 0)
						if (was_b && cooldown_data.last_not_found != 0) {
							elapsed := QPC() - cooldown_data.last_not_found
							if (elapsed <= cooldown_data.duration) {
								is_trigger_active := true
							} else if (elapsed > cooldown_data.cooldown) {
								cooldown_data.last_not_found := 0
								cooldown_data.was_building := false
							}
						}
					}
				} else {
					is_trigger_active := icon_on_screen
				}
			}

			if (InStr(ui_mode_name, "Not On ") && !is_trigger_active) {
				passive_ok := true
				break
			} else if (InStr(ui_mode_name, "On ") && !InStr(ui_mode_name, "Not On ") && is_trigger_active) {
				passive_ok := true
				break
			} else if (InStr(ui_mode_name, "Re-") && !is_trigger_active) {
				passive_ok := true
				break
			}
		}

		if (has_passive && !passive_ok)
			return false
		return true
	}

	static init() {
		if (A_Args.Length > 0) {
			this.master_pid := A_Args[1]
		}

		this.gui_obj := Gui("-Caption +E0x80000 +E0x08000000 +AlwaysOnTop +ToolWindow +OwnDialogs", "Boost Bar")
		this.gui_obj.Show("NA Hide")
		this.hbm := CreateDIBSection(this.width, this.height)
		this.hdc := CreateCompatibleDC()
		this.obm := SelectObject(this.hdc, this.hbm)
		this.G := Gdip_GraphicsFromHDC(this.hdc)
		Gdip_SetSmoothingMode(this.G, 4)

		this.init_brushes()
		this.draw()

		this.hud_gui := Gui("-Caption +E0x80000 +E0x08000000 +AlwaysOnTop +ToolWindow +OwnDialogs", "Main Buffs HUD")
		this.hud_gui.Show("NA Hide")
		this.hud_hbm := CreateDIBSection(this.hud_w, this.hud_h)
		this.hud_hdc := CreateCompatibleDC()
		this.hud_obm := SelectObject(this.hud_hdc, this.hud_hbm)
		this.hud_G := Gdip_GraphicsFromHDC(this.hud_hdc)
		Gdip_SetSmoothingMode(this.hud_G, 4)
		this.draw_hud()

		roblox.start_tracker()

		OnMessage(0x201, ObjBindMethod(this, "on_click"))
		OnMessage(0x204, ObjBindMethod(this, "on_right_click"))

		if (this.master_pid) {
			SetTimer(ObjBindMethod(this, "send_heartbeat"), 2000)
		}

		IPC.init(ObjBindMethod(this, "handle_command"))
		this.startup_timer := ObjBindMethod(this, "request_startup_settings")
		SetTimer(this.startup_timer, 250)
		this.request_startup_settings()
	}

	static request_startup_settings() {
		payload := Map(
			"action", "request_startup_settings",
			"script", this.my_path,
			"pid", ProcessExist()
		)
		IPC.send_message("ahk_pid " this.master_pid, 1, payload)
	}

	static handle_command(data) {
		action := data["action"]

		if (action == "sync_buff_data") {
			this.latest_buff_data := data["data"]
			return
		}
		if (action == "sync_network_buff_data") {
			this.latest_network_buff_data := data["data"]
			this.last_network_packet_tick := A_TickCount
			now := A_TickCount
			if (now - this.last_hud_draw_tick >= 300) {
				this.last_hud_draw_tick := now
				this.draw_hud()
			}
			return
		}

		if (action == "comms_connected_state") {
			this.comms_status_connected := (data.Has("connected") && data["connected"]) ? true : false
			if (!this.comms_status_connected) {
				this.main_network_state := "stopped"
				this.last_main_running_tick := 0
				this.draw()
			}
			return
		}

		if (action == "main_network_state") {
			new_state := data.Has("state") ? String(data["state"]) : "stopped"
			prev_state := this.main_network_state
			this.main_network_state := new_state
			this.last_main_running_tick := (new_state == "running") ? A_TickCount : 0
			if (prev_state != new_state)
				this.draw()
			return
		}

		if (action == "pattern_sync_hold") {
			this.pattern_sync_hold := (data.Has("hold") && data["hold"]) ? true : false
			return
		}

		if (action == "network_boost_fire") {
			this.last_network_packet_tick := A_TickCount
			slot := data["slot"]
			if (this.current_state == "running" && this.settings["main"]["boost_bar_enabled"]) {
				this.handle_network_boost_fire(slot)
			}
			return
		}

		if (action == "queue_identity_assign") {
			nonce := data.Has("target_nonce") ? String(data["target_nonce"]) : ""
			protocol_id := data.Has("protocol_id") ? String(data["protocol_id"]) : ""
			if (nonce != "" && nonce == this.get_queue_client_nonce() && protocol_id != "") {
				this.assigned_queue_client_id := protocol_id
				ack_payload := Map(
					"action", "queue_identity_ack",
					"client_id", protocol_id,
					"display_id", this.get_display_client_id(),
					"client_nonce", nonce,
					"protocol_id", protocol_id
				)
				master := this.master_pid
				SetTimer(() => IPC.send_message("ahk_pid " master, 1, ack_payload), -1)
			}
			return
		}

		if (action == "queue_grant" || action == "queue_sync") {
			this.last_network_packet_tick := A_TickCount
			if (action == "queue_sync")
				return
			grantee := data.Has("grantee") ? data["grantee"] : ""
			slot := data.Has("slot") ? Integer(data["slot"]) : 1
			q_id := data.Has("queue_id") ? data["queue_id"] : ""
			g_id := data.Has("grant_id") ? String(data["grant_id"]) : ""
			my_id := this.get_my_client_id()
			if (grantee != "" && grantee == my_id) {
				SetTimer(() => (
					IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "comms_log", "level", "INFO", "source", "QUEUE", "text", "[" my_id "] Received GRANT for Slot " slot " [" q_id "] -> FIRING NOW")),
					this.execute_queue_fire(slot, q_id, g_id)
				), -1)
			} else if (grantee != "") {
				SetTimer(() => IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "comms_log", "level", "INFO", "source", "QUEUE", "text", "[" my_id "] Grant for " grantee " [" q_id "] -> Ignored (Not me)")), -1)
			}
			return
		}

		if (action == "pattern_boost_gate") {
			if (data.Has("allowed")) {
				this.pattern_boost_allowed := data["allowed"] ? 1 : 0
				if (this.current_state == "running") {
					this.draw()
				}
			}
			return
		}

		if (action == "set_run_allowed" || action == "alt_in_field") {
			val := data.Has("allowed") ? (data["allowed"] ? 1 : 0) : (data.Has("in_field") ? (data["in_field"] ? 1 : 0) : 0)
			this.boost_run_allowed := val
			this.alt_in_field := val
			if (val) {
				loop 7 {
					if (!this.last_fire.Has(A_Index))
						this.last_fire[A_Index] := 0
				}
			}
			if (this.current_state == "running") {
				this.draw()
			}
			return
		}

		if (action == "set_state") {
			if (!data.Has("state"))
				return

			switch data["state"] {
				case "running", "start", "resumed":
					this.start()
				case "stopped", "stop":
					this.stop()
				case "paused":
					this.pause()
				case "toggle":
					(this.current_state == "running") ? this.stop() : this.start()
			}
			return
		}

		if (action == "apply_startup_settings") {
			if (this.HasOwnProp("startup_timer") && this.startup_timer) {
				SetTimer(this.startup_timer, 0)
				this.startup_timer := 0
				SetTimer(ObjBindMethod(this, "follow_window"), 50)
			}

			for section_name, section_data in data["settings"] {
				if (!this.settings.Has(section_name)) {
					this.settings[section_name] := Map()
				}
				for key, val in section_data {
					this.settings[section_name][key] := val
					Config.Set(section_name, key, val)
				}
			}
			if (data.Has("macro_state")) {
				switch data["macro_state"] {
					case "running", "resumed":
						this.start()
					case "paused":
						this.pause()
					case "stopped":
						this.stop()
				}
			}

			this.draw()

			ready_payload := Map(
				"action", "module_ready"
				, "script", this.my_path
				, "pid", ProcessExist()
				, "state", this.current_state
			)
			SetTimer(ObjBindMethod(IPC, "send_message", "ahk_pid " this.master_pid, 1, ready_payload), -1)
			return
		}

		if (action == "update_setting") {
			section := data["section"]
			key := data["key"]
			val := data["value"]

			if (!this.settings.Has(section)) {
				this.settings[section] := Map()
			}
			this.settings[section][key] := val
			Config.Set(section, key, val)
			if (section == "bitmaps" && IsSet(bm) && HasProp(bm, "LoadLayersFromConfig")) {
				bm.LoadLayersFromConfig(key == "active_layers" ? val : "")
			}

			this.draw()
			if (key == "boost_bar_enabled" || key == "hide_when_running" || key == "show_when_active") {
				this.follow_window()
			}
			if (key == "boost_bar_enabled") {
				if (this.current_state == "running" && val) {
					SetTimer(this.spam_func, 5)
				} else if (!val) {
					SetTimer(this.spam_func, 0)
				}
			}
			return
		}

		if (action == "reload_bitmaps") {
			if (IsSet(bm) && HasProp(bm, "LoadLayersFromConfig"))
				bm.LoadLayersFromConfig()
			return
		}

		if (action == "exit") {
			SetTimer(() => (this.cleanup(), ExitApp()), -1)
			return
		}
	}

	static start() {
		if (this.current_state == "running") {
			if (this.settings["main"]["boost_bar_enabled"]) {
				SetTimer(this.spam_func, 5)
			}
			return
		}

		this.current_state := "running"
		loop 7 {
			if !this.last_fire.Has(A_Index)
				this.last_fire[A_Index] := 0
		}
		if (this.settings["main"]["boost_bar_enabled"]) {
			SetTimer(this.spam_func, 5)
		}
		this.draw()
		this.follow_window()
	}

	static stop() {
		if (this.current_state == "stopped")
			return

		this.current_state := "stopped"
		this.boost_run_allowed := 0
		this.alt_in_field := 0
		this.pattern_boost_allowed := 0
		this.last_fire.Clear()
		SetTimer(this.spam_func, 0)
		this.cancel_pending_queues()
		this.draw()
		this.follow_window()
	}

	static pause() {
		if (this.current_state == "paused")
			return

		this.current_state := "paused"
		this.boost_run_allowed := 0
		this.alt_in_field := 0
		this.pattern_boost_allowed := 0
		SetTimer(this.spam_func, 0)
		this.cancel_pending_queues()
		this.draw()
		this.follow_window()
	}

	static cancel_pending_queues() {
		my_id := this.get_my_client_id()
		loop 7 {
			mode_str := this.settings["boost_bar"]["slot_mode_" A_Index]
			if (InStr("|" mode_str "|", "|Network Queue|")) {
				queue_id := this.settings["boost_bar"]["slot_queue_id_" A_Index]
				IPC.send_message("ahk_pid " this.master_pid, 1, Map(
					"action", "queue_announce",
					"queue_id", queue_id,
					"slot", A_Index,
					"ready", 0,
					"client_id", my_id,
					"display_id", this.get_display_client_id(),
					"client_nonce", this.get_queue_client_nonce()
				))
				IPC.send_message("ahk_pid " this.master_pid, 1, Map(
					"action", "queue_cancel",
					"queue_id", queue_id,
					"slot", A_Index,
					"client_id", my_id,
					"display_id", this.get_display_client_id(),
					"client_nonce", this.get_queue_client_nonce()
				))
			}
		}
		this.queue_status.Clear()
		this.last_queue_ready.Clear()
		this.last_queue_announce.Clear()
	}

	static get_my_client_id() {
		if (this.assigned_queue_client_id != "")
			return this.assigned_queue_client_id
		return this.get_display_client_id()
	}

	static get_display_client_id() {
		acct := (this.settings.Has("main") && this.settings["main"].Has("account_type")) ? this.settings["main"]["account_type"] : Config.Get("main", "account_type", "Main")
		if (acct == "Main")
			return "Main"

		alt_num := Config.Get("alt", "alt_number", 1)
		cid := (this.settings.Has("main") && this.settings["main"].Has("client_id")) ? this.settings["main"]["client_id"] : Config.Get("main", "client_id", "")
		if (cid != "" && cid != "Main") {
			if (cid == "Alt_1" && alt_num > 1)
				return "Alt_" alt_num
			return cid
		}

		comm_id := (this.settings.Has("communicator") && this.settings["communicator"].Has("alt_id")) ? this.settings["communicator"]["alt_id"] : Config.Get("communicator", "alt_id", "")
		if (comm_id != "" && comm_id != "Main") {
			if (comm_id == "Alt_1" && alt_num > 1)
				return "Alt_" alt_num
			return comm_id
		}

		return "Alt_" alt_num
	}

	static get_queue_client_nonce() {
		if (this.get_display_client_id() == "Main")
			return ""
		if (this.queue_client_nonce == "") {
			this.queue_client_nonce := GenerateGuid()
			if (this.queue_client_nonce == "" && !this.queue_identity_error_logged) {
				this.queue_identity_error_logged := true
				IPC.send_message("ahk_pid " this.master_pid, 1, Map(
					"action", "comms_log",
					"level", "ERROR",
					"source", "QUEUE",
					"text", "Could not generate a connection nonce; this Alt will use its legacy queue identity."
				))
			}
		}
		return this.queue_client_nonce
	}

	static send_queue_result(action, slot, queue_id, grant_id := "", reason := "") {
		my_id := this.get_my_client_id()
		payload := Map(
			"action", action,
			"queue_id", queue_id,
			"slot", slot,
			"client_id", my_id,
			"display_id", this.get_display_client_id(),
			"client_nonce", this.get_queue_client_nonce(),
			"grant_id", grant_id
		)
		if (action == "queue_busy") {
			payload["ready"] := 0
			payload["state"] := "busy"
			payload["interval"] := this.settings["boost_bar"]["slot_timer_" slot]
			if (reason != "")
				payload["reason"] := reason
		}

		if (grant_id != "") {
			if (!this.queue_grant_results.Has(grant_id)) {
				this.queue_grant_result_order.Push(grant_id)
				if (this.queue_grant_result_order.Length > 64) {
					expired_id := this.queue_grant_result_order.RemoveAt(1)
					this.queue_grant_results.Delete(expired_id)
				}
			}
			this.queue_grant_results[grant_id] := payload
		}
		IPC.send_message("ahk_pid " this.master_pid, 1, payload)
	}

	static execute_queue_fire(slot, queue_id := "", grant_id := "") {
		now := A_TickCount
		if (grant_id != "" && this.queue_grant_results.Has(grant_id)) {
			IPC.send_message("ahk_pid " this.master_pid, 1, this.queue_grant_results[grant_id])
			return
		}

		min_cd := Min(1500, Max(50, Integer(this.settings["boost_bar"]["slot_timer_" slot])))
		if (this.last_fire.Has(slot) && (now - this.last_fire[slot] < min_cd)) {
			this.send_queue_result("queue_busy", slot, queue_id, grant_id, "cooldown")
			return
		}

		if (this.is_slot_gated(slot)) {
			q_id := (queue_id != "") ? queue_id : this.settings["boost_bar"]["slot_queue_id_" slot]
			IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "comms_log", "level", "WARN", "source", "QUEUE", "text", "[" this.get_my_client_id() "] Gated/Busy on Slot " slot " [" q_id "] -> Sending queue_busy failover"))
			this.send_queue_result("queue_busy", slot, q_id, grant_id, "gated")
			return
		}

		Send("{Blind}{" slot "}")
		this.last_fire[slot] := A_TickCount
		this.queue_status[slot] := "fire"
		this.draw()

		q_id := (queue_id != "") ? queue_id : this.settings["boost_bar"]["slot_queue_id_" slot]
		IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "comms_log", "level", "INFO", "source", "QUEUE", "text", "[" this.get_my_client_id() "] Fired hotkey {" slot "} for [" q_id "] -> Sending queue_confirm"))
		this.send_queue_result("queue_confirm", slot, q_id, grant_id)

		slot_delay := this.settings["boost_bar"].Has("slot_timer_" slot) ? Integer(this.settings["boost_bar"]["slot_timer_" slot]) : 1000
		fire_flash_ms := Min(250, Max(80, slot_delay // 4))
		SetTimer(() => (this.queue_status[slot] := "cd", this.draw()), -fire_flash_ms)
	}

	static cleanup() {
		this.stop()
		this.dispose_brushes()
		SelectObject(this.hdc, this.obm)
		DeleteObject(this.hbm)
		DeleteDC(this.hdc)
		Gdip_DeleteGraphics(this.G)
		this.gui_obj.Destroy()

		if (this.hud_gui) {
			SelectObject(this.hud_hdc, this.hud_obm)
			DeleteObject(this.hud_hbm)
			DeleteDC(this.hud_hdc)
			Gdip_DeleteGraphics(this.hud_G)
			this.hud_gui.Destroy()
		}
	}

	static get_standard_data(buff_name, std_data) {
		if (!std_data.Has("passives"))
			return Map("is_active", false, "stacks", 0)

		if (std_data["passives"].Has(buff_name)) {
			p_val := std_data["passives"][buff_name]
			act := p_val.Has("star_active") ? p_val["star_active"] : p_val["is_active"]
			stk := p_val.Has("stacks") ? p_val["stacks"] : 0
			res := Map("is_active", act, "stacks", stk)
			if (p_val.Has("star_active"))
				res["star_active"] := p_val["star_active"]
			return res
		}
		if (std_data["buffs"].Has(buff_name))
			return std_data["buffs"][buff_name]
		if (buff_name == "gummystar" && std_data["custom"].Has("gummy_pity")) {
			val := std_data["custom"]["gummy_pity"]
			return Map("is_active", val["is_active"], "stacks", val["pity_count"])
		}
		if (buff_name == "glitter" && std_data["field_boosts"].Has("glitter"))
			return std_data["field_boosts"]["glitter"]

		return Map("is_active", false, "stacks", 0)
	}

	static follow_window() {
		try {
			win := Roblox.Get()
			if (IsObject(win) && win.is_ok) {
				target_x := win.x + (win.w // 2) - 261
				target_y := win.y + win.h - 182
				is_hidden_running := this.settings["boost_bar"].Has("hide_when_running") ? this.settings["boost_bar"]["hide_when_running"] : 0
				show_when_active := this.settings["boost_bar"].Has("show_when_active") ? this.settings["boost_bar"]["show_when_active"] : 1
				is_focused := roblox.is_focused() || IsObject(this.mode_gui) || IsObject(this.timer_gui)
				should_show := this.settings["main"]["boost_bar_enabled"] && (this.current_state != "running" || (this.current_state == "running" && !is_hidden_running)) && (!show_when_active || is_focused)
				if (should_show) {
					this.gui_obj.Show("NA x" target_x " y" target_y " w" this.width " h" this.height)
					comms_enabled := this.is_comms_connected()
					if (this.hud_gui) {
						if (comms_enabled && this.latest_network_buff_data.Count > 0) {
							hud_y := target_y - this.hud_h - 4
							this.hud_gui.Show("NA x" target_x " y" hud_y " w" this.hud_w " h" this.hud_h)
						} else {
							this.hud_gui.Hide()
						}
					}
				} else {
					this.gui_obj.Hide()
					if (this.hud_gui)
						this.hud_gui.Hide()
				}
			} else {
				this.gui_obj.Hide()
				if (this.hud_gui)
					this.hud_gui.Hide()
			}
		}
	}

	static last_hud_draw_tick := 0

	static short_buff_name(name) {
		name_lower := StrLower(name)
		short_map := Map(
			"super_smoothie", "smoothie",
			"supersmoothie", "smoothie",
			"super smoothie", "smoothie",
			"smoothie", "smoothie",
			"scorch_star", "Scorch",
			"x_flame", "x-flame",
			"pop_star", "Pop",
			"star_shower", "Shower",
			"gummy_star", "Gummy",
			"gummy_morph", "gum morph",
			"gummy_baller", "baller",
			"coconut_combo", "coco combo",
			"combo", "coco combo",
			"combo_buff", "combo buff",
			"glitter", "glitter",
			"precise", "Precise"
		)
		return short_map.Has(name_lower) ? short_map[name_lower] : (StrLen(name) > 8 ? SubStr(name, 1, 7) "." : name)
	}

	static draw_hud(*) {
		if (!this.hud_G)
			return

		Gdip_GraphicsClear(this.hud_G)
		Gdip_FillRoundedRectangle(this.hud_G, this.brush_hud_bg, 0, 0, this.hud_w, this.hud_h, 4)

		opt_lbl := "x8 y3 w85 h16 vCenter cFF888888 s8 Bold"
		Gdip_TextToGraphics(this.hud_G, "[MAIN BUFFS]", opt_lbl, "Segoe UI")

		active_pills := []
		b_data := this.latest_network_buff_data
		static ignored_hud_aliases := Map(
			"scorch", 1, "scorching_star", 1, "popstar", 1, "pop", 1, "shower", 1,
			"x-flame", 1, "gummymorph", 1, "morph", 1, "gummystar", 1, "guiding", 1,
			"gummyballer", 1, "baller", 1, "gummyballer_combo", 1, "gummy_baller_combo", 1,
			"combo_coconut", 1, "coconut_haste", 1, "supersmoothie", 1, "precision", 1
		)

		if (b_data.Has("passives") && IsObject(b_data["passives"])) {
			for name, item in b_data["passives"] {
				if (ignored_hud_aliases.Has(name))
					continue
				is_act := item.Has("star_active") ? item["star_active"] : (item.Has("is_active") && item["is_active"])
				if (is_act) {
					st := (item.Has("stacks") && item["stacks"] > 0) ? " x" item["stacks"] : ""
					active_pills.Push(this.short_buff_name(name) st)
				}
			}
		}
		if (b_data.Has("buffs") && IsObject(b_data["buffs"])) {
			for name, item in b_data["buffs"] {
				if (ignored_hud_aliases.Has(name))
					continue
				is_act := item.Has("star_active") ? item["star_active"] : (item.Has("is_active") && item["is_active"])
				if (is_act) {
					tl := item.Has("time_left") && item["time_left"] != "" ? " " item["time_left"] : ""
					active_pills.Push(this.short_buff_name(name) tl)
				}
			}
		}
		if (b_data.Has("field_boosts") && IsObject(b_data["field_boosts"])) {
			for name, item in b_data["field_boosts"] {
				is_act := item.Has("star_active") ? item["star_active"] : (item.Has("is_active") && item["is_active"])
				if (is_act) {
					mul := (item.Has("multiplier") && item["multiplier"] != "0") ? " x" item["multiplier"] : ""
					active_pills.Push(this.short_buff_name(name) mul)
				}
			}
		}

		if (this.latest_network_buff_data.Count == 0) {
			opt_empty := "x100 y3 w420 h16 vCenter cFF777777 s8"
			Gdip_TextToGraphics(this.hud_G, "Waiting for Main buff sync...", opt_empty, "Segoe UI")
		} else if (active_pills.Length == 0) {
			opt_empty := "x100 y3 w420 h16 vCenter cFF777777 s8"
			Gdip_TextToGraphics(this.hud_G, "No active buffs from Main", opt_empty, "Segoe UI")
		} else {
			pill_x := 100
			max_x := this.hud_w - 8
			for idx, pill_text in active_pills {
				pill_w := (StrLen(pill_text) * 6) + 12

				if (pill_x + pill_w > max_x) {
					remaining := active_pills.Length - idx + 1
					more_text := "+" remaining " more"
					more_w := (StrLen(more_text) * 6) + 10
					if (pill_x + more_w <= max_x) {
						Gdip_FillRoundedRectangle(this.hud_G, this.brush_hud_pill, pill_x, 2, more_w, 18, 3)
						opt_more := "x" pill_x " y3 w" more_w " h16 Center vCenter cFFAAAAAA s7 Bold"
						Gdip_TextToGraphics(this.hud_G, more_text, opt_more, "Segoe UI")
					}
					break
				}

				Gdip_FillRoundedRectangle(this.hud_G, this.brush_hud_pill, pill_x, 2, pill_w, 18, 3)
				opt_pill := "x" pill_x " y3 w" pill_w " h16 Center vCenter cFF4CAF50 s7 Bold"
				Gdip_TextToGraphics(this.hud_G, pill_text, opt_pill, "Segoe UI")
				pill_x += pill_w + 5
			}
		}

		UpdateLayeredWindow(this.hud_gui.hwnd, this.hud_hdc, , , this.hud_w, this.hud_h)
	}

	static abbreviate_mode(mode_name) {
		t_name := Trim(mode_name)
		static abbrevs := Map(
			"network queue", "Ntw Queue",
			"on gummy star", "On Gmy Star",
			"on star shower", "On Shower",
			"on gummyballer", "On Baller",
			"on gummy morph", "On Gmy Morph",
			"not on gummy morph", "Not Gmy",
			"on coconut combo", "On Combo",
			"on scorch star", "On Scorch",
			"on pop star", "On Pop",
			"re-smoothie", "Smoothie",
			"re-glitter", "Glitter",
			"on x-flame", "X-Flame",
			"network sync", "Ntw Sync",
			"main detection sync", "Det Sync",
			"pattern safe only", "Pat Safe",
			"safe in pattern", "Pat Safe",
			"require shift lock", "Shift Lock",
			"require shiftlock", "Shift Lock",
			"require main running", "Main Run",
			"main started", "Main Run",
			"not on scorch star", "Not Scorch",
			"not on pop star", "Not Pop",
			"not on gummy star", "Not Gmy Star",
			"not on star shower", "Not Shower",
			"not on gummyballer", "Not Baller",
			"not on coconut combo", "Not Combo",
			"not on x-flame", "Not X-Flame",
			"timer", "Timer"
		)
		key := StrLower(t_name)
		return abbrevs.Has(key) ? abbrevs[key] : t_name
	}

	static draw(*) {
		Gdip_GraphicsClear(this.G)

		Gdip_FillRoundedRectangle(this.G, this.brush_bg, 0, 0, this.width, this.height, 5)

		c_accent := (this.current_state == "running") ? this.color_active : this.color_inactive
		c_ind := Gdip_BrushCreateSolid(c_accent)
		Gdip_FillRoundedRectangle(this.G, c_ind, 5, 5, 5, this.height - 10, 2)
		Gdip_DeleteBrush(c_ind)

		start_x := 15

		loop 7 {
			idx := A_Index
			is_active := this.settings["boost_bar"]["slot_active_" idx]
			mode_str := this.settings["boost_bar"]["slot_mode_" idx]
			timer_val := this.settings["boost_bar"]["slot_timer_" idx]
			raw_modes := (mode_str == "") ? [] : StrSplit(mode_str, "|")
			active_modes := []
			for _, m in raw_modes {
				trimmed := Trim(m)
				if (trimmed != "" && trimmed != "Timer")
					active_modes.Push(trimmed)
			}

			x := start_x + (idx - 1) * (this.slot_w + this.gap)
			y := 2

			has_net_queue := InStr("|" mode_str "|", "|Network Queue|")
			has_net_sync := InStr("|" mode_str "|", "|Network Sync|") || InStr("|" mode_str "|", "|Main Detection Sync|")
			has_req_main := InStr("|" mode_str "|", "|Require Main Running|") || InStr("|" mode_str "|", "|Main Started|")

			if (!is_active) {
				btn_color := this.brush_off
				display_text := "Off"
			} else if ((has_net_queue || has_net_sync) && !this.is_comms_connected()) {
				btn_color := this.brush_disc
				display_text := "DISC"
			} else if (has_req_main && !this.is_main_running_connected()) {
				btn_color := this.brush_disc
				display_text := !this.is_comms_connected() ? "DISC" : "WAIT"
			} else if (has_net_queue && this.current_state == "running") {
				q_stat := this.queue_status.Has(idx) ? this.queue_status[idx] : "ready"
				switch q_stat {
					case "fire", "firing":
						btn_color := this.brush_fire
						display_text := "FIRE"
					case "cd", "cool", "cooldown":
						btn_color := this.brush_cd
						display_text := "CD"
					case "busy", "gate", "gated":
						btn_color := this.brush_busy
						display_text := "BUSY"
					default:
						btn_color := this.brush_ready
						display_text := "READY"
				}
			} else {
				if (active_modes.Length > 1) {
					btn_color := this.brush_multi
					display_text := "Multi"
				} else if (active_modes.Length == 1 && active_modes[1] != "" && active_modes[1] != "Timer") {
					display_text := this.abbreviate_mode(active_modes[1])
					btn_color := this.brush_special
				} else {
					btn_color := this.brush_on
					display_text := "Timer"
				}
			}

			Gdip_FillRoundedRectangle(this.G, btn_color, x, y, this.slot_w, 16, 3)
			font_size := (StrLen(display_text) >= 11) ? "s7" : (StrLen(display_text) >= 8) ? "s8" : "s9"
			options := "x" x " y" y + 1 " w" this.slot_w " h16 Center vCenter cFFFFFFFF NoWrap " font_size " Bold"
			Gdip_TextToGraphics(this.G, display_text, options, "Segoe UI")

			Gdip_FillRoundedRectangle(this.G, this.brush_timer, x, y + 18, this.slot_w, 14, 3)
			options := "x" x " y" y + 18 " w" this.slot_w " h14 Center vCenter cFFFFFFFF s10"
			Gdip_TextToGraphics(this.G, String(timer_val), options, "Segoe UI")
		}

		UpdateLayeredWindow(this.gui_obj.hwnd, this.hdc, , , this.width, this.height)
	}

	static on_click(wParam, lParam, msg, hwnd) {
		if (hwnd != this.gui_obj.hwnd) {
			return
		}
		x := lParam & 0xFFFF
		y := lParam >> 16
		this.handle_click(x, y, "Left")
	}

	static on_right_click(wParam, lParam, msg, hwnd) {
		if (hwnd != this.gui_obj.hwnd) {
			return
		}
		x := lParam & 0xFFFF
		y := lParam >> 16
		this.handle_click(x, y, "Right")
	}

	static handle_click(x, y, click_type) {
		start_x := 15

		loop 7 {
			slot_x := start_x + (A_Index - 1) * (this.slot_w + this.gap)

			if (x < slot_x || x > slot_x + this.slot_w)
				continue

			if (y <= 18) {
				if (click_type == "Right") {
					this.open_mode_menu(A_Index)
					return
				}

				try WinActivate("ahk_id " WinExist("Roblox ahk_exe RobloxPlayerBeta.exe"))
				this.toggle_slot(A_Index)
				return
			}

			if (y > 18 && y < 34) {
				this.open_edit(A_Index, slot_x, 20)
				return
			}
		}
	}

	static toggle_slot(idx) {
		curr := this.settings["boost_bar"]["slot_active_" idx]
		new_val := !curr
		this.settings["boost_bar"]["slot_active_" idx] := new_val
		if (new_val)
			this.last_fire[idx] := A_TickCount
		else if this.last_fire.Has(idx)
			this.last_fire.Delete(idx)
		this.save_settings_to_master("boost_bar", "slot_active_" idx, new_val)
		this.draw()
	}

	static open_mode_menu(idx) {
		if (this.mode_gui) {
			this.close_mode_menu()
		}

		this.mode_gui := Gui("-Caption +AlwaysOnTop +ToolWindow +Border", "Slot " idx " Modes")
		this.mode_gui.BackColor := "1E1E1E"
		this.mode_gui.SetFont("s9 cWhite", "Segoe UI")
		this.mode_gui.OnEvent("Escape", (*) => this.close_mode_menu())

		this.mode_checkboxes.Clear()

		current_str := this.settings["boost_bar"]["slot_mode_" idx]
		has_mode(name) => (InStr("|" current_str "|", "|" name "|") > 0)
		is_main := (Config.Get("main", "account_type", "Main") == "Main")

		menu_modes := [
			"Network Queue",
			"Not On Coconut Combo",
			"Not On Gummy Morph",
			"Not On Gummy Star",
			"Not On Gummyballer",
			"Not On Pop Star",
			"Not On Scorch Star",
			"Not On Star Shower",
			"Not On X-Flame",
			"On Coconut Combo",
			"On Gummy Morph",
			"On Gummy Star",
			"On Gummyballer",
			"On Pop Star",
			"On Scorch Star",
			"On Star Shower",
			"On X-Flame",
			"Re-Glitter",
			"Re-Smoothie"
		]

		if (!is_main) {
			menu_modes.Push("Main Detection Sync")
			menu_modes.Push("Require Shiftlock")
			menu_modes.Push("Require Main Running")
			menu_modes.Push("Safe in Pattern")
		}

		y_pos := 15
		for mode_name in menu_modes {
			display_label := this.abbreviate_mode(mode_name)
			cb := this.mode_gui.Add("CheckBox", "x15 y" y_pos " w140 h20 Checked" (has_mode(mode_name) ? 1 : 0), display_label)
			cb.OnEvent("Click", ObjBindMethod(this, "toggle_mode", idx, mode_name))
			this.mode_checkboxes[cb.hwnd] := { ctrl: cb, mode: mode_name }
			y_pos += 25

			if (mode_name == "Network Queue") {
				queue_id := this.settings["boost_bar"]["slot_queue_id_" idx]
				ed := this.mode_gui.Add("Edit", "x35 y" (y_pos - 5) " w100 h18 cWhite Background2A2A2A", queue_id)
				ed.OnEvent("Change", ObjBindMethod(this, "save_queue_id", idx))
				this.mode_queue_edit := ed
				y_pos += 20
			}
		}

		y_pos += 5
		btn_copy := this.mode_gui.Add("Button", "x15 y" y_pos " w68 h22", "Copy")
		btn_copy.OnEvent("Click", (*) => this.copy_slot(idx))

		btn_paste := this.mode_gui.Add("Button", "x87 y" y_pos " w68 h22", "Paste")
		btn_paste.OnEvent("Click", (*) => this.paste_slot(idx))
		y_pos += 26

		WinSetTransparent(230, this.mode_gui.hwnd)

		WinGetPos(&wx, &wy, &ww, &wh, "ahk_id " this.gui_obj.hwnd)
		menu_w := 170
		menu_h := y_pos + 10
		start_x := 15

		slot_x := wx + start_x + (idx - 1) * (this.slot_w + this.gap)
		final_x := slot_x - (menu_w // 2) + (this.slot_w // 2)
		final_y := wy - menu_h - 10

		this.mode_gui.Show("x" final_x " y" final_y)

		SetTimer(ObjBindMethod(this, "check_menu_focus"), 100)
	}

	static toggle_mode(idx, mode_name, ctrl, *) {
		is_checked := ctrl.Value
		current_str := this.settings["boost_bar"]["slot_mode_" idx]
		current_list := current_str == "" ? [] : StrSplit(current_str, "|")

		new_list := []

		opposite_map := Map(
			"On Scorch Star", "Not On Scorch Star", "Not On Scorch Star", "On Scorch Star",
			"On Pop Star", "Not On Pop Star", "Not On Pop Star", "On Pop Star",
			"On Gummy Star", "Not On Gummy Star", "Not On Gummy Star", "On Gummy Star",
			"On Star Shower", "Not On Star Shower", "Not On Star Shower", "On Star Shower",
			"On X-Flame", "Not On X-Flame", "Not On X-Flame", "On X-Flame",
			"On Coconut Combo", "Not On Coconut Combo", "Not On Coconut Combo", "On Coconut Combo",
			"On Gummyballer", "Not On Gummyballer", "Not On Gummyballer", "On Gummyballer",
			"On Gummy Morph", "Not On Gummy Morph", "Not On Gummy Morph", "On Gummy Morph"
		)

		for item in current_list {
			t_item := Trim(item)
			if (t_item != mode_name && t_item != "" && t_item != "Timer") {
				if !(is_checked && opposite_map.Has(mode_name) && opposite_map[mode_name] == t_item)
					new_list.Push(t_item)
			}
		}

		if (is_checked) {
			new_list.Push(mode_name)
		}

		new_str := ""
		for item in new_list {
			new_str .= (A_Index > 1 ? "|" : "") item
		}

		if (new_str == "") {
			new_str := "Timer"
		}

		this.settings["boost_bar"]["slot_mode_" idx] := new_str
		this.save_settings_to_master("boost_bar", "slot_mode_" idx, new_str)
		this.draw()

		if (this.mode_gui) {
			for hwnd, item in this.mode_checkboxes {
				item.ctrl.Value := (InStr("|" new_str "|", "|" item.mode "|") > 0)
			}
		}
	}

	static save_queue_id(idx, ctrl, *) {
		new_id := ctrl.Value
		if (new_id == "") {
			new_id := "jellybeans"
		}
		this.settings["boost_bar"]["slot_queue_id_" idx] := new_id
		this.settings["boost_bar"]["slot_network_handle_" idx] := new_id
		this.save_settings_to_master("boost_bar", "slot_queue_id_" idx, new_id)
		this.save_settings_to_master("boost_bar", "slot_network_handle_" idx, new_id)
	}

	static check_menu_focus() {
		if (this.mode_gui) {
			if (!WinActive("ahk_id " this.mode_gui.hwnd)) {
				this.close_mode_menu()
			}
		} else {
			SetTimer(ObjBindMethod(this, "check_menu_focus"), 0)
		}
	}

	static close_mode_menu() {
		if (this.mode_gui) {
			try this.mode_gui.Destroy()
			this.mode_gui := 0
			this.mode_checkboxes.Clear()
			this.mode_queue_edit := 0
		}
		SetTimer(ObjBindMethod(this, "check_menu_focus"), 0)
	}

	static copy_slot(idx) {
		if (idx < 1 || idx > 7)
			return

		t_val := this.settings["boost_bar"]["slot_timer_" idx]
		payload := Map(
			"type", "boost_slot",
			"version", 1,
			"slot", idx,
			"active", this.settings["boost_bar"]["slot_active_" idx] ? 1 : 0,
			"timer", (IsInteger(t_val) || IsNumber(t_val)) ? Integer(t_val) : 100,
			"mode", String(this.settings["boost_bar"]["slot_mode_" idx]),
			"queue_id", String(this.settings["boost_bar"]["slot_queue_id_" idx])
		)
		A_Clipboard := JSON.stringify(payload)
		ToolTip("Slot " idx " copied to clipboard!")
		SetTimer(() => ToolTip(), -1500)
	}

	static sanitize_modes_for_account(mode_str, account_type) {
		if (mode_str == "" || mode_str == "Timer")
			return "Timer"
		modes := StrSplit(mode_str, "|")
		clean_modes := []
		for m in modes {
			m := Trim(m)
			if (m == "" || m == "Timer")
				continue
			if (account_type == "Main") {
				if (m == "Network Sync" || m == "Main Detection Sync" || m == "Pattern Safe Only" || m == "Safe in Pattern" || m == "Require Shift Lock" || m == "Require Shiftlock" || m == "Require Main Running" || m == "Main Started")
					continue
			}
			clean_modes.Push(m)
		}
		if (clean_modes.Length == 0)
			return "Timer"
		res := ""
		for idx, m in clean_modes {
			res .= (idx > 1 ? "|" : "") m
		}
		return res
	}

	static paste_slot(idx) {
		if (idx < 1 || idx > 7)
			return

		raw := Trim(A_Clipboard)
		if (raw == "" || SubStr(raw, 1, 1) != "{") {
			ToolTip("Clipboard does not contain valid Boost Bar slot settings!")
			SetTimer(() => ToolTip(), -2000)
			return
		}

		try {
			parsed := JSON.parse(raw)
			slot_data := 0
			p_type := parsed.Has("type") ? parsed["type"] : (parsed.Has("kairos_schema") ? parsed["kairos_schema"] : "")

			if (p_type == "boost_slot" || p_type == "kairos_boost_slot" || (!parsed.Has("slots") && parsed.Has("timer"))) {
				slot_data := parsed
			} else if ((p_type == "boost_bar" || p_type == "kairos_boost_bar" || parsed.Has("slots")) && parsed.Has("slots")) {
				slot_str := String(idx)
				if (parsed["slots"].Has(slot_str)) {
					slot_data := parsed["slots"][slot_str]
				} else {
					for _, s_data in parsed["slots"] {
						slot_data := s_data
						break
					}
				}
			}

			if (!slot_data) {
				ToolTip("No valid slot payload found in clipboard.")
				SetTimer(() => ToolTip(), -2000)
				return
			}

			if (slot_data.Has("active")) {
				val := slot_data["active"] ? 1 : 0
				this.settings["boost_bar"]["slot_active_" idx] := val
				this.save_settings_to_master("boost_bar", "slot_active_" idx, val)
			}
			if (slot_data.Has("timer")) {
				val := Integer(slot_data["timer"])
				this.settings["boost_bar"]["slot_timer_" idx] := val
				this.save_settings_to_master("boost_bar", "slot_timer_" idx, val)
			}
			if (slot_data.Has("mode")) {
				val := this.sanitize_modes_for_account(slot_data["mode"], Config.Get("main", "account_type", "Main"))
				this.settings["boost_bar"]["slot_mode_" idx] := val
				this.save_settings_to_master("boost_bar", "slot_mode_" idx, val)
			}
			if (slot_data.Has("queue_id")) {
				val := slot_data["queue_id"]
				this.settings["boost_bar"]["slot_queue_id_" idx] := val
				this.save_settings_to_master("boost_bar", "slot_queue_id_" idx, val)
			}

			this.draw()
			if (this.mode_gui) {
				current_str := this.settings["boost_bar"]["slot_mode_" idx]
				for hwnd, item in this.mode_checkboxes {
					item.ctrl.Value := (InStr("|" current_str "|", "|" item.mode "|") > 0)
				}
				if (this.mode_queue_edit && slot_data.Has("queue_id")) {
					this.mode_queue_edit.Value := this.settings["boost_bar"]["slot_queue_id_" idx]
				}
			}
			ToolTip("Slot " idx " settings pasted successfully!")
			SetTimer(() => ToolTip(), -1500)
		} catch as err {
			ToolTip("Error pasting slot: " err.Message)
			SetTimer(() => ToolTip(), -2000)
		}
	}

	static open_edit(idx, x, y) {
		this.timer_gui := Gui("-Caption +Owner" this.gui_obj.hwnd)
		temp_gui := this.timer_gui
		temp_gui.SetFont("s10", "Segoe UI")
		WinGetPos(&wx, &wy, &ww, &wh, "ahk_id " this.gui_obj.hwnd)

		screen_x := wx + x
		screen_y := wy + y
		current_val := this.settings["boost_bar"]["slot_timer_" idx]

		ed := temp_gui.Add("Edit", "w" this.slot_w " h18 Center Number", current_val)

		submit_edit(*) {
			try {
				new_timer := Integer(ed.Value)
				this.settings["boost_bar"]["slot_timer_" idx] := new_timer
				this.save_settings_to_master("boost_bar", "slot_timer_" idx, new_timer)
			}
			this.timer_gui := 0
			temp_gui.Destroy()
			this.draw()
		}

		ed.OnEvent("LoseFocus", submit_edit)
		temp_gui.OnEvent("Escape", (*) => (this.timer_gui := 0, temp_gui.Destroy()))
		HotIfWinActive("ahk_id " temp_gui.hwnd)
		Hotkey("Enter", submit_edit, "On")
		HotIf

		temp_gui.Show("x" screen_x " y" screen_y " NoActivate")
		ed.Focus()
		Send("^a")
	}

	static spam_loop(*) {
		if (this.current_state != "running" || !this.settings["main"]["boost_bar_enabled"] || this.pattern_sync_hold) {
			return
		}

		now := A_TickCount

		loop 7 {
			idx := A_Index
			if (!this.settings["boost_bar"]["slot_active_" idx]) {
				if (this.last_fire.Has(idx)) {
					this.last_fire.Delete(idx)
				}
				if (this.queue_status.Has(idx)) {
					this.queue_status.Delete(idx)
				}
				continue
			}

			mode_str := this.settings["boost_bar"]["slot_mode_" idx]
			raw_modes := (mode_str == "") ? [] : StrSplit(mode_str, "|")
			active_modes := []
			for _, m in raw_modes {
				trimmed := Trim(m)
				if (trimmed != "" && trimmed != "Timer")
					active_modes.Push(trimmed)
			}

			has_network_queue := false
			has_network_sync := false
			has_other_modes := false

			for _, ui_mode_name in active_modes {
				if (ui_mode_name == "Require Shift Lock" || ui_mode_name == "Require Shiftlock" || ui_mode_name == "Require Main Running" || ui_mode_name == "Main Started" || ui_mode_name == "Pattern Safe Only" || ui_mode_name == "Safe in Pattern") {
					continue
				}
				if (ui_mode_name == "Network Queue") {
					has_network_queue := true
					continue
				}
				if (ui_mode_name == "Network Sync" || ui_mode_name == "Main Detection Sync") {
					has_network_sync := true
					continue
				}
			}

			is_gated := this.is_slot_gated(idx)

			has_valid_condition := false
			has_trigger_mode := false

			for _, ui_mode_name in active_modes {
				if (ui_mode_name == "Require Shift Lock" || ui_mode_name == "Require Shiftlock" || ui_mode_name == "Require Main Running" || ui_mode_name == "Main Started" || ui_mode_name == "Pattern Safe Only" || ui_mode_name == "Safe in Pattern" || ui_mode_name == "Network Queue")
					continue
				if (ui_mode_name == "Timer" || ui_mode_name == "")
					continue
				if (ui_mode_name == "Network Sync" || ui_mode_name == "Main Detection Sync")
					continue

				has_trigger_mode := true

				scanner_key := this.available_modes.Has(ui_mode_name) ? this.available_modes[ui_mode_name] : ""
				try {
					if (scanner_key != "") {
						buff_info := this.get_standard_data(scanner_key, this.latest_buff_data)
						icon_on_screen := buff_info["is_active"]
						is_star := InStr("|gummy_star|pop_star|scorch_star|scorching_star|star_shower|guiding_star|star_saw|x_flame|coconut_combo|combo|combo_coconut|inspire_coconut|gummy_morph|", "|" scanner_key "|")
						is_trigger_active := false

						if (has_network_sync && this.is_comms_connected() && this.is_alt_client()) {
							net_buff := this.get_standard_data(scanner_key, this.latest_network_buff_data)
							if (net_buff.Has("star_active")) {
								is_trigger_active := net_buff["star_active"]
							} else {
								is_trigger_active := net_buff["is_active"]
							}
						} else {
							if (is_star) {
								if (buff_info.Has("star_active")) {
									is_trigger_active := buff_info["star_active"]
								} else if (icon_on_screen) {
									if (this.cooldowns.Has(scanner_key)) {
										this.cooldowns[scanner_key].last_not_found := QPC()
										this.cooldowns[scanner_key].was_building := true
									}
									is_trigger_active := false
								} else if (this.cooldowns.Has(scanner_key)) {
									cooldown_data := this.cooldowns[scanner_key]
									was_b := cooldown_data.HasOwnProp("was_building") ? cooldown_data.was_building : (cooldown_data.last_not_found != 0)
									if (was_b && cooldown_data.last_not_found != 0) {
										elapsed := QPC() - cooldown_data.last_not_found
										if (elapsed <= cooldown_data.duration) {
											is_trigger_active := true
										} else if (elapsed > cooldown_data.cooldown) {
											cooldown_data.last_not_found := 0
											cooldown_data.was_building := false
										}
									}
								}
							} else {
								is_trigger_active := icon_on_screen
							}
						}

						if (InStr(ui_mode_name, "Not On ") && !is_trigger_active) {
							has_valid_condition := true
						} else if (InStr(ui_mode_name, "On ") && !InStr(ui_mode_name, "Not On ") && is_trigger_active) {
							has_valid_condition := true
						} else if (InStr(ui_mode_name, "Re-") && !is_trigger_active) {
							has_valid_condition := true
						}
					}
				}
			}

			if (!has_trigger_mode) {
				has_valid_condition := true
			}

			if (has_network_sync) {
				if (!this.is_comms_connected()) {
					has_valid_condition := false
				} else if (!has_trigger_mode && !has_network_queue) {
					continue
				}
			}

			if (has_network_queue && !has_trigger_mode && !has_network_sync) {
				has_valid_condition := true
			}

			if (!has_trigger_mode && !has_network_sync && !has_network_queue) {
				has_valid_condition := true
			}

			if (!(this.is_alt_client() && has_network_queue) && !has_valid_condition) {
				is_gated := true
			}

			delay := this.settings["boost_bar"]["slot_timer_" idx]
			time_left := this.last_fire.Has(idx) ? delay - (now - this.last_fire[idx]) : 0

			if (has_network_queue) {
				if (this.is_comms_connected()) {
					cur_q := this.queue_status.Has(idx) ? this.queue_status[idx] : ""
					if (cur_q != "fire" && cur_q != "firing") {
						if (time_left > 0) {
							new_q := "cd"
							is_ready := 0
						} else {
							new_q := is_gated ? "busy" : "ready"
							is_ready := is_gated ? 0 : 1
						}

						if (cur_q != new_q) {
							this.queue_status[idx] := new_q
							this.draw()
						}
					} else {
						is_ready := 0
					}

					last_ann := this.last_queue_announce.Has(idx) ? this.last_queue_announce[idx] : 0
					last_rdy := this.last_queue_ready.Has(idx) ? this.last_queue_ready[idx] : -1
					if ((now - last_ann > 500) || (last_rdy != is_ready)) {
						this.last_queue_announce[idx] := now
						this.last_queue_ready[idx] := is_ready
						queue_id := this.settings["boost_bar"]["slot_queue_id_" idx]
						my_id := this.get_my_client_id()
						IPC.send_message("ahk_pid " this.master_pid, 1, Map(
							"action", "queue_announce",
							"queue_id", queue_id,
							"slot", idx,
							"ready", is_ready,
							"state", (cur_q != "" ? cur_q : (is_ready ? "ready" : "busy")),
							"interval", delay,
							"client_id", my_id,
							"display_id", this.get_display_client_id(),
							"client_nonce", this.get_queue_client_nonce(),
							"mode", mode_str
						))
					}
					continue
				} else {
					cur_q := this.queue_status.Has(idx) ? this.queue_status[idx] : ""
					if (cur_q != "disc") {
						this.queue_status[idx] := "disc"
						this.draw()
					}
					continue
				}
			}

			if (is_gated || time_left > 0)
				continue

			Send("{Blind}{" idx "}")
			this.last_fire[idx] := now
			if (Config.Get("communicator", "role", 1) == 1 && Config.Get("communicator", "communication_enabled", 0)) {
				this.broadcast_slot_fire(idx)
			}
		}
	}

	static is_comms_connected() {
		comm_en := (this.settings.Has("communicator") && this.settings["communicator"].Has("communication_enabled")) ? this.settings["communicator"]["communication_enabled"] : Config.Get("communicator", "communication_enabled", 0)
		if (!comm_en)
			return false
		role := (this.settings.Has("communicator") && this.settings["communicator"].Has("role")) ? this.settings["communicator"]["role"] : Config.Get("communicator", "role", 1)
		acct := (this.settings.Has("main") && this.settings["main"].Has("account_type")) ? this.settings["main"]["account_type"] : Config.Get("main", "account_type", "Main")
		if (role == 1 || acct == "Main")
			return true
		if (this.comms_status_connected)
			return true
		if (this.last_network_packet_tick > 0 && (A_TickCount - this.last_network_packet_tick < 15000))
			return true
		alt_m := (this.settings.Has("communicator") && this.settings["communicator"].Has("alt_mode")) ? this.settings["communicator"]["alt_mode"] : Config.Get("communicator", "alt_mode", 2)
		if (alt_m == 1)
			return true
		return (this.latest_network_buff_data.Count > 0)
	}

	static broadcast_slot_fire(idx) {
		payload := JSON.stringify(Map("action", "network_boost_fire", "slot", idx))
		IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "send_network_message", "payload", payload))
	}

	static handle_network_boost_fire(slot) {
		if (!this.settings["boost_bar"].Has("slot_active_" slot) || !this.settings["boost_bar"]["slot_active_" slot])
			return

		mode_str := this.settings["boost_bar"]["slot_mode_" slot]
		if (!InStr("|" mode_str "|", "|Network Sync|") && !InStr("|" mode_str "|", "|Main Detection Sync|"))
			return

		if (InStr("|" mode_str "|", "|Network Queue|"))
			return

		if (!this.is_comms_connected())
			return

		if ((InStr("|" mode_str "|", "|Require Shift Lock|") || InStr("|" mode_str "|", "|Require Shiftlock|")) && !this.is_shiftlock_active())
			return

		if ((InStr("|" mode_str "|", "|Pattern Safe Only|") || InStr("|" mode_str "|", "|Safe in Pattern|")) && !this.pattern_boost_allowed)
			return

		if ((InStr("|" mode_str "|", "|Require Main Running|") || InStr("|" mode_str "|", "|Main Started|")) && !this.is_main_running_connected())
			return

		if (!this.is_slot_passive_satisfied(slot))
			return

		now := A_TickCount
		delay := this.settings["boost_bar"]["slot_timer_" slot]
		if (this.last_fire.Has(slot) && (now - this.last_fire[slot] < delay))
			return

		Send("{Blind}{" slot "}")
		this.last_fire[slot] := now
	}

	static save_settings_to_master(section, key, val) {
		payload := Map(
			"action", "save_setting",
			"section", section,
			"key", key,
			"value", val
		)
		IPC.send_message("ahk_pid " this.master_pid, 1, payload)
	}

	static send_heartbeat(*) {
		if (this.master_pid && !ProcessExist(this.master_pid)) {
			ExitApp()
		}
		payload := Map("action", "heartbeat", "script", this.my_path)
		try IPC.send_message("ahk_pid " this.master_pid, 2, payload)
	}

	static init_brushes() {
		if (this.brush_bg)
			return
		this.brush_bg := Gdip_BrushCreateSolid(this.color_bg)
		this.brush_off := Gdip_BrushCreateSolid(0xFF333333)
		this.brush_on := Gdip_BrushCreateSolid(0xFF4cAF50)
		this.brush_special := Gdip_BrushCreateSolid(0xFF3480EB)
		this.brush_multi := Gdip_BrushCreateSolid(0xFF9C27B0)
		this.brush_timer := Gdip_BrushCreateSolid(0xFF222222)
		this.brush_hud_bg := Gdip_BrushCreateSolid(0xCC1A1A1A)
		this.brush_hud_pill := Gdip_BrushCreateSolid(0xFF2A2A2A)
		this.brush_busy := Gdip_BrushCreateSolid(0xFF3E3E3E)
		this.brush_cd := Gdip_BrushCreateSolid(0xFF2563EB)
		this.brush_ready := Gdip_BrushCreateSolid(0xFFD97706)
		this.brush_fire := Gdip_BrushCreateSolid(0xFF10B981)
		this.brush_disc := Gdip_BrushCreateSolid(0xFFDC2626)
	}

	static dispose_brushes() {
		brushes := [
			this.brush_bg, this.brush_off, this.brush_on,
			this.brush_special, this.brush_multi, this.brush_timer,
			this.brush_hud_bg, this.brush_hud_pill,
			this.brush_busy, this.brush_cd, this.brush_ready,
			this.brush_fire, this.brush_disc
		]
		for _, handle in brushes {
			if (handle)
				Gdip_DeleteBrush(handle)
		}
		this.brush_bg := 0
		this.brush_off := 0
		this.brush_on := 0
		this.brush_special := 0
		this.brush_multi := 0
		this.brush_timer := 0
		this.brush_hud_bg := 0
		this.brush_hud_pill := 0
		this.brush_busy := 0
		this.brush_cd := 0
		this.brush_ready := 0
		this.brush_fire := 0
		this.brush_disc := 0
	}
}

boost_bar.init()