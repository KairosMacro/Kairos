#Requires AutoHotkey v2.0
#SingleInstance Force
#Include "..\..\lib\core\logger.ahk"
#MaxThreads 255
#Warn VarUnset, Off
#NoTrayIcon

SetWorkingDir A_ScriptDir "\..\.."
CoordMode "Mouse", "Screen"
CoordMode "Pixel", "Screen"
CoordMode "ToolTip", "Screen"
SendMode "Event"

#Include "..\..\lib\core\IPC.ahk"
#Include "..\..\lib\core\roblox.ahk"
#Include "..\..\lib\core\process_manager.ahk"
#Include "..\..\lib\core\Gdip_All.ahk"
#Include "..\..\lib\core\Gdip_ImageSearch.ahk"
#Include "..\..\lib\core\scanner.ahk"
#Include "..\..\lib\core\detector.ahk"
#Include "..\..\lib\utils\JSON.ahk"
#Include "..\..\lib\utils\utility.ahk"
#Include "..\..\lib\utils\config.ahk"

if !(pToken := Gdip_Startup())
	throw Error("GDI+ failed to start, exiting script.")

#Include "..\..\lib\utils\bitmap_manager.ahk"
bm.Init()

TraySetIcon "Assets\Images\Kairos.ico"

class buff_scanner {
	static master_pid := ""
	static my_path := "scripts\scanner\buff_scanner.ahk"
	static current_state := "stopped"
	static scanner := unset
	static last_data_str := ""
	static is_standalone := (A_Args.Length == 0)

	static broadcast_func := ObjBindMethod(this, "broadcast_data")

	static init() {
		config.Load()
		this.scanner := ScannerEngine()
		this.update_subscriptions()

		if (!this.is_standalone) {
			this.master_pid := A_Args[1]
			IPC.init(ObjBindMethod(this, "handle_command"))
			SetTimer(ObjBindMethod(this, "send_heartbeat"), 2000)
			ready_payload := Map("action", "module_ready", "script", this.my_path, "pid", ProcessExist(), "state", this.current_state)
			SetTimer(() => IPC.send_message("ahk_pid " this.master_pid, 1, ready_payload), -1)
		} else {
			ToolTip("Buff Scanner - Standalone Debug Mode`nPress F1 to Start, F2 to Stop", 10, 10)
			Hotkey("F1", (*) => this.start(), "On")
			Hotkey("F2", (*) => this.stop(), "On")
			Hotkey("F3", (*) => this.restart(), "On")
		}
	}

	static normalize_tracker_profile_key(p) {
		static alias_map := Map(
			"scorch", "scorching_star",
			"scorch_star", "scorching_star",
			"scorching_star", "scorching_star",
			"popstar", "pop_star",
			"pop", "pop_star",
			"pop_star", "pop_star",
			"gummystar", "gummy_star",
			"gummy", "gummy_star",
			"gummy_star", "gummy_star",
			"supersmoothie", "super_smoothie",
			"super_smoothie", "super_smoothie",
			"smoothie", "super_smoothie",
			"precision", "precision",
			"precise", "precision",
			"x-flame", "x_flame",
			"x_flame", "x_flame",
			"gummymorph", "gummy_morph",
			"morph", "gummy_morph",
			"gummy_morph", "gummy_morph",
			"gummyballer", "gummy_baller",
			"baller", "gummy_baller",
			"gummy_baller", "gummy_baller",
			"gummyballer_combo", "gummy_baller_combo",
			"gummy_baller_combo", "gummy_baller_combo",
			"shower", "star_shower",
			"star_shower", "star_shower",
			"cocoinspire", "inspire_coconut",
			"coco_inspire", "inspire_coconut",
			"inspire_coconut", "inspire_coconut",
			"combo_coconut", "coconut_combo",
			"combo", "coconut_combo",
			"coconut_combo", "coconut_combo",
			"combo_buff", "combo_buff",
			"coconut_haste_surge", "coconut_haste_surge",
			"coconut_haste", "coconut_haste_surge",
			"guiding_star", "guiding_star",
			"guiding", "guiding_star"
		)
		return alias_map.Has(p) ? alias_map[p] : p
	}

	static update_subscriptions() {
		if (this.is_standalone) {
			this.scanner.subscribed_profiles := this.scanner.profiles.Clone()
			return
		}

		subs := Map()

		if (Config.Get("main", "tracker_enabled", 0)) {
			passives := StrSplit(Config.Get("tracker", "passives", ""), "|")
			for _, p in passives {
				p_key := this.normalize_tracker_profile_key(p)
				if (p_key != "" && this.scanner.profiles.Has(p_key))
					subs[p_key] := this.scanner.profiles[p_key]
			}
		}

		if (Config.Get("main", "warns_enabled", 0)) {
			warn_key_map := Map(
				"precise", "precision",
				"precision", "precision",
				"smoothie", "super_smoothie",
				"super_smoothie", "super_smoothie",
				"gummy", "gummy_star",
				"gummy_star", "gummy_star",
				"pop", "pop_star",
				"pop_star", "pop_star",
				"scorch", "scorching_star",
				"scorch_star", "scorching_star",
				"scorching_star", "scorching_star",
				"shower", "star_shower",
				"star_shower", "star_shower",
				"morph", "gummy_morph",
				"gummy_morph", "gummy_morph",
				"baller", "gummy_baller",
				"gummy_baller", "gummy_baller",
				"combo", "coconut_combo",
				"coconut_combo", "coconut_combo",
				"combo_buff", "combo_buff",
				"x_flame", "x_flame"
			)
			for prefix, s_key in warn_key_map {
				if (Config.Get("warns", prefix "_enabled", 0) && this.scanner.profiles.Has(s_key)) {
					subs[s_key] := this.scanner.profiles[s_key]
				}
			}
		}

		if (Config.Get("main", "boost_bar_enabled", 0)) {
			mode_to_key := Map(
				"Re-Glitter", "glitter",
				"On Scorch Star", "scorching_star",
				"On Scorching Star", "scorching_star",
				"Re-Smoothie", "super_smoothie",
				"On Pop Star", "pop_star",
				"On Gummyballer", "gummy_baller",
				"On Star Shower", "star_shower",
				"On Gummy Star", "gummy_star",
				"On Gummy Morph", "gummy_morph",
				"Not On Gummy Morph", "gummy_morph",
				"On Coconut Combo", "coconut_combo",
				"On X-Flame", "x_flame"
			)
			loop 7 {
				if (Config.Get("boost_bar", "slot_active_" A_Index, 0)) {
					modes := StrSplit(Config.Get("boost_bar", "slot_mode_" A_Index, "Timer"), "|")
					for _, mode in modes {
						if (mode_to_key.Has(mode) && this.scanner.profiles.Has(mode_to_key[mode])) {
							subs[mode_to_key[mode]] := this.scanner.profiles[mode_to_key[mode]]
						}
					}
				}
			}
		}

		if (Config.Get("main", "account_type", "Main") == "Main" && (Config.Get("main", "stat_monitor_enabled", 0) || Config.Get("main", "show_detection", 0))) {
			subs := this.scanner.profiles.Clone()
		}

		if (Config.Get("main", "account_type", "Main") != "Main") {
			for p_key in ["pop_star", "scorching_star", "scorch_star", "gummy_star", "star_shower", "gummy_morph", "coconut_combo", "combo", "x_flame", "guiding_star"] {
				if (this.scanner.profiles.Has(p_key))
					subs[p_key] := this.scanner.profiles[p_key]
			}
		}

		if (this.scanner.profiles.Has("boosts_handler"))
			subs["boosts_handler"] := this.scanner.profiles["boosts_handler"]

		this.scanner.subscribed_profiles := subs
	}

	static handle_command(data) {
		action := data["action"]

		if (action == "update_setting") {
			Config.Set(data["section"], data["key"], data["value"])
			if (data["section"] == "bitmaps" && IsSet(bm) && HasProp(bm, "LoadLayersFromConfig"))
				bm.LoadLayersFromConfig(data["key"] == "active_layers" ? data["value"] : "")
			this.update_subscriptions()
			return
		}

		if (action == "reload_bitmaps") {
			if (IsSet(bm) && HasProp(bm, "LoadLayersFromConfig"))
				bm.LoadLayersFromConfig()
			return
		}

		if (action == "update_settings_batch") {
			if (data.Has("settings") && IsObject(data["settings"])) {
				for k, v in data["settings"]
					Config.Set(data["section"], k, v)
			}
			this.update_subscriptions()
			return
		}

		if (action == "refresh_subscriptions") {
			Config.Load()
			this.update_subscriptions()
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

		if (action == "exit") {
			this.stop()
			ExitApp()
		}
	}

	static start() {
		Config.Load()
		this.update_subscriptions()

		if (this.current_state == "running")
			return
		this.current_state := "running"

		this.last_data_str := ""
		this.scanner.toggle(1)
		roblox.start_tracker()
		SetTimer(this.broadcast_func, 100)
	}

	static pause() {
		if (this.current_state == "paused")
			return
		this.current_state := "paused"

		this.last_data_str := ""
		this.scanner.toggle(0)
		roblox.stop_tracker()
		SetTimer(this.broadcast_func, 0)
	}

	static stop() {
		if (this.current_state == "stopped")
			return
		this.current_state := "stopped"

		this.scanner.toggle(0)
		roblox.stop_tracker()
		SetTimer(this.broadcast_func, 0)

		if (this.is_standalone) {
			ToolTip("Scanner Stopped.", 10, 10)
			ExitApp()
		}
	}

	static restart() {
		Reload()
	}

	static format_time(total_secs) {
		if (total_secs <= 0)
			return "0s"
		if (total_secs < 60)
			return total_secs "s"

		mins := Floor(total_secs / 60)
		secs := Mod(total_secs, 60)

		if (secs > 0)
			return mins "m " secs "s"
		return mins "m"
	}

	static format_buff_data(raw_data) {
		formatted := Map(
			"passives", Map(),
			"buffs", Map(),
			"field_boosts", Map(),
			"custom", Map()
		)

		static passive_caps := Map(
			"scorch_star", 30,
			"scorching_star", 30,
			"x_flame", 25,
			"pop_star", 30,
			"gummy_morph", 30,
			"star_shower", 40,
			"combo", 40,
			"coconut_combo", 40,
			"gummy_baller", 1000,
			"gummy_baller_combo", 1000,
			"gummy_star", 75,
			"guiding_star", 250,
			"star_saw", 3,
			"coconut_haste_surge", 10,
			"emergency_coconut_shield", 1,
			"inspire_coconut", 5,
			"haste_pulser", 10,
			"focus_pulser", 10,
			"bubble_bombs", 25,
			"diamond_drain", 30,
			"ignite", 15,
			"coin_scatter", 20,
			"petal_storm", 30
		)
		passives_list := [
			"scorching_star", "scorch_star", "x_flame", "pop_star", "gummy_morph", "star_shower",
			"coconut_combo", "combo", "gummy_baller", "gummy_baller_combo", "guiding_star", "star_saw",
			"coconut_haste_surge", "emergency_coconut_shield", "inspire_coconut",
			"haste_pulser", "focus_pulser", "bubble_bombs", "diamond_drain",
			"ignite", "coin_scatter", "petal_storm"
		]
		for _, key in passives_list {
			val := raw_data.Has(key) ? raw_data[key] : (key == "combo" && raw_data.Has("coconut_combo") ? raw_data["coconut_combo"] : (key == "scorch_star" && raw_data.Has("scorching_star") ? raw_data["scorching_star"] : (key == "coconut_combo" && raw_data.Has("combo") ? raw_data["combo"] : (key == "scorching_star" && raw_data.Has("scorch_star") ? raw_data["scorch_star"] : -1))))
			if (val > 0 && passive_caps.Has(key) && val > passive_caps[key]) {
				if (val // 10 > 0 && val // 10 <= passive_caps[key])
					val := val // 10
				else
					val := passive_caps[key]
			}
			formatted["passives"][key] := Map(
				"is_active", val != -1,
				"stacks", (val != -1) ? val : 0
			)
		}

		if (formatted["passives"].Has("scorching_star")) {
			formatted["passives"]["scorch"] := formatted["passives"]["scorching_star"]
			formatted["passives"]["scorch_star"] := formatted["passives"]["scorching_star"]
		}
		alias_map := Map(
			"scorching_star", ["scorch", "scorch_star"],
			"pop_star", ["popstar", "pop"],
			"star_shower", ["shower"],
			"x_flame", ["x-flame"],
			"gummy_morph", ["gummymorph", "morph"],
			"gummy_baller", ["gummyballer", "baller", "gummyballer_combo", "gummy_baller_combo"],
			"gummy_star", ["gummystar"],
			"coconut_combo", ["combo", "combo_coconut"],
			"coconut_haste_surge", ["coconut_haste"],
			"guiding_star", ["guiding"],
			"inspire_coconut", ["cocoinspire", "coco_inspire"]
		)
		for canonical, aliases in alias_map {
			src_key := formatted["passives"].Has(canonical) ? canonical : (aliases.Length > 0 && formatted["passives"].Has(aliases[1]) ? aliases[1] : "")
			if (src_key != "" && formatted["passives"].Has(src_key)) {
				entry := formatted["passives"][src_key]
				formatted["passives"][canonical] := entry
				for _, a in aliases {
					formatted["passives"][a] := entry
				}
			}
		}

		buffs_config := Map(
			"super_smoothie", 1200,
			"precision", 60,
			"combo_buff", 30
		)
		static buff_anchors := Map()
		for key, max_time in buffs_config {
			item := raw_data.Has(key) ? raw_data[key] : -1
			val := -1
			stack := 0
			is_active := false
			if (IsObject(item)) {
				val := item.Has("time") ? item["time"] : -1
				stack := item.Has("stack") ? item["stack"] : (item.Has("active") ? item["active"] : 0)
				is_active := (val > 0) || (stack > 0)
			} else if (item != -1 && item > 0) {
				val := item
				is_active := true
			}

			if (is_active && val > 0) {
				pct := Round(val)
				scanned_secs := Round((val / 100) * max_time)
				now := QPC()

				if (!buff_anchors.Has(key) || scanned_secs > buff_anchors[key].scanned_secs + 10 || Abs(scanned_secs - buff_anchors[key].scanned_secs) > 40) {
					buff_anchors[key] := { scanned_secs: scanned_secs, anchor_tick: now }
				}

				elapsed_s := (now - buff_anchors[key].anchor_tick) / 1000
				pred_secs := Max(0, Round(buff_anchors[key].scanned_secs - elapsed_s))

				if (scanned_secs < buff_anchors[key].scanned_secs) {
					buff_anchors[key].scanned_secs := scanned_secs
					buff_anchors[key].anchor_tick := now
					pred_secs := scanned_secs
				}

				if (pred_secs > 0) {
					b_entry := Map(
						"is_active", true,
						"multiplier", (stack > 0 ? stack : 1),
						"stacks", (stack > 0 ? stack : 1),
						"percent", pct,
						"time_left", this.format_time(pred_secs),
						"raw_secs", pred_secs
					)
					formatted["buffs"][key] := b_entry
					formatted["passives"][key] := b_entry
					continue
				}
			} else if (is_active) {
				b_entry := Map(
					"is_active", true,
					"multiplier", (stack > 0 ? stack : 1),
					"stacks", (stack > 0 ? stack : 1),
					"percent", 100,
					"time_left", this.format_time(max_time),
					"raw_secs", max_time
				)
				formatted["buffs"][key] := b_entry
				formatted["passives"][key] := b_entry
				continue
			} else {
				if (buff_anchors.Has(key))
					buff_anchors.Delete(key)
			}
			b_entry := Map("is_active", false, "percent", 0, "time_left", "0s", "raw_secs", 0, "stacks", 0, "multiplier", 0)
			formatted["buffs"][key] := b_entry
			formatted["passives"][key] := b_entry
		}

		guiding_star_field_active := raw_data.Has("guiding_star_field") && raw_data["guiding_star_field"] > 0
		formatted["buffs"]["guiding_star_field"] := Map(
			"is_active", guiding_star_field_active,
			"percent", guiding_star_field_active ? 1 : 0
		)

		formatted["buffs"]["supersmoothie"] := formatted["buffs"]["super_smoothie"]
		formatted["buffs"]["precise"] := formatted["buffs"]["precision"]
		formatted["passives"]["supersmoothie"] := formatted["buffs"]["super_smoothie"]
		formatted["passives"]["precise"] := formatted["buffs"]["precision"]

		if (raw_data.Has("tide_power") && raw_data["tide_power"] > 0) {
			formatted["passives"]["tide_power"] := Map("is_active", true, "stacks", raw_data["tide_power"])
			formatted["buffs"]["tide_power"] := Map("is_active", true, "stacks", raw_data["tide_power"])
		}
		if (raw_data.Has("tide_blessing") && raw_data["tide_blessing"] > 0) {
			formatted["passives"]["tide_blessing"] := Map("is_active", true, "stacks", raw_data["tide_blessing"])
			formatted["buffs"]["tide_blessing"] := Map("is_active", true, "stacks", raw_data["tide_blessing"])
		}
		if (raw_data.Has("tide_surge") && raw_data["tide_surge"] > 0) {
			formatted["passives"]["tide_surge"] := Map("is_active", true, "stacks", raw_data["tide_surge"])
			formatted["buffs"]["tide_surge"] := Map("is_active", true, "stacks", raw_data["tide_surge"])
		}

		for key, val in raw_data {
			if (key == "glitter" || key == "glitter_mult" || key == "gummy_star")
				continue
			if (buffs_config.Has(key) || formatted["passives"].Has(key))
				continue

			is_stacked := InStr("|scorch_star|pop_star|star_shower|x_flame|combo|gummy_baller|gummyballer|baller|gummyballer_combo|gummy_baller_combo|tabby_love|guiding_star|precision|tide_power|tide_surge|tide_blessing|", "|" key "|")
			formatted["passives"][key] := Map(
				"is_active", val != -1,
				"stacks", (val != -1) ? (is_stacked ? val : (val != 1 ? val : 0)) : 0
			)
		}

		glitter_val := raw_data.Has("glitter") ? raw_data["glitter"] : -1
		glitter_mult := raw_data.Has("glitter_mult") ? raw_data["glitter_mult"] : "0"

		if (glitter_val > 0) {
			pct := Round(glitter_val * 100)
			secs := Round(glitter_val * 900)
			formatted["field_boosts"]["glitter"] := Map(
				"is_active", true,
				"percent", pct,
				"multiplier", glitter_mult,
				"time_left", this.format_time(secs),
				"raw_secs", secs
			)
		} else {
			formatted["field_boosts"]["glitter"] := Map("is_active", false, "percent", 0, "multiplier", "0", "time_left", "0s", "raw_secs", 0)
		}

		gummy_pity := raw_data.Has("gummy_star") ? raw_data["gummy_star"] : (raw_data.Has("gummystar") ? raw_data["gummystar"] : -1)
		formatted["custom"]["gummy_pity"] := Map(
			"is_active", gummy_pity >= 0,
			"pity_count", gummy_pity >= 0 ? gummy_pity : 0
		)
		formatted["passives"]["gummy_star"] := Map(
			"is_active", gummy_pity >= 0,
			"stacks", gummy_pity >= 0 ? gummy_pity : 0
		)
		formatted["passives"]["gummystar"] := formatted["passives"]["gummy_star"]

		return formatted
	}

	static broadcast_data() {
		if (this.current_state != "running")
			return

		win := roblox.get()
		if (!IsObject(win) || !win.is_ok)
			return

		if (!this.scanner.HasOwnProp("data") || !IsObject(this.scanner.data))
			return

		standardized_data := this.format_buff_data(this.scanner.data)
		current_data_str := JSON.stringify(standardized_data)

		if (current_data_str == this.last_data_str)
			return

		this.last_data_str := current_data_str

		if (this.is_standalone) {
			display_str := "=== buff_scanner LIVE DATA ===`n"

			for category, items in standardized_data {
				display_str .= "`n[" StrUpper(category) "]`n"
				for key, data in items {
					if (data["is_active"]) {
						if (data.Has("time_left") && data.Has("multiplier")) {
							val := "x" data["multiplier"] " | " data["percent"] "% | " data["time_left"]
						} else if (data.Has("time_left")) {
							val := data["percent"] "% | " data["time_left"]
						} else if (data.Has("stacks")) {
							val := "Stacks: " data["stacks"]
						} else if (data.Has("pity_count")) {
							val := "Pity: " data["pity_count"]
						} else {
							val := ""
						}
						display_str .= "  > " key ": ACTIVE (" val ")`n"
					} else {
						display_str .= "  - " key ": inactive`n"
					}
				}
			}
			ToolTip(display_str, win.x + 350, 200)
		} else {
			payload := Map(
				"action", "sync_buff_data",
				"script", this.my_path,
				"data", standardized_data
			)
			IPC.send_message("ahk_pid " this.master_pid, 1, payload)
		}
	}

	static send_heartbeat(*) {
		if (this.master_pid && !ProcessExist(this.master_pid)) {
			ExitApp()
		}
		payload := Map("action", "heartbeat", "script", this.my_path)
		try IPC.send_message("ahk_pid " this.master_pid, 2, payload)
	}
}

buff_scanner.init()