#Include "*i ..\utils\bitmap_manager.ahk"
#Include "*i region.ahk"

class ScannerEngine {
	is_running := false
	detector := unset
	active_field_override := "blue_flower"

	data := Map()
	buff_states := Map()
	passive_states := Map()
	percent_buffers := Map()
	gummy_star := { slot: -1, pity: 0, last_use: 0 }

	subscribed_profiles := Map()

	profiles := Map(
		; --- Passives (Bottom Bar) ---
		"scorching_star", { type: "passive", img: "scorching_star", x1: 0, x2: 0, y1: 11, y2: 16, var: 30, dir: 1, limit: 30 }
		, "x_flame", { type: "passive", x1: 0, x2: 0, y1: 9, y2: 18, var: 30, dir: 1, limit: 25 }
		, "pop_star", { type: "passive", img: "pop_star", x1: 0, x2: 0, y1: 7, y2: 19, var: 30, dir: 1, limit: 30 }
		, "gummy_morph", { type: "passive", x1: 0, x2: 0, y1: 7, y2: 14, var: 30, dir: 1, limit: 30 }
		, "star_shower", { type: "passive", x1: 0, x2: 0, y1: 6, y2: 19, var: 30, dir: 1, limit: 40 }
		, "coconut_combo", { type: "passive", x1: 0, x2: 0, y1: 0, y2: 0, var: 30, dir: 1, limit: 40 }
		, "gummy_star", { type: "custom_bottom", img: "gummy_star", method: "detect_gumdrops", x1: 0, x2: 0, y1: 10, y2: 17, var: 30, dir: 1, limit: 75 }
		, "guiding_star", { type: "passive", img: "guiding_star", x1: 0, x2: 0, y1: 7, y2: 19, var: 30, dir: 1, limit: 250 }
		, "star_saw", { type: "passive", x1: 0, x2: 0, y1: 0, y2: 0, var: 30, dir: 1, limit: 3 }
		, "coconut_haste_surge", { type: "passive", x1: 0, x2: 0, y1: 0, y2: 0, var: 45, dir: 1, limit: 10 }
		, "emergency_coconut_shield", { type: "passive", x1: 0, x2: 0, y1: 0, y2: 0, var: 30, dir: 1, limit: 1 }
		, "inspire_coconut", { type: "passive", x1: 0, x2: 0, y1: 0, y2: 0, var: 30, dir: 1, limit: 5 }
		, "haste_pulser", { type: "passive", x1: 0, x2: 0, y1: 0, y2: 0, var: 30, dir: 1, limit: 10 }
		, "focus_pulser", { type: "passive", x1: 0, x2: 0, y1: 0, y2: 0, var: 30, dir: 1, limit: 10 }
		, "bubble_bombs", { type: "passive", x1: 0, x2: 0, y1: 0, y2: 0, var: 30, dir: 1, limit: 25 }
		, "diamond_drain", { type: "passive", x1: 0, x2: 0, y1: 0, y2: 0, var: 30, dir: 1, limit: 30 }
		, "ignite", { type: "passive", x1: 0, x2: 0, y1: 0, y2: 0, var: 30, dir: 1, limit: 15 }
		, "coin_scatter", { type: "passive", x1: 0, x2: 0, y1: 0, y2: 0, var: 30, dir: 1, limit: 20 }
		, "petal_storm", { type: "passive", x1: 0, x2: 0, y1: 0, y2: 0, var: 30, dir: 1, limit: 30 }
		; --- Special & Custom Handlers (Top Bar) ---
		, "boosts_handler", { type: "special_boosts", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 7 }
		, "haste", { type: "special_haste", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6, limit: 10 }
		, "balloon_blessing", { type: "special_balloon", x1: 0, x2: 0, y1: 20, y2: 50, var: 21, dir: 6, limit: 100 }
		, "glitter", { type: "custom_top", method: "detect_glitter" }
		; --- Multi-Field Percent & Stack / Active Buffs (Top Bar) ---
		, "super_smoothie", {
			type: "percent_buff", img: "super_smoothie", x_off: 26, row_y_offset: -37, var: 4, dir: 6,
			colors_by_y: [
				0xFFFEC650, 0xFFFEC650, 0xFFFEC650, 0xFFFEC650, 0xFFFEC650, 0xFFFEC650,
				0xFFFEC650, 0xFFFEC650, 0xFFFEC650, 0xFFFEC650, 0xFFFEC650, 0xFFFEC650,
				0xFFFEC650, 0xFF8B7037, 0xFF625C4F, 0xFFD2D3C1, 0xFFE6E7D4, 0xFFD5D2C3,
				0xFFC2BBAF, 0xFFA69E93, 0xFF696457, 0xFF554F43, 0xFF585141, 0xFF585141,
				0xFF5C5445, 0xFF6B6456, 0xFFA69E92, 0xFFC1B9AD, 0xFFC9C4B6, 0xFFA3A18F,
				0xFF574E3A, 0xFFCB9F42, 0xFFFEC650, 0xFFFEC650, 0xFFFEC650, 0xFFFEC650,
				0xFFFEC650, 0xFFFEC650
			]
		}
		, "precision", {
			type: "percent_buff", img: "precision", x1: 0, x2: 0, y1: 0, y2: 50,
			x_off: -1, row_y_offset: -37, var: 5, dir: 6, limit: 10,
			colors_by_y: [
				0xFF8F4EB4, 0xFF8F4EB4, 0xFF8F4EB4, 0xFF8F4EB4, 0xFF8F4EB4, 0xFF8E4EB3,
				0xFF8B4CAF, 0xFF6E3C8A, 0xFF34223F, 0xFF231B27, 0xFF251B2A, 0xFF3A2545,
				0xFF784297, 0xFF8C4CB0, 0xFF8F4EB4, 0xFF8F4EB4, 0xFF8F4EB4, 0xFF8F4EB4,
				0xFF8F4EB4, 0xFF8F4EB4, 0xFF8F4EB4, 0xFF8F4EB4, 0xFF8F4EB4, 0xFF8F4EB4,
				0xFF8F4EB4, 0xFF8F4EB4, 0xFF8F4EB4, 0xFF8F4EB4, 0xFF8F4EB4, 0xFF8F4EB4,
				0xFF8F4EB4, 0xFF8F4EB4, 0xFF8F4EB4, 0xFF8F4EB4, 0xFF8F4EB4, 0xFF8F4EB4,
				0xFF8F4EB4, 0xFF8F4EB4
			]
		}
		, "combo_buff", { type: "percent_buff", img: "combo_buff", x1: 0, x2: 0, y1: 40, y2: 47, x_off: -3, tolerance: 0, var: 5, dir: 6, colors: [0xff88633E, 0xff854C30, 0xffAE2317, 0xffAE2216, 0xff9D3321, 0xff835535, 0xff86613D], limit: 100 }
		; --- Scaling Buffs ---
		, "flame_heat", { type: "scaling", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6 }
		, "bubble_bloat", { type: "scaling", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6 }
		, "comforting", { type: "scaling", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6 }
		, "motivating", { type: "scaling", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6 }
		, "satisfying", { type: "scaling", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6 }
		, "refreshing", { type: "scaling", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6 }
		, "invigorating", { type: "scaling", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6 }
		, "tide_blessing", { type: "scaling", x1: 0, x2: 0, y1: 20, y2: 45, var: 15, dir: 6 }
		; --- Numbered / Stat Buffs ---
		, "focus", { type: "stat_buff", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6, limit: 10 }
		, "bomb", { type: "stat_buff", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6, limit: 10 }
		, "rage", { type: "stat_buff", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6, limit: 4 }
		, "inspire", { type: "stat_buff", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6, limit: 50 }
		, "balloon_aura", { type: "stat_buff", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6, limit: 10 }
		, "clock", { type: "stat_buff", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6, limit: 5 }
		, "honey_mark", { type: "stat_buff", x1: 0, x2: 0, y1: 20, y2: 50, var: 6, dir: 6, limit: 10 }
		, "pollen_mark", { type: "stat_buff", x1: 0, x2: 0, y1: 20, y2: 50, var: 6, dir: 6, limit: 10 }
		, "precise_mark", { type: "stat_buff", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6, limit: 10 }
		, "reindeer_guidance", { type: "stat_buff", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6, limit: 10 }
		, "mondo", { type: "stat_buff", x1: 0, x2: 0, y1: 20, y2: 46, var: 21, dir: 6, limit: 10 }
		, "map_corruption", { type: "stat_buff", x1: 0, x2: 0, y1: 40, y2: 47, var: 30, dir: 6, limit: 100 }
		, "cool_breeze", { type: "stat_buff", x1: 0, x2: 0, y1: 40, y2: 47, var: 6, dir: 6, limit: 100 }
		, "tide_power", { type: "special_tide", x1: 0, x2: 0, y1: 20, y2: 45, var: 15, dir: 6, limit: 500 }
		, "tide_surge", { type: "special_tide", x1: 0, x2: 0, y1: 20, y2: 45, var: 15, dir: 6, limit: 100 }
		, "sticker_stack", { type: "stat_buff", x1: 0, x2: 0, y1: 40, y2: 47, var: 5, dir: 6, limit: 300 }
		, "puffshroom_blessing", { type: "stat_buff", x1: 0, x2: 0, y1: 40, y2: 47, var: 0, dir: 6, limit: 100 }
		, "robo_party", { type: "stat_buff", x1: 0, x2: 0, y1: 40, y2: 47, var: 0, dir: 6, limit: 100 }
		, "dark_heat", { type: "stat_buff", x1: 0, x2: 0, y1: 40, y2: 47, var: 5, dir: 6, limit: 100 }
		, "festive_nymph", { type: "stat_buff", x1: 0, x2: 0, y1: 40, y2: 47, var: 5, dir: 6, limit: 250 }
		, "gummy_baller", { type: "stat_buff", x1: 0, x2: 0, y1: 0, y2: 0, var: 35, dir: 6, limit: 1000 }
		, "gummy_baller_combo", { type: "stat_buff", x1: 0, x2: 0, y1: 0, y2: 0, var: 35, dir: 6, limit: 1000 }
		, "tabby_love", { type: "stat_buff", x1: 200, x2: 0, y1: 30, y2: 50, var: 6, dir: 6, limit: 1000 }
		, "polar_power", { type: "stat_buff", x1: 0, x2: 0, y1: 30, y2: 50, var: 5, dir: 6, limit: 9999 }
		, "science_enhancement", { type: "stat_buff", x1: 0, x2: 0, y1: 30, y2: 50, var: 5, dir: 6, limit: 35 }
		; --- Boolean / On-Off Buffs ---
		, "bear_brown", { type: "boolean", img: "brown_bear", x1: 0, x2: 0, y1: 0, y2: 0, var: 8, dir: 2 }
		, "bear_black", { type: "boolean", img: "black_bear", x1: 0, x2: 0, y1: 0, y2: 0, var: 8, dir: 2 }
		, "bear_panda", { type: "boolean", img: "panda_bear", x1: 0, x2: 0, y1: 0, y2: 0, var: 8, dir: 2 }
		, "bear_polar", { type: "boolean", img: "polar_bear", x1: 0, x2: 0, y1: 0, y2: 0, var: 8, dir: 2 }
		, "bear_gummy", { type: "boolean", img: "gummy_bear", x1: 0, x2: 0, y1: 0, y2: 0, var: 8, dir: 2 }
		, "bear_science", { type: "boolean", img: "science_bear", x1: 0, x2: 0, y1: 0, y2: 0, var: 8, dir: 2 }
		, "bear_mother", { type: "boolean", img: "mother_bear", x1: 0, x2: 0, y1: 0, y2: 0, var: 8, dir: 2 }
		, "melody", { type: "boolean", x1: 0, x2: 0, y1: 15, y2: 40, var: 12, dir: 1 }
		, "oil", { type: "boolean", x1: 0, x2: 0, y1: 30, y2: 50, var: 4, dir: 2 }
		, "bomb_sync_red", { type: "boolean", x1: 0, x2: 0, y1: 37, y2: 47, var: 20, dir: 6 }
		, "bomb_sync_blue", { type: "boolean", x1: 0, x2: 0, y1: 37, y2: 47, var: 20, dir: 6 }
		, "festive_blessing", { type: "boolean", x1: 0, x2: 0, y1: 30, y2: 50, var: 15, dir: 6 }
		, "beesmas_cheer", { type: "boolean", x1: 0, x2: 0, y1: 30, y2: 50, var: 15, dir: 6 }
		, "tabby_blessing", { type: "boolean", x1: 0, x2: 200, y1: 30, y2: 50, var: 6, dir: 6 }
		, "clouds", { type: "boolean", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6 }
		, "baby_love", { type: "boolean", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6 }
		, "festive_mark", { type: "boolean", x1: 0, x2: 0, y1: 30, y2: 50, var: 6, dir: 6 }
		, "flame_fuel", { type: "boolean", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6 }
		, "stinger", { type: "boolean", x1: 0, x2: 0, y1: 40, y2: 47, var: 5, dir: 6 }
		, "enzyme", { type: "boolean", x1: 0, x2: 0, y1: 25, y2: 47, var: 5, dir: 6 }
		, "puppy_love", { type: "boolean", x1: 0, x2: 0, y1: 30, y2: 50, var: 15, dir: 6 }
		, "unlimited_gumdrops", { type: "boolean", x1: 0, x2: 0, y1: 30, y2: 50, var: 5, dir: 6 }
		, "whirligig_boost", { type: "boolean", x1: 0, x2: 0, y1: 30, y2: 50, var: 15, dir: 6 }
		, "haste_plus", { type: "boolean", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6 }
		, "field_winds", { type: "boolean", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 6 }
		, "ant_challenge", { type: "boolean", x1: 0, x2: 0, y1: 30, y2: 50, var: 5, dir: 6 }
		, "extract_red", { type: "boolean", x1: 0, x2: 0, y1: 31, y2: 47, var: 5, dir: 6 }
		, "extract_blue", { type: "boolean", x1: 0, x2: 0, y1: 31, y2: 47, var: 5, dir: 6 }
		, "glue", { type: "boolean", x1: 0, x2: 0, y1: 31, y2: 47, var: 5, dir: 6 }
		, "tropical_drink", { type: "boolean", x1: 0, x2: 0, y1: 31, y2: 47, var: 5, dir: 6 }
		, "purple_potion", { type: "boolean", x1: 0, x2: 0, y1: 40, y2: 47, var: 5, dir: 6 }
		, "marshmallow_bee", { type: "boolean", x1: 0, x2: 0, y1: 28, y2: 47, var: 5, dir: 6 }
		, "jellybean_sharing", { type: "boolean", x1: 0, x2: 0, y1: 30, y2: 50, var: 0, dir: 7 }
		, "guiding_star_field", { type: "boolean", x1: 0, x2: 0, y1: 30, y2: 50, var: 10, dir: 7 }
	)

	loop_func := ""

	apply_buff_params() {
		params_source := (IsSet(bm) && HasProp(bm, "buff_params") && IsObject(bm.buff_params) && bm.buff_params.Count > 0) ? bm.buff_params : ((IsSet(buff_params) && IsObject(buff_params)) ? buff_params : "")
		if (!IsObject(params_source) || params_source.Count == 0)
			return

		static alias_map := Map(
			"scorch_star", "scorching_star",
			"scorching_star", "scorch_star",
			"coconut_combo", "combo",
			"combo", "coconut_combo",
			"gummy_baller", "gummyballer",
			"gummyballer", "gummy_baller",
			"gummyballer_combo", "gummy_baller_combo",
			"gummy_baller_combo", "gummyballer_combo",
			"coconut_haste", "coconut_haste_surge",
			"coconut_haste_surge", "coconut_haste"
		)

		for name, profile in this.profiles {
			bp_key := params_source.Has(name) ? name : (alias_map.Has(name) ? alias_map[name] : name)
			if (params_source.Has(bp_key)) {
				bp := params_source[bp_key]
				if (IsObject(bp)) {
					if (bp.HasProp("var"))
						profile.var := bp.var
					if (bp.HasProp("x1"))
						profile.x1 := bp.x1
					if (bp.HasProp("x2"))
						profile.x2 := bp.x2
					if (bp.HasProp("y1"))
						profile.y1 := bp.y1
					if (bp.HasProp("y2"))
						profile.y2 := bp.y2
					if (bp.HasProp("dir"))
						profile.dir := bp.dir
				}
			}
		}
	}

	__New() {
		this.loop_func := ObjBindMethod(this, "main_loop")
		this.detector := detection()
		this.apply_buff_params()
		for name, profile in this.profiles {
			if (profile.type == "passive" || profile.type == "buff" || profile.type == "percent_buff")
				this.data[name] := -1
			else if (profile.type == "scaling")
				this.data[name] := 0.0
			else
				this.data[name] := 0
		}
		this.data["boost_red"] := 0
		this.data["boost_blue"] := 0
		this.data["boost_white"] := 0
	}

	get_image(name, fallback := "") {
		for cat in ["passives", "number_buffs", "on_off_buffs", "scaled_buffs", "stat_buff", "buff"] {
			if (bm.Has(cat, name))
				return bm[cat, name]
		}
		if (fallback != "") {
			for cat in ["passives", "number_buffs", "on_off_buffs", "scaled_buffs", "stat_buff", "buff"] {
				if (bm.Has(cat, fallback))
					return bm[cat, fallback]
			}
		}
		return 0
	}

	toggle(force_state := -1) {
		if (force_state != -1) {
			this.is_running := force_state
		} else {
			this.is_running ^= 1
		}

		if (this.is_running) {
			scan_interval := (Config.Get("main", "account_type", "Main") != "Main") ? 250 : 100
			SetTimer(this.loop_func, scan_interval)
			return
		}
		SetTimer(this.loop_func, 0)
	}

	main_loop(*) {
		if (!this.is_running || this.subscribed_profiles.Count == 0)
			return

		win := (IsSet(roblox) && HasMethod(roblox, "get")) ? roblox.get() : { is_ok: false }
		if (!IsObject(win) || !win.is_ok)
			return

		scale := IsSet(region) ? region.get_scale() : 1.0
		bm_top := Gdip_BitmapFromScreen(IsSet(region) ? region.buff_region(win, 1, scale) : (win.x "|" win.y + win.y_offset + 30 "|" win.w "|50"))
		bm_bottom := Gdip_BitmapFromScreen(IsSet(region) ? region.passive_region(win, 0, scale) : (win.x + (win.w // 2) - 257 "|" win.y + win.h - 142 "|517|36"))
		bm_hotbar := Gdip_BitmapFromScreen(IsSet(region) ? region.hotbar_region(win, 0, scale) : (win.x + (win.w // 2) - 261 "|" win.y + win.h - 102 "|517|68"))
		DllCall("gdi32\GdiFlush")

		if (!bm_top || !bm_bottom || !bm_hotbar) {
			if (bm_top)
				Gdip_DisposeImage(bm_top)
			if (bm_bottom)
				Gdip_DisposeImage(bm_bottom)
			if (bm_hotbar)
				Gdip_DisposeImage(bm_hotbar)
			return
		}

		for name, profile in this.subscribed_profiles {
			old_val := this.data.Has(name) ? this.data[name] : 0
			new_val := 0

			try {
				switch profile.type {
					case "passive":
						new_val := this.scan_passive(bm_bottom, name, profile)
					case "buff":
						new_val := this.scan_buff(bm_top, name, profile)
					case "stat_buff":
						new_val := this.scan_stat_buff(bm_top, name, profile)
					case "boolean":
						new_val := this.scan_boolean(bm_top, name, profile)
					case "scaling":
						new_val := this.scan_scaling(bm_top, name, profile)
					case "special_haste":
						new_val := this.scan_haste(bm_top, profile)
					case "special_balloon":
						new_val := this.scan_balloon(bm_top, profile)
					case "special_boosts":
						new_val := this.scan_boosts(bm_top, profile, win.w)
					case "special_tide":
						new_val := this.scan_tide(bm_top, name, profile)
					case "percent_buff":
						new_val := this.scan_percent_buff(bm_top, name, profile)
					case "custom_bottom":
						method := profile.method
						new_val := this.%method%(bm_bottom, bm_hotbar)
					case "custom_top":
						method := profile.method
						new_val := this.%method%(bm_top)
				}
			} catch {
				continue
			}

			if (new_val != -2 && new_val != old_val) {
				if (!IsObject(new_val) && profile.HasProp("limit") && profile.limit > 0 && new_val > profile.limit) {
					if (new_val // 10 > 0 && new_val // 10 <= profile.limit)
						new_val := new_val // 10
					else
						new_val := profile.limit
				}
				this.data[name] := new_val
			}
		}

		Gdip_DisposeImage(bm_top)
		Gdip_DisposeImage(bm_bottom)
		Gdip_DisposeImage(bm_hotbar)
	}

	scan_passive(pBitmap, name, profile) {
		dir := profile.HasProp("dir") ? profile.dir : 6
		img_name := (name != "" && (bm.Has("buff", name) || bm.Has("stat_buff", name))) ? name : (profile.HasProp("img") ? profile.img : name)
		bmp := this.get_image(img_name)
		if (!bmp)
			return -1

		if (!this.passive_states.Has(name))
			this.passive_states[name] := { val: -1, fail: 0, last_seen_tick: 0 }

		state := this.passive_states[name]
		limit := (profile.HasProp("limit") && profile.limit > 0) ? profile.limit : 0
		now := A_TickCount

		icon := this.detector.SearchIcon(pBitmap, bmp, profile.x1, profile.y1, profile.x2, profile.y2, profile.var, dir)
		if (!icon.found) {
			if (state.val > 0 && limit > 0 && state.val >= Floor(limit * 0.9)) {
				state.val := -1
				state.fail := 0
				state.last_seen_tick := 0
				return -1
			}

			if (state.val != -1 && state.last_seen_tick > 0 && (now - state.last_seen_tick <= 1000)) {
				state.fail++
				return state.val
			}

			state.val := -1
			state.fail := 0
			state.last_seen_tick := 0
			return -1
		}

		icon_num := Floor(icon.x / 40)

		val := this.detector.ReadDigits(pBitmap, icon_num * 40 + 8, 20, icon_num * 40 + 38, 34, "passive", name)
		if (limit > 0 && val > limit) {
			sVal := String(val)
			if (SubStr(sVal, 1, 1) == "1" && StrLen(sVal) > 1 && Integer(SubStr(sVal, 2)) <= limit)
				val := Integer(SubStr(sVal, 2))
			else if (val // 10 > 0 && val // 10 <= limit)
				val := val // 10
			else
				val := limit
		}

		if (val == 0 && state.val > 0 && (now - state.last_seen_tick <= 1000) && !(limit > 0 && state.val >= Floor(limit * 0.9))) {
			state.fail++
			return state.val
		}

		state.val := val
		state.fail := 0
		state.last_seen_tick := now
		return val
	}

	scan_buff(pBitmap, name, profile) {
		dir := profile.HasProp("dir") ? profile.dir : 6
		img_name := profile.HasProp("img") ? profile.img : name
		bmp := this.get_image(img_name)
		if (!bmp)
			return -1

		if (!this.buff_states.Has(name))
			this.buff_states[name] := { val: 0, fail: 0 }

		icon := this.detector.SearchIcon(pBitmap, bmp, profile.x1, profile.y1, profile.x2, profile.y2, profile.var, dir)
		if (!icon.found) {
			if (++this.buff_states[name].fail < 10 && this.buff_states[name].val > 0)
				return this.buff_states[name].val
			this.buff_states[name].val := 0
			this.buff_states[name].fail := 0
			return -1
		}

		val := this.detector.ReadDigits(pBitmap, Max(0, icon.x - 2), 20, icon.x + 36, 48, "auto", name)
		if (profile.HasProp("limit") && profile.limit > 0 && val > profile.limit) {
			if (val // 10 > 0 && val // 10 <= profile.limit)
				val := val // 10
			else
				val := profile.limit
		}
		if (val > 1) {
			this.buff_states[name].val := val
			this.buff_states[name].fail := 0
		} else {
			if (++this.buff_states[name].fail < 10)
				val := this.buff_states[name].val
			else
				this.buff_states[name].val := 0
		}
		return (val > 0) ? val : -1
	}

	scan_stat_buff(pBitmap, name, profile) {
		dir := profile.HasProp("dir") ? profile.dir : 6
		img_name := profile.HasProp("img") ? profile.img : name
		bmp := this.get_image(img_name)
		if (!bmp)
			return 0

		icon := this.detector.SearchIcon(pBitmap, bmp, profile.x1, profile.y1, profile.x2, profile.y2, profile.var, dir)
		if (!icon.found)
			return 0

		val := this.detector.ReadDigits(pBitmap, Max(0, icon.x - 2), 20, icon.x + 36, 48, "auto", name)
		if (profile.HasProp("limit") && profile.limit > 0 && val > profile.limit) {
			if (val // 10 > 0 && val // 10 <= profile.limit)
				val := val // 10
			else
				val := profile.limit
		}
		return (val > 0) ? val : 1
	}

	scan_boolean(pBitmap, name, profile) {
		dir := profile.HasProp("dir") ? profile.dir : 6
		img_name := profile.HasProp("img") ? profile.img : name
		bmp := this.get_image(img_name)
		if (!bmp)
			return 0

		icon := this.detector.SearchIcon(pBitmap, bmp, profile.x1, profile.y1, profile.x2, profile.y2, profile.var, dir)
		return icon.found ? 1 : 0
	}

	scan_scaling(pBitmap, name, profile) {
		dir := profile.HasProp("dir") ? profile.dir : 6
		img_name := profile.HasProp("img") ? profile.img : name
		bmp := this.get_image(img_name)
		if (!bmp)
			return 0.0

		icon := this.detector.SearchIcon(pBitmap, bmp, profile.x1, profile.y1, profile.x2, profile.y2, profile.var, dir)
		if (!icon.found)
			return 0.0

		if (name = "tide_blessing") {
			pProbe := Gdip_CreateBitmap(36, 1)
			Gdip_SetPixel(pProbe, 0, 0, 0xff91c2fd)
			Gdip_SetPixel(pProbe, 35, 0, 0xff91c2fd)
			s := Gdip_ImageSearch(pBitmap, pProbe, &pLoc, Max(0, icon.x - 16), 6, icon.x + 36, 44)
			Gdip_DisposeImage(pProbe)
			if (s = 1) {
				py := Integer(SubStr(pLoc, InStr(pLoc, ",") + 1))
				return Round(1.01 + 0.19 * (44.3 - py) / 38, 2)
			}
			return 1.01
		}

		slot_x := Floor(icon.x / 38) * 38
		return this.measure_boost(pBitmap, slot_x)
	}

	scan_haste(pBitmap, profile) {
		dir := profile.HasProp("dir") ? profile.dir : 6
		melody_bmp := this.get_image("melody")
		haste_bmp := this.get_image("haste")

		if (!melody_bmp || !haste_bmp)
			return 0

		melody_icon := this.detector.SearchIcon(pBitmap, melody_bmp, 0, 15, 0, 40, 12, 1)
		haste_icon := this.detector.SearchIcon(pBitmap, haste_bmp, profile.x1, profile.y1, profile.x2, profile.y2, profile.var, dir)

		if (!haste_icon.found)
			return 0

		if (melody_icon.found && Abs(melody_icon.x - haste_icon.x) < 5)
			return 0

		return this.detector.ReadDigits(pBitmap, haste_icon.x - 5, 0, haste_icon.x + 38, 32, "auto", "haste")
	}

	scan_balloon(pBitmap, profile) {
		dir := profile.HasProp("dir") ? profile.dir : 6
		bmp_100 := this.get_image("balloon_blessing_100")
		bmp_gen := this.get_image("balloon_blessing")

		if (bmp_100 && Gdip_ImageSearch(pBitmap, bmp_100, &loc, profile.x1, profile.y1, profile.x2, profile.y2, profile.var, , dir) = 1) {
			return 100
		}

		if (!bmp_gen)
			return 0

		icon := this.detector.SearchIcon(pBitmap, bmp_gen, profile.x1, profile.y1, profile.x2, profile.y2, profile.var, dir)
		if (!icon.found)
			return 0

		return this.detector.ReadDigits(pBitmap, icon.x + 8, 15, icon.x + 36, 46, "auto", "balloon_blessing")
	}

	scan_tide(pBitmap, name, profile) {
		static pBM_tide := 0
		static tide_prev := 0
		static is_surge := 0
		static surge_grace := 0
		static build_lock := 0
		static tide_bug := 0
		static last_check_tick := 0
		static cached_power := 0
		static cached_surge := 0

		if (!pBM_tide) {
			pBM_tide := Gdip_CreateBitmap(10, 1)
			Loop 10 {
				Gdip_SetPixel(pBM_tide, A_Index - 1, 0, 0xff91c2fd)
			}
		}

		now := A_TickCount
		if (now - last_check_tick < 50) {
			return (name == "tide_surge") ? cached_surge : cached_power
		}
		last_check_tick := now

		blessSlotX := -1
		bmpBless := this.get_image("tide_blessing")
		if (bmpBless) {
			blessIcon := this.detector.SearchIcon(pBitmap, bmpBless, 0, 20, 0, 45, 40, 6)
			if (blessIcon.found)
				blessSlotX := Floor(blessIcon.x / 38) * 38
		}

		searchX := 0
		foundSlotX := -1

		Loop 4 {
			if (Gdip_ImageSearch(pBitmap, pBM_tide, &loc, searchX, 15, 0, 48, 15, , 6) = 1) {
				tx := Integer(SubStr(loc, 1, InStr(loc, ",") - 1))
				slotX := Floor(tx / 38) * 38
				if (blessSlotX >= 0 && Abs(slotX - blessSlotX) < 20) {
					searchX := slotX + 38
					continue
				}
				foundSlotX := slotX
				break
			} else {
				break
			}
		}

		val := 0
		if (foundSlotX >= 0) {
			val := this.detector.ReadDigits(pBitmap, Max(0, foundSlotX - 2), 20, foundSlotX + 38, 48, "auto", "tide_power")
			if (val = 0 && tide_prev > 1 && ++tide_bug <= 5)
				val := tide_prev
			else
				tide_bug := 0
		}

		if (now < build_lock) {
			is_surge := 0
		} else {
			if (val != 0 && tide_prev > val && val <= 100 && is_surge = 0) {
				is_surge := 1
				surge_grace := now + 10000
			} else if (val > 100 || ((val = 0 || tide_prev <= val) && now > surge_grace)) {
				if (is_surge = 1)
					build_lock := now + 15000
				is_surge := 0
			}
		}

		if (val != 0)
			tide_prev := val

		is_shade_present := false
		if (foundSlotX >= 0 && val <= 100) {
			pTopCenter := Gdip_GetPixel(pBitmap, foundSlotX + 18, 12)
			b_val := pTopCenter & 0xFF
			g_val := (pTopCenter >> 8) & 0xFF
			r_val := (pTopCenter >> 16) & 0xFF
			if ((r_val + g_val + b_val) < 380)
				is_shade_present := true
		}

		cached_power := 0
		cached_surge := 0

		if (foundSlotX >= 0) {
			if ((is_surge || is_shade_present) && val <= 100) {
				if (val > 100)
					val := (val // 10 > 0 && val // 10 <= 100) ? val // 10 : 100
				cached_surge := val > 0 ? val : 1
			} else {
				if (val > 500)
					val := (val // 10 > 0 && val // 10 <= 500) ? val // 10 : 500
				cached_power := val > 0 ? val : 1
			}
		}

		return (name == "tide_surge") ? cached_surge : cached_power
	}

	scan_boosts(pBitmap, profile, win_w) {
		red := 0, blue := 0, white := 0
		search_x := win_w

		boost_bmp := this.get_image("boost")
		boost_red_bmp := this.get_image("boost_red")
		boost_blue_bmp := this.get_image("boost_blue")

		if (!boost_bmp)
			return -2

		loop 3 {
			if (Gdip_ImageSearch(pBitmap, boost_bmp, &loc, 0, profile.y1, search_x, profile.y2, profile.var, , profile.dir) = 1) {
				x := Integer(SubStr(loc, 1, InStr(loc, ",") - 1))
				y := Integer(SubStr(loc, InStr(loc, ",") + 1))

				is_red := 0, is_blue := 0
				if (boost_red_bmp)
					is_red := Gdip_ImageSearch(pBitmap, boost_red_bmp, &r_loc, x - 30, 15, x - 4, 34, 20, , 1, 2)
				if (boost_blue_bmp)
					is_blue := Gdip_ImageSearch(pBitmap, boost_blue_bmp, &b_loc, x - 30, 15, x - 4, 34, 20, , 1, 2)

				val := this.detector.ReadDigits(pBitmap, x - 30, 15, x + 3, 50, "big")

				if (is_red == 2) {
					red := val
				} else if (is_blue == 2) {
					blue := val
				} else {
					white := val
				}
				search_x := x - (2 * y - 53)
			} else {
				break
			}
		}

		this.data["boost_red"] := red
		this.data["boost_blue"] := blue
		this.data["boost_white"] := white
		return -2
	}

	scan_percent_buff(pBitmap, name, profile) {
		img_name := profile.HasProp("img") ? profile.img : name
		bmp := this.get_image(img_name)
		if (!bmp)
			return -1

		if (!this.percent_buffers.Has(name) || !IsObject(this.percent_buffers[name]))
			this.percent_buffers[name] := { vals: [], fail: 0, last_val: -1, last_map: Map() }

		search_var := profile.HasProp("var") ? profile.var : (profile.HasProp("tolerance") ? profile.tolerance : 4)
		px1 := profile.HasProp("x1") ? profile.x1 : 0
		py1 := profile.HasProp("y1") ? profile.y1 : 0
		px2 := profile.HasProp("x2") ? profile.x2 : 0
		py2 := profile.HasProp("y2") ? profile.y2 : 0
		pdir := profile.HasProp("dir") ? profile.dir : 6
		icon := this.detector.SearchIcon(pBitmap, bmp, px1, py1, px2, py2, search_var, pdir)

		if (!icon.found) {
			if (++this.percent_buffers[name].fail < 15) {
				if (this.percent_buffers[name].last_map.Count > 0)
					return this.percent_buffers[name].last_map
				return this.percent_buffers[name].last_val
			}
			this.percent_buffers[name].vals := []
			this.percent_buffers[name].last_val := -1
			if (name == "precision" || name == "combo_buff")
				return Map("stack", 0, "time", 0)
			if (name == "super_smoothie")
				return Map("active", 0, "time", 0)
			return -1
		}

		this.percent_buffers[name].fail := 0

		if (profile.HasProp("colors_by_y")) {
			low_y := this.detector.ReadPercentageFillByRow(
				pBitmap, icon.x + profile.x_off, icon.y, profile.row_y_offset, profile.colors_by_y
			)
			fill_height := profile.colors_by_y.Length - 1
		} else {
			tol := profile.HasProp("tolerance") ? profile.tolerance : 0
			top_limit := (icon.y >= 37) ? (icon.y - 37) : 0
			low_y := this.detector.ReadPercentageFill(pBitmap, icon.x + profile.x_off, top_limit, icon.y, profile.colors, tol)
			fill_height := 37
		}
		raw := Min(100.0, Round((icon.y - low_y) / fill_height * 100, 2))
		if (raw <= 2) {
			if (this.percent_buffers[name].last_val > 2)
				raw := this.percent_buffers[name].last_val
			else
				raw := 5
		}

		this.percent_buffers[name].vals.Push(raw)
		if (this.percent_buffers[name].vals.Length > 6)
			this.percent_buffers[name].vals.RemoveAt(1)

		best := []
		for _, val1 in this.percent_buffers[name].vals {
			current := []
			for _, val2 in this.percent_buffers[name].vals {
				if (Abs(val1 - val2) <= 5)
					current.Push(val2)
			}
			if (current.Length > best.Length)
				best := current
		}

		final_val := raw
		if (best.Length > 0) {
			sum := 0
			for _, val in best
				sum += val
			final_val := Round(sum / best.Length, 2)
		}
		this.percent_buffers[name].last_val := final_val

		if (name == "precision" || name == "combo_buff") {
			stack := this.detector.ReadDigits(pBitmap, Max(0, icon.x - 5), 20, icon.x + 38, 48, "auto", name)
			if (stack <= 0 && this.percent_buffers[name].last_map.Has("stack"))
				stack := this.percent_buffers[name].last_map["stack"]
			if (stack <= 0)
				stack := 1
			if (profile.HasProp("limit") && profile.limit > 0 && stack > profile.limit)
				stack := (stack // 10 > 0 && stack // 10 <= profile.limit) ? (stack // 10) : profile.limit
			resMap := Map("stack", stack, "time", final_val)
			this.percent_buffers[name].last_map := resMap
			return resMap
		}
		if (name == "super_smoothie") {
			resMap := Map("active", 1, "time", final_val)
			this.percent_buffers[name].last_map := resMap
			return resMap
		}

		return final_val
	}

	detect_gumdrops(pBMBottom, pBMHotbar) {
		if (this.scan_passive(pBMBottom, "gummy_star", this.profiles["gummy_star"]) == -1) {
			this.gummy_star.pity := 0
			return -1
		}

		if (this.gummy_star.slot == -1) {
			if ((bm.Has("hotbar", "gumdrop_1") && Gdip_ImageSearch(pBMHotbar, bm["hotbar", "gumdrop_1"], &loc, , , , , 5) == 1) || (bm.Has("hotbar", "gumdrop_2") && Gdip_ImageSearch(pBMHotbar, bm["hotbar", "gumdrop_2"], &loc, , , , , 5) == 1)) {
				found_x := Integer(SubStr(loc, 1, InStr(loc, ",") - 1))
				this.gummy_star.slot := Floor(found_x / 75)
			} else {
				return this.gummy_star.pity
			}
		}

		x_off := this.gummy_star.slot * 75
		x_size := x_off + 5
		y_off := 15
		y_size := y_off + 38
		if (bm.Has("hotbar", "unused_slot") && Gdip_ImageSearch(pBMHotbar, bm["hotbar", "unused_slot"], &loc, x_off, y_off, x_size, y_size, 5) == 0) {
			if (A_TickCount - this.gummy_star.last_use >= 2015) {
				this.gummy_star.pity++
				this.gummy_star.last_use := A_TickCount
			}
			if (this.gummy_star.pity >= 75)
				this.gummy_star.pity := 0
		}
		return this.gummy_star.pity
	}

	detect_glitter(pBitmap) {
		field := (this.active_field_override != "") ? this.active_field_override : config.Get("alt", "default_field", "pepper")
		if (field == "blueflower")
			field := "blue_flower"
		else if (field == "pinetree")
			field := "pine_tree"
		else if (field == "mountaintop")
			field := "mountain_top"

		for _, variant in [3, 1, 0] {
			try {
				field_key := field "_" variant
				f_rules := bm.params.Has("field_" field) ? bm.params["field_" field] : { var: 35, var3: 50 }
				f_var := (variant = 3) ? (f_rules.HasOwnProp("var3") ? f_rules.var3 : f_rules.var) : f_rules.var
				if (bm.Has("boost", field_key) && Gdip_ImageSearch(pBitmap, bm["boost", field_key], &loc, , , , , f_var) == 1) {
					comma_idx := InStr(loc, ",")
					x_coord := Integer(SubStr(loc, 1, comma_idx - 1))
					grid_x := Floor(x_coord / 38) * 38

					this.data["glitter_mult"] := variant
					return this.measure_boost(pBitmap, grid_x)
				}
			}
		}

		this.data["glitter_mult"] := "0"
		return 0
	}

	measure_boost(pBitmap, slot_x) {
		static fail_count := 0
		static last_val := 0

		is_booster(c) {
			return ((((c) & 0x00FF0000) >= 0x00b80000) && (((c) & 0x00FF0000) <= 0x00e10000)) && ((((c) & 0x0000FF00) >= 0x0000a400) && (((c) & 0x0000FF00) <= 0x0000cd00)) && ((((c) & 0x000000FF) >= 0x0000003a) && (((c) & 0x000000FF) <= 0x00000063))
		}

		scan_x := slot_x
		if (!is_booster(Gdip_GetPixel(pBitmap, scan_x, 37))) {
			if (++fail_count < 15)
				return last_val
			return 0
		}

		fail_count := 0
		low := 0
		high := 35

		while (low < high) {
			mid := Floor((low + high) / 2)
			if (is_booster(Gdip_GetPixel(pBitmap, scan_x, mid))) {
				high := mid
			} else {
				low := mid + 1
			}
		}

		last_val := Round((36 - low) / 36, 2)
		return last_val
	}
}