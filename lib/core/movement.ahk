#Include "*i ..\utils\utility.ahk"
#Include "*i wincapture.ahk"
#Include "*i roblox.ahk"

class Movement {
	static wgc_session := ""
	static wgc_target := 0
	static wgc_is_window := false
	static dxgi_session := ""
	static dxgi_unavailable := false
	static active_mode := "WGC"
	static needle_cache := Map()

	static gdi_hdcScreen := 0
	static gdi_hdcMem := 0
	static gdi_hbm := 0
	static gdi_pBits := 0
	static gdi_w := 0
	static gdi_h := 0
	static gdi_bb := 0

	static CaptureGDI(x, y, w, h) {
		if (this.gdi_w != w || this.gdi_h != h || !this.gdi_bb) {
			this.CleanupGDI()
			this.gdi_w := w, this.gdi_h := h
			this.gdi_hdcScreen := DllCall("GetDC", "ptr", 0, "ptr")
			this.gdi_hdcMem := DllCall("CreateCompatibleDC", "ptr", this.gdi_hdcScreen, "ptr")

			bi := Buffer(40, 0)
			NumPut("uint", 40, "int", w, "int", -h, "ushort", 1, "ushort", 32, bi)
			this.gdi_hbm := DllCall("CreateDIBSection", "ptr", this.gdi_hdcMem, "ptr", bi, "uint", 0, "ptr*", &pBits := 0, "ptr", 0, "uint", 0, "ptr")
			this.gdi_pBits := pBits
			DllCall("SelectObject", "ptr", this.gdi_hdcMem, "ptr", this.gdi_hbm)

			stride := ((w * 4 + 3) & -4)
			this.gdi_bb := BitmapBuffer(this.gdi_pBits, stride, w, h, 4)
		}

		DllCall("BitBlt", "ptr", this.gdi_hdcMem, "int", 0, "int", 0, "int", w, "int", h, "ptr", this.gdi_hdcScreen, "int", x, "int", y, "uint", 0x00CC0020)
		return this.gdi_bb
	}

	static CleanupGDI() {
		if (this.gdi_hbm) {
			DllCall("DeleteObject", "ptr", this.gdi_hbm)
			this.gdi_hbm := 0
		}
		if (this.gdi_hdcMem) {
			DllCall("DeleteDC", "ptr", this.gdi_hdcMem)
			this.gdi_hdcMem := 0
		}
		if (this.gdi_hdcScreen) {
			DllCall("ReleaseDC", "ptr", 0, "ptr", this.gdi_hdcScreen)
			this.gdi_hdcScreen := 0
		}
		this.gdi_bb := 0
	}

	static native_read_range_fn := 0
	static native_set_trace_log_fn := 0
	static native_set_trace_tag_fn := 0
	static native_trace_enabled := false
	static native_h_mod := 0
	static native_view_fns := Map()
	static native_checked := false

	static _GetNativeReadRange() {
		if (Movement.native_checked)
			return Movement.native_read_range_fn
		Movement.native_checked := true
		for _, cand in [
			A_LineFile "\..\..\scripts\bin\screen_detect.dll",
			A_WorkingDir "\scripts\bin\screen_detect.dll",
			A_WorkingDir "\bin\screen_detect.dll",
			A_ScriptDir "\scripts\bin\screen_detect.dll",
			A_ScriptDir "\..\bin\screen_detect.dll",
			A_ScriptDir "\..\..\scripts\bin\screen_detect.dll"
		] {
			if (FileExist(cand)) {
				h_mod := DllCall("LoadLibrary", "Str", cand, "Ptr")
				if (h_mod) {
					Movement.native_h_mod := h_mod
					Movement.native_read_range_fn := DllCall("GetProcAddress", "Ptr", h_mod, "AStr", "read_digits_range", "Ptr")
					Movement.native_set_trace_log_fn := DllCall("GetProcAddress", "Ptr", h_mod, "AStr", "set_digit_trace_log", "Ptr")
					Movement.native_set_trace_tag_fn := DllCall("GetProcAddress", "Ptr", h_mod, "AStr", "set_digit_trace_tag", "Ptr")
					if (Movement.native_read_range_fn)
						return Movement.native_read_range_fn
				}
			}
		}
		return 0
	}

	static _CallNativeView(fn_name, pBMScreen) {
		if (!pBMScreen)
			return 0
		if (!Movement.native_h_mod)
			Movement._GetNativeReadRange()
		if (!Movement.native_h_mod)
			return -1
		if (!Movement.native_view_fns.Has(fn_name)) {
			fn := DllCall("GetProcAddress", "Ptr", Movement.native_h_mod, "AStr", fn_name, "Ptr")
			Movement.native_view_fns[fn_name] := fn ? fn : 0
		}
		fn_ptr := Movement.native_view_fns[fn_name]
		if (!fn_ptr)
			return -1
		imgW := 0, imgH := 0
		Gdip_GetImageDimensions(pBMScreen, &imgW, &imgH)
		if (imgW <= 0 || imgH <= 0)
			return 0
		stride := 0, scan0 := 0, bitmapData := ""
		if (Gdip_LockBits(pBMScreen, 0, 0, imgW, imgH, &stride, &scan0, &bitmapData, 1) != 0)
			return 0
		try {
			return DllCall(fn_ptr, "Ptr", scan0, "Int", imgW, "Int", imgH, "Int", stride, "Int")
		} finally {
			Gdip_UnlockBits(pBMScreen, &bitmapData)
		}
	}

	static stat_needle_cache := Map()

	static GetStatNeedleBB(name) {
		if (Movement.stat_needle_cache.Has(name))
			return Movement.stat_needle_cache[name]
		if (!IsSet(bm) || !bm.Has("stat_buff", name))
			return 0
		pBmp := bm["stat_buff", name]
		if (!pBmp)
			return 0
		w := 0, h := 0
		Gdip_GetImageDimensions(pBmp, &w, &h)
		if (w <= 0 || h <= 0)
			return 0
		stride := 0, scan0 := 0, bitmapData := ""
		if (Gdip_LockBits(pBmp, 0, 0, w, h, &stride, &scan0, &bitmapData, 1) != 0)
			return 0
		bb := 0
		try {
			bb := BitmapBuffer.create(w, h, 4)
			row_bytes := w * 4
			Loop h {
				row_idx := A_Index - 1
				DllCall("RtlMoveMemory", "Ptr", bb.ptr + row_idx * bb.pitch, "Ptr", scan0 + row_idx * stride, "UPtr", row_bytes)
			}
		} finally {
			Gdip_UnlockBits(pBmp, &bitmapData)
		}
		if (bb)
			Movement.stat_needle_cache[name] := bb
		return bb
	}

	static _ConfigureNativeDigitTrace() {
		global ShowCaptureTooltip
		should_trace := IsSet(ShowCaptureTooltip) && ShowCaptureTooltip
		if (should_trace == Movement.native_trace_enabled || !Movement.native_set_trace_log_fn)
			return

		trace_path := ""
		if (should_trace) {
			trace_dir := A_WorkingDir "\logs\detect_trace_logs"
			if (!DirExist(trace_dir))
				DirCreate(trace_dir)
			trace_path := trace_dir "\movement_digit_trace.txt"
		}
		DllCall(Movement.native_set_trace_log_fn, "AStr", trace_path)
		Movement.native_trace_enabled := should_trace
	}

	static ReadHasteNative(frame, x1, y1, x2, y2) {
		fn := Movement._GetNativeReadRange()
		if (!fn || !frame || !frame.HasOwnProp("ptr") || !frame.ptr)
			return -1
		if (x2 - x1 <= 4 || y2 - y1 <= 4)
			return -1
		Movement._ConfigureNativeDigitTrace()
		if (Movement.native_trace_enabled && Movement.native_set_trace_tag_fn)
			DllCall(Movement.native_set_trace_tag_fn, "AStr", "movement_haste")
		return DllCall(fn, "Ptr", frame.ptr, "Int", frame.width, "Int", frame.height, "Int", frame.pitch, "Int", x1, "Int", y1, "Int", x2, "Int", y2, "Double", 1.0, "Int", 1, "Int", 1, "Int", 1, "Int", 10, "Int")
	}

	static GetMoveNeedle(name) {
		name_str := String(name)
		if (this.needle_cache.Has(name_str))
			return this.needle_cache[name_str]

		base_dir := DirExist(A_WorkingDir "\assets\packs\default\move") ? (A_WorkingDir "\assets\packs\default\move\") : (SubStr(A_LineFile, 1, InStr(A_LineFile, "\", , -3)) "assets\packs\default\move\")
		f := base_dir name_str ".png"
		if FileExist(f) {
			try {
				bb := BitmapBuffer.loadPicture(f)
				this.needle_cache[name_str] := bb
				return bb
			}
		}
		return 0
	}

	GetMoveNeedle(name) => Movement.GetMoveNeedle(name)
	CaptureGDI(x, y, w, h) => Movement.CaptureGDI(x, y, w, h)

	static GetPreferredMode() {
		static last_mode_check := 0
		static cached_pref_mode := "wgc"
		if (A_TickCount - last_mode_check > 500) {
			last_mode_check := A_TickCount
			curr_mode := ""
			if (IsSet(StateManager) && HasMethod(StateManager, "Get"))
				curr_mode := StateManager.Get("detection", "capture_mode", "")
			else if (IsSet(Config) && HasMethod(Config, "Get"))
				curr_mode := Config.Get("detection", "capture_mode", "")
			if (!curr_mode) {
				try curr_mode := IniRead(A_WorkingDir "\settings\config.ini", "detection", "capture_mode", "")
				catch
					curr_mode := ""
			}
			if (!curr_mode && IsSet(PreferredCaptureMode) && PreferredCaptureMode != "")
				curr_mode := PreferredCaptureMode
			if (!curr_mode)
				curr_mode := "wgc"
			curr_mode := StrLower(curr_mode)

			if (cached_pref_mode != curr_mode) {
				this.wgc_session := ""
				this.wgc_target := 0
				this.dxgi_session := ""
				this.dxgi_unavailable := false
				this.CleanupGDI()
				cached_pref_mode := curr_mode
			}
		}
		return cached_pref_mode
	}

	static _CaptureWGCFrame(x, y, w, h, win := 0, pref_mode := "wgc") {
		if (!IsObject(win) || !win.HasOwnProp("x")) {
			if (IsSet(roblox) && HasMethod(roblox, "get"))
				win := roblox.get()
		}

		target := (IsObject(win) && win.HasOwnProp("hwnd") && win.hwnd && DllCall("IsWindow", "ptr", win.hwnd)) ? win.hwnd : 0
		if (this.wgc_session == "" || this.wgc_target != target) {
			this.wgc_session := ""
			this.wgc_target := target
			this.wgc_is_window := (target != 0)
			this.wgc_session := wincapture.WGC(target, true)
			try this.wgc_session.isBorderRequired(false)
			try this.wgc_session.showCursor(false)
		}

		used_client_box := this.wgc_is_window
		frame := ""
		if (used_client_box) {
			try frame := this.wgc_session.capture(1)
			catch {
				used_client_box := false
				frame := ""
			}
		}
		if (!frame)
			frame := this.wgc_session.capture(0)
		if (!frame || frame.width <= 0 || frame.height <= 0)
			return 0

		if (this.wgc_is_window && IsObject(win) && win.HasOwnProp("x")) {
			if (used_client_box && (!win.HasOwnProp("w") || Abs(frame.width - win.w) <= 4)) {
				rx := x - win.x
				ry := y - win.y
			} else {
				wx := win.x, wy := win.y
				try WinGetPos(&wx, &wy, , , target)
				rx := x - wx
				ry := y - wy
			}
		} else {
			rx := x
			ry := y
		}

		rx := Max(0, Min(frame.width - 1, rx))
		ry := Max(0, Min(frame.height - 1, ry))
		rw := Min(w, frame.width - rx)
		rh := Min(h, frame.height - ry)
		if (rw <= 0 || rh <= 0)
			return 0

		this.active_mode := (pref_mode == "wgc_fallback") ? "WGC (DXGI Fallback)" : "WGC"
		return frame.range(rx, ry, rx + rw, ry + rh, false)
	}

	static CaptureRegionBuffer(x, y, w, h, win := 0) {
		pref_mode := this.GetPreferredMode()

		if (pref_mode == "dxgi") {
			if (!this.dxgi_unavailable) {
				try {
					if (this.dxgi_session == "")
						this.dxgi_session := wincapture.DXGI()
					box := [x, y, x + w, y + h]
					bb := this.dxgi_session.captureAndSave(box, 0)
					if (bb && bb.width > 0 && bb.height > 0) {
						this.active_mode := "DXGI"
						return bb
					}
				} catch {
					this.dxgi_session := ""
					this.dxgi_unavailable := true
				}
			}
			pref_mode := "wgc_fallback"
		}

		if (pref_mode == "wgc" || pref_mode == "wgc_fallback") {
			try {
				slice := this._CaptureWGCFrame(x, y, w, h, win, pref_mode)
				if (slice)
					return slice
			} catch {
				this.wgc_session := ""
				this.wgc_target := 0
			}
		}

		this.active_mode := (pref_mode == "wgc" || pref_mode == "wgc_fallback") ? "GDI (Fallback)" : "GDI"
		return this.CaptureGDI(x, y, w, h)
	}

	static CaptureRegion(x, y, w, h, win := 0) {
		pref_mode := this.GetPreferredMode()

		if (pref_mode == "dxgi") {
			if (!this.dxgi_unavailable) {
				try {
					if (this.dxgi_session == "")
						this.dxgi_session := wincapture.DXGI()
					box := [x, y, x + w, y + h]
					bb := this.dxgi_session.captureAndSave(box, 0)
					if (bb && bb.width > 0 && bb.height > 0) {
						hbm := bb.HBITMAP()
						this.active_mode := "DXGI"
						return Gdip_CreateBitmapFromHBITMAP(hbm.ptr)
					}
				} catch {
					this.dxgi_session := ""
					this.dxgi_unavailable := true
				}
			}
			pref_mode := "wgc_fallback"
		}

		if (pref_mode == "wgc" || pref_mode == "wgc_fallback") {
			try {
				slice := this._CaptureWGCFrame(x, y, w, h, win, pref_mode)
				if (slice) {
					hbm := slice.HBITMAP()
					return Gdip_CreateBitmapFromHBITMAP(hbm.ptr)
				}
			} catch {
				this.wgc_session := ""
				this.wgc_target := 0
			}
		}

		this.active_mode := (pref_mode == "wgc" || pref_mode == "wgc_fallback") ? "GDI (Fallback)" : "GDI"
		return Gdip_BitmapFromScreen(x "|" y "|" w "|" h)
	}

	__New() {
		this.current_paths := []
		this.is_running := false
		this.is_paused := false
		this.pending_drift_comp := false
		this.active_keys := Map()

		this.hive_slot := 1
		this.is_claimed := 1
		this.pitch := 1
		this.last_rot_time := 0
	}

	Pause() {
		this.is_paused := true
	}

	Resume() {
		this.is_paused := false
	}

	Stop() {
		this.is_running := false
		this.is_paused := false
		this.ReleaseAllKeys()
		ToolTip(, , , 2)
		if (Movement.wgc_session != "") {
			try Movement.wgc_session.release()
			Movement.wgc_session := ""
			Movement.wgc_target := 0
		}
		if (Movement.dxgi_session != "") {
			try Movement.dxgi_session := ""
		}
	}

	Walk(tiles, dir1, dir2?) {
		s := QPC()
		this.HoldKey(dir1)
		if IsSet(dir2)
			this.HoldKey(dir2)

		dist_walked := 0
		last_tick := QPC()
		max_duration := Max(5000, ((tiles * 4) / 10.0) * 1000 + 4000)

		while (dist_walked < (tiles * 4) - 0.45) {
			if (!this.is_running || (QPC() - s) > max_duration)
				break

			if (this.is_paused) {
				pause_start := QPC()
				this.ReleaseAllKeys()

				while (this.is_paused && this.is_running)
					sleep 10

				if (this.is_running) {
					this.HoldKey(dir1)
					if IsSet(dir2)
						this.HoldKey(dir2)
				}
				s += (QPC() - pause_start)
				last_tick := QPC()
			}

			current_tick := QPC()
			delta_time := (current_tick - last_tick) / 1000

			if (delta_time > 0.5) {
				delta_time := 0.25
			}

			last_tick := current_tick
			dist_walked += this.DetectMovespeed(true) * delta_time
			Sleep -1
		}
		this.ReleaseKey(dir1)
		if IsSet(dir2)
			this.ReleaseKey(dir2)
	}

	Move(tiles) {
		s := QPC()
		dist_walked := 0
		last_tick := QPC()
		max_duration := Max(5000, ((tiles * 4) / 10.0) * 1000 + 4000)

		while (dist_walked < (tiles * 4) - 0.45) {
			if (!this.is_running || (QPC() - s) > max_duration)
				break

			if (this.is_paused) {
				pause_start := QPC()
				this.ReleaseAllKeys()
				while (this.is_paused && this.is_running)
					sleep 10
				s += (QPC() - pause_start)
				last_tick := QPC()
			}

			current_tick := QPC()
			delta_time := (current_tick - last_tick) / 1000

			if (delta_time > 0.5) {
				delta_time := 0.25
			}

			last_tick := current_tick
			dist_walked += this.DetectMovespeed(true) * delta_time
			Sleep -1
		}
		return QPC() - s
	}

	GetYOffset(win) {
		global offsetY
		if (win.HasOwnProp("y_offset") && win.y_offset != 0)
			return win.y_offset
		if (IsSet(offsetY) && offsetY != 0)
			return offsetY
		try {
			yo := roblox.get_y_offset(win.hwnd, , true)
			if (yo != 0)
				return yo
		}
		return 32
	}

	DetectMovespeed(getMovespeed?, force := false) {
		s := QPC()
		static coconut_haste_state := false, coconut_haste_pending := false, coconut_haste_pending_frames := 0
		global HastyGuards, BaseMovespeed, GiftedHasty, Whistles, WhistleMult, bitmaps, offsetY, movespeed_detect_interval
		static last_hz_check := 0
		static live_detect_interval := (IsSet(movespeed_detect_interval) && movespeed_detect_interval > 0) ? movespeed_detect_interval : 16
		if (A_TickCount - last_hz_check > 500) {
			last_hz_check := A_TickCount
			curr_hz := 60
			if (IsSet(StateManager) && HasMethod(StateManager, "Get"))
				curr_hz := StateManager.Get("detection", "polling_rate_hz", 60)
			else if (IsSet(Config) && HasMethod(Config, "Get"))
				curr_hz := Config.Get("detection", "polling_rate_hz", 60)
			else if (IsSet(PollingRateHz))
				curr_hz := PollingRateHz
			else {
				try curr_hz := Integer(IniRead(A_WorkingDir "\settings\config.ini", "detection", "polling_rate_hz", "60"))
				catch
					curr_hz := 60
			}
			curr_hz := Min(120, Max(25, curr_hz))
			live_detect_interval := Max(8, Round(1000 / curr_hz))
		}
		detect_interval := live_detect_interval

		static last_check := 0, cached_speed := 0, last_scan_dur := 0, last_cap_dur := 0, last_search_dur := 0, last_interval_ms := 0, scan_count := 0

		if (!force && cached_speed > 0 && (s - last_check < detect_interval)) {
			return cached_speed
		}

		if (last_check > 0) {
			last_interval_ms := Round(s - last_check, 4)
		}
		last_check := s
		scan_count++

		win := Roblox.Get()
		y_off := this.GetYOffset(win)

		t_cap_start := QPC()
		screen_bb := Movement.CaptureRegionBuffer(win.x, win.y + y_off + 30, win.w, 50, win)
		t_cap_end := QPC()
		last_cap_dur := Round(t_cap_end - t_cap_start, 4)

		t_search_start := QPC()
		Haste := 0
		x := 0
		x1 := 0
		y1 := 0
		matched_digit := -1
		coconutHaste := 0
		BearMorph := 0
		Multiplier := 1
		HastePlus := 1

		frame := (screen_bb && screen_bb.width > 0 && screen_bb.height > 0) ? screen_bb : Movement.CaptureGDI(win.x, win.y + y_off + 30, win.w, 50)
		if (frame) {
			pBMFrame := 0
			haste_positions := []
			has_stat := IsSet(bm) && bm.Has("stat_buff", "haste")
			if (has_stat)
				DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", frame.width, "Int", frame.height, "Int", frame.pitch, "Int", 0x26200A, "Ptr", frame.ptr, "Ptr*", &pBMFrame)
			if (pBMFrame) {
				try {
					h_rules := bm.params.Has("haste") ? bm.params["haste"] : { y1: 30, y2: 50, var: 0, dir: 6 }
					m_rules := bm.params.Has("melody") ? bm.params["melody"] : { y1: 15, y2: 40, var: 12 }
					searchX := 0
					loop 3 {
						if (Gdip_ImageSearch(pBMFrame, bm["stat_buff", "haste"], &loc, searchX, h_rules.y1, 0, h_rules.y2, h_rules.var, , h_rules.dir) != 1)
							break
						hx := Integer(SubStr(loc, 1, InStr(loc, ",") - 1))
						hy := Integer(SubStr(loc, InStr(loc, ",") + 1))
						is_melody := (bm.Has("stat_buff", "melody") && Gdip_ImageSearch(pBMFrame, bm["stat_buff", "melody"], , hx + 2, m_rules.y1, Min(frame.width, hx + 34), m_rules.y2, m_rules.var) = 1)
						if (!is_melody) {
							Haste++
							haste_positions.Push(hx)
							if (Haste == 1) {
								x1 := hx
								y1 := hy
							}
						}
						searchX := hx + 44
					}
					if (Haste) {
						native_val := Movement.ReadHasteNative(frame, haste_positions[1] + 6, 15, Min(frame.width, haste_positions[1] + 38), 50)
						if (native_val >= 1 && native_val <= 10) {
							matched_digit := native_val
							Haste := 1 + (native_val / 10.0)
						} else {
							Haste := 1.1
						}
					} else {
						Haste := 1
					}

					morph_rules := bm.params.Has("morph") ? bm.params["morph"] : { y1: 0, y2: 0, var: 8, dir: 2 }
					for bear in ["brown", "black", "mother", "panda", "polar", "science", "gummy"] {
						pBear := bm.Has("stat_buff", bear) ? bm["stat_buff", bear] : (bm.Has("stat_buff", bear "_bear") ? bm["stat_buff", bear "_bear"] : 0)
						if (pBear && Gdip_ImageSearch(pBMFrame, pBear, , 0, morph_rules.y1, 0, morph_rules.y2, morph_rules.var, , morph_rules.dir) = 1) {
							BearMorph := 4
							break
						}
					}

					s_rules := bm.params.Has("super_smoothie") ? bm.params["super_smoothie"] : { y1: 30, y2: 50, var: 4, dir: 2 }
					o_rules := bm.params.Has("oil") ? bm.params["oil"] : { y1: 30, y2: 50, var: 4, dir: 2 }
					hp_rules := bm.params.Has("haste_plus") ? bm.params["haste_plus"] : { y1: 30, y2: 50, var: 0, dir: 6 }
					if (bm.Has("stat_buff", "super_smoothie") && Gdip_ImageSearch(pBMFrame, bm["stat_buff", "super_smoothie"], , 0, s_rules.y1, 0, s_rules.y2, s_rules.var, , s_rules.dir) = 1)
						Multiplier := 1.25
					else if (bm.Has("stat_buff", "oil") && Gdip_ImageSearch(pBMFrame, bm["stat_buff", "oil"], , 0, o_rules.y1, 0, o_rules.y2, o_rules.var, , o_rules.dir) = 1)
						Multiplier := 1.2

					if (bm.Has("stat_buff", "haste_plus") && Gdip_ImageSearch(pBMFrame, bm["stat_buff", "haste_plus"], , 0, hp_rules.y1, 0, hp_rules.y2, hp_rules.var, , hp_rules.dir) = 1)
						HastePlus := 2
				} finally {
					Gdip_DisposeImage(pBMFrame)
				}
			} else {
				if (has_stat) {
					h_rules := bm.params.Has("haste") ? bm.params["haste"] : { y1: 30, y2: 50, var: 0, dir: 6 }
					m_rules := bm.params.Has("melody") ? bm.params["melody"] : { y1: 15, y2: 40, var: 12 }
					haste_needle := Movement.GetStatNeedleBB("haste")
					melody_needle := Movement.GetStatNeedleBB("melody")
					searchX := 0
					loop 3 {
						if (!haste_needle || !frame.Search(&x, &y, haste_needle, searchX, h_rules.y1, 0, h_rules.y2, h_rules.var, h_rules.dir))
							break
						is_melody := (melody_needle && frame.Search(&mx, &my, melody_needle, x + 2, m_rules.y1, Min(frame.width, x + 34), m_rules.y2, m_rules.var))
						if (!is_melody) {
							Haste++
							haste_positions.Push(x)
							if (Haste == 1) {
								x1 := x
								y1 := y
							}
						}
						searchX := x + 44
					}
				}
				if (Haste) {
					native_val := Movement.ReadHasteNative(frame, haste_positions[1] + 6, 15, Min(frame.width, haste_positions[1] + 38), 50)
					if (native_val >= 1 && native_val <= 10) {
						matched_digit := native_val
						Haste := 1 + (native_val / 10.0)
					} else {
						Haste := 1.1
					}
				} else {
					Haste := 1
				}
			}
			coco_candidate := haste_positions.Length >= 2
			if (coco_candidate == coconut_haste_state) {
				coconut_haste_pending_frames := 0
			} else {
				if (coco_candidate != coconut_haste_pending) {
					coconut_haste_pending := coco_candidate
					coconut_haste_pending_frames := 1
				} else {
					coconut_haste_pending_frames++
				}
				if (coconut_haste_pending_frames >= 2) {
					coconut_haste_state := coco_candidate
					coconut_haste_pending_frames := 0
				}
			}
			coconutHaste := coconut_haste_state ? 10 : 0
		}

		t_search_end := QPC()
		last_search_dur := Round(t_search_end - t_search_start, 4)
		last_scan_dur := Round(QPC() - s, 4)

		base_ms := IsSet(BaseMovespeed) ? BaseMovespeed : (IsSet(movespeed) ? movespeed : 29)
		has_gh := IsSet(GiftedHasty) ? GiftedHasty : false
		has_hg := IsSet(HastyGuards) ? HastyGuards : false
		whistle_cnt := IsSet(Whistles) ? Whistles : 0
		whistle_mult := IsSet(WhistleMult) ? WhistleMult : (1.0 + 0.01 * whistle_cnt)
		raw_speed := (base_ms + BearMorph + CoconutHaste) * Multiplier * Haste * HastePlus * (has_gh ? 1.15 : 1) * (has_hg ? 1.1 : 1) * whistle_mult
		final_speed := raw_speed * (IsSet(getMovespeed) ? 1 : (QPC() - s) / 1000)
		cached_speed := final_speed

		haste_stacks := (Haste == 1) ? 0 : (matched_digit > 0 ? matched_digit : (Haste == 1.1 ? 1 : Round((Haste - 1.0) * 10)))
		hz_val := (last_interval_ms > 0) ? Round(1000 / last_interval_ms, 2) : 0
		if (IsSet(StateManager) && HasMethod(StateManager, "Set")) {
			StateManager.Set("detection", "capture_latency_ms", Round(last_cap_dur, 2))
			StateManager.Set("detection", "scan_latency_ms", Round(last_scan_dur, 2))
			StateManager.Set("detection", "active_mode", Movement.active_mode)
		}

		static last_cfg_check := 0
		static cached_show_tt := -1
		if (A_TickCount - last_cfg_check > 500 || cached_show_tt == -1) {
			last_cfg_check := A_TickCount
			if (IsSet(StateManager) && HasMethod(StateManager, "Get"))
				cached_show_tt := StateManager.Get("detection", "show_capture_tooltip", 0)
			else if (IsSet(Config) && HasMethod(Config, "Get"))
				cached_show_tt := Config.Get("detection", "show_capture_tooltip", 0)
			else if (IsSet(ShowCaptureTooltip))
				cached_show_tt := ShowCaptureTooltip
			else {
				try cached_show_tt := Integer(IniRead(A_WorkingDir "\settings\config.ini", "detection", "show_capture_tooltip", "0"))
				catch
					cached_show_tt := 0
			}
		}
		show_tt := cached_show_tt

		if (show_tt) {
			CoordMode "ToolTip", "Screen"
			mode_label := StrUpper(Movement.active_mode || "WGC")
			haste_str := (haste_stacks > 0) ? (haste_stacks "x") : "None"
			extra_buffs := (coconutHaste ? "Coco " : "")
				. (HastePlus == 2 ? "Haste+ " : "")
				. (BearMorph ? "Morph " : "")
				. (Multiplier == 1.25 ? "Smoothie " : (Multiplier == 1.2 ? "Oil " : ""))
				. (has_gh ? "GiftedHasty " : "")
				. (has_hg ? "HastyGuards " : "")
				. (whistle_cnt > 0 ? ("Whistle(" whistle_cnt "x) ") : "")
			if (extra_buffs != "")
				haste_str .= " [" Trim(extra_buffs) "]"

			tt_msg := Format("Detection: {1} ({2:0.2f} ms) | Search: {3:0.2f} ms`nTotal: {4:0.2f} ms | Rate: {5:0.1f} Hz`nSpeed: {6:0.3f} (Base: {7:0.2f} | Cfg: {8:0.2f}) | Haste: {9}",
				mode_label,
				last_cap_dur,
				last_search_dur,
				last_scan_dur,
				hz_val,
				raw_speed,
				base_ms,
				IsSet(movespeed) ? movespeed : base_ms,
				haste_str)

			mid_x := (IsObject(win) && win.HasOwnProp("x") && win.HasOwnProp("w") && win.w > 0) ? (win.x + (win.w // 2) - 85) : (A_ScreenWidth // 2 - 85)
			mid_y := (IsObject(win) && win.HasOwnProp("y") && win.HasOwnProp("h") && win.h > 0) ? (win.y + (win.h // 2)) : (A_ScreenHeight // 2)
			ToolTip(tt_msg, mid_x, mid_y + 25, 2)
		} else {
			try ToolTip(, , , 2)
		}
		return final_speed
	}

	HoldKey(key) {
		if (!this.active_keys.Has(key) || !this.active_keys[key] || !GetKeyState(key)) {
			send "{" key " down}"
			this.active_keys[key] := true
		}
	}

	ReleaseKey(key) {
		if (this.active_keys.Has(key) && this.active_keys[key]) {
			send "{" key " up}"
			this.active_keys[key] := false
		}
	}

	ReleaseAllKeys() {
		keys := [FwdKey, BackKey, LeftKey, RightKey, "Space", "Shift", "F15", "w", "a", "s", "d"]
		loop 3 {
			for k in keys {
				try SendEvent("{" k " up}")
			}
			try Click("up")
			Sleep(10)
		}
		if (this.HasProp("active_keys") && IsObject(this.active_keys)) {
			for key, is_down in this.active_keys {
				this.active_keys[key] := false
			}
		}
	}

	GotoRamp() {
		if (this.is_claimed) {
			this.Walk(5, FwdKey)
			this.Walk(9.2 * this.hive_slot, RightKey)
		} else {
			this.Walk(30, FwdKey, RightKey)
			this.Walk(5, RightKey)
		}
	}

	GotoCannon() {
		static pBMCannon := Gdip_BitmapFromBase64("iVBORw0KGgoAAAANSUhEUgAAABsAAAAMAQMAAACpyVQ1AAAABlBMVEUAAAD3//lCqWtQAAAAAXRSTlMAQObYZgAAAEdJREFUeAEBPADD/wDAAGBgAMAAYGAA/gBgYAD+AGBgAMAAYGAAwABgYADAAGBgAMAAYGAAwABgYADAAGBgAMAAYGAAwABgYDdgEn1l8cC/AAAAAElFTkSuQmCC")
		win := Roblox.Get()
		y_off := this.GetYOffset(win)
		SendEvent "{Click " win.x + 350 " " win.y + y_off + 100 " 0}"

		success := false
		loop 10 {
			this.HoldKey(SC_Space)
			this.HoldKey(RightKey)
			sleep 100
			this.ReleaseKey(SC_Space)
			this.Walk(2, RightKey)
			this.Walk(1.5, FwdKey, RightKey)
			this.HoldKey(RightKey)

			DllCall("GetSystemTimeAsFileTime", "int64p", &s := 0)
			n := s, f := s + 100000000

			while (n < f) {
				pBMScreen := Gdip_BitmapFromScreen(win.x + win.w // 2 - 200 "|" win.y + y_off "|400|125")
				if (Gdip_ImageSearch(pBMScreen, pBMCannon, , , , , , 2, , 2) = 1) {
					success := true
					Gdip_DisposeImage(pBMScreen)
					break
				}
				Gdip_DisposeImage(pBMScreen)
				DllCall("GetSystemTimeAsFileTime", "int64p", &n)
			}

			this.ReleaseKey(RightKey)

			if (success = 1) {
				Loop 10 {
					if (A_Index = 10) {
						success := false
						break
					}
					Sleep 500
					pBMScreen := Gdip_BitmapFromScreen(win.x + win.w // 2 - 200 "|" win.y + y_off "|400|125")
					if (Gdip_ImageSearch(pBMScreen, pBMCannon, , , , , , 2, , 2) = 1) {
						Gdip_DisposeImage(pBMScreen)
						break 2
					} else
						this.Walk(1.5, LeftKey)
					Gdip_DisposeImage(pBMScreen)
				}
			}

			if (success = false) {
				this.ResetCharacter()
				this.GotoRamp()
			} else
				break
		}
	}

	ResetCharacter() {
		static hive_down := 0
		static pBMR := Gdip_BitmapFromBase64("iVBORw0KGgoAAAANSUhEUgAAACgAAAAGCAAAAACUM4P3AAAAAnRSTlMAAHaTzTgAAAAXdEVYdFNvZnR3YXJlAFBob3RvRGVtb24gOS4wzRzYMQAAAyZpVFh0WE1MOmNvbS5hZG9iZS54bXAAAAAAADw/eHBhY2tldCBiZWdpbj0n77u/JyBpZD0nVzVNME1wQ2VoaUh6cmVTek5UY3prYzlkJz8+Cjx4OnhtcG1ldGEgeG1sbnM6eD0nYWRvYmU6bnM6bWV0YS8nIHg6eG1wdGs9J0ltYWdlOjpFeGlmVG9vbCAxMi40NCc+CjxyZGY6UkRGIHhtbG5zOnJkZj0naHR0cDovL3d3dy53My5vcmcvMTk5OS8wMi8yMi1yZGYtc3ludGF4LW5zIyc+CgogPHJkZjpEZXNjcmlwdGlvbiByZGY6YWJvdXQ9JycKICB4bWxuczpleGlmPSdodHRwOi8vbnMuYWRvYmUuY29tL2V4aWYvMS4wLyc+CiAgPGV4aWY6UGl4ZWxYRGltZW5zaW9uPjQwPC9leGlmOlBpeGVsWERpbWVuc2lvbj4KICA8ZXhpZjpQaXhlbFlEaW1lbnNpb24+NjwvZXhpZjpQaXhlbFlEaW1lbnNpb24+CiA8L3JkZjpEZXNjcmlwdGlvbj4KCiA8cmRmOkRlc2NyaXB0aW9uIHJkZjphYm91dD0nJwogIHhtbG5zOnRpZmY9J2h0dHA6Ly9ucy5hZG9iZS5jb20vdGlmZi8xLjAvJz4KICA8dGlmZjpJbWFnZUxlbmd0aD42PC90aWZmOkltYWdlTGVuZ3RoPgogIDx0aWZmOkltYWdlV2lkdGg+NDA8L3RpZmY6SW1hZ2VXaWR0aD4KICA8dGlmZjpPcmllbnRhdGlvbj4xPC90aWZmOk9yaWVudGF0aW9uPgogIDx0aWZmOlJlc29sdXRpb25Vbml0PjI8L3RpZmY6UmVzb2x1dGlvblVuaXQ+CiAgPHRpZmY6WFJlc29sdXRpb24+OTYvMTwvdGlmZjpYUmVzb2x1dGlvbj4KICA8dGlmZjpZUmVzb2x1dGlvbj45Ni8xPC90aWZmOllSZXNvbHV0aW9uPgogPC9yZGY6RGVzY3JpcHRpb24+CjwvcmRmOlJERj4KPC94OnhtcG1ldGE+Cjw/eHBhY2tldCBlbmQ9J3InPz77yGiWAAAAI0lEQVR42mNUYyAOMDJggOUMDAyRmAqXMxAHmBiobjWxngEAj7gC+wwAe1AAAAAASUVORK5CYII=")
		win := Roblox.Get()
		y_off := this.GetYOffset(win)
		success := 0
		SendEvent "{Click " win.x + 350 " " win.y + y_off + 100 " 0}"
		Loop 10 {
			Roblox.Activate()
			PrevKeyDelay := A_KeyDelay
			SetKeyDelay 250
			SendEvent "{" SC_Esc "}{" SC_R "}{" SC_Enter "}"
			SetKeyDelay PrevKeyDelay

			state := 0
			alive_count := 0
			while ((state < 2) && (A_Index <= 100)) {
				sleep 100
				is_dead := 0
				pBMScreen := Gdip_BitmapFromScreen(win.x "|" win.y "|" win.w "|50")
				if (pBMScreen) {
					is_dead := Gdip_ImageSearch(pBMScreen, pBMR, , , , , , 10)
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
			sleep 1000
			pBMFull := Gdip_BitmapFromScreen(win.x "|" win.y "|" win.w "|" win.h)
			native_hive := pBMFull ? Movement._CallNativeView("detect_hive_view", pBMFull) : -1
			if (pBMFull)
				Gdip_DisposeImage(pBMFull)
			if (native_hive == 1) {
				success := 1
				SendEvent "{" ZoomOut " 5}"
				break
			}

			SendEvent "{" ZoomIn " 10}"
			sleep 100
			SendEvent "{" RotDown " 11}"
			sleep 100
			SendEvent "{" RotUp " 5}"
			loop 4 {
				sleep 250
				pBMFull := Gdip_BitmapFromScreen(win.x "|" win.y "|" win.w "|" win.h)
				is_hive := pBMFull ? Movement._CallNativeView("detect_hive_view", pBMFull) : 0
				is_spawn := (!is_hive && pBMFull) ? Movement._CallNativeView("detect_spawn_view", pBMFull) : 0
				if (pBMFull)
					Gdip_DisposeImage(pBMFull)
				if (is_hive == 1) {
					success := 1
					SendEvent "{" RotUp " 2}"
					SendEvent "{" ZoomOut " 5}"
					break 2
				}
				if (is_spawn == 1) {
					this.is_claimed := 0
					success := 1
					SendEvent "{" RotUp " 2}"
					SendEvent "{" ZoomOut " 5}"
					break 2
				}
				if (A_Index < 4)
					Send "{" RotRight " 4}"
			}
			SendEvent "{" ZoomOut " 5}"
		}
	}

	FieldDriftCompensate() {
		win := Roblox.Get()
		center_x := win.w // 2
		center_y := win.h // 2

		dead_x := win.h * 0.02
		dead_y := win.h * 0.02

		held_x := ""
		held_y := ""
		miss := 0
		start := A_TickCount
		send "{F15 Down}"

		if !this.LocateSprinkler() {
			send "{F15 Up}"
			return
		}

		while (this.is_running && (A_TickCount - start < 7000)) { ; 7 second limit for sprinkler...
			if (this.is_paused) {
				this.ReleaseAllKeys()
				send "{F15 Up}"
				pause_start := A_TickCount

				while (this.is_paused && this.is_running)
					sleep 10

				if (!this.is_running)
					break

				send "{F15 Down}"
				start += (A_TickCount - pause_start)
			}


			if (this.LocateSprinkler(&x, &y) = 0) {
				if (miss++ > 3)
					break
				continue
			}
			miss := 0

			vec_x := x - center_x
			vec_y := y - center_y
			target_x := ""
			target_y := ""

			if (Abs(vec_x) > dead_x)
				target_x := (vec_x > 0) ? RightKey : LeftKey
			if (Abs(vec_y) > dead_y)
				target_y := (vec_y > 0) ? BackKey : FwdKey

			if (held_x != target_x) {
				if (held_x)
					this.ReleaseKey(held_x)
				if (target_x)
					this.HoldKey(target_x)
				held_x := target_x
			}
			if (held_y != target_y) {
				if (held_y)
					this.ReleaseKey(held_y)
				if (target_y)
					this.HoldKey(target_y)
				held_y := target_y
			}

			if (held_x = "" && held_y = "")
				break
		}
		send "{F15 Up}"
		this.ReleaseAllKeys()
	}

	LocateSprinkler(&x := "", &y := "") {
		global SprinklerImages
		static init := false
		static sprinkler_data := []
		static last_pos := ""

		win := Roblox.Get()
		hwnd := win.Hwnd

		center_x := win.w // 2
		center_y := win.h // 2

		if (!init) {
			for i, k in SprinklerImages {
				Gdip_GetImageDimensions(bitmaps[k], &nWidth, &nHeight)
				Gdip_LockBits(bitmaps[k], 0, 0, nWidth, nHeight, &nStride, &nScan, &nBitmapData)
				nWidth := NumGet(nBitmapData, 0, "UInt")
				nHeight := NumGet(nBitmapData, 4, "UInt")
				sprinkler_data.Push({ width: nWidth, height: nHeight, stride: nStride, scan: nScan, name: k })
			}
			init := true
		}

		found := false
		name := ""
		best_x := 0
		best_y := 0
		min_dist := 999999
		v := 50

		ParsePos(pos_str, offset_x, offset_y, img_name) {
			Loop Parse, pos_str, "`n" {
				if (A_LoopField = "")
					continue
				cur_x := offset_x + SubStr(A_LoopField, 1, InStr(A_LoopField, ",") - 1)
				cur_y := offset_y + SubStr(A_LoopField, InStr(A_LoopField, ",") + 1)
				dist := Sqrt((cur_x - center_x) ** 2 + (cur_y - center_y) ** 2)
				if (dist < min_dist) {
					min_dist := dist
					best_x := cur_x
					best_y := cur_y
					found := true
					name := img_name
				}
			}
		}

		if (last_pos) {
			scan_w := Round(win.w * 0.2)
			scan_h := Round(win.h * 0.2)
			rel_x := last_pos.x - (scan_w // 2)
			rel_y := last_pos.y - (scan_h // 2)

			rel_x := Max(0, rel_x)
			rel_y := Max(0, rel_y)
			scan_w := Min(scan_w, win.w - rel_x)
			scan_h := Min(scan_h, win.h - rel_y)

			abs_x := win.x + rel_x
			abs_y := win.y + rel_y

			pBM := Movement.CaptureRegion(abs_x, abs_y, scan_w, scan_h, win)
			Gdip_GetImageDimensions(pBM, &lWidth, &lHeight)
			Gdip_LockBits(pBM, 0, 0, lWidth, lHeight, &lStride, &lScan, &lBitmapData)

			for img in sprinkler_data {
				sx2 := lWidth - img.width
				sy2 := lHeight - img.height
				if (sx2 > 0 && sy2 > 0 && Gdip_MultiLockedBitsSearch(lStride, lScan, lWidth, lHeight, img.Stride, img.Scan, img.Width, img.Height, &pos, 0, 0, sx2, sy2, v, 1, 1) > 0) {
					ParsePos(pos, rel_x, rel_y, img.name)
				}
			}
			Gdip_UnlockBits(pBM, &lBitmapData)
			Gdip_DisposeImage(pBM)
		}
		if (!found) {
			scan_y_offset := this.GetYOffset(win) + 75
			hWidth := win.w
			hHeight := win.h - scan_y_offset
			pBMScreen := Movement.CaptureRegion(win.x, win.y + scan_y_offset, hWidth, hHeight, win)
			Gdip_LockBits(pBMScreen, 0, 0, hWidth, hHeight, &hStride, &hScan, &hBitmapData)

			for img in sprinkler_data {
				sx2 := hWidth - img.width
				sy2 := hHeight - img.height
				if (sx2 > 0 && sy2 > 0 && Gdip_MultiLockedBitsSearch(hStride, hScan, hWidth, hHeight, img.Stride, img.Scan, img.Width, img.Height, &pos, 0, 0, sx2, sy2, v, 1, 1) > 0) {
					ParsePos(pos, 0, scan_y_offset, img.name)
				}
			}
			Gdip_UnlockBits(pBMScreen, &hBitmapData)
			Gdip_DisposeImage(pBMScreen)
		}
		if (found) {
			x := best_x
			y := best_y
			last_pos := { x: x, y: y }
			return 1
		} else {
			x := "", y := ""
			last_pos := ""
			return 0
		}
	}

	UpdateHeldKeys(target_arr) {
		for key, is_down in this.active_keys {
			if (is_down) {
				keep := false
				for t_key in target_arr {
					if (key = t_key)
						keep := true
				}
				if (!keep)
					this.ReleaseKey(key)
			}
		}
		for t_key in target_arr
			this.HoldKey(t_key)
	}
}