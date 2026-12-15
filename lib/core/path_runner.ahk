/************************************************************************
 * @description: Child-process walk engine (ported from Kairos Lib/Core/
 * Path.ahk). Builds a standalone AHK v2 script around a path/pattern's
 * movement text (walk(), gotoRamp(), Rotate(), etc.), pipes it into a
 * fresh AutoHotkey process over stdin, and controls it via WM messages
 * (0x5000: pause/resume/restart/driftcomp). The child holds F14 down
 * while movement is running so the parent can KeyWait on it.
 ***********************************************************************/

#Include "..\utils\config.ahk"

global exe_path64 := (A_Is64bitOS && FileExist(A_WorkingDir "\scripts\bin\AutoHotkey64.exe")) ? (A_WorkingDir "\scripts\bin\AutoHotkey64.exe") : (FileExist("C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe") ? "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" : A_AhkPath)

if !IsSet(FwdKey) {
	global TCFBKey := FwdKey := "sc011"
	global TCLRKey := LeftKey := "sc01e"
	global AFCFBKey := BackKey := "sc01f"
	global AFCLRKey := RightKey := "sc020"
	global RotLeft := "sc033"
	global RotRight := "sc034"
	global RotUp := "sc149"
	global RotDown := "sc151"
	global ZoomIn := "sc017"
	global ZoomOut := "sc018"
	global SC_E := "sc012"
	global SC_R := "sc013"
	global SC_L := "sc026"
	global SC_Esc := "sc001"
	global SC_Enter := "sc01c"
	global SC_LShift := "sc02a"
	global SC_Space := "sc039"
	global SC_1 := "sc002"
	global SC_Slash := "sc035"
}

class Path {
	static GetMultBuffs(movespeed, gh_cfg := -1, hg_cfg := -1, whistle_cfg := -1) {
		target := Round(Float(movespeed), 2)
		w_list := (whistle_cfg >= 0) ? [whistle_cfg] : [0, 1, 2, 3]
		gh_list := (gh_cfg != -1) ? [gh_cfg ? 1 : 0] : [0, 1]
		hg_list := (hg_cfg != -1) ? [hg_cfg ? 1 : 0] : [0, 1]

		best := 0
		best_err := 999.0
		for _, w in w_list {
			wm := 1.0 + 0.01 * w
			loop 13 {
				base := 17 + A_Index
				for _, gh in gh_list {
					for _, hg in hg_list {
						m := (gh ? 1.15 : 1.0) * (hg ? 1.10 : 1.0) * wm
						exact := base * m
						err := Abs(exact - target)
						if (err <= 0.0051) {
							if (!best || err < best_err) {
								best := { base_speed: base, gifted_hasty: gh, hasty_guards: hg, whistles: w, whistle_mult: wm }
								best_err := err
							}
						}
					}
				}
			}
			if (best)
				return best
		}

		gh := (gh_cfg != -1) ? (gh_cfg ? 1 : 0) : 0
		hg := (hg_cfg != -1) ? (hg_cfg ? 1 : 0) : 0
		w := (whistle_cfg >= 0) ? whistle_cfg : 0
		wm := 1.0 + 0.01 * w
		div := (gh ? 1.15 : 1.0) * (hg ? 1.10 : 1.0) * wm
		return { base_speed: Round(Float(movespeed) / div, 4), gifted_hasty: gh, hasty_guards: hg, whistles: w, whistle_mult: wm }
	}

	static KeyVars() {
		return
		(
			'
			global FwdKey := "' FwdKey '"
			global LeftKey := "' LeftKey '"
			global BackKey := "' BackKey '"
			global RightKey := "' RightKey '"
			global RotLeft := "' RotLeft '"
			global RotRight := "' RotRight '"
			global RotUp := "' RotUp '"
			global RotDown := "' RotDown '"
			global ZoomIn := "' ZoomIn '"
			global ZoomOut := "' ZoomOut '"
			global SC_E := "' SC_E '"
			global SC_R := "' SC_R '"
			global SC_L := "' SC_L '"
			global SC_Esc := "' SC_Esc '"
			global SC_Enter := "' SC_Enter '"
			global SC_LShift := "' SC_LShift '"
			global SC_Space := "' SC_Space '"
			global SC_1 := "' SC_1 '"
			global SC_Slash := "' SC_Slash '"
			global TCFBKey := "' TCFBKey '"
			global AFCFBKey := "' AFCFBKey '"
			global TCLRKey := "' TCLRKey '"
			global AFCLRKey := "' AFCLRKey '"
			'
		)
	}

	static currentWalk := { pid: "", name: "" }
	static active_pids := Map()
	static active_hive_slot := 0
	static last_error := ""
	static SprinklerImages := ["saturator"]
	static FieldSize := Map(
		"sunflower", { width: 33, height: 20 }
		, "dandelion", { width: 36, height: 18 }
		, "mushroom", { width: 32, height: 23 }
		, "blueflower", { width: 43, height: 17 }
		, "clover", { width: 29, height: 26 }
		, "strawberry", { width: 22, height: 26 }
		, "spider", { width: 28, height: 26 }
		, "bamboo", { width: 39, height: 18 }
		, "pineapple", { width: 33, height: 23 }
		, "stump", { width: 11, height: 9 }
		, "cactus", { width: 33, height: 18 }
		, "pumpkin", { width: 33, height: 17 }
		, "pinetree", { width: 31, height: 23 }
		, "rose", { width: 31, height: 20 }
		, "mountaintop", { width: 24, height: 28 }
		, "pepper", { width: 27, height: 21 }
		, "coconut", { width: 30, height: 21 }
	)

	static GetFieldSize(field) {
		f := StrLower(StrReplace(field, " "))
		return this.FieldSize.Has(f) ? this.FieldSize[f] : { width: 30, height: 20 }
	}

	static Execute(movement, name := "", timeout := 120, vars := "") {
		if !this.Run(movement, name, vars)
			return false
		KeyWait "F14", "D T5 L"
		KeyWait "F14", "T" timeout " L"
		this.End()
		return true
	}

	static Run(movement, name := "", vars := "", loops := 1, simulateSetup := false, configSection := "alt") {
		this.End()
		script := this.Build(movement, name, vars, loops, simulateSetup, configSection)
		shell := ComObject("WScript.Shell")
		exec := shell.Exec('"' exe_path64 '" /script /force *')
		exec.StdIn.Write(script), exec.StdIn.Close()

		DetectHiddenWindows true
		if WinWait("ahk_class AutoHotkey ahk_pid " exec.ProcessID, , 4) {
			DetectHiddenWindows false
			this.active_pids[exec.ProcessID] := true
			this.currentWalk := { pid: exec.ProcessID, name: name, loops: loops }
			return true
		} else {
			DetectHiddenWindows false
			this.last_error := ""
			if (exec.Status == 1) {
				try this.last_error := exec.StdErr.ReadAll()
			}
			return false
		}
	}

	static Build(movement, name := "", vars := "", loops := 1, simulateSetup := false, configSection := "alt") {
		Config.ReadIni()
		imgStr := "["
		for index, imgName in this.SprinklerImages
			imgStr .= '"' imgName '", '
		imgStr := RTrim(imgStr, ", ") "]"

		is_path_runner := (configSection == "path_runner")
		is_path := InStr(name, "gtf-") || InStr(movement, "gotoRamp()")
		if (is_path) {
			simulateSetup := false
			loops := 1
		}

		field := StrLower(StrReplace(Config.Get(configSection, "default_field", Config.Get("alt", "default_field", "pepper")), " "))
		dims := this.GetFieldSize(field)
		movespeed := Config.Get(configSection, "move_speed", Config.Get("alt", "move_speed", 29))
		gifted_hasty_cfg := Integer(Config.Get(configSection, "gifted_hasty", Config.Get("alt", "gifted_hasty", -1)))
		hasty_guards_cfg := Integer(Config.Get(configSection, "hasty_guards", Config.Get("alt", "hasty_guards", -1)))
		whistles_cfg := Integer(Config.Get(configSection, "whistles", Config.Get("alt", "whistles", -1)))
		ms_prof := Path.GetMultBuffs(movespeed, gifted_hasty_cfg, hasty_guards_cfg, whistles_cfg)
		shiftlock := Config.Get(configSection, "shift_lock", Config.Get("alt", "shift_lock", 0))
		sprinkler_y := Config.Get(configSection, "sprinkler_y", Config.Get("alt", "sprinkler_y", 0))
		sprinkler_x := Config.Get(configSection, "sprinkler_x", Config.Get("alt", "sprinkler_x", 0))
		rot_lr_amt := Config.Get(configSection, "rot_lr_amount", Config.Get("alt", "rot_lr_amount", 0))
		rot_lr_dir := Config.Get(configSection, "rot_lr_dir", Config.Get("alt", "rot_lr_dir", "Right"))
		use_tool := Config.Get(configSection, "use_tool", Config.Get("alt", "use_tool", 0)) ? 1 : 0
		cam_pitch := Config.Get(configSection, "camera_pitch", Config.Get("alt", "camera_pitch", 4))
		alt_num := Config.Get(configSection, "alt_number", Config.Get("alt", "alt_number", 1))
		hive_slot := (this.HasOwnProp("active_hive_slot") && this.active_hive_slot) ? this.active_hive_slot : Config.Get(configSection, "hive_slot", Config.Get("alt", "hive_slot", 1))
		y_off := (IsSet(roblox) && IsObject(roblox.Get()) && roblox.Get().y_offset != 0) ? roblox.Get().y_offset : 32

		patternName := Config.Get(configSection, "pattern", Config.Get("alt", "pattern", "general_booster"))
		if (name != "") {
			SplitPath(name, , , , &nameNoExt)
			if (nameNoExt != "")
				patternName := nameNoExt
		}

		custom_injections := ""
		if RegExMatch(movement, "is)/\*+\s*PATTERN CUSTOM SETTINGS\s*([\s\S]*?)\*+/", &match) {
			for line in StrSplit(match[1], "`n", "`r") {
				line := Trim(line)
				if RegExMatch(line, "i)^(\w+)\s*:=\s*([^|]+)", &varMatch) {
					k := Trim(varMatch[1])
					defVal := Trim(varMatch[2])
					cfgVal := Config.Get("pattern_" patternName, k, defVal)
					custom_injections .= "global " k " := " cfgVal "`r`n`t`t`t"
				}
			}
		}

		classes_block := ""
		clean_movement := ""
		pos := 1
		len := StrLen(movement)
		while RegExMatch(movement, "i)class\s+([A-Za-z0-9_]+)\s*\{", &match, pos) {
			clean_movement .= SubStr(movement, pos, match.Pos - pos)
			brace_depth := 1
			idx := match.Pos + match.Len
			start_idx := match.Pos
			while (idx <= len && brace_depth > 0) {
				ch := SubStr(movement, idx, 1)
				if (ch == "{")
					brace_depth++
				else if (ch == "}")
					brace_depth--
				idx++
			}
			class_code := SubStr(movement, start_idx, idx - start_idx)
			classes_block .= class_code "`r`n`r`n"
			pos := idx
		}
		clean_movement .= SubStr(movement, pos)

		focus_roblox_block := '
		(
			FocusRobloxAndCenterMouse() {
				try {
					target_hwnd := (IsSet(TargetHwnd) && TargetHwnd && DllCall("IsWindow", "ptr", TargetHwnd)) ? TargetHwnd : 0
					if (target_hwnd) {
						WinActivate("ahk_id " target_hwnd)
						Roblox.get_client_pos(target_hwnd)
					} else {
						Roblox.Activate()
						Roblox.Update()
					}
					win := Roblox.Get()
					if (IsObject(win) && win.is_ok) {
						WinActivate("ahk_id " win.hwnd)
						MouseMove(win.x + (win.w // 2), win.y + (win.h // 2))
					} else {
						WinActivate("ahk_exe RobloxPlayerBeta.exe")
						MouseMove(A_ScreenWidth // 2, A_ScreenHeight // 2)
					}
					Sleep 100
				}
			}
		)'

		runner_entry := ""
		if (is_path_runner) {
			runner_entry := focus_roblox_block '
			(
				runner_main() {
					global target_loops, index, SimSetup, UseToolVal, shiftlock
					allow_boostbar(0)
					FocusRobloxAndCenterMouse()
					if (SimSetup) {
						SimulateFieldSetup()
					} else if (shiftlock) {
						EnableShift(1)
						Sleep 100
					}
					if (UseToolVal) {
						Click("down")
						Sleep 50
					}
					while (target_loops == 0 || index < target_loops) {
						if (UseToolVal && !GetKeyState("LButton"))
							Click("down")
						start()
						if (target_loops > 0 && index >= target_loops)
							break
						Sleep 200
					}
					allow_boostbar(0)
					if (UseToolVal)
						try Click("up")
					ExitApp()
				}
				
				runner_main()
				return
			)'
		} else {
			runner_entry := focus_roblox_block "`r`n`t`t`tFocusRobloxAndCenterMouse()`r`n`t`t`tstart()`r`n`t`t`treturn"
		}

		script :=
		(
			'
			#SingleInstance Off
			#NoTrayIcon
			Persistent()
			SetWorkingDir "' A_WorkingDir '"
			ProcessSetPriority("AboveNormal")
			KeyHistory 0
			ListLines 0
			DetectHiddenWindows 1
			CoordMode "Mouse", "Screen"
			CoordMode "Pixel", "Screen"
			CoordMode "ToolTip", "Screen"
			SendMode "Event"
			OnExit(ExitFunc)
			#Include "' A_WorkingDir '\lib\core\Gdip_All.ahk"
			#Include "' A_WorkingDir '\lib\core\Gdip_ImageSearch.ahk"
			#Include "' A_WorkingDir '\lib\utils\utility.ahk"
			#Include "' A_WorkingDir '\lib\core\roblox.ahk"
			#Include "' A_WorkingDir '\lib\core\movement.ahk"
			#Include "' A_WorkingDir '\lib\utils\JSON.ahk"
			#Include "' A_WorkingDir '\lib\core\IPC.ahk"
			
			global movespeed := ' movespeed '
			global HastyGuards := ' (ms_prof.hasty_guards ? 1 : 0) '
			global GiftedHasty := ' (ms_prof.gifted_hasty ? 1 : 0) '
			global Whistles := ' ms_prof.whistles '
			global WhistleMult := ' ms_prof.whistle_mult '
			global both := (HastyGuards && GiftedHasty)
			global BaseMovespeed := ' ms_prof.base_speed '
			global movespeed_detect_interval := ' Max(8, Round(1000 / Max(1, Min(120, Max(25, Integer(Config.Get("detection", "polling_rate_hz", 60))))))) '
			global PollingRateHz := ' Min(120, Max(25, Integer(Config.Get("detection", "polling_rate_hz", 60)))) '
			global ShowCaptureTooltip := ' Config.Get("detection", "show_capture_tooltip", 0) '
			global PreferredCaptureMode := "' Config.Get("detection", "capture_mode", "wgc") '"
			
			global pToken := Gdip_Startup()
			#Include "' A_WorkingDir '\lib\utils\bitmap_manager.ahk"
			bm.Init()
			global bitmaps := bm.bitmaps
			if (bm.Has("general")) {
				for k, v in bm["general"]
					bitmaps[k] := v
			}
			
			global offsetY := ' y_off '
			global SprinklerImages := ' imgStr '
			' this.KeyVars() '
			Roblox.start_tracker()
			Roblox.Update()
			
			global MoveSys := Movement()
			MoveSys.hive_slot := ' hive_slot '
			MoveSys.is_claimed := ' Config.Get(configSection, "claim_hive", Config.Get("alt", "claim_hive", 1)) '
			MoveSys.pitch := ' cam_pitch '
			
			global field := "' field '"
			global fieldWidth := ' dims.width '
			global fieldHeight := ' dims.height '
			global size := ' Config.Get(configSection, "pattern_size", Config.Get("alt", "pattern_size", 1)) '
			global reps := ' Config.Get(configSection, "pattern_width", Config.Get("alt", "pattern_width", 1)) '
			global pitch := ' cam_pitch '
			global shiftlock := ' shiftlock '
			global MoveMethod := "' Config.Get(configSection, "move_method", Config.Get("alt", "move_method", "cannon")) '"
			global AltNumber := ' alt_num '
			global SessionStartUnix := ' Config.Get("alt", "session_start_unix", 0) '
			global SprinklerY := ' sprinkler_y '
			global SprinklerX := ' sprinkler_x '
			global RotAmt := ' rot_lr_amt '
			global RotDir := "' rot_lr_dir '"
			global UseToolVal := ' use_tool '
			global SimSetup := ' (simulateSetup ? 1 : 0) '
			
			gotoRamp() => MoveSys.GotoRamp()
			gotoCannon() => MoveSys.GotoCannon()
			Reset() => MoveSys.ResetCharacter()
			
			walk(tiles, dir1, dir2?) => MoveSys.Walk(tiles, dir1, dir2?)
			move(tiles) => MoveSys.Move(tiles)
			FieldDriftCompensate() => MoveSys.FieldDriftCompensate()
			LocateSprinkler(&x:="", &y:="") => MoveSys.LocateSprinkler(&x, &y)
			
			Rotate(n) {
				if (n = 0)
					return
				send "{" (n > 0 ? RotRight : RotLeft) " " Abs(n) "}"
				sleep 50
			}
			
			EnableShift(state := 0) {
				Roblox.Update()
				win := Roblox.Get()
				if (!IsObject(win) || !win.is_ok)
					return
				if (!WinActive("ahk_id " win.hwnd)) {
					if (state == 0)
						return
					Roblox.Activate()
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
						send "{" SC_LShift "}"
						sleep 100
					} else {
						break
					}
				}
				sleep 50
			}
			
			nm_CameraRotation(Dir, count) {
				Static LR := 0, UD := 0, init := OnExit((*) => send("{" Rot%(LR > 0 ? "Left" : "Right")% " " Mod(Abs(LR), 8) "}{" Rot%(UD > 0 ? "Up" : "Down")% " " Abs(UD) "}"), -1)
				send "{" Rot%Dir% " " count "}"
				Switch Dir,0 {
					Case "Left": LR -= count
					Case "Right": LR += count
					Case "Up": UD -= count
					Case "Down": UD += count
				}
			}
			
			allow_boostbar(state := 1) {
				static is_allowed := 0
				is_allowed := state ? 1 : 0
				payload := Map("action", "pattern_boost_gate", "allowed", is_allowed)
				try IPC.send_message("boost_bar.ahk ahk_class AutoHotkey", 1, payload)
				if (IsSet(MasterPid) && MasterPid != "") {
					try IPC.send_message("ahk_pid " MasterPid, 1, payload)
				}
			}
			
			' custom_injections '
			' vars '
			global TargetHwnd := IsSet(TargetHwnd) ? TargetHwnd : 0
			global index := 0
			OnMessage(0x5000, IPC_Receive_Control)
			
			IPC_Receive_Control(wParam, lParam, *) {
				global UseToolVal
				if (wParam = 1) {
					MoveSys.Pause()
					MoveSys.ReleaseAllKeys()
					allow_boostbar(0)
					if (UseToolVal)
						try Click("up")
				} else if (wParam = 0) {
					MoveSys.Resume()
					allow_boostbar(1)
					if (UseToolVal)
						try Click("down")
				} else if (wParam = 2) {
					FocusRobloxAndCenterMouse()
					SetTimer(start, -1)
				} else if (wParam = 3) {
					SetTimer(TriggerDriftComp, -1)
				} else if (wParam = 4) {
					ExitApp()
				}
			}
			
			global target_loops := ' loops '
			
			SimulateFieldSetup() {
				global SprinklerY, SprinklerX, RotAmt, RotDir, pitch, shiftlock, UseToolVal
				MoveSys.is_running := true
				EnableShift(0)
				
				if (SprinklerY != 0) {
					key := (SprinklerY > 0) ? FwdKey : BackKey
					MoveSys.Walk(Abs(SprinklerY), key)
				}
				if (SprinklerX != 0) {
					key := (SprinklerX > 0) ? RightKey : LeftKey
					MoveSys.Walk(Abs(SprinklerX), key)
				}
				if (SprinklerY != 0 || SprinklerX != 0)
					Sleep(100)
				Send("{" SC_1 "}")
				Sleep(500)
			
				if (RotAmt > 0 && RotAmt <= 8) {
					lr_key := (RotDir == "Left") ? RotLeft : RotRight
					Send("{" lr_key " " RotAmt "}")
					Sleep(100)
				}
				diff := pitch - 4
				if (diff > 0) {
					Send("{" RotDown " " diff "}")
					Sleep(100)
				} else if (diff < 0) {
					Send("{" RotUp " " Abs(diff) "}")
					Sleep(100)
				}
			
				if (shiftlock) {
					EnableShift(1)
					Sleep(100)
				}
			
				if (UseToolVal) {
					Click("down")
				}
			}
			
			' runner_entry '
			
			' classes_block '
			
			start() {
				global index
				index++
				' custom_injections '
				MoveSys.is_running := true
				send "{F14 down}"
				' clean_movement '
				send "{F14 up}"
				MoveSys.is_running := false
			}
			
			TriggerDriftComp() {
				MoveSys.is_running := true
				send "{F14 down}"
				MoveSys.FieldDriftCompensate()
				send "{F14 up}"
				MoveSys.is_running := false
			}
			
			ExitFunc(*) {
				allow_boostbar(0)
				try Click("up")
				MoveSys.Stop()
				ToolTip(, , , 2)
				EnableShift(0)
				Send "{' LeftKey ' up}{' RightKey ' up}{' FwdKey ' up}{' BackKey ' up}{' SC_Space ' up}{F14 up}{' SC_E ' up}"
				try Gdip_Shutdown(pToken)
			}
			'
		)
		return script
	}

	static Pause() => this.PostControl(1)
	static Resume() => this.PostControl(0)

	static IsRunning() {
		if (!this.currentWalk.HasOwnProp("pid") || !this.currentWalk.pid)
			return false
		if !ProcessExist(this.currentWalk.pid) {
			this.currentWalk.pid := ""
			return false
		}
		return true
	}

	static RunFile(filePath, name := "", vars := "", loops := 1, simulateSetup := false, configSection := "path_runner") {
		if (!FileExist(filePath))
			return false
		content := FileRead(filePath)
		if (name == "") {
			SplitPath(filePath, &outFileName)
			name := outFileName
		}
		return this.Run(content, name, vars, loops, simulateSetup, configSection)
	}

	static ExecuteFile(filePath, name := "", timeout := 120, vars := "") {
		if (!FileExist(filePath))
			return false
		content := FileRead(filePath)
		if (name == "") {
			SplitPath(filePath, &outFileName)
			name := outFileName
		}
		return this.Execute(content, name, timeout, vars)
	}

	static PostControl(wParam) {
		if (!this.currentWalk.HasOwnProp("pid") || this.currentWalk.pid = "")
			return false
		DetectHiddenWindows true
		sent := false
		if WinExist("ahk_class AutoHotkey ahk_pid " this.currentWalk.pid) {
			try PostMessage(0x5000, wParam, 0, , "ahk_class AutoHotkey ahk_pid " this.currentWalk.pid), sent := true
		}
		DetectHiddenWindows false
		return sent
	}

	static is_ending := false
	static End() {
		if (this.is_ending)
			return
		this.is_ending := true

		DetectHiddenWindows true
		pids_to_kill := []
		if (this.currentWalk.HasOwnProp("pid") && this.currentWalk.pid) {
			pids_to_kill.Push(this.currentWalk.pid)
		}
		if (this.HasOwnProp("active_pids")) {
			for pid, _ in this.active_pids {
				if (pid && ProcessExist(pid))
					pids_to_kill.Push(pid)
			}
		}

		for _, pid in pids_to_kill {
			if !ProcessExist(pid)
				continue
			try PostMessage(0x5000, 4, 0, , "ahk_class AutoHotkey ahk_pid " pid)
			try WinClose "ahk_class AutoHotkey ahk_pid " pid
		}

		if (pids_to_kill.Length > 0) {
			start_wait := A_TickCount
			while (A_TickCount - start_wait < 60) {
				all_closed := true
				for _, pid in pids_to_kill {
					if ProcessExist(pid) {
						all_closed := false
						break
					}
				}
				if (all_closed)
					break
				Sleep 5
			}
		}

		for _, pid in pids_to_kill {
			if ProcessExist(pid) {
				try ProcessClose(pid)
			}
		}

		if (this.HasOwnProp("active_pids"))
			this.active_pids.Clear()
		this.currentWalk := { pid: "", name: "" }
		DetectHiddenWindows false
		this.ReleaseAllKeysRepeatedly()
		this.is_ending := false
	}

	static ReleaseAllKeysRepeatedly() {
		keys := ["w", "a", "s", "d", "Up", "Down", "Left", "Right", "Space", "Shift", "F15", ",", ".", "pgup", "pgdn"]
		prev_delay := A_KeyDelay
		SetKeyDelay(-1, -1)
		for k in keys {
			try SendEvent("{" k " up}")
		}
		SetKeyDelay(prev_delay)
		try Click("up")
	}
}

OnExit((*) => (Path.ReleaseAllKeysRepeatedly(), Path.End()))