class config {
	static currentPreset := "config"
	static path => A_WorkingDir "\settings\" this.currentPreset ".ini"
	static Data := Map()

	static Default := Map(
		"main", Map(
			"start_hotkey", "F1",
			"pause_hotkey", "F2",
			"stop_hotkey", "F3",
			"warns_enabled", 0,
			"boost_bar_enabled", 0,
			"alt_macro_enabled", 0,
			"tracker_enabled", 0,
			"key_alignment_enabled", 0,
			"magnifier_enabled", 0,
			"stat_monitor_enabled", 0,
			"always_on_top", 0,
			"hide_on_run", 1,
			"gui_x", (A_ScreenWidth - 750) // 2,
			"gui_y", (A_ScreenHeight - 500) // 2,
			"dark_mode", 1,
			"account_type", "Main"
		),
		"alt", Map(
			"move_speed", 29,
			"hive_slot", 1,
			"field_drift_comp", 0,
			"alt_number", 1,
			"default_field", "pepper",
			"pattern", "general_booster",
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
			"ignore_inactive_honey", 0,
			"use_tool", 1,
			"coco_catch", 0,
			"movespeed_detect_interval", 16,
			"allow_remote_control", 1,
			"close_roblox_on_remote_stop", 0
		),
		"boost_bar", Map(
			"slot_active_1", 0, "slot_timer_1", 100, "slot_mode_1", "Timer",
			"slot_active_2", 0, "slot_timer_2", 100, "slot_mode_2", "Timer",
			"slot_active_3", 0, "slot_timer_3", 100, "slot_mode_3", "Timer",
			"slot_active_4", 0, "slot_timer_4", 100, "slot_mode_4", "Timer",
			"slot_active_5", 0, "slot_timer_5", 100, "slot_mode_5", "Timer",
			"slot_active_6", 0, "slot_timer_6", 100, "slot_mode_6", "Timer",
			"slot_active_7", 0, "slot_timer_7", 100, "slot_mode_7", "Timer",
			"show_when_active", 1,
			"slot_unit_timer", "ms",
			"hide_when_running", 0
		),
		"path_runner", Map(
			"default_field", "pepper",
			"move_speed", 29,
			"pattern_size", 1,
			"pattern_width", 1,
			"sprinkler_location", "Center",
			"sprinkler_distance", 1,
			"sprinkler_y", 0,
			"sprinkler_x", 0,
			"rot_lr_amount", 0,
			"rot_lr_dir", "Right",
			"camera_pitch", 4,
			"shift_lock", 0,
			"use_tool", 0,
			"alt_number", 1,
			"simulate_field_setup", 0,
			"movespeed_detect_interval", 16
		),
		"warns", Map(
			"precise_enabled", 0,
			"precise_threshold", 25,
			"precise_volume", 25,
			"precise_play_once", 1,
			"precise_sound_file", "assets\audio\precision.mp3",
			"smoothie_enabled", 0,
			"smoothie_threshold", 180,
			"smoothie_volume", 25,
			"smoothie_play_once", 1,
			"smoothie_sound_file", "assets\audio\smoothie.mp3",
			"pop_enabled", 0,
			"pop_threshold", 25,
			"pop_volume", 25,
			"pop_play_once", 1,
			"pop_sound_file", "assets\audio\pop_star.mp3",
			"scorch_enabled", 0,
			"scorch_threshold", 25,
			"scorch_volume", 25,
			"scorch_play_once", 1,
			"scorch_sound_file", "assets\audio\scorch_star.mp3",
			"shower_enabled", 0,
			"shower_threshold", 20,
			"shower_volume", 25,
			"shower_play_once", 1,
			"shower_sound_file", "assets\audio\shower.mp3",
			"morph_enabled", 0,
			"morph_threshold", 25,
			"morph_volume", 25,
			"morph_play_once", 1,
			"morph_sound_file", "assets\audio\gummy_morph.mp3",
			"gummy_enabled", 0,
			"gummy_threshold", 70,
			"gummy_volume", 27,
			"gummy_play_once", 0,
			"gummy_sound_file", "assets\audio\gummy_star.mp3",
			"baller_enabled", 0,
			"baller_threshold", 901,
			"baller_volume", 25,
			"baller_play_once", 1,
			"baller_sound_file", "assets\audio\baller.mp3",
			"combo_enabled", 0,
			"combo_threshold", 35,
			"combo_volume", 25,
			"combo_play_once", 1,
			"combo_sound_file", "assets\audio\coco_combo.mp3",
			"combo_buff_enabled", 0,
			"combo_buff_threshold", 15,
			"combo_buff_volume", 25,
			"combo_buff_play_once", 1,
			"combo_buff_sound_file", "assets\audio\fred.mp3",
			"x_flame_enabled", 0,
			"x_flame_threshold", 15,
			"x_flame_volume", 25,
			"x_flame_play_once", 1,
			"x_flame_sound_file", "assets\audio\x_flame.mp3"
		),
		"tracker", Map(
			"passives", "scorch"
		),
		"detectable_buffs", Map(
			"melody", 1, "black_bear", 1, "brown_bear", 1, "gummy_bear", 1, "mother_bear", 1,
			"panda_bear", 1, "polar_bear", 1, "science_bear", 1, "beesmas_repentance", 1, "baby_love", 1,
			"beesmas_cheer", 1, "clouds", 1, "festive_mark", 1, "flame_fuel", 1, "tabby_love", 1,
			"puppy_love", 1, "unlimited_gumdrops", 1, "coconut_haste", 1, "festive_blessing", 1,
			"whirligig_boost", 1, "haste_plus", 1, "bomb_sync_red", 1, "bomb_sync_blue", 1, "ant_challenge", 1,
			"super_smoothie", 1, "marshmallow_bee", 1, "jellybean_sharing", 1, "oil", 1,
			"enzyme", 1, "extract_red", 1, "extract_blue", 1, "glue", 1, "tropical_drink", 1,
			"purple_potion", 1, "stinger", 1,
			"pop_star", 1, "scorching_star", 1, "gummy_star", 1, "guiding_star", 1, "combo_coconut", 1, "combo", 1, "x_flame", 1, "x-flame", 1,
			"star_saw", 1, "inspire_coconut", 1, "petal_storm", 1, "coconut_haste_surge", 1,
			"emergency_coconut_shield", 1, "haste_pulser", 1, "focus_pulser", 1, "bubble_bombs", 1,
			"diamond_drain", 1, "ignite", 1, "coin_scatter", 1,
			"balloon_blessing", 1, "bubble_bloat", 1, "tide_blessing", 1, "clock", 1, "mondo", 1,
			"comforting", 1, "motivating", 1, "satisfying", 1, "refreshing", 1, "invigorating", 1,
			"tabby_blessing", 1, "polar_power", 1, "science_enhancement", 1, "sticker_stack", 1, "festive_nymph", 1,
			"puffshroom_blessing", 1, "robo_party", 1, "galentine", 1, "honeyday", 1,
			"boost_red", 1, "boost_blue", 1, "boost_white", 1, "haste", 1, "focus", 1, "precision", 1,
			"bomb", 1, "balloon_aura", 1, "inspire", 1, "reindeer_guidance", 1, "cool_breeze", 1,
			"map_corruption", 1, "coconut_combo", 1, "mechsquito_toxin", 1, "honey_mark", 1,
			"pollen_mark", 1, "shower", 1, "tide_power", 1, "tide_surge", 1, "rage", 1,
			"precise_mark", 1, "dark_heat", 1, "flame_heat", 1, "gummyballer_combo", 1,
			"sunflower", 1, "dandelion", 1, "mushroom", 1, "blueflower", 1, "clover", 1,
			"spider", 1, "bamboo", 1, "strawberry", 1, "pineapple", 1, "stump", 1,
			"cactus", 1, "pumpkin", 1, "pinetree", 1, "rose", 1, "mountaintop", 1,
			"coconut", 1, "pepper", 1,
			"scorch", 1, "combo_buff", 1, "gummy_morph", 1, "gummy_baller", 1,
			"morph", 1, "bear_morph", 1, "boost", 1, "crit", 1, "mark", 1
		),
		"magnifier", Map(
			"zoom_factor", 1.3,
			"target_offset", -300,
			"offset_x", 260,
			"offset_y", 230,
			"fps", 30,
		),
		"key_alignment", Map(
			"alignment_key", "e",
			"rebind_hotkey", "^+k",
			"rot_right", ",",
			"rot_left", "."
		),
		"communicator", Map(
			"main_id", "Main",
			"alt_id", "Alt_1",
			"communication_enabled", 0,
			"role", 1,
			"display_name", "User_" Random(1000, 9999),
			"channel_token", "",
			"lan_port", "8765",
			"lan_token", "t_" Format("{:08X}{:08X}", Random(0, 0xFFFFFFFF), Random(0, 0xFFFFFFFF)),
			"host_ip", "127.0.0.1",
			"broker_address", "broker.hivemq.com",
			"wan_port", "1883",
			"wan_topic", "k_" Format("{:08X}{:08X}", Random(0, 0xFFFFFFFF), Random(0, 0xFFFFFFFF)),
			"main_ipc", 1,
			"main_lan", 1,
			"main_wan", 1,
			"alt_mode", 3,
			"alt_wan_broker", "broker.hivemq.com",
			"alt_wan_port", "1883",
			"pattern_sync_timeout", 10,
			"delay_main_start_until_alts", 0
		),
		"stat_monitor", Map(
			"enabled", 0,
			"auto_open_graph", 0,
			"export_format", "csv",
			"track_honey", 1,
			"track_capacity", 1,
			"track_buffs", 1,
			"date_format", "MMM d, yyyy",
			"ocr_language", "en-US",
			"generate_all_buffs", 0
		),
		"guide", Map(
			"enabled", 0,
			"field", "pepper",
			"priv_link", ""
		),
		"detection", Map(
			"color_variance_offset", "auto",
			"auto_gpu_offset", 1,
			"gpu_warning_dismissed", 0,
			"capture_mode", "wgc",
			"show_capture_tooltip", 0,
			"polling_rate_hz", 60
		)
	)

	static Init() {
		if !DirExist("settings")
			DirCreate "settings"
		globalPath := A_WorkingDir "\settings\global.ini"
		try
			this.currentPreset := IniRead(globalPath, "Global", "LastPreset", "config")
		catch
			this.currentPreset := "config"
	}

	static SetPreset(presetName) {
		this.currentPreset := presetName

		globalPath := A_WorkingDir "\settings\global.ini"
		IniWrite(presetName, globalPath, "Global", "LastPreset")

		this.Data.Clear()
		this.Load()
	}

	static GetPresets() {
		if !DirExist("settings")
			DirCreate "settings"
		list := []
		Loop Files A_WorkingDir "\settings\*.ini" {
			name := SubStr(A_LoopFileName, 1, -4)
			if (name != "global")
				list.Push(name)
		}
		if (list.Length = 0)
			list.Push("config")
		return list
	}

	static Load() {
		this.Init()

		for section, keys in this.Default {
			if !this.Data.Has(section)
				this.Data[section] := Map()
			for key, val in keys {
				this.Data[section][key] := val
			}
		}
		if FileExist(this.path) {
			this.ReadIni()
		} else if FileExist(this.path ".bak") {
			try FileCopy(this.path ".bak", this.path, 1)
			this.ReadIni()
		}
	}

	static ReadIni() {
		str := ""
		loop 5 {
			try {
				if FileExist(this.path) {
					iniFile := FileOpen(this.path, "r", "UTF-8")
					str := iniFile.Read()
					iniFile.Close()
					if (Trim(str) != "")
						break
				}
			} catch {
				Sleep 25
			}
		}

		if (Trim(str) == "" && FileExist(this.path ".bak")) {
			try {
				iniBak := FileOpen(this.path ".bak", "r", "UTF-8")
				str := iniBak.Read()
				iniBak.Close()
				if (Trim(str) != "") {
					try FileCopy(this.path ".bak", this.path, 1)
				}
			}
		}

		if (Trim(str) == "")
			return

		currentSection := ""

		Loop Parse, str, "`n", "`r" {
			line := Trim(A_LoopField)
			if (line = "" || SubStr(line, 1, 1) = ";")
				continue

			if (SubStr(line, 1, 1) = "[" && SubStr(line, -1) = "]") {
				currentSection := SubStr(line, 2, -1)
				if (StrLower(currentSection) == "monitor")
					currentSection := "stat_monitor"
				if (StrLower(currentSection) == "alt")
					currentSection := "alt"
				if !this.Data.Has(currentSection)
					this.Data[currentSection] := Map()
				continue
			}

			if (p := InStr(line, "=")) && (currentSection != "") {
				key := Trim(SubStr(line, 1, p - 1))
				val := Trim(SubStr(line, p + 1))
				if (currentSection = "communicator" && key = "dweet_name")
					continue
				if (currentSection = "warns") {
					if InStr(key, "_playonce") {
						canonical_key := StrReplace(key, "_playonce", "_play_once")
						if (!this.Data["warns"].Has(canonical_key) || this.Data["warns"][canonical_key] == "")
							this.Data["warns"][canonical_key] := val
						continue
					}
					if InStr(key, "_soundfile") {
						canonical_key := StrReplace(key, "_soundfile", "_sound_file")
						if (!this.Data["warns"].Has(canonical_key) || this.Data["warns"][canonical_key] == "")
							this.Data["warns"][canonical_key] := val
						continue
					}
				}
				if (currentSection = "tracker") {
					static detectable_keys := Map("precision", 1, "super_smoothie", 1, "coconut_combo", 1, "scorch", 1, "x_flame", 1, "gummy_star", 1, "gummy_morph", 1, "gummy_baller", 1, "combo_buff", 1, "pop_star", 1)
					if (detectable_keys.Has(key)) {
						if (!this.Data.Has("detectable_buffs"))
							this.Data["detectable_buffs"] := Map()
						this.Data["detectable_buffs"][key] := IsInteger(val) ? Integer(val) : val
						continue
					}
				}
				if (currentSection = "warns" && InStr(val, "assets\audio")) {
					val := StrReplace(val, "assets\audio", "assets\audio")
				}
				if IsInteger(val)
					val := Integer(val)
				if IsFloat(val)
					val := Round(Float(val), 4)
				this.Data[currentSection][key] := val
			}
		}
	}

	static WriteIni() {
		if !DirExist("settings") {
			DirCreate("settings")
		}

		if (this.Data.Has("Alt"))
			this.Data.Delete("Alt")
		if (this.Data.Has("monitor"))
			this.Data.Delete("monitor")
		if (this.Data.Has("communicator") && this.Data["communicator"].Has("dweet_name"))
			this.Data["communicator"].Delete("dweet_name")
		if (this.Data.Has("warns")) {
			obsolete_warn_keys := []
			for k, _ in this.Data["warns"] {
				if (InStr(k, "_playonce") || InStr(k, "_soundfile"))
					obsolete_warn_keys.Push(k)
			}
			for _, k in obsolete_warn_keys {
				this.Data["warns"].Delete(k)
			}
		}

		ini_str := ""
		for section, keys in this.Data {
			ini_str .= "[" section "]`r`n"
			for key, val in keys {
				if IsFloat(val) {
					val := Round(val, 2)
				}
				ini_str .= key "=" val "`r`n"
			}
			ini_str .= "`r`n"
		}

		if (StrLen(ini_str) < 50 || !InStr(ini_str, "[main]"))
			return

		tmp_path := this.path ".tmp"
		bak_path := this.path ".bak"

		try {
			f := FileOpen(tmp_path, "w", "UTF-8")
			if (f) {
				f.Write(ini_str)
				f.Close()
			}
			if (FileExist(tmp_path) && FileGetSize(tmp_path) > 50) {
				if FileExist(this.path) {
					try FileCopy(this.path, bak_path, 1)
				}
				loop 5 {
					try {
						FileMove(tmp_path, this.path, 1)
						break
					} catch {
						Sleep 25
					}
				}
			}
		} catch {
			try FileDelete(tmp_path)
		}
	}

	static resolve_sound_path(path) {
		if (path != "" && FileExist(path))
			return path

		if (path != "" && FileExist(A_WorkingDir "\" path))
			return A_WorkingDir "\" path

		if (path != "") {
			SplitPath(path, &fname)
			if (fname != "" && FileExist(A_WorkingDir "\assets\audio\" fname))
				return A_WorkingDir "\assets\audio\" fname
			if (fname != "" && FileExist(A_WorkingDir "\assets\audio\" fname))
				return A_WorkingDir "\assets\audio\" fname
		}

		default_sound := "C:\Windows\Media\Windows Critical Stop.wav"
		if (FileExist(default_sound))
			return default_sound

		return ""
	}

	static Set(section, key, val) {
		sec := StrLower(section) == "alt" ? "alt" : (StrLower(section) == "monitor" ? "stat_monitor" : section)
		if (this.Data.Has(sec))
			this.Data[sec][key] := val
		else
			this.Data[sec] := Map(key, val)
		this.WriteIni()
	}
	static Get(section, key, defaultVal := "") {
		sec := StrLower(section) == "alt" ? "alt" : (StrLower(section) == "monitor" ? "stat_monitor" : section)
		return (this.Data.Has(sec) && this.Data[sec].Has(key)) ? this.Data[sec][key] : defaultVal
	}
}