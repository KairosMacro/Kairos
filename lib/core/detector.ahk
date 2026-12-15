#Include "*i ..\utils\bitmap_manager.ahk"
#Include "*i ..\utils\utility.ahk"

class detection {
	numOffset := Map(0, 7, 1, 2, 2, 6, 3, 6, 4, 7, 5, 6, 6, 7, 7, 7, 8, 7, 9, 7)
	bigOffset := Map(0, 8, 1, 2, 2, 7, 3, 7, 4, 8, 5, 7, 6, 8, 7, 8, 8, 8, 9, 8)
	tinyOffset := Map(0, 6, 1, 1, 2, 5, 3, 4, 4, 6, 5, 5, 6, 5, 7, 6, 8, 5, 9, 5)
	miniOffset := Map(0, 6, 1, 3, 2, 6, 3, 6, 4, 6, 5, 6, 6, 6, 7, 6, 8, 6, 9, 6)
	miniMeta := Map(
		0, { width: 6, x_offset: 0, y_offset: 2 },
		1, { width: 3, x_offset: 1, y_offset: 0 },
		2, { width: 6, x_offset: 0, y_offset: 4 },
		3, { width: 6, x_offset: 4, y_offset: 2 },
		4, { width: 6, x_offset: 0, y_offset: 0 },
		5, { width: 6, x_offset: 0, y_offset: 0 },
		6, { width: 6, x_offset: 0, y_offset: 1 },
		7, { width: 6, x_offset: 0, y_offset: 0 },
		8, { width: 6, x_offset: 0, y_offset: 2 },
		9, { width: 6, x_offset: 0, y_offset: 2 }
	)
	passivePriority := [8, 0, 6, 9, 4, 7, 2, 3, 5, 1]
	bigPriority := [8, 0, 6, 9, 4, 7, 2, 3, 5, 1]
	tinyPriority := [8, 0, 6, 9, 4, 7, 2, 3, 5, 1]
	miniPriority := [4, 7, 2, 1, 8, 5, 6, 9, 0, 3]
	passiveVar := 6
	bigVar := 0
	tinyVar := 0
	miniVar := 0
	miniAnchor := { width: 6, x_offset: 0, y_offset: 4 }
	profile_synced := false
	static native_read_fn := 0
	static native_read_ex_fn := 0
	static native_read_range_fn := 0
	static native_set_trace_log_fn := 0
	static native_set_trace_tag_fn := 0
	static native_trace_enabled := false
	static native_checked := false

	__New() {
		this.SyncProfile()
		this._InitNativeDetector()
	}

	_InitNativeDetector() {
		if (detection.native_checked)
			return
		detection.native_checked := true
		dll_path := A_LineFile "\..\..\scripts\bin\screen_detect.dll"
		if (!FileExist(dll_path))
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
		fn := DllCall("GetProcAddress", "Ptr", h_mod, "AStr", "read_buff_stack", "Ptr")
		if (fn)
			detection.native_read_fn := fn
		fn_ex := DllCall("GetProcAddress", "Ptr", h_mod, "AStr", "read_digits_ex", "Ptr")
		if (fn_ex)
			detection.native_read_ex_fn := fn_ex
		fn_rng := DllCall("GetProcAddress", "Ptr", h_mod, "AStr", "read_digits_range", "Ptr")
		if (fn_rng)
			detection.native_read_range_fn := fn_rng
		fn_log := DllCall("GetProcAddress", "Ptr", h_mod, "AStr", "set_digit_trace_log", "Ptr")
		if (fn_log)
			detection.native_set_trace_log_fn := fn_log
		fn_tag := DllCall("GetProcAddress", "Ptr", h_mod, "AStr", "set_digit_trace_tag", "Ptr")
		if (fn_tag)
			detection.native_set_trace_tag_fn := fn_tag
	}

	SetDigitTraceLog(path := "") {
		this._InitNativeDetector()
		detection.native_trace_enabled := (path != "")
		if (detection.native_set_trace_log_fn)
			DllCall(detection.native_set_trace_log_fn, "AStr", path)
	}

	_ReadNativeDigits(pBitmap, x1, y1, x2, y2, scale := 1.0, require_x := 1, default_val := 1, min_val := 0, max_val := 0) {
		if (!detection.native_read_range_fn && !detection.native_read_ex_fn && !detection.native_read_fn)
			return -1
		imgW := 0, imgH := 0
		Gdip_GetImageDimensions(pBitmap, &imgW, &imgH)
		if (imgW <= 0 || imgH <= 0)
			return -1
		stride := 0, scan0 := 0, bitmapData := ""
		if (Gdip_LockBits(pBitmap, 0, 0, imgW, imgH, &stride, &scan0, &bitmapData, 1) != 0)
			return -1
		try {
			if (detection.native_read_range_fn) {
				val := DllCall(detection.native_read_range_fn, "Ptr", scan0, "Int", imgW, "Int", imgH, "Int", stride, "Int", x1, "Int", y1, "Int", x2, "Int", y2, "Double", scale, "Int", require_x, "Int", default_val, "Int", min_val, "Int", max_val, "Int")
			} else if (detection.native_read_ex_fn) {
				val := DllCall(detection.native_read_ex_fn, "Ptr", scan0, "Int", imgW, "Int", imgH, "Int", stride, "Int", x1, "Int", y1, "Int", x2, "Int", y2, "Double", scale, "Int", require_x, "Int", default_val, "Int")
			} else {
				val := DllCall(detection.native_read_fn, "Ptr", scan0, "Int", imgW, "Int", imgH, "Int", stride, "Int", x1, "Int", y1, "Int", x2, "Int", y2, "Double", scale, "Int")
			}
		} finally {
			Gdip_UnlockBits(pBitmap, &bitmapData)
		}
		return val
	}

	_ReadMiniNative(pBitmap, x1, y1, x2, y2, scale := 1.0, min_val := 0, max_val := 0) {
		val := this._ReadNativeDigits(pBitmap, x1, y1, x2, y2, scale, 1, 1, min_val, max_val)
		return (val >= 0) ? val : 0
	}

	SyncProfile() {
		if (!IsSet(bm) || !bm.profile.Has("digits"))
			return
		d := bm.profile["digits"]
		if (d.Has("passive")) {
			if (HasProp(d["passive"], "priority"))
				this.passivePriority := d["passive"].priority
			if (HasProp(d["passive"], "glyphs"))
				this.numOffset := d["passive"].glyphs
			if (HasProp(d["passive"], "var"))
				this.passiveVar := d["passive"].var
		}
		if (d.Has("big")) {
			if (HasProp(d["big"], "priority"))
				this.bigPriority := d["big"].priority
			if (HasProp(d["big"], "glyphs"))
				this.bigOffset := d["big"].glyphs
			if (HasProp(d["big"], "var"))
				this.bigVar := d["big"].var
		}
		if (d.Has("tiny")) {
			if (HasProp(d["tiny"], "priority"))
				this.tinyPriority := d["tiny"].priority
			if (HasProp(d["tiny"], "glyphs"))
				this.tinyOffset := d["tiny"].glyphs
			if (HasProp(d["tiny"], "var"))
				this.tinyVar := d["tiny"].var
		}
		if (d.Has("mini")) {
			if (HasProp(d["mini"], "priority"))
				this.miniPriority := d["mini"].priority
			if (HasProp(d["mini"], "glyphs")) {
				this.miniMeta := d["mini"].glyphs
				for k, v in this.miniMeta
					this.miniOffset[k] := (IsObject(v) && HasProp(v, "width")) ? v.width : v
			}
			if (HasProp(d["mini"], "x_anchor"))
				this.miniAnchor := d["mini"].x_anchor
			if (HasProp(d["mini"], "var"))
				this.miniVar := d["mini"].var
		}
		this.profile_synced := true
	}

	GetColorVarianceOffset() {
		if (IsSet(StateManager) && HasMethod(StateManager, "Get")) {
			raw_off := StateManager.Get("detection", "color_variance_offset", "")
			if (raw_off !== "" && IsNumber(raw_off))
				return Integer(raw_off)
		}
		if (IsSet(Config) && HasMethod(Config, "Get")) {
			raw_off := Config.Get("detection", "color_variance_offset", "")
			if (raw_off !== "" && raw_off !== "auto" && IsNumber(raw_off))
				return Integer(raw_off)
			is_auto := (raw_off == "auto" || raw_off == "" || Config.Get("detection", "auto_gpu_offset", 1) = 1)
			if (is_auto) {
				static auto_offset := -1
				if (auto_offset == -1) {
					try {
						gpu := DetectGPU()
						auto_offset := (gpu.vendor == "AMD" || gpu.vendor == "Intel") ? 1 : 0
					} catch {
						auto_offset := 0
					}
				}
				return auto_offset
			}
		}
		return 0
	}

	SearchIcon(pBitmap, pImg, x1 := 0, y1 := 0, x2 := 0, y2 := 0, var := 6, dir := 6) {
		color_off := this.GetColorVarianceOffset()
		effective_var := var + color_off
		if (Gdip_ImageSearch(pBitmap, pImg, &loc, x1, y1, x2, y2, effective_var, , dir) = 1)
			return { found: true, x: Integer(SubStr(loc, 1, InStr(loc, ",") - 1)), y: Integer(SubStr(loc, InStr(loc, ",") + 1)) }
		return { found: false, x: 0, y: 0 }
	}

	ReadDigits(pBitmap, x1, y1, x2, y2, numType := "auto", name := "", minVal := 0, maxVal := 0) {
		if (detection.native_trace_enabled && detection.native_set_trace_tag_fn)
			DllCall(detection.native_set_trace_tag_fn, "AStr", name)
		if (numType = "passive")
			return this._ReadPassive(pBitmap, x1, y1, x2, y2, 6, minVal, maxVal)

		if (numType = "percent" || numType = "percent_strict" || numType = "pct_right") {
			req_mode := (numType = "percent_strict" || numType = "pct_right") ? 3 : 2
			native_val := this._ReadNativeDigits(pBitmap, x1, y1, x2, y2, 1.0, req_mode, 0, minVal, maxVal)
			return (native_val >= 0) ? native_val : 0
		}

		if (numType = "x_left") {
			native_val := this._ReadNativeDigits(pBitmap, x1, y1, x2, y2, 1.0, 1, 1, minVal, maxVal)
			return (native_val >= 1) ? native_val : 1
		}

		if (numType = "mini")
			return this._ReadMiniNative(pBitmap, x1, y1, x2, y2, 1.0, minVal, maxVal)

		if (numType = "big")
			return this._ReadMiniNative(pBitmap, x1, y1, x2, y2, 1.09, minVal, maxVal)

		if (numType = "tiny" || numType = "small")
			return this._ReadMiniNative(pBitmap, x1, y1, x2, y2, 0.89, minVal, maxVal)

		if (numType = "auto") {
			val := this._ReadMiniNative(pBitmap, x1, y1, x2, y2, 1.0, minVal, maxVal)
			return (val > 1) ? val : 1
		}
		return 1
	}

	ReadPercentageFill(pBitmap, scanX, topY, bottomY, targetColors, tolerance := 0) {
		color_off := this.GetColorVarianceOffset()
		effective_tol := tolerance + color_off
		low := bottomY
		y := bottomY
		while (y >= topY) {
			pixelColor := Gdip_GetPixel(pBitmap, scanX, y)
			match := false
			if IsObject(targetColors) {
				for col in targetColors {
					if this._IsColorMatch(pixelColor, col, effective_tol) {
						match := true
						break
					}
				}
			} else {
				match := this._IsColorMatch(pixelColor, targetColors, effective_tol)
			}
			if (match) {
				low := y
				y--
			} else {
				if (y > topY) {
					nextColor := Gdip_GetPixel(pBitmap, scanX, y - 1)
					nextMatch := false
					if IsObject(targetColors) {
						for col in targetColors {
							if this._IsColorMatch(nextColor, col, effective_tol) {
								nextMatch := true
								break
							}
						}
					} else {
						nextMatch := this._IsColorMatch(nextColor, targetColors, effective_tol)
					}
					if (nextMatch) {
						low := y - 1
						y -= 2
						continue
					}
				}
				break
			}
		}
		return low
	}

	ReadPercentageFillByRow(pBitmap, scanX, anchorY, rowYOffset, targetColors) {
		effectiveTolerance := Max(1, this.GetColorVarianceOffset())
		topY := anchorY + rowYOffset
		bottomRow := targetColors.Length - 1
		low := topY + bottomRow
		row := bottomRow
		minRow := Max(0, -topY)

		while (row >= minRow) {
			y := topY + row
			pixelColor := Gdip_GetPixel(pBitmap, scanX, y)
			if (this._IsColorMatch(pixelColor, targetColors[row + 1], effectiveTolerance)) {
				low := y
				row--
				continue
			}

			if (row > minRow) {
				nextRow := row - 1
				nextY := topY + nextRow
				nextColor := Gdip_GetPixel(pBitmap, scanX, nextY)
				if (this._IsColorMatch(nextColor, targetColors[nextRow + 1], effectiveTolerance)) {
					low := nextY
					row -= 2
					continue
				}
			}
			break
		}
		return low
	}

	_IsColorMatch(pixel, target, tolerance := 0) {
		if (tolerance = 0)
			return (pixel & 0xFFFFFF) = (target & 0xFFFFFF)
		r := (pixel >> 16) & 0xFF
		g := (pixel >> 8) & 0xFF
		b := pixel & 0xFF

		tr := (target >> 16) & 0xFF
		tg := (target >> 8) & 0xFF
		tb := target & 0xFF

		return (Abs(r - tr) <= tolerance) && (Abs(g - tg) <= tolerance) && (Abs(b - tb) <= tolerance)
	}

	_AssembleDigits(found, max_gap := 10) {
		if (found.Length == 0)
			return 0

		loop found.Length {
			i := A_Index
			loop found.Length - i {
				j := i + A_Index
				if (found[i].x > found[j].x) {
					temp := found[i]
					found[i] := found[j]
					found[j] := temp
				}
			}
		}

		result := String(found[1].num)
		prev_end := found[1].x + found[1].w
		loop found.Length - 1 {
			item := found[A_Index + 1]
			if ((item.x - prev_end) > max_gap)
				break
			result .= item.num
			prev_end := item.x + item.w
		}
		return Integer(result)
	}

	_ReadPassive(pBitmap, x1, y1, x2, y2, var := 6, min_val := 0, max_val := 0) {
		native_val := this._ReadNativeDigits(pBitmap, x1, y1, x2, y2, 1.0, 0, 0, min_val, max_val)
		return (native_val >= 0) ? native_val : 0
	}

	_ReadBuff(pBitmap, sizeType, x1, y1, x2, y2, var := 0) {
		if (sizeType == "mini")
			return this._ReadMini(pBitmap, x1, y1, x2, y2, var)

		if (detection.native_read_ex_fn) {
			native_scale := (sizeType == "big") ? 1.09 : 0.89
			native_val := this._ReadNativeDigits(pBitmap, x1, y1, x2, y2, native_scale, 1, 0)
			if (native_val >= 0)
				return native_val
		}

		this.SyncProfile()
		offsets := (sizeType == "big") ? this.bigOffset : this.tinyOffset
		map_name := (sizeType == "big") ? "stat_digits_big" : "stat_digits_tiny"
		search_var := (var >= 0) ? var : ((sizeType == "big") ? this.bigVar : this.tinyVar)

		if (bm.Has(map_name) && bm[map_name].Has("x") && Gdip_ImageSearch(pBitmap, bm[map_name, "x"], &x_loc, x1, y1, x2, y2, search_var, , 6) > 0) {
			ax := Integer(SubStr(x_loc, 1, InStr(x_loc, ",") - 1))
			x_advance := (sizeType == "big") ? 6 : 3
			x1 := Max(x1, ax + x_advance)
		}

		found := []
		priorityOrder := (sizeType == "big") ? this.bigPriority : this.tinyPriority

		for idx in priorityOrder {
			if (!bm.Has(map_name) || !bm[map_name].Has(idx))
				continue
			currentX := x1
			while (currentX <= x2 && Gdip_ImageSearch(pBitmap, bm[map_name, idx], &loc, currentX, y1, x2, y2, search_var, , 6) > 0) {
				mX := Integer(SubStr(loc, 1, InStr(loc, ",") - 1))
				isOverlap := false
				for item in found {
					if (mX >= item.x && mX < item.x + item.w) || (item.x >= mX && item.x < mX + offsets[idx]) {
						isOverlap := true
						break
					}
				}
				if (!isOverlap)
					found.Push({ num: idx, x: mX, w: offsets[idx] })
				currentX := mX + 1
				if (currentX >= x2)
					break
			}
		}
		return this._AssembleDigits(found)
	}

	_ReadMini(pBitmap, x1, y1, x2, y2, var := -1) {
		if (detection.native_read_fn) {
			native_val := this._ReadMiniNative(pBitmap, x1, y1, x2, y2, 1.0)
			if (native_val > 0)
				return native_val
		}
		this.SyncProfile()
		search_var := (var >= 0) ? var : this.miniVar
		color_off := this.GetColorVarianceOffset()
		effective_var := search_var + color_off

		digit_x1 := x1
		baselineY := -1

		needle_x := bm.Has("stat_digits_mini", "x") ? bm["stat_digits_mini", "x"] : (bm.Has("digits") && bm["digits"].Has("mini") && bm["digits"]["mini"].Has("x") ? bm["digits"]["mini"]["x"] : 0)
		if (needle_x && Gdip_ImageSearch(pBitmap, needle_x, &loc, x1, y1, x2, y2, effective_var, , 6) > 0) {
			ax := Integer(SubStr(loc, 1, InStr(loc, ",") - 1))
			ay := Integer(SubStr(loc, InStr(loc, ",") + 1))
			anc := this.miniAnchor
			digit_x1 := ax + (HasProp(anc, "width") ? anc.width - 1 : 5)
			baselineY := ay - (HasProp(anc, "y_offset") ? anc.y_offset : 4)
		}

		found := []
		priorityOrder := this.miniPriority

		for idx in priorityOrder {
			needle := bm.Has("stat_digits_mini", idx) ? bm["stat_digits_mini", idx] : (bm.Has("digits") && bm["digits"].Has("mini") && bm["digits"]["mini"].Has(idx) ? bm["digits"]["mini"][idx] : 0)
			if (!needle)
				continue

			meta := this.miniMeta[idx]
			w := meta.width
			ox := meta.x_offset
			oy := meta.y_offset

			sy1 := (baselineY != -1) ? (baselineY + oy) : y1
			sy2 := y2

			currentX := digit_x1
			while (currentX <= x2 && Gdip_ImageSearch(pBitmap, needle, &loc, currentX, sy1, x2, sy2, effective_var, , 6) > 0) {
				mX := Integer(SubStr(loc, 1, InStr(loc, ",") - 1))
				mY := Integer(SubStr(loc, InStr(loc, ",") + 1))
				gx := mX - ox
				gy := mY - oy

				if (baselineY != -1 && gy != baselineY) {
					currentX := mX + 1
					continue
				}

				isOverlap := false
				for item in found {
					if (gx >= item.x && gx < item.x + item.w) || (item.x >= gx && item.x < gx + w) {
						isOverlap := true
						break
					}
				}

				if (!isOverlap) {
					if (baselineY == -1 && (idx != 3 && idx != 0))
						baselineY := gy
					found.Push({ num: idx, x: gx, w: w })
				}
				currentX := mX + 1
				if (currentX >= x2)
					break
			}
		}

		return this._AssembleDigits(found)
	}
}