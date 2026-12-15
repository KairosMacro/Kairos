#Requires AutoHotkey v2.0
#SingleInstance Force
#Warn VarUnset, Off
Persistent()

#Include "..\lib\webview2\WebViewToo.ahk"
#Include "..\lib\utils\JSON.ahk"
#Include "..\lib\utils\config.ahk"
#Include "..\lib\state_manager.ahk"
#Include "..\lib\ipc_router.ahk"

#Include "home\feature.ahk"
#Include "warns\feature.ahk"
#Include "boost_bar\feature.ahk"
#Include "tracker\feature.ahk"
#Include "stat_monitor\feature.ahk"
#Include "path_runner\feature.ahk"
#Include "comms\feature.ahk"
#Include "macro_settings\feature.ahk"
#Include "alt\feature.ahk"
#Include "credits\feature.ahk"

class KairosUI {
	static Web := ""
	static Router := ""
	static Width := 880
	static Height := 560
	static IsExiting := false
	static UiReady := false
	static IsRevealed := false
	static OnUiReadyCallback := ""
	static ReloadCtxPath := A_Temp "\kairos_reload_ctx.json"

	static FnWmClose := (w, l, m, h) => KairosUI.OnWmClose(h)
	static FnWmSysCommand := (w, l, m, h) => KairosUI.OnWmSysCommand(w, h)
	static FnWmWindowPos := (w, l, m, h) => KairosUI.OnWmWindowPos(m, h)

	static SyncAllSlices() {
		if (!this.Router)
			return
		HomeFeature.Init(this.Router)
		TrackerFeature.Init(this.Router)
		WarnsFeature.Init(this.Router)
		BoostBarFeature.Init(this.Router)
		StatMonitorFeature.Init(this.Router)
		CommsFeature.Init(this.Router)
		PathRunnerFeature.Init(this.Router)
		MacroSettingsFeature.Init(this.Router)
		AltFeature.Init(this.Router)
		CreditsFeature.Init(this.Router)
	}

	static Init(startHidden := false, onUiReady := "") {
		if (this.Web)
			return

		this.UiReady := false
		this.IsRevealed := !startHidden
		this.OnUiReadyCallback := onUiReady

		this.Web := WebViewToo(, , , True)
		this.Web.Gui.Title := "Kairos Macro"
		this.Web.Gui.BackColor := "18191c"
		try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", this.Web.Gui.Hwnd, "int", 20, "int*", 1, "int", 4)
		try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", this.Web.Gui.Hwnd, "int", 19, "int*", 1, "int", 4)

		this.Web.Gui.OnEvent("Close", (*) => KairosUI.OnExit())
		this.Web.Gui.OnEvent("Escape", (*) => KairosUI.OnExit())
		OnMessage(0x0010, this.FnWmClose)
		OnMessage(0x0112, this.FnWmSysCommand)
		OnMessage(0x0003, this.FnWmWindowPos)
		OnMessage(0x0046, this.FnWmWindowPos)
		OnMessage(0x0047, this.FnWmWindowPos)
		OnMessage(0x0232, this.FnWmWindowPos)
		OnExit((*) => KairosUI.Cleanup())

		try {
			settings := this.Web.CoreWebView2.Settings
			settings.AreDefaultContextMenusEnabled := false
			settings.IsZoomControlEnabled := false
			settings.IsStatusBarEnabled := false
			settings.IsSwipeNavigationEnabled := false
			settings.AreBrowserAcceleratorKeysEnabled := true
		}

		try {
			this.Web.PermissionRequested((thisPtr, senderPtr, argsPtr, *) => (
				args := WebView2.PermissionRequestedEventArgs(argsPtr),
				args.State := 1,
				args.Handled := 1
			))
		}

		this.Router := IpcRouter(this.Web)

		HomeFeature.Init(this.Router)
		TrackerFeature.Init(this.Router)
		WarnsFeature.Init(this.Router)
		BoostBarFeature.Init(this.Router)
		StatMonitorFeature.Init(this.Router)
		CommsFeature.Init(this.Router)
		PathRunnerFeature.Init(this.Router)
		MacroSettingsFeature.Init(this.Router)
		AltFeature.Init(this.Router)
		CreditsFeature.Init(this.Router)

		if (IsSet(kairos_main)) {
			this.Router.Register("macro:start", (p, m) => (kairos_main.on_start(), Map("action", "start", "status", "ok")))
			this.Router.Register("macro:pause", (p, m) => (kairos_main.on_pause(), Map("action", "pause", "status", "ok")))
			this.Router.Register("macro:stop", (p, m) => (kairos_main.on_stop(), Map("action", "stop", "status", "ok")))
		}
		this.Router.Register("system:ui_ready", (p, m) => (KairosUI.MarkUiReady(), Map("status", "ok")))

		htmlPath := "ui\index.html"
		if !FileExist(A_WorkingDir "\" htmlPath) {
			MsgBox("Error: UI shell not found at " A_WorkingDir "\" htmlPath, "Kairos Launch Error", 16)
			ExitApp()
		}

		try this.Web.DefaultBackgroundColor := "18191c"
		this.Web.Load(htmlPath)

		gx := config.Get("main", "gui_x", "")
		gy := config.Get("main", "gui_y", "")
		posOpt := " Center"
		hasSavedPos := false
		tx := 0, ty := 0
		if (IsNumber(gx) && IsNumber(gy)) {
			ix := Integer(gx), iy := Integer(gy)
			dpiScale := A_ScreenDPI / 96.0
			pw := Round(this.Width * dpiScale)
			ph := Round(this.Height * dpiScale)
			vx := SysGet(76), vy := SysGet(77), vw := SysGet(78), vh := SysGet(79)
			maxX := vx + Max(0, vw - pw)
			maxY := vy + Max(0, vh - ph)
			tx := Min(maxX, Max(vx, ix))
			ty := Min(maxY, Max(vy, iy))
			ux := Round(tx / dpiScale)
			uy := Round(ty / dpiScale)
			posOpt := " x" ux " y" uy
			hasSavedPos := true
		}
		if (startHidden) {
			this.Web.Show("w" this.Width " h" this.Height posOpt " Hide")
			if (hasSavedPos && this.Web.Gui)
				DllCall("SetWindowPos", "Ptr", this.Web.Gui.Hwnd, "Ptr", 0, "Int", tx, "Int", ty, "Int", 0, "Int", 0, "UInt", 0x0015)
		} else {
			this.Web.Show("w" this.Width " h" this.Height posOpt)
			if (hasSavedPos && this.Web.Gui)
				DllCall("SetWindowPos", "Ptr", this.Web.Gui.Hwnd, "Ptr", 0, "Int", tx, "Int", ty, "Int", 0, "Int", 0, "UInt", 0x0015)
			if Integer(config.Get("main", "always_on_top", 0)) {
				try {
					if (this.Web.Gui)
						WinSetAlwaysOnTop(1, this.Web.Gui.Hwnd)
				}
			}
		}
	}

	static MarkUiReady() {
		if (this.UiReady)
			return
		this.UiReady := true
		if (IsSet(kairos_main) && HasProp(kairos_main, "modules_ready") && kairos_main.modules_ready && IsSet(StateManager)) {
			StateManager.Set("system", "modules_ready", 1)
		}
		if (this.OnUiReadyCallback) {
			cb := this.OnUiReadyCallback
			this.OnUiReadyCallback := ""
			try cb.Call()
		}
	}

	static Reveal() {
		if (this.IsRevealed || this.IsExiting || !this.Web || !this.Web.Gui)
			return
		this.IsRevealed := true
		this.AnimateOpen()
	}

	static _apply_center_bounds(hwnd, gx, gy, gw, gh, e) {
		cur_w := Max(24, Round(24 + (gw - 24) * e))
		cur_h := Max(16, Round(16 + (gh - 16) * e))
		cur_x := gx + (gw - cur_w) // 2
		cur_y := gy + (gh - cur_h) // 2

		DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", 0, "Int", cur_x, "Int", cur_y, "Int", cur_w, "Int", cur_h, "UInt", 0x0014)
	}

	static _is_desktop_or_shell(hwnd) {
		if (!hwnd)
			return true
		cls := ""
		try cls := WinGetClass("ahk_id " hwnd)
		return (cls == "Progman" || cls == "WorkerW" || cls == "Shell_TrayWnd" || cls == "Shell_SecondaryTrayWnd")
	}

	static SaveReloadContext() {
		if (!this.Web || !this.Web.Gui)
			return
		macro_hwnd := this.Web.Gui.Hwnd
		fg_hwnd := DllCall("GetForegroundWindow", "Ptr")
		was_focused := (fg_hwnd == macro_hwnd) ? 1 : 0
		macro_aot := 0
		try macro_aot := (WinGetExStyle("ahk_id " macro_hwnd) & 0x8) ? 1 : 0

		prev_above := 0
		if (!was_focused) {
			cur := macro_hwnd
			loop 64 {
				cur := DllCall("GetWindow", "Ptr", cur, "UInt", 3, "Ptr") ; GW_HWNDPREV
				if (!cur)
					break
				if (!DllCall("IsWindowVisible", "Ptr", cur) || this._is_desktop_or_shell(cur))
					continue
				ex := 0
				try ex := WinGetExStyle("ahk_id " cur)
				if (ex & 0x80) ; WS_EX_TOOLWINDOW
					continue
				if (!macro_aot && (ex & 0x8)) ; WS_EX_TOPMOST
					continue
				cw := 0, ch := 0
				try WinGetPos(, , &cw, &ch, "ahk_id " cur)
				if (cw <= 0 || ch <= 0)
					continue
				prev_above := cur
				break
			}
		}

		ctx := Map(
			"was_macro_focused", was_focused,
			"prev_fg_hwnd", fg_hwnd,
			"prev_above_hwnd", prev_above
		)
		try {
			if FileExist(this.ReloadCtxPath)
				FileDelete(this.ReloadCtxPath)
			FileAppend(JSON.stringify(ctx), this.ReloadCtxPath, "UTF-8")
		}
	}

	static ConsumeReloadContext() {
		if (!FileExist(this.ReloadCtxPath))
			return ""
		raw := ""
		try {
			raw := FileRead(this.ReloadCtxPath, "UTF-8")
			FileDelete(this.ReloadCtxPath)
		}
		if (raw == "")
			return ""
		try return JSON.parse(raw)
		return ""
	}

	static AnimateOpen() {
		if (!this.Web || !this.Web.Gui)
			return
		hwnd := this.Web.Gui.Hwnd
		gx := 0, gy := 0, gw := Round(this.Width * (A_ScreenDPI / 96.0)), gh := Round(this.Height * (A_ScreenDPI / 96.0))
		rect := Buffer(16, 0)
		if (DllCall("GetWindowRect", "Ptr", hwnd, "Ptr", rect)) {
			gx := NumGet(rect, 0, "Int")
			gy := NumGet(rect, 4, "Int")
			rw := NumGet(rect, 8, "Int") - gx
			rh := NumGet(rect, 12, "Int") - gy
			if (rw > 0 && rh > 0)
				gw := rw, gh := rh
		}

		is_aot := Integer(config.Get("main", "always_on_top", 0))
		reload_ctx := this.ConsumeReloadContext()
		insert_after := is_aot ? -1 : 0
		should_activate := !is_aot

		if (!is_aot) {
			if (IsObject(reload_ctx)) {
				if (reload_ctx.Get("was_macro_focused", 0) == 1) {
					insert_after := 0
					should_activate := true
				} else {
					prev_above := Integer(reload_ctx.Get("prev_above_hwnd", 0))
					prev_fg := Integer(reload_ctx.Get("prev_fg_hwnd", 0))
					if (prev_above && prev_above != hwnd && DllCall("IsWindowVisible", "Ptr", prev_above)) {
						insert_after := prev_above
						should_activate := false
					} else if (prev_fg && prev_fg != hwnd && !this._is_desktop_or_shell(prev_fg) && DllCall("IsWindowVisible", "Ptr", prev_fg)) {
						insert_after := prev_fg
						should_activate := false
					} else {
						fg_hwnd := DllCall("GetForegroundWindow", "Ptr")
						if (fg_hwnd && fg_hwnd != hwnd && !this._is_desktop_or_shell(fg_hwnd)) {
							insert_after := fg_hwnd
							should_activate := false
						}
					}
				}
			} else {
				fg_hwnd := DllCall("GetForegroundWindow", "Ptr")
				is_roblox_fg := false
				if (fg_hwnd && fg_hwnd != hwnd) {
					if (IsSet(roblox) && roblox.state.hwnd && fg_hwnd == roblox.state.hwnd) {
						is_roblox_fg := true
					} else {
						proc_name := "", fg_title := ""
						try proc_name := StrLower(WinGetProcessName("ahk_id " fg_hwnd))
						try fg_title := WinGetTitle("ahk_id " fg_hwnd)
						if (proc_name == "robloxplayerbeta.exe" || (proc_name == "applicationframehost.exe" && InStr(fg_title, "Roblox")))
							is_roblox_fg := true
					}
				}
				if (is_roblox_fg) {
					insert_after := fg_hwnd
					should_activate := false
				}
			}
		}

		try {
			this.Web.SuppressFill := true
			cur_x := gx + (gw - 24) // 2
			cur_y := gy + (gh - 16) // 2
			swp_flags := should_activate ? 0x0040 : 0x0050
			DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", insert_after, "Int", cur_x, "Int", cur_y, "Int", 24, "Int", 16, "UInt", swp_flags)
			if (is_aot) {
				try WinSetAlwaysOnTop(1, hwnd)
			}

			duration_ms := 460
			start_tick := A_TickCount
			while (!this.IsExiting) {
				elapsed := A_TickCount - start_tick
				t := Min(1.0, Max(0.0, elapsed / duration_ms))
				e := 1.0 - (1.0 - t) ** 3
				this._apply_center_bounds(hwnd, gx, gy, gw, gh, e)
				if (t >= 1.0)
					break
				Sleep(15)
			}
		} finally {
			this.Web.SuppressFill := false
			if (!this.IsExiting) {
				DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", 0, "Int", gx, "Int", gy, "Int", gw, "Int", gh, "UInt", 0x0014)
				try this.Web.Fill()
				if (should_activate)
					try this.Web.Gui.Show()
			}
		}
	}

	static AnimateClose() {
		if (!this.Web || !this.Web.Gui || !this.IsRevealed)
			return
		hwnd := this.Web.Gui.Hwnd
		if (!DllCall("IsWindowVisible", "Ptr", hwnd) || WinGetMinMax("ahk_id " hwnd) == -1)
			return

		gx := 0, gy := 0, gw := Round(this.Width * (A_ScreenDPI / 96.0)), gh := Round(this.Height * (A_ScreenDPI / 96.0))
		rect := Buffer(16, 0)
		if (DllCall("GetWindowRect", "Ptr", hwnd, "Ptr", rect)) {
			gx := NumGet(rect, 0, "Int")
			gy := NumGet(rect, 4, "Int")
			rw := NumGet(rect, 8, "Int") - gx
			rh := NumGet(rect, 12, "Int") - gy
			if (rw > 0 && rh > 0)
				gw := rw, gh := rh
		}
		if (!gw || !gh)
			return

		this.Web.SuppressFill := true
		duration_ms := 380
		start_tick := A_TickCount
		while (true) {
			elapsed := A_TickCount - start_tick
			t := Min(1.0, Max(0.0, elapsed / duration_ms))
			e := 1.0 - (t * t)
			this._apply_center_bounds(hwnd, gx, gy, gw, gh, e)
			if (t >= 1.0)
				break
			Sleep(15)
		}
		try this.Web.Gui.Hide()
		this.Web.SuppressFill := false
	}

	static Minimize() {
		try {
			if (this.Web)
				this.Web.Minimize()
		}
	}

	static Restore() {
		try {
			if (this.Web)
				this.Web.Restore()
		}
	}

	static DeregisterHooks() {
		try OnMessage(0x0010, this.FnWmClose, 0)
		try OnMessage(0x0112, this.FnWmSysCommand, 0)
		try OnMessage(0x0003, this.FnWmWindowPos, 0)
		try OnMessage(0x0046, this.FnWmWindowPos, 0)
		try OnMessage(0x0047, this.FnWmWindowPos, 0)
		try OnMessage(0x0232, this.FnWmWindowPos, 0)
	}

	static OnWmClose(hwnd) {
		if (this.IsExiting)
			return 0
		try {
			if (!this.Web || !HasProp(this.Web, "Gui") || !this.Web.Gui)
				return 0
			webHwnd := 0
			try webHwnd := this.Web.Hwnd
			if (webHwnd && hwnd == webHwnd) {
				this.DeregisterHooks()
				SetTimer(() => KairosUI.OnExit(), -1)
				return 0
			}
		}
		return 0
	}

	static OnWmSysCommand(wParam, hwnd) {
		if (this.IsExiting)
			return 0
		if ((wParam & 0xFFF0) == 0xF060) {
			this.DeregisterHooks()
			SetTimer(() => KairosUI.OnExit(), -1)
			return 0
		}
	}

	static OnWmWindowPos(msg, hwnd) {
		if (this.IsExiting)
			return
		try {
			if (!this.Web || !HasProp(this.Web, "Gui") || !this.Web.Gui)
				return
			webHwnd := 0
			try webHwnd := this.Web.Hwnd
			if (!webHwnd || hwnd != webHwnd)
				return
			if (this.Web.SuppressFill)
				return
			if (HasProp(this.Web, "wvc") && this.Web.wvc)
				this.Web.NotifyParentWindowPositionChanged()
			if (msg == 0x0232 && IsSet(kairos_main) && HasMethod(kairos_main, "save_window_position"))
				SetTimer(() => kairos_main.save_window_position(), -150)
		} catch {
			return
		}
	}

	static OnExit() {
		if this.IsExiting
			return
		this.IsExiting := true
		if (IsSet(kairos_main) && HasMethod(kairos_main, "save_window_position"))
			try kairos_main.save_window_position()
		this.DeregisterHooks()
		try this.AnimateClose()
		this.Cleanup()
		if (IsSet(kairos_main) && HasMethod(kairos_main, "on_exit_cleanup")) {
			try kairos_main.on_exit_cleanup()
		} else if (IsSet(process_manager)) {
			try process_manager.kill_all(true)
		}
		ExitApp()
	}

	static Cleanup() {
		static cleaned := false
		if cleaned
			return
		cleaned := true
		this.DeregisterHooks()
		try {
			if (KairosUI.Web) {
				KairosUI.Web.Destroy()
			}
		}
	}
}

KairosApp := KairosUI

if (A_LineFile == A_ScriptFullPath) {
	SetWorkingDir A_ScriptDir "\.."
	KairosUI.Init()
}