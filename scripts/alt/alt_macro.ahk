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

if (A_Args.Length == 0) {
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
#Include "..\..\lib\utils\config.ahk"
#Include "..\..\lib\utils\custom_tooltip.ahk"
#Include "..\..\lib\utils\file_importer.ahk"
#Include "..\..\lib\core\path_runner.ahk"

if !(pToken := Gdip_Startup()) {
	throw Error("GDI+ failed to start, exiting script.")
}

#Include "..\..\lib\utils\bitmap_manager.ahk"
bm.Init()

class alt_macro {
	static master_pid := ""
	static my_path := "scripts\alt\alt_macro.ahk"
	static current_state := "stopped"
	static startup_timer := 0
	static Fancy := 0
	static is_running := false
	static IGNORE_DO_NOT_REMOVE_IT_BREAKS_THE_MACRO := Gui()

	static slotMove := [
		[{ dir: "Right", dist: 4 }, { dir: ["Right", "Fwd"], dist: 20 }],
		[{ dir: ["Fwd", "Right"], dist: 13 }, { dir: "Fwd", dist: 6 }],
		[{ dir: "Fwd", dist: 20 }, { dir: "Back", dist: 4 }],
		[{ dir: ["Left", "Fwd"], dist: 13 }, { dir: "Fwd", dist: 6 }],
		[{ dir: "Left", dist: 4 }, { dir: ["Left", "Fwd"], dist: 20 }],
		[{ dir: ["Left", "Fwd"], dist: 12 }, { dir: "Left", dist: 13 }, { dir: ["Left", "Fwd"], dist: 10 }]
	]

	static settings := Map(
		"main", Map(
			"alt_macro_enabled", 0
		),
		"alt", Map(
			"hive_slot", 1,
			"move_speed", 29,
			"alt_number", 1,
			"session_start_unix", 0,
			"field_drift_comp", 0,
			"default_field", "pepper",
			"pattern", "general_booster",
			"use_tool", 1,
			"ignore_inactive_honey", 0,
			"pattern_size", 1,
			"pattern_width", 1,
			"rot_lr_amount", 0,
			"rot_lr_dir", "Right",
			"camera_pitch", 4,
			"shift_lock", 0,
			"sprinkler_y", 0,
			"sprinkler_x", 0,
			"priv_server", "",
			"claim_hive", 1,
			"pattern_run_sync", 0,
			"movespeed_detect_interval", 16
		)
	)

	static heartbeat_func := ObjBindMethod(this, "send_heartbeat")

	static init() {
		if (A_Args.Length > 0)
			this.master_pid := A_Args[1]

		this.Fancy := GdipTooltip()
		importPaths()
		importPatterns()

		if (this.master_pid)
			SetTimer(this.heartbeat_func, 2000)


		roblox.start_tracker()
		IPC.init(ObjBindMethod(this, "handle_command"))
		this.startup_timer := ObjBindMethod(this, "request_startup_settings")
		SetTimer(this.startup_timer, 250)
		this.request_startup_settings()
	}

	static request_startup_settings() {
		payload := Map("action", "request_startup_settings", "script", this.my_path, "pid", ProcessExist())
		try IPC.send_message("ahk_pid " this.master_pid, 1, payload)
	}

	static send_heartbeat(*) {
		if (this.master_pid && !ProcessExist(this.master_pid)) {
			ExitApp()
		}
		payload := Map("action", "heartbeat", "script", this.my_path)
		try IPC.send_message("ahk_pid " this.master_pid, 2, payload)
	}

	static pattern_sync_nonce := ""
	static pattern_sync_go_received := false
	static pattern_sync_session_done := false

	static get_pattern_sync_nonce() {
		if (this.pattern_sync_nonce == "")
			this.pattern_sync_nonce := GenerateGuid()
		return this.pattern_sync_nonce
	}

	static send_pattern_sync_status(at_field := 0) {
		if (!this.master_pid)
			return
		enabled := (this.settings["alt"].Has("pattern_run_sync") && this.settings["alt"]["pattern_run_sync"]) ? 1 : 0
		disp := Config.Get("communicator", "alt_id", "Alt_" Config.Get("alt", "alt_number", 1))
		payload := Map(
			"action", "pattern_sync_status",
			"client_nonce", this.get_pattern_sync_nonce(),
			"display_id", disp,
			"enabled", enabled,
			"at_field", at_field ? 1 : 0
		)
		try IPC.send_message("ahk_pid " this.master_pid, 1, payload)
	}

	static wait_for_pattern_sync() {
		if (this.pattern_sync_session_done)
			return
		if (!this.settings["alt"].Has("pattern_run_sync") || !this.settings["alt"]["pattern_run_sync"])
			return
		if (!this.settings.Has("communicator") || !this.settings["communicator"].Has("communication_enabled") || !this.settings["communicator"]["communication_enabled"]) {
			if (!Config.Get("communicator", "communication_enabled", 0))
				return
		}

		this.pattern_sync_go_received := false
		this.send_pattern_sync_status(1)
		this.Fancy.Show("Pattern Run Sync: Waiting for Alts...")
		last_ping := A_TickCount
		wait_start := A_TickCount
		while (this.is_running && !this.pattern_sync_go_received) {
			if (this.check_pause())
				return
			if (!this.settings["alt"].Has("pattern_run_sync") || !this.settings["alt"]["pattern_run_sync"])
				break
			now := A_TickCount
			if (now - last_ping >= 1000) {
				last_ping := now
				this.send_pattern_sync_status(1)
			}
			if (now - wait_start >= 45000)
				break
			Sleep(50)
		}
		this.pattern_sync_session_done := true
		SetTimer(() => this.Fancy.Hide(), -500)
	}

	static handle_command(data) {
		action := data["action"]

		if (action == "pattern_sync_go") {
			this.pattern_sync_go_received := true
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
			}
			return
		}

		if (action == "apply_startup_settings") {
			if (this.HasOwnProp("startup_timer") && this.startup_timer) {
				SetTimer(this.startup_timer, 0)
				this.startup_timer := 0
			}

			for section_name, section_data in data["settings"] {
				if (!this.settings.Has(section_name))
					this.settings[section_name] := Map()
				if (!Config.Data.Has(section_name))
					Config.Data[section_name] := Map()

				for key, val in section_data {
					this.settings[section_name][key] := val
					Config.Data[section_name][key] := val
				}
			}

			ready_payload := Map(
				"action", "module_ready"
				, "script", this.my_path
			)
			SetTimer(ObjBindMethod(IPC, "send_message", "ahk_pid " this.master_pid, 1, ready_payload), -1)
			SetTimer(() => this.send_pattern_sync_status(0), -200)
			SetTimer(() => this.send_pattern_sync_status(this.pattern_sync_session_done ? 1 : 0), 2000)
			return
		}

		if (action == "update_setting") {
			section := data["section"]
			key := data["key"]
			val := data["value"]
			if (!this.settings.Has(section))
				this.settings[section] := Map()
			if (!Config.Data.Has(section))
				Config.Data[section] := Map()
			this.settings[section][key] := val
			Config.Data[section][key] := val
			if (section == "alt" && key == "hive_slot") {
				Path.active_hive_slot := 0
			}
			if (section == "alt" && key == "pattern_run_sync") {
				this.send_pattern_sync_status(0)
			}
			if (section == "main" && key == "alt_macro_enabled") {
				if (!val) {
					this.cleanup()
				} else if (this.current_state == "running") {
					SetTimer(ObjBindMethod(this, "main_loop"), -200)
				}
			}
			return
		}

		if (action == "test_join_server") {
			link := data.Has("link") ? data["link"] : Config.Get("alt", "priv_server", "")
			SetTimer(() => this.TestJoinServer(link), -10)
			return
		}

		if (action == "exit") {
			this.current_state := "stopped"
			this.is_running := false
			this.is_paused := false
			this.cleanup(true)
			ExitApp()
		}
	}

	static start() {
		if (this.current_state == "running")
			return

		if (this.current_state == "paused") {
			this.current_state := "running"
			this.is_paused := false
			if (this.settings["main"].Has("alt_macro_enabled") && !this.settings["main"]["alt_macro_enabled"]) {
				return
			}
			try {
				roblox.activate()
				roblox.update()
				win := roblox.get()
				if (IsObject(win) && win.is_ok) {
					WinActivate("ahk_id " win.hwnd)
					MouseMove(win.x + (win.w // 2), win.y + (win.h // 2))
				}
			}
			if (this.settings["alt"]["shift_lock"])
				this.EnableShift(1)
			if (this.settings["alt"]["use_tool"])
				Click("down")
			this.set_in_field(1)
			try IPC.send_message("boost_bar.ahk ahk_class AutoHotkey", 1, Map("action", "set_state", "state", "running"))
			Path.Resume()
			ToolTip(, , , 3)
			return
		}

		this.current_state := "running"
		this.is_running := true
		this.is_paused := false
		this.pattern_sync_go_received := false
		this.pattern_sync_session_done := false
		this.set_in_field(0)
		this.send_pattern_sync_status(0)

		if (this.settings["main"].Has("alt_macro_enabled") && this.settings["main"]["alt_macro_enabled"]) {
			this.Fancy.Show("Alt Macro: ON")
			roblox.activate()
			SetTimer(() => this.Fancy.Hide(), -500)
			SetTimer(ObjBindMethod(this, "main_loop"), 1000)
		}
	}

	static set_in_field(state := 1) {
		static last_state := -1
		state := state ? 1 : 0
		if (last_state == state)
			return
		last_state := state
		payload := Map("action", "set_run_allowed", "allowed", state, "in_field", state, "script", this.my_path)
		try IPC.send_message("boost_bar.ahk ahk_class AutoHotkey", 1, payload)
		if (this.master_pid) {
			try IPC.send_message("ahk_pid " this.master_pid, 1, payload)
		}
	}

	static stop() {
		this.current_state := "stopped"
		this.is_running := false
		this.is_paused := false
		this.pattern_sync_go_received := false
		this.pattern_sync_session_done := false
		this.send_pattern_sync_status(0)
		this.set_in_field(0)
		ToolTip(, , , 3)
		SetTimer(ObjBindMethod(this, "main_loop"), 0)
		this.cleanup()
	}

	static pause() {
		if (this.current_state != "running")
			return
		this.current_state := "paused"
		this.is_paused := true
		this.set_in_field(0)
		try IPC.send_message("boost_bar.ahk ahk_class AutoHotkey", 1, Map("action", "set_state", "state", "paused"))
		this.release_all_keys()
		Path.Pause()
		this.EnableShift(0)
		ToolTip("Alt Macro: PAUSED", , , 3)

		SetTimer((*) => ToolTip(, , , 3), -500)
	}

	static check_pause() {
		if (!this.is_running)
			return true
		if (this.is_paused) {
			this.release_all_keys()
			this.EnableShift(0)
			this.set_in_field(0)
			while (this.is_paused && this.is_running) {
				Sleep(50)
			}
			if (!this.is_running)
				return true
		}
		return false
	}

	static pause_sleep(ms) {
		start := A_TickCount
		while (A_TickCount - start < ms) {
			if (this.check_pause())
				return true
			Sleep(Min(50, ms - (A_TickCount - start)))
		}
		return this.check_pause()
	}

	static is_cleaning := false
	static cleanup(is_exiting := false) {
		if (this.is_cleaning)
			return
		this.is_cleaning := true
		Critical
		ToolTip(, , , 3)
		if (!is_exiting)
			this.set_in_field(0)
		this.release_all_keys()
		Path.End()
		if (!is_exiting)
			this.EnableShift(0)
		this.is_cleaning := false
	}

	static release_all_keys() {
		keys := ["w", "a", "s", "d", "Up", "Down", "Left", "Right", "Space", "Shift", "F14", "F15", ",", ".", "pgup", "pgdn"]
		prev_delay := A_KeyDelay
		SetKeyDelay(-1, -1)
		for k in keys {
			try SendEvent("{" k " up}")
		}
		SetKeyDelay(prev_delay)
		try Click("up")
	}

	static main_loop() {
		if (!this.is_running || (this.settings["main"].Has("alt_macro_enabled") && !this.settings["main"]["alt_macro_enabled"]))
			return

		local inactiveHoney := 0

		this.set_in_field(0)
		this.EnableShift(0)
		if !(this.Reconnect())
			this.Reset()

		if (this.check_pause())
			return
		this.EnableShift(0)
		this.set_in_field(0)
		fieldName := this.settings["alt"]["default_field"]
		this.GotoField(fieldName)
		if (this.check_pause())
			return
		this.PlaceSprinkler()
		if (this.check_pause())
			return
		this.Rotation()
		this.EnableShift(this.settings["alt"]["shift_lock"] ? 1 : 0)
		Sleep(100)
		this.set_in_field(1)
		this.wait_for_pattern_sync()
		if (this.check_pause())
			return

		loop {
			while (this.is_paused && this.is_running) {
				Sleep(100)
				last_dead_check := A_TickCount
				last_reconnect_check := A_TickCount
				last_honey_check := A_TickCount
				inactiveHoney := 0
			}

			if (!this.is_running || (this.settings["main"].Has("alt_macro_enabled") && !this.settings["main"]["alt_macro_enabled"])) {
				this.cleanup()
				break
			}

			if (!this.settings["alt"]["shift_lock"]) {
				if (this.settings["alt"]["use_tool"])
					Click("up")
				roblox.update()
				win := roblox.get()
				if (IsObject(win) && win.is_ok)
					MouseMove(win.x + (win.w // 2), win.y + (win.h // 2))
				else
					MouseMove(A_ScreenWidth // 2, A_ScreenHeight // 2)
			}

			if (this.settings["alt"]["use_tool"] && !GetKeyState("LButton"))
				Click("down")

			if (!this.is_running) {
				Click("up")
				this.EnableShift(0)
				break
			}

			this.Gather(this.settings["alt"]["pattern"], fieldName, A_Index)

			last_dead_check := A_TickCount
			last_reconnect_check := A_TickCount
			last_honey_check := A_TickCount
			last_tool_reclick := A_TickCount
			while (this.is_running) {
				while (this.is_paused && this.is_running) {
					Sleep(50)
					last_dead_check := A_TickCount
					last_reconnect_check := A_TickCount
					last_honey_check := A_TickCount
					last_tool_reclick := A_TickCount
					inactiveHoney := 0
				}

				if (!this.is_running) {
					Click("up")
					this.EnableShift(0)
					break 2
				}

				if (KeyWait("F14", "T0.05 L") == 1 || !Path.currentWalk.pid || !ProcessExist(Path.currentWalk.pid)) {
					if (GetKeyState("F14"))
						try SendEvent("{F14 up}")
					break
				}

				now_check := A_TickCount
				if (this.settings["alt"]["use_tool"]) {
					if (!GetKeyState("LButton")) {
						Click("down")
						last_tool_reclick := now_check
					} else if (now_check - last_tool_reclick >= 3500) {
						last_tool_reclick := now_check
						Click("up")
						Sleep(25)
						Click("down")
					}
				}

				if (now_check - last_dead_check >= 250) {
					last_dead_check := now_check
					if (this.isDead()) {
						Click("up")
						this.EnableShift(0)
						this.set_in_field(0)
						break 2
					}
				}

				if (now_check - last_reconnect_check >= 1000) {
					last_reconnect_check := now_check
					if (this.Reconnect()) {
						Click("up")
						this.EnableShift(0)
						this.set_in_field(0)
						break 2
					}
				}

				if (now_check - last_honey_check >= 1000) {
					last_honey_check := now_check
					if (!this.ActiveHoney()) {
						if (++inactiveHoney >= 3) {
							Click("up")
							this.EnableShift(0)
							this.set_in_field(0)
							break 2
						}
					} else {
						inactiveHoney := 0
					}
				}
			}

			driftCompVal := (this.settings["alt"].Has("field_drift_comp")) ? Integer(this.settings["alt"]["field_drift_comp"]) : 0
			if (driftCompVal && Path.currentWalk.pid) {
				Click("up")
				this.EnableShift(0)
				DetectHiddenWindows(true)
				if WinExist("ahk_class AutoHotkey ahk_pid " Path.currentWalk.pid) {
					PostMessage(0x5000, 3, 0, , "ahk_class AutoHotkey ahk_pid " Path.currentWalk.pid)
					if (KeyWait("F15", "D T1 L") == 1)
						KeyWait("F15", "T120 L")
				}
				DetectHiddenWindows(false)
			}
		}

		this.set_in_field(0)
		this.EnableShift(0)
		this.cleanup()
		Sleep(500)
	}

	static Gather(patternName, field, index) {
		if (!this.is_running)
			return

		pPath := A_WorkingDir "\patterns\" patternName ".ahk"
		content := FileExist(pPath) ? FileRead(pPath, "UTF-8") : (patterns.Has(patternName) ? patterns[patternName] : "")
		if (content == "") {
			this.Fancy.Show("Pattern '" patternName "' does not exist!")
			return
		}

		try {
			roblox.activate()
			roblox.update()
			win := roblox.get()
			if (IsObject(win) && win.is_ok) {
				WinActivate("ahk_id " win.hwnd)
				MouseMove(win.x + (win.w // 2), win.y + (win.h // 2))
			} else {
				WinActivate("ahk_exe RobloxPlayerBeta.exe")
				MouseMove(A_ScreenWidth // 2, A_ScreenHeight // 2)
			}
			Sleep 50
		}

		DetectHiddenWindows(true)
		pathRunning := WinExist("ahk_class AutoHotkey ahk_pid " Path.currentWalk.pid)

		if (index == 1 || !pathRunning) {
			altN := (this.settings["alt"].Has("alt_number") && this.settings["alt"]["alt_number"] != "") ? this.settings["alt"]["alt_number"] : Config.Get("alt", "alt_number", 1)
			vars := "global AltNumber := " altN "`r`nglobal MasterPid := " (this.master_pid ? this.master_pid : 0)
			Path.Run(content, patternName, vars)
		} else if (WinExist("ahk_class AutoHotkey ahk_pid " Path.currentWalk.pid)) {
			PostMessage(0x5000, 2, 0, , "ahk_class AutoHotkey ahk_pid " Path.currentWalk.pid)
		}

		DetectHiddenWindows(false)
		KeyWait("F14", "D T5 L")
	}

	static GotoField(fieldName) {
		if (!this.is_running || this.check_pause())
			return

		this.EnableShift(0)
		field := StrReplace(fieldName, " ")
		if (!paths["gtf"].Has(field)) {
			MsgBox("Path not found: gtf-" field ".ahk")
			return
		}

		if (this.check_pause())
			return
		Path.Execute(paths["gtf"][field], "goto_" field)
		this.pause_sleep(100)
		this.EnableShift(0)
	}

	static PlaceSprinkler() {
		if (this.check_pause())
			return
		this.EnableShift(0)

		moveY := (this.settings["alt"].Has("sprinkler_y")) ? Float(this.settings["alt"]["sprinkler_y"]) : 0
		moveX := (this.settings["alt"].Has("sprinkler_x")) ? Float(this.settings["alt"]["sprinkler_x"]) : 0

		if (moveX == 0 && moveY == 0) {
			if (this.check_pause())
				return
			Send("{" SC_1 "}")
			this.pause_sleep(500)
			return
		}

		if (moveY != 0) {
			if (this.check_pause())
				return
			key := (moveY > 0) ? FwdKey : BackKey
			Path.Execute('walk(' Abs(moveY) ', "' key '")', "sprinkler_y", 15)
		}
		if (moveX != 0) {
			if (this.check_pause())
				return
			key := (moveX > 0) ? RightKey : LeftKey
			Path.Execute('walk(' Abs(moveX) ', "' key '")', "sprinkler_x", 15)
		}
		this.pause_sleep(100)
		if (this.check_pause())
			return
		Send("{" SC_1 "}")
		this.pause_sleep(500)
	}

	static Rotation() {
		if (this.check_pause())
			return
		this.EnableShift(0)
		lr_amt := this.settings["alt"]["rot_lr_amount"]
		if (lr_amt > 0 && lr_amt <= 8) {
			if (this.check_pause())
				return
			lr_key := (this.settings["alt"]["rot_lr_dir"] == "Left") ? RotLeft : RotRight
			Send("{" lr_key " " lr_amt "}")
			this.pause_sleep(100)
		}
		if (this.check_pause())
			return
		targetPitch := this.settings["alt"]["camera_pitch"]
		currentPitch := 4
		diff := targetPitch - currentPitch

		if (diff > 0) {
			Send("{" RotDown " " diff "}")
			this.pause_sleep(100)
		} else if (diff < 0) {
			Send("{" RotUp " " Abs(diff) "}")
			this.pause_sleep(100)
		}
	}

	static EnableShift(state := 0) {
		roblox.update()
		win := roblox.get()
		if (!IsObject(win) || !win.is_ok)
			return
		if (state && !this.settings["alt"]["shift_lock"])
			return

		if (!WinActive("ahk_id " win.hwnd)) {
			if (state == 0)
				return
			roblox.activate()
			Sleep(100)
		}

		target := state ? 1 : 0
		loop 2 {
			pBMScreen := Gdip_BitmapFromScreen(win.x + 5 "|" win.y + win.h - 54 "|50|50")
			if (pBMScreen) {
				res := Gdip_ImageSearch(pBMScreen, bm["general", "shiftlock"], &pos, , , , , 8)
				Gdip_DisposeImage(pBMScreen)
				if (res == target)
					break
				Send("{" SC_LShift "}")
				Sleep(100)
			} else {
				break
			}
		}
		Sleep(50)
	}

	static is_testing_join := false
	static TestJoinServer(link := "") {
		if (this.is_testing_join)
			return
		this.is_testing_join := true
		link := Trim(String(link != "" ? link : Config.Get("alt", "priv_server", "")))
		if (link == "") {
			this.Fancy.Show("Test Join: No link/code provided")
			SetTimer(() => this.Fancy.Hide(), -2500)
			this.is_testing_join := false
			return
		}

		this.Fancy.Show("Test Join: Closing Roblox...")
		roblox.close()
		this.Fancy.Show("Test Join: Launching private server...")
		roblox.join(link)

		success := 0
		loop 240 {
			if (roblox.get_hwnd()) {
				roblox.activate()
				break
			}
			if (A_Index == 240)
				break
			Sleep(1000)
		}

		if (roblox.get_hwnd()) {
			this.Fancy.Show("Test Join: Waiting for game to load...")
			loop 180 {
				roblox.activate()
				win := roblox.get()
				if (!win.is_ok) {
					Sleep(1000)
					continue
				}
				pBMScreen := Gdip_BitmapFromScreen(win.x "|" win.y + 30 "|" win.w "|" win.h - 30)
				if (!pBMScreen)
					continue

				if (Gdip_ImageSearch(pBMScreen, bm["general", "loading"], , , , , 150, 4) == 1) {
					Gdip_DisposeImage(pBMScreen)
					break
				}
				if (Gdip_ImageSearch(pBMScreen, bm["general", "science"], , , , , 150, 2) == 1) {
					Gdip_DisposeImage(pBMScreen)
					success := 1
					break
				}
				if (Gdip_ImageSearch(pBMScreen, bm["general", "disconnected"], , , , , , 2) == 1) {
					Gdip_DisposeImage(pBMScreen)
					break
				}
				Gdip_DisposeImage(pBMScreen)
				if (A_Index == 180)
					break
				Sleep(1000)
			}

			if (!success) {
				loop 180 {
					roblox.activate()
					win := roblox.get()
					if (!win.is_ok)
						break

					pBMScreen := Gdip_BitmapFromScreen(win.x "|" win.y + 30 "|" win.w "|" win.h - 30)
					if (!pBMScreen)
						continue

					if ((Gdip_ImageSearch(pBMScreen, bm["general", "loading"], , , , , 150, 4) == 0) || (Gdip_ImageSearch(pBMScreen, bm["general", "science"], , , , , 150, 2) == 1)) {
						Gdip_DisposeImage(pBMScreen)
						success := 1
						break
					}
					if (Gdip_ImageSearch(pBMScreen, bm["general", "disconnected"], , , , , , 2) == 1) {
						Gdip_DisposeImage(pBMScreen)
						break
					}
					Gdip_DisposeImage(pBMScreen)
					if (A_Index == 180)
						break
					Sleep(1000)
				}
			}

			roblox.activate()
			win := roblox.get()
			if (win.is_ok) {
				MouseMove(win.x + (win.w // 2), win.y + (win.h // 2))
			}
			if (success) {
				this.Fancy.Show("Test Join: Joined successfully!")
			} else {
				this.Fancy.Show("Test Join: Window ready")
			}
			SetTimer(() => this.Fancy.Hide(), -3000)
		} else {
			this.Fancy.Show("Test Join: Failed to open Roblox")
			SetTimer(() => this.Fancy.Hide(), -3000)
		}

		this.is_testing_join := false
	}

	static Reconnect() {
		if (this.check_pause())
			return 0
		reconnect := 0
		win := roblox.get()

		if (!win.is_ok)
			reconnect := 1
		else {
			pBMScreen := Gdip_BitmapFromScreen(win.x + (win.w // 2) "|" win.y + win.h // 2 "|200|80")
			if (pBMScreen && Gdip_ImageSearch(pBMScreen, bm["general", "disconnected"], , , , , , 2) == 1)
				reconnect := 1
			if (pBMScreen)
				Gdip_DisposeImage(pBMScreen)
		}

		if (!reconnect)
			return 0

		this.set_in_field(0)
		Click("up")
		this.EnableShift(0)
		Path.End()
		link := Config.Get("alt", "priv_server", "")

		loop {
			if (this.check_pause())
				return 0
			success := 0
			roblox.close()
			roblox.join(link)

			loop 240 {
				if (this.check_pause())
					return 0
				if (roblox.get_hwnd()) {
					roblox.activate()
					break
				}
				if (A_Index == 240)
					break 2
				if (Mod(A_Index, 30) == 0)
					roblox.join(link)
				this.pause_sleep(1000)
			}

			loop 180 {
				if (this.check_pause())
					return 0
				roblox.activate()
				win := roblox.get()
				if (!win.is_ok) {
					this.pause_sleep(1000)
					continue
				}
				pBMScreen := Gdip_BitmapFromScreen(win.x "|" win.y + 30 "|" win.w "|" win.h - 30)
				if (!pBMScreen)
					continue

				if (Gdip_ImageSearch(pBMScreen, bm["general", "loading"], , , , , 150, 4) == 1) {
					Gdip_DisposeImage(pBMScreen)
					break
				}
				if (Gdip_ImageSearch(pBMScreen, bm["general", "science"], , , , , 150, 2) == 1) {
					Gdip_DisposeImage(pBMScreen)
					success := 1
					break 2
				}
				if (Gdip_ImageSearch(pBMScreen, bm["general", "disconnected"], , , , , , 2) == 1) {
					Gdip_DisposeImage(pBMScreen)
					continue 2
				}
				Gdip_DisposeImage(pBMScreen)
				if (A_Index == 180)
					break 2
				this.pause_sleep(1000)
			}

			loop 180 {
				if (this.check_pause())
					return 0
				roblox.activate()
				win := roblox.get()
				if (!win.is_ok)
					continue 2

				pBMScreen := Gdip_BitmapFromScreen(win.x "|" win.y + 30 "|" win.w "|" win.h - 30)
				if (!pBMScreen)
					continue

				if ((Gdip_ImageSearch(pBMScreen, bm["general", "loading"], , , , , 150, 4) == 0) || (Gdip_ImageSearch(pBMScreen, bm["general", "science"], , , , , 150, 2) == 1)) {
					Gdip_DisposeImage(pBMScreen)
					success := 1
					break 2
				}
				if (Gdip_ImageSearch(pBMScreen, bm["general", "disconnected"], , , , , , 2) == 1) {
					Gdip_DisposeImage(pBMScreen)
					continue 2
				}
				Gdip_DisposeImage(pBMScreen)
				if (A_Index == 180)
					break 2
				this.pause_sleep(1000)
			}
		}

		if (!success || this.check_pause())
			return 0

		roblox.activate()
		win := roblox.get()
		MouseMove(win.x + (win.w // 2), win.y + (win.h // 2))
		this.pause_sleep(500)
		if (this.check_pause())
			return 0

		if (!this.settings["alt"]["claim_hive"]) {
			this.DetectSpawn()
			return 1
		}
		if (this.ClaimHive())
			return 1
	}

	static _CallNativeView(fn_name, pBMScreen) {
		static fns := Map()
		static h_mod := 0
		if (!pBMScreen)
			return fn_name == "detect_hive_prompt" ? -1 : 0
		if (!h_mod) {
			dll_path := A_LineFile "\..\..\bin\screen_detect.dll"
			if (!FileExist(dll_path))
				dll_path := A_ScriptDir "\scripts\bin\screen_detect.dll"
			if (!FileExist(dll_path))
				dll_path := A_ScriptDir "\..\bin\screen_detect.dll"
			if (!FileExist(dll_path))
				dll_path := A_ScriptDir "\..\..\scripts\bin\screen_detect.dll"
			if (!FileExist(dll_path))
				dll_path := A_WorkingDir "\scripts\bin\screen_detect.dll"
			if (FileExist(dll_path))
				h_mod := DllCall("LoadLibrary", "Str", dll_path, "Ptr")
		}
		if (!h_mod && fn_name == "detect_hive_prompt")
			throw Error("Native detector could not be loaded. Rebuild screen_detect.dll.")
		if (!h_mod)
			return 0
		if (!fns.Has(fn_name))
			fns[fn_name] := DllCall("GetProcAddress", "Ptr", h_mod, "AStr", fn_name, "Ptr")
		fn := fns[fn_name]
		if (!fn && fn_name == "detect_hive_prompt")
			throw Error("Hive prompt detector export is missing. Rebuild screen_detect.dll.")
		if (!fn)
			return 0
		imgW := 0, imgH := 0
		Gdip_GetImageDimensions(pBMScreen, &imgW, &imgH)
		if (imgW <= 0 || imgH <= 0)
			return fn_name == "detect_hive_prompt" ? -1 : 0
		stride := 0, scan0 := 0, bitmapData := ""
		if (Gdip_LockBits(pBMScreen, 0, 0, imgW, imgH, &stride, &scan0, &bitmapData, 1) != 0)
			return fn_name == "detect_hive_prompt" ? -1 : 0
		res := 0
		try {
			if (fn_name == "detect_hive_prompt")
				res := DllCall(fn, "Ptr", scan0, "Int", imgW, "Int", imgH, "Int", stride,
					"Int")
			else
				res := DllCall(fn, "Ptr", scan0, "Int", imgW, "Int", imgH, "Int", stride, "Int")
		} finally {
			Gdip_UnlockBits(pBMScreen, &bitmapData)
		}
		if (fn_name == "detect_hive_prompt" && res < -1)
			throw Error("Hive prompt detector failed to process the captured image.")
		return res
	}

	static ClaimHive(ignoreCam := 0) {
		if (this.check_pause())
			return 0
		win := roblox.get()

		GetImg() {
			if (this.check_pause())
				return 0
			w_in := roblox.get()
			pBMScreen := Gdip_BitmapFromScreen(w_in.x + (w_in.w // 2) "|" w_in.y + w_in.y_offset "|400|125")
			fj := bm["friend_join"]
			while ((A_Index <= 20) && pBMScreen && (Gdip_ImageSearch(pBMScreen, fj[1], , , , , , 3) == 1 || Gdip_ImageSearch(pBMScreen, fj[2], , , , , , 3) == 1)) {
				Gdip_DisposeImage(pBMScreen)
				if (this.check_pause())
					return 0
				MouseMove(w_in.x + (w_in.w // 2) - 3, w_in.y + 24)
				Click()
				MouseMove(w_in.x + 350, w_in.y + w_in.y_offset + 100)
				this.pause_sleep(500)
				if (this.check_pause())
					return 0
				pBMScreen := Gdip_BitmapFromScreen(w_in.x + (w_in.w // 2) - 200 "|" w_in.y + w_in.y_offset "|400|125")
			}
			return pBMScreen
		}

		system := 1
		loop 5 {
			if (this.check_pause())
				return 0
			roblox.activate()
			win := roblox.get()
			MouseMove(win.x + 350, win.y + win.y_offset + 100)

			if (A_Index > 1) {
				if (this.check_pause())
					return 0
				PrevKeyDelay := A_KeyDelay
				SetKeyDelay(300)
				Send("{" SC_Esc "}{" SC_R "}{" SC_Enter "}")
				SetKeyDelay(PrevKeyDelay)
				state := 0
				alive_count := 0
				while ((state < 2) && (A_Index <= 70)) {
					if (this.check_pause())
						return 0
					this.pause_sleep(100)
					if (this.check_pause())
						return 0
					is_dead := 0
					pBMScreen := Gdip_BitmapFromScreen(win.x "|" win.y "|" win.w "|50")
					if (pBMScreen) {
						is_dead := Gdip_ImageSearch(pBMScreen, bm["general", "empty_health"], , , , , , 10) || this.HealthBar()
						Gdip_DisposeImage(pBMScreen)
					}

					if (state == 0) {
						if (is_dead)
							state := 1
					} else if (state == 1) {
						if (!is_dead) {
							alive_count++
							if (alive_count >= 20) ; 2 seconds
								state := 2
						} else {
							alive_count := 0
						}
					}
				}
				this.pause_sleep(500)
			}
			if (this.check_pause())
				return 0
			if (!ignoreCam) {
				if (!this.DetectSpawn())
					continue
			}
			if (this.check_pause())
				return 0

			if (system == 1) {
				target_slot := this.settings["alt"]["hive_slot"]
				movement := this.spawnMoveTo(this.slotMove[target_slot])
				Path.Execute(movement, "claim_hive")
				this.pause_sleep(500)
				if (this.check_pause())
					return 0

				hive_state := this.atHive()
				if (hive_state == "make_honey" || hive_state == "stop_making_honey"
					|| hive_state == "collect_pollen") {
					Path.active_hive_slot := target_slot
					MouseMove(win.x + 350, win.y + win.y_offset + 100)
					return 1
				}
				pBMScreen := GetImg()
				if (hive_state == "claim_hive"
					|| (pBMScreen && Gdip_ImageSearch(pBMScreen, bm["general", "claim_hive"], , , , , , 2, , 6) == 1)) {
					if (pBMScreen)
						Gdip_DisposeImage(pBMScreen)
					if (this.check_pause())
						return 0
					Send("{" SC_E " down}")
					this.pause_sleep(500)
					Send("{" SC_E " up}")
					MouseMove(win.x + 350, win.y + win.y_offset + 100)
					if (this._ConfirmHiveClaimed()) {
						Path.active_hive_slot := target_slot
						return 1
					}
					system := 0
					continue
				}
				if (pBMScreen)
					Gdip_DisposeImage(pBMScreen)
				system := 0
				continue
			}
			this.pause_sleep(500)
			if (this.check_pause())
				return 0
			win := roblox.get()
			MouseMove(win.x + 350, win.y + win.y_offset + 100)
			Send("{" ZoomOut " 8}")

			movement := 'walk(4, "' RightKey '")`nwalk(20, "' RightKey '", "' FwdKey '")'
			Path.Execute(movement, "claim_hive")

			slots := Map()
			move := 'walk(9.2, "' LeftKey '")'
			target_slot := this.settings["alt"]["hive_slot"]
			claimed := false
			claimed_slot := target_slot

			Loop target_slot {
				if (this.check_pause())
					return 0
				if (A_Index > 1) {
					Path.Execute(move, "claim_hive")
				}

				this.pause_sleep(500)
				if (this.check_pause())
					return 0
				pBMScreen := GetImg()
				if (pBMScreen && Gdip_ImageSearch(pBMScreen, bm["general", "claim_hive"], , , , , , 2, , 6) == 1) {
					slots[A_Index] := 1
				}
				if (pBMScreen)
					Gdip_DisposeImage(pBMScreen)

				if (A_Index == target_slot) {
					if (slots.Has(target_slot)) {
						claimed_slot := target_slot
						claimed := true
						break
					}
					best_slot := 0
					Loop target_slot {
						if (slots.Has(A_Index)) {
							best_slot := A_Index
							break
						}
					}

					if (best_slot > 0) {
						if (this.check_pause())
							return 0
						movement := 'walk(' (target_slot - best_slot) * 9.2 ', "' RightKey '")'
						Path.Execute(movement, "claim_hive")
						this.pause_sleep(500)
						claimed_slot := best_slot
						claimed := true
						break
					}
					Loop (6 - target_slot) {
						if (this.check_pause())
							return 0
						Path.Execute(move, "claim_hive")
						this.pause_sleep(500)
						if (this.check_pause())
							return 0
						pBMScreen := GetImg()
						if (pBMScreen && Gdip_ImageSearch(pBMScreen, bm["general", "claim_hive"], , , , , , 2, , 6) == 1) {
							claimed_slot := target_slot + A_Index
							claimed := true
							if (pBMScreen)
								Gdip_DisposeImage(pBMScreen)
							break
						}
						if (pBMScreen)
							Gdip_DisposeImage(pBMScreen)
					}
					break
				}
			}

			if (!claimed || this.check_pause())
				return 0

			Send("{" SC_E " down}")
			this.pause_sleep(100)
			Send("{" SC_E " up}")
			MouseMove(win.x + 350, win.y + win.y_offset + 100)
			if (this._ConfirmHiveClaimed()) {
				Path.active_hive_slot := claimed_slot
				return 1
			}
		}
		return 0
	}

	static _ConfirmHiveClaimed() {
		this.pause_sleep(350)
		if (this.check_pause())
			return false
		state := this.atHive()
		if (state == "claim_hive") {
			Send("{" SC_E " down}")
			this.pause_sleep(150)
			Send("{" SC_E " up}")
			this.pause_sleep(350)
			if (this.check_pause())
				return false
			state := this.atHive()
		}
		return (state == "make_honey" || state == "stop_making_honey" || state == "collect_pollen")
	}

	static spawnMoveTo(moves) {
		script := ""
		for k in moves {
			if (Type(k.dir) == "Array")
				script .= 'walk(' k.dist ', "' %k.dir[1] "Key"% '", "' %k.dir[2] "Key"% '")`n'
			else
				script .= 'walk(' k.dist ', "' %k.dir "Key"% '")`n'
		}
		return script
	}

	static Reset() {
		static HiveDown := false
		this.set_in_field(0)
		this.EnableShift(0)
		if (this.check_pause())
			return
		win := roblox.get()
		this.Fancy.Show("Reset: Starting sequence...")

		Loop 5 {
			if (this.check_pause())
				return
			this.Fancy.Show("Reset: Attempt " A_Index " of 5")
			roblox.activate()
			win := roblox.get()
			PrevKeyDelay := A_KeyDelay
			SetKeyDelay(300)
			Send("{" SC_Esc "}{" SC_R "}{" SC_Enter "}")
			SetKeyDelay(PrevKeyDelay)

			state := 0
			alive_count := 0
			while ((state < 2) && (A_Index <= 60)) {
				if (this.check_pause())
					return
				this.pause_sleep(200)
				if (this.check_pause())
					return
				is_dead := 0
				pBMScreen := Gdip_BitmapFromScreen(win.x "|" win.y "|" win.w "|50")
				if (pBMScreen) {
					is_dead := Gdip_ImageSearch(pBMScreen, bm["general", "empty_health"], , , , , , 10) || this.HealthBar()
					Gdip_DisposeImage(pBMScreen)
				}

				if (state == 0) {
					if (is_dead)
						state := 1
				} else if (state == 1) {
					if (!is_dead) {
						alive_count++
						if (alive_count >= 12) ; 2.4 seconds
							state := 2
					} else {
						alive_count := 0
					}
				}
			}
			if (this.check_pause())
				return
			this.pause_sleep(750)
			if (this.check_pause())
				return

			if (!this.settings["alt"]["claim_hive"]) {
				this.Fancy.Show("Reset: Checking spawn...")
				if (this.DetectSpawn()) {
					if (this.check_pause())
						return
					this.Fancy.Show("Reset: Spawn detected!")
					this.pause_sleep(1000)
					this.Fancy.Hide()
					return
				}
			} else {
				hive_state := this.atHive()
				if (hive_state == "claim_hive" || (hive_state == "absent" && this.DetectSpawn())) {
					if (this.check_pause())
						return
					this.Fancy.Show("Reset: Claiming hive...")
					this.pause_sleep(500)
					if (this.check_pause())
						return
					if (this.ClaimHive(1)) {
						if (this.check_pause())
							return
						this.Fancy.Show("Reset: Hive claimed!")
						this.pause_sleep(1000)
						this.Fancy.Hide()
						return
					}
				}
				if (this.check_pause())
					return
				if (HiveDown)
					SendInput("{" RotDown "}")

				this.Fancy.Show("Reset: Scanning for hive...")
				loop 4 {
					if (this.check_pause())
						return
					this.pause_sleep(250)
					if (this.check_pause())
						return
					pBMScreen := Gdip_BitmapFromScreen(win.x "|" win.y "|" win.w "|" win.h)
					if (!pBMScreen)
						continue

					is_hive := this._CallNativeView("detect_hive_view", pBMScreen)
					Gdip_DisposeImage(pBMScreen)
					if (is_hive) {
						this.Fancy.Show("Reset: Hive located!")
						if (this.check_pause())
							return
						if (HiveDown)
							SendInput("{" RotUp "}")
						Send("{" ZoomOut " 5}")
						this.pause_sleep(1000)
						this.Fancy.Hide()
						return
					}
					if (this.check_pause())
						return
					SendInput("{" RotRight " 4}" ((A_Index == 2) ? ("{" ((HiveDown := !HiveDown) ? RotDown : RotUp) "}") : ""))
				}
			}
		}

		if (this.check_pause())
			return
		this.Fancy.Show("Reset: Failed, reconnecting...")
		this.pause_sleep(1000)
		this.Fancy.Hide()
		roblox.close()
		if (this.Reconnect())
			return
	}

	static HealthBar() {
		detection := 0
		isDead(c) => ((((c) & 0x00FF0000 >= 0x004D0000) && ((c) & 0x00FF0000 <= 0x00830000)) && (((c) & 0x0000FF00 >= 0x00004D00) && ((c) & 0x0000FF00 <= 0x00008300)) && (((c) & 0x000000FF >= 0x0000004D) && ((c) & 0x000000FF <= 0x00000083)))
		try {
			win := roblox.get()
			pBMScreen := Gdip_BitmapFromScreen(win.x + win.w - 100 "|" win.y + win.y_offset "|50|24")
			if (pBMScreen) {
				p := Gdip_GetPixel(pBMScreen, 25, 12)
				if (isDead(p))
					detection := 1
				Gdip_DisposeImage(pBMScreen)
			}
		} catch {
			return 0
		}
		return detection
	}

	static test_hive_prompt() {
		if (this.is_running) {
			status := "stop Alt Macro before testing"
		} else {
			roblox.update()
			win := roblox.get()
			status := win.is_ok ? this.atHive(true) : "Roblox window unavailable"
		}
		label := status == "claim_hive" ? "Claim Hive"
			: status == "make_honey" ? "Make Honey"
			: status == "stop_making_honey" ? "Stop Making Honey"
			: status == "collect_pollen" ? "Collect Pollen"
			: status == "absent" ? "No prompt"
			: status
		ToolTip("Hive prompt: " label, , , 3)
		SetTimer(() => ToolTip(, , , 3), -3000)
	}

	static atHive(manual_test := false) {
		if (!manual_test && this.check_pause())
			return "unknown"
		roblox.activate()
		win := roblox.get()
		capture_h := win.h - win.y_offset
		if (capture_h <= 0)
			return manual_test ? "capture unavailable" : "unknown"
		pBMScreen := Gdip_BitmapFromScreen(win.x "|" win.y + win.y_offset "|" win.w "|" capture_h)
		if (!pBMScreen)
			return manual_test ? "capture failed" : "unknown"

		try {
			result := this._CallNativeView("detect_hive_prompt", pBMScreen)
		} finally {
			Gdip_DisposeImage(pBMScreen)
		}
		return result == 1 ? "claim_hive"
			: result == 2 ? "make_honey"
			: result == 3 ? "stop_making_honey"
			: result == 4 ? "collect_pollen"
			: result == 0 ? "absent"
			: "unknown"
	}

	static DetectSpawn() {
		if (this.check_pause())
			return 0
		roblox.activate()
		win := roblox.get()
		loop 10 {
			if (this.check_pause())
				return 0
			Send("{" ZoomIn "}")
			this.pause_sleep(50)
		}
		if (this.check_pause())
			return 0
		Send("{" RotUp " 12}")
		this.pause_sleep(100)
		if (this.check_pause())
			return 0
		Send("{" RotDown " 4}")

		spawnConfirmed := 0

		loop 8 {
			if (this.check_pause())
				return 0
			this.pause_sleep(250)
			if (this.check_pause())
				return 0
			pBMScreen := Gdip_BitmapFromScreen(win.x "|" win.y "|" win.w "|" win.h)
			if (!pBMScreen)
				continue

			is_spawn := this._CallNativeView("detect_spawn_view", pBMScreen)
			Gdip_DisposeImage(pBMScreen)
			if (is_spawn) {
				spawnConfirmed := 1
				if (this.check_pause())
					return 0
				loop 5 {
					if (this.check_pause())
						return 0
					Send("{" ZoomOut "}")
					this.pause_sleep(50)
				}
				break
			}
			if (this.check_pause())
				return 0
			SendInput("{" RotRight " 4}")
		}
		return spawnConfirmed
	}

	static ActiveHoney() {
		static a := unset
		if (!IsSet(a)) {
			a := Gdip_CreateBitmap(1, 1)
			pGraphics := Gdip_GraphicsFromImage(a)
			Gdip_GraphicsClear(pGraphics, 0xFFFFE280)
			Gdip_DeleteGraphics(pGraphics)
		}

		win := roblox.get()
		if (!win.is_ok)
			return false

		if (this.settings["alt"]["ignore_inactive_honey"])
			return true

		pBMScreen := Gdip_BitmapFromScreen(win.x + win.w // 2 - 90 "|" win.y + win.y_offset "|70|34")
		if (!pBMScreen)
			return false

		if (Gdip_ImageSearch(pBMScreen, a, , , , , , 20) > 0) {
			Gdip_DisposeImage(pBMScreen)
			return true
		}

		Gdip_DisposeImage(pBMScreen)
		return false
	}

	static isDead() {
		static LastDeath := 0
		if ((nowUnix() - LastDeath) < 5)
			return true

		win := roblox.get()
		pBMScreen := Gdip_BitmapFromScreen(win.x + win.w // 2 "|" win.y + win.h // 2 "|" win.w // 2 "|" win.h // 2)
		if (!pBMScreen)
			return false

		if (Gdip_ImageSearch(pBMScreen, bm["general", "died"], , , , , , 20) == 1) {
			Gdip_DisposeImage(pBMScreen)
			LastDeath := nowUnix()
			this.set_in_field(0)
			return true
		}
		Gdip_DisposeImage(pBMScreen)
		return false
	}
	static IsShiftLocked() {
		roblox.update()
		win := roblox.get()
		if (!IsObject(win) || !win.is_ok)
			return -1
		pBMScreen := Gdip_BitmapFromScreen(win.x + 5 "|" win.y + win.h - 54 "|50|50")
		if (!pBMScreen)
			return -1
		res := Gdip_ImageSearch(pBMScreen, bm["general", "shiftlock"], &pos, , , , , 8)
		Gdip_DisposeImage(pBMScreen)
		return (res == 1) ? 1 : 0
	}
}

alt_macro.init()
OnExit((*) => alt_macro.cleanup(true))
F4:: {
	state := alt_macro.IsShiftLocked()
	msg := (state == 1) ? "ShiftLock: ENABLED" : (state == 0 ? "ShiftLock: DISABLED" : "ShiftLock: Roblox unavailable")
	alt_macro.Fancy.Show(msg)
	SetTimer(() => alt_macro.Fancy.Hide(), -2000)
}