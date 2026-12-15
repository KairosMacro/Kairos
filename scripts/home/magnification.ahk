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
#Include "..\..\lib\utils\utility.ahk"

if !(pToken := Gdip_Startup())
	throw Error("GDI+ failed to start, exiting script.")

#Include "..\..\lib\utils\bitmap_manager.ahk"
bm.Init()


TraySetIcon "Assets\Images\Kairos.ico"


class magnification {
	static master_pid := ""
	static my_path := "scripts\home\magnification.ahk"
	static startup_timer := 0
	static current_state := "stopped"
	static width := 594
	static height := 36
	static hdc_screen := 0
	static hdc_gui := 0
	static is_rendering := false
	static src := { x: 0, y: 0, w: 0, h: 0 }
	static gui_obj := ""

	static settings := Map(
		"main", Map(
			"magnifier_enabled", 0
			, "boost_bar_enabled", 0
			, "show_when_active", 1
		)
		, "boost_bar", Map(
			"show_when_active", 1
			, "hide_when_running", 0
		)
		, "magnifier", Map(
			"zoom_factor", 1.3
			, "target_offset", -300
			, "offset_x", 260
			, "offset_y", 230
			, "fps", 30
		)
	)

	static update_func := ObjBindMethod(this, "update")

	static init() {
		if (A_Args.Length > 0)
			this.master_pid := A_Args[1]

		this.gui_obj := Gui("-Caption +E0x20 +AlwaysOnTop +ToolWindow +OwnDialogs ", "Magnifying Glass")
		this.gui_obj.BackColor := "Black"
		if (this.master_pid)
			SetTimer(ObjBindMethod(this, "send_heartbeat"), 2000)
		IPC.init(ObjBindMethod(this, "handle_command"))

		roblox.start_tracker(50)
		this.startup_timer := ObjBindMethod(this, "request_startup_settings")
		SetTimer(this.startup_timer, 250)
		this.request_startup_settings()
		SetTimer(ObjBindMethod(this, "follow_window"), 50)
	}

	static request_startup_settings() {
		payload := Map(
			"action", "request_startup_settings",
			"script", this.my_path,
			"pid", ProcessExist()
		)
		try IPC.send_message("ahk_pid " this.master_pid, 1, payload)
	}

	static handle_command(data) {
		action := data["action"]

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
			}

			for section_name, section_data in data["settings"] {
				if (!this.settings.Has(section_name)) {
					this.settings[section_name] := Map()
				}
				for key, val in section_data {
					this.settings[section_name][key] := val
				}
			}

			if (data.Has("macro_state")) {
				switch data["macro_state"] {
					case "running", "resumed":
						if (this.is_enabled())
							this.start()
					case "paused":
						if (this.is_enabled())
							this.pause()
					case "stopped":
						this.stop()
				}
			}

			ready_payload := Map(
				"action", "module_ready"
				, "script", this.my_path
				, "pid", ProcessExist()
				, "state", this.current_state
			)
			SetTimer(() => IPC.send_message("ahk_pid " this.master_pid, 1, ready_payload), -1)
			this.follow_window()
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

			if (key == "fps" && this.is_rendering) {
				fps := val > 0 ? val : 30
				SetTimer(this.update_func, 1000 // fps)
			}
			this.follow_window()
			return
		}

		if (action == "update_settings_batch") {
			if (!data.Has("settings"))
				return
			for section_name, section_data in data["settings"] {
				if (!this.settings.Has(section_name)) {
					this.settings[section_name] := Map()
				}
				for k, v in section_data {
					this.settings[section_name][k] := v
				}
			}
			this.follow_window()
			return
		}

		if (action == "exit") {
			SetTimer(() => (this.cleanup(), ExitApp()), -1)
			return
		}
	}

	static _resolve_setting(key, default_val := 0, sections*) {
		for sec in sections {
			if (this.settings.Has(sec) && this.settings[sec].Has(key))
				return this.settings[sec][key]
		}
		return default_val
	}

	static is_enabled() {
		if (this.settings.Has("main") && this.settings["main"].Has("magnifier_enabled"))
			return !!this.settings["main"]["magnifier_enabled"]
		if (this.settings.Has("magnifier") && this.settings["magnifier"].Has("enabled"))
			return !!this.settings["magnifier"]["enabled"]
		return false
	}

	static ensure_rendering(should_show) {
		if (should_show) {
			if (!this.is_rendering) {
				if (!this.hdc_screen)
					this.hdc_screen := DllCall("GetDC", "Ptr", 0, "Ptr")
				if (!this.hdc_gui) {
					this.hdc_gui := DllCall("GetDC", "Ptr", this.gui_obj.hwnd, "Ptr")
					DllCall("SetStretchBltMode", "Ptr", this.hdc_gui, "Int", 4)
				}
				fps := this._resolve_setting("fps", 30, "magnifier")
				if (fps <= 0)
					fps := 30
				SetTimer(this.update_func, 1000 // fps)
				this.is_rendering := true
			}
		} else {
			if (this.is_rendering || this.hdc_screen || this.hdc_gui) {
				SetTimer(this.update_func, 0)
				if (this.hdc_screen) {
					DllCall("ReleaseDC", "Ptr", 0, "Ptr", this.hdc_screen)
					this.hdc_screen := 0
				}
				if (this.hdc_gui) {
					DllCall("ReleaseDC", "Ptr", this.gui_obj.hwnd, "Ptr", this.hdc_gui)
					this.hdc_gui := 0
				}
				this.is_rendering := false
			}
		}
	}

	static start() {
		this.current_state := "running"
		Roblox.start_tracker(50)
		this.follow_window()
	}

	static resume() {
		this.current_state := "running"
		this.follow_window()
	}

	static stop() {
		this.current_state := "stopped"
		this.follow_window()
	}

	static pause() {
		this.current_state := "paused"
		this.follow_window()
	}

	static cleanup() {
		this.current_state := "stopped"
		this.ensure_rendering(false)
		try this.gui_obj.Destroy()
	}

	static follow_window() {
		try {
			win := Roblox.Get()
			if (IsObject(win) && win.is_ok) {
				this.src.x := win.x + (win.w // 2) + this.settings["magnifier"]["target_offset"]
				this.src.y := win.y + win.y_offset
				this.src.w := this.width
				this.src.h := this.height

				gui_w := Floor(this.width * this.settings["magnifier"]["zoom_factor"])
				gui_h := Floor(this.height * this.settings["magnifier"]["zoom_factor"])
				target_x := win.x + (win.w // 2) - (gui_w // 2)

				is_bar_visible := false
				anchor_top := 0
				prev_dhw := A_DetectHiddenWindows
				DetectHiddenWindows true
				hwnd := WinExist("Boost Bar ahk_class AutoHotkeyGUI")
				if (hwnd && DllCall("IsWindowVisible", "Ptr", hwnd)) {
					is_bar_visible := true
					hud_hwnd := WinExist("Main Buffs HUD ahk_class AutoHotkeyGUI")
					if (hud_hwnd && DllCall("IsWindowVisible", "Ptr", hud_hwnd)) {
						WinGetPos(, &hud_y, , , "ahk_id " hud_hwnd)
						anchor_top := hud_y
					} else {
						WinGetPos(, &bar_y, , , "ahk_id " hwnd)
						anchor_top := bar_y
					}
				}
				DetectHiddenWindows prev_dhw

				offset_adjust := (this.settings["magnifier"]["offset_y"] - 230)
				if (is_bar_visible && anchor_top > 0) {
					target_y := anchor_top - gui_h - 6 - offset_adjust
				} else {
					target_y := win.y + win.h - 220 - offset_adjust
				}

				show_when_active := this._resolve_setting("show_when_active", 1, "boost_bar", "main")
				is_focused := roblox.is_focused()
				is_running := (this.current_state == "running")
				should_show := this.is_enabled() && is_running && (!show_when_active || is_focused)

				if (should_show) {
					this.ensure_rendering(true)
					this.gui_obj.Show("NA x" target_x " y" target_y " w" gui_w " h" gui_h)
				} else {
					this.ensure_rendering(false)
					this.gui_obj.Hide()
				}
			} else {
				this.ensure_rendering(false)
				this.gui_obj.Hide()
			}
		}
	}

	static send_heartbeat() {
		if (this.master_pid && !ProcessExist(this.master_pid)) {
			ExitApp()
		}
		payload := Map("action", "heartbeat", "script", this.my_path)
		try IPC.send_message("ahk_pid " this.master_pid, 2, payload)
	}

	static update() {
		if (!this.hdc_gui || !this.hdc_screen)
			return
		DllCall("gdi32\StretchBlt"
			, "Ptr", this.hdc_gui
			, "Int", 0
			, "Int", 0
			, "Int", this.src.w * this.settings["magnifier"]["zoom_factor"]
			, "Int", this.src.h * this.settings["magnifier"]["zoom_factor"]
			, "Ptr", this.hdc_screen
			, "Int", this.src.x
			, "Int", this.src.y
			, "Int", this.src.w
			, "Int", this.src.h
			, "UInt", 0x00CC0020)
	}
}

magnification.init()