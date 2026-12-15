/***********************************************************
 * @description: Functions for automating the Roblox window
 * @author SP (Merged & Refactored), FenixJK (WindowTracker)
 ***********************************************************/
#Include "*i Gdip_All.ahk"
#Include "*i Gdip_ImageSearch.ahk"
#Include "*i ..\utils\bitmap_manager.ahk"

class roblox {
	static state := { hwnd: 0, x: 0, y: 0, w: 0, h: 0, y_offset: 0, y_offset_detected: false, is_ok: false, ok: false, ts: 0 }
	static interval := 250
	static is_tracking := false
	static tracker_func := ObjBindMethod(roblox, "update")
	static hook := 0
	static hook_cb := 0
	static native_y_offset_fn := 0
	static native_y_offset_checked := false

	static _init_native_y_offset() {
		if (this.native_y_offset_checked)
			return
		this.native_y_offset_checked := true
		dll_path := A_ScriptDir "\scripts\bin\screen_detect.dll"
		if (!FileExist(dll_path))
			dll_path := A_ScriptDir "\..\bin\screen_detect.dll"
		if (!FileExist(dll_path))
			dll_path := A_ScriptDir "\..\..\scripts\bin\screen_detect.dll"
		if (!FileExist(dll_path))
			return
		h_mod := DllCall("LoadLibrary", "Str", dll_path, "Ptr")
		if (!h_mod)
			return
		fn := DllCall("GetProcAddress", "Ptr", h_mod, "AStr", "detect_y_offset", "Ptr")
		if (fn)
			this.native_y_offset_fn := fn
	}

	static _on_win_event(hWinEventHook, event, hwnd, idObject, idChild, idEventThread, dwmsEventTime) {
		if (hwnd == roblox.state.hwnd && idObject == 0)
			roblox.update()
	}

	static start_tracker(interval := 250) {
		this.interval := interval
		this.update()
		this.is_tracking := true

		if (!this.hook) {
			this.hook_cb := CallbackCreate(ObjBindMethod(roblox, "_on_win_event"), "F", 7)
			this.hook := DllCall("SetWinEventHook"
				, "uint", 0x000A
				, "uint", 0x000B
				, "ptr", 0
				, "ptr", this.hook_cb
				, "uint", 0
				, "uint", 0
				, "uint", 0)
		}

		SetTimer(this.tracker_func, interval)
	}

	static stop_tracker() {
		this.is_tracking := false
		SetTimer(this.tracker_func, 0)
		if (this.hook) {
			DllCall("UnhookWinEvent", "ptr", this.hook)
			this.hook := 0
		}
		if (this.hook_cb) {
			CallbackFree(this.hook_cb)
			this.hook_cb := 0
		}
	}

	static get() {
		return this.state
	}

	static update(*) {
		hwnd := this.get_hwnd()
		if (!hwnd) {
			this.state := { hwnd: 0, x: 0, y: 0, w: 0, h: 0, y_offset: 0, y_offset_detected: false, is_ok: false, ok: false, ts: A_TickCount }
			return
		}

		if (this.state.hwnd != hwnd) {
			this.state.hwnd := hwnd
			this.state.y_offset := 0
			this.state.y_offset_detected := false
		}

		this.state.is_ok := this.get_client_pos(hwnd)
		this.state.ok := this.state.is_ok
		this.state.ts := A_TickCount

		static last_offset_scan := 0
		if (this.state.is_ok && !this.state.y_offset_detected && this.state.y_offset == 0 && (A_TickCount - last_offset_scan > 1000)) {
			last_offset_scan := A_TickCount
			failed := false
			this.get_y_offset(hwnd, &failed, true)
			if (failed && IsSet(kairos_main) && kairos_main.is_running && IsSet(StateManager))
				StateManager.Set("system", "y_offset_warning", 1)
		}
	}

	static get_hwnd() {
		if (IsSet(TargetHwnd) && TargetHwnd && DllCall("IsWindow", "ptr", TargetHwnd))
			return TargetHwnd
		if (hwnd := WinExist("Roblox ahk_exe RobloxPlayerBeta.exe"))
			return hwnd
		else if (WinExist("Roblox ahk_exe ApplicationFrameHost.exe")) {
			try return ControlGetHwnd("ApplicationFrameInputSinkWindow1")
			catch TargetError
				return 0
		}
		return 0
	}

	static get_client_pos(hwnd?) {
		if (!IsSet(hwnd))
			hwnd := this.get_hwnd()

		try {
			WinGetClientPos(&x, &y, &w, &h, "ahk_id " hwnd)
			this.state.x := x
			this.state.y := y
			this.state.w := w
			this.state.h := h
			return true
		} catch TargetError {
			this.state.x := 0, this.state.y := 0, this.state.w := 0, this.state.h := 0
			return false
		}
	}

	static get_y_offset(hwnd?, &has_failed?, should_not_focus?) {
		if (!IsSet(hwnd))
			hwnd := this.get_hwnd()

		if (IsSet(has_failed)) {
			has_failed := false
		}

		if (hwnd && hwnd == this.state.hwnd && (this.state.y_offset_detected || this.state.y_offset != 0))
			return this.state.y_offset

		if (!WinExist("ahk_id " hwnd)) {
			if (IsSet(has_failed))
				has_failed := true
			return 0
		}

		if (!IsSet(should_not_focus) || !should_not_focus)
			this.activate()

		this._init_native_y_offset()
		this.get_client_pos(hwnd)

		if (this.native_y_offset_fn && this.state.w > 20 && this.state.h > 20) {
			top_h := Min(200, this.state.h)
			pBMTop := Gdip_BitmapFromScreen(this.state.x "|" this.state.y "|" this.state.w "|" top_h)
			if (pBMTop) {
				stride := 0, scan0 := 0, bitmapData := ""
				if (Gdip_LockBits(pBMTop, 0, 0, this.state.w, top_h, &stride, &scan0, &bitmapData, 1) == 0) {
					try y_off := DllCall(this.native_y_offset_fn, "Ptr", scan0, "Int", this.state.w, "Int", top_h, "Int", stride, "Int")
					finally Gdip_UnlockBits(pBMTop, &bitmapData)
					Gdip_DisposeImage(pBMTop)
					if (y_off >= 0) {
						this.state.y_offset := y_off
						this.state.y_offset_detected := true
						if (IsSet(StateManager))
							StateManager.Set("system", "y_offset_warning", 0)
						return this.state.y_offset
					}
				} else {
					Gdip_DisposeImage(pBMTop)
				}
			}
		}

		if (!IsSet(bm) || !HasMethod(bm, "Has") || !bm.Has("general", "top_pollen") || !bm.Has("general", "top_pollen_fill")) {
			if (IsSet(has_failed))
				has_failed := true
			return 0
		}

		scan_region := (this.state.x + (this.state.w // 2)) "|" this.state.y "|60|100"

		max_tries := (IsSet(should_not_focus) && should_not_focus) ? 5 : 20
		loop max_tries {
			pBMScreen := Gdip_BitmapFromScreen(scan_region)
			if (!pBMScreen)
				continue

			has_top := Gdip_ImageSearch(pBMScreen, bm["general", "top_pollen"], &pos, , , , , 15)
			if (has_top == 1) {
				idx := InStr(pos, ",")
				x_pos := Integer(SubStr(pos, 1, idx - 1))
				y_pos := Integer(SubStr(pos, idx + 1))

				has_fill := Gdip_ImageSearch(pBMScreen, bm["general", "top_pollen_fill"], , x_pos, y_pos, x_pos + 41, y_pos + 10, 15)
				if (has_fill == 0) {
					Gdip_DisposeImage(pBMScreen)
					this.state.y_offset := y_pos - 14
					this.state.y_offset_detected := true
					if (IsSet(StateManager))
						StateManager.Set("system", "y_offset_warning", 0)
					return this.state.y_offset
				}
			}

			Gdip_DisposeImage(pBMScreen)

			if (A_Index == max_tries) {
				if (IsSet(has_failed)) {
					has_failed := true
				}
				return 0
			}
			Sleep(25)
		}
		return 0
	}

	static activate() {
		try {
			if (IsSet(TargetHwnd) && TargetHwnd && DllCall("IsWindow", "ptr", TargetHwnd)) {
				WinActivate("ahk_id " TargetHwnd)
				return 1
			}
			WinActivate "ahk_exe RobloxPlayerBeta.exe"
			return 1
		} catch
			return 0
	}

	static is_focused() {
		hwnd := this.state.hwnd ? this.state.hwnd : this.get_hwnd()
		if (!hwnd)
			return false

		active_hwnd := WinActive("A")
		if (!active_hwnd)
			return false

		if (active_hwnd == hwnd)
			return true

		try {
			if (WinGetPID("ahk_id " active_hwnd) == WinGetPID("ahk_id " hwnd))
				return true
		}

		if (WinActive("Roblox ahk_exe ApplicationFrameHost.exe"))
			return true

		return false
	}

	static is_active() {
		return this.is_focused()
	}

	static close() {
		hwnd := this.get_hwnd()
		if (!hwnd)
			return

		this.activate()
		PrevKeyDelay := A_KeyDelay
		SetKeyDelay 250 + PrevKeyDelay
		esc_key := (IsSet(SC_Esc) && SC_Esc) ? "{" SC_Esc "}" : "{Esc}"
		l_key := (IsSet(SC_L) && SC_L) ? "{" SC_L "}" : "{l}"
		enter_key := (IsSet(SC_Enter) && SC_Enter) ? "{" SC_Enter "}" : "{Enter}"
		send esc_key l_key enter_key
		SetKeyDelay PrevKeyDelay

		try WinClose "Roblox"
		sleep 500
		try WinClose "Roblox"
		sleep 4500

		; (+) We can keep adding more custom roblox bootstrappers into this list.
		for p in ComObjGet("winmgmts:").ExecQuery("SELECT * FROM Win32_Process WHERE Name LIKE '%Roblox%' OR CommandLine LIKE '%ROBLOXCORPORATION%' OR Name LIKE '%Bloxstrap%' OR Name LIKE '%Voidstrap%' Or Name LIKE '%Fishstrap%' Or Name LIKE '%FrostStrap%'")
			ProcessClose p.ProcessID
	}

	static join(link := "") {
		link := Trim(link)
		linkCode := ""

		if RegExMatch(link, "i)(?:privateServerLinkCode|linkCode|joinCode)=([^&]+)", &m) {
			linkCode := m[1]
		} else if (StrLen(link) >= 20 && !InStr(link, "/") && !InStr(link, "=") && !InStr(link, " ")) {
			linkCode := link
		}

		if (linkCode != "") {
			try Run('roblox://placeID=1537690962&linkCode=' linkCode)
		} else if RegExMatch(link, "i)share\?code=([a-f0-9]{32})", &m) {
			try Run('roblox://navigation/share_links?code=' m[1] '&type=Server')
		} else if InStr(link, "roblox://") {
			try Run(link)
		} else if (link != "") {
			try Run(link)
		} else {
			try Run('roblox://placeID=1537690962')
		}
	}
}