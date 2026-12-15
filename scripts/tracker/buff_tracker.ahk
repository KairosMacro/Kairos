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
#Include "..\..\lib\utils\custom_tooltip.ahk"

if !(pToken := Gdip_Startup()) {
	throw Error("GDI+ failed to start, exiting script.")
}

#Include "..\..\lib\utils\bitmap_manager.ahk"
bm.Init()

TraySetIcon "Assets\Images\Kairos.ico"

class buff_tracker {
	static master_pid := ""
	static my_path := "scripts\tracker\buff_tracker.ahk"
	static loop_interval := 100
	static WM_EXITSIZEMOVE := 0x0232
	static startup_timer := 0

	static current_state := "stopped"
	static is_edit_mode := false
	static offset_x := 0
	static offset_y := 0
	static last_target_x := 0
	static last_target_y := 0

	static scanner := unset
	static tooltip_gui := 0

	static latest_buff_data := Map()

	static cooldowns := Map(
		"scorching_star", { last_not_found: 0, cooldown: 60000, duration: 45000 }
		, "scorch_star", { last_not_found: 0, cooldown: 60000, duration: 45000 }
		, "scorch", { last_not_found: 0, cooldown: 60000, duration: 45000 }
		, "pop_star", { last_not_found: 0, cooldown: 60000, duration: 45000 }
		, "popstar", { last_not_found: 0, cooldown: 60000, duration: 45000 }
		, "pop", { last_not_found: 0, cooldown: 60000, duration: 45000 }
		, "gummy_star", { last_not_found: 0, cooldown: 60000, duration: 45000 }
		, "gummystar", { last_not_found: 0, cooldown: 60000, duration: 45000 }
		, "gummy", { last_not_found: 0, cooldown: 60000, duration: 45000 }
		, "star_shower", { last_not_found: 0, cooldown: 60000, duration: 45000 }
		, "shower", { last_not_found: 0, cooldown: 60000, duration: 45000 }
		, "guiding_star", { last_not_found: 0, cooldown: 660000, duration: 600000 }
		, "guiding", { last_not_found: 0, cooldown: 660000, duration: 600000 }
		, "star_saw", { last_not_found: 0, cooldown: 30000, duration: 30000 }
		, "saw", { last_not_found: 0, cooldown: 30000, duration: 30000 }
		, "x_flame", { last_not_found: 0, cooldown: 20000, duration: 10000 }
		, "x-flame", { last_not_found: 0, cooldown: 20000, duration: 10000 }
		, "coconut_combo", { last_not_found: 0, cooldown: 10000, duration: 10000 }
		, "combo", { last_not_found: 0, cooldown: 10000, duration: 10000 }
		, "combo_coconut", { last_not_found: 0, cooldown: 10000, duration: 10000 }
		, "inspire_coconut", { last_not_found: 0, cooldown: 10000, duration: 10000 }
		, "cocoinspire", { last_not_found: 0, cooldown: 10000, duration: 10000 }
		, "coco_inspire", { last_not_found: 0, cooldown: 10000, duration: 10000 }
		, "gummy_morph", { last_not_found: 0, cooldown: 10000, duration: 10000 }
		, "morph", { last_not_found: 0, cooldown: 10000, duration: 10000 }
		, "bubble_bombs", { last_not_found: 0, cooldown: 120000, duration: 10000 }
		, "diamond_drain", { last_not_found: 0, cooldown: 45000, duration: 15000 }
		, "ignite", { last_not_found: 0, cooldown: 15000, duration: 15000 }
		, "coin_scatter", { last_not_found: 0, cooldown: 120000, duration: 10000 }
		, "petal_storm", { last_not_found: 0, cooldown: 30000, duration: 10000 }
		, "emergency_coconut_shield", { last_not_found: 0, cooldown: 300000, duration: 10000 }
		, "coconut_haste_surge", { last_not_found: 0, cooldown: 2000, duration: 2000 }
	)

	static caps := Map(
		"scorching_star", 30
		, "scorch_star", 30
		, "scorch", 30
		, "x_flame", 25
		, "x-flame", 25
		, "pop_star", 30
		, "popstar", 30
		, "gummy_star", 75
		, "gummystar", 75
		, "coconut_combo", 40
		, "combo", 40
		, "inspire_coconut", 5
		, "cocoinspire", 5
		, "coco_inspire", 5
		, "gummy_morph", 30
		, "star_saw", 3
		, "saw", 3
		, "star_shower", 40
		, "shower", 40
		, "guiding_star", 250
		, "guiding", 250
		, "gummy_baller", 1000
		, "gummyballer", 1000
		, "baller", 1000
		, "gummyballer_combo", 1000
		, "gummy_baller_combo", 1000
	)

	static recent_stacks := Map()

	static settings := Map(
		"main", Map(
			"tracker_enabled", 0
		)
		, "tracker", Map(
			"passives", "scorch"
			, "offset_x", 0
			, "offset_y", 0
			, "zoom", 1.0
		)
	)

	static check_func := ObjBindMethod(this, "check_loop")
	static heartbeat_func := ObjBindMethod(this, "send_heartbeat")

	static init() {
		if (A_Args.Length > 0) {
			this.master_pid := A_Args[1]
		}
		this.tooltip_gui := GdipTooltip(true)

		if (this.master_pid) {
			SetTimer(this.heartbeat_func, 2000)
		}

		roblox.start_tracker()

		OnMessage(this.WM_EXITSIZEMOVE, ObjBindMethod(this, "on_drag_end"))

		IPC.init(ObjBindMethod(this, "handle_command"))
		this.startup_timer := ObjBindMethod(this, "request_startup_settings")
		SetTimer(this.startup_timer, 250)
		this.request_startup_settings()
	}

	static request_startup_settings() {
		payload := Map(
			"action", "request_startup_settings"
			, "script", this.my_path
			, "pid", ProcessExist()
		)
		try IPC.send_message("ahk_pid " this.master_pid, 1, payload)
	}

	static handle_command(data) {
		action := data["action"]

		if (action == "sync_buff_data") {
			this.latest_buff_data := data["data"]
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
			this.offset_x := this.settings["tracker"]["offset_x"]
			this.offset_y := this.settings["tracker"]["offset_y"]
			if (this.tooltip_gui) {
				this.tooltip_gui.Zoom := this.settings["tracker"]["zoom"]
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

			if (key == "offset_x") {
				this.offset_x := val
			}
			if (key == "offset_y") {
				this.offset_y := val
			}
			if (key == "zoom" && this.tooltip_gui) {
				this.tooltip_gui.Zoom := val
			}
			if (section == "main" && key == "tracker_enabled") {
				if (!val && this.current_state == "running") {
					this.stop()
				} else if (val && this.current_state != "running") {
					this.start()
				}
			}
			if (section == "bitmaps" && IsSet(bm) && HasProp(bm, "LoadLayersFromConfig")) {
				bm.LoadLayersFromConfig(key == "active_layers" ? val : "")
			}
			return
		}

		if (action == "reload_bitmaps") {
			if (IsSet(bm) && HasProp(bm, "LoadLayersFromConfig"))
				bm.LoadLayersFromConfig()
			return
		}

		if (action == "exit") {
			SetTimer(() => (this.cleanup(), ExitApp()), -1)
			return
		}
	}

	static is_enabled() {
		return (this.settings.Has("main") && this.settings["main"].Has("tracker_enabled") && this.settings["main"]["tracker_enabled"])
	}

	static start() {
		if (!this.is_enabled())
			return
		if (this.current_state == "running")
			return
		this.current_state := "running"
		SetTimer(this.check_func, this.loop_interval)
	}

	static resume() {
		if (!this.is_enabled())
			return
		if (this.current_state == "running")
			return
		this.current_state := "running"
		SetTimer(this.check_func, this.loop_interval)
	}

	static stop() {
		if (this.current_state == "stopped")
			return
		this.current_state := "stopped"
		this.recent_stacks.Clear()
		SetTimer(this.check_func, 0)
		if (this.tooltip_gui && HasMethod(this.tooltip_gui, "Hide"))
			SetTimer(() => this.tooltip_gui.Hide(), -100)
	}

	static pause() {
		if (this.current_state == "paused")
			return
		this.current_state := "paused"
		this.recent_stacks.Clear()
		SetTimer(this.check_func, 0)
		if (this.tooltip_gui && HasMethod(this.tooltip_gui, "Hide"))
			SetTimer(() => this.tooltip_gui.Hide(), -100)
	}

	static cleanup() {
		this.stop()
	}

	static normalize_name(name) {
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
			"smoothie", "super_smoothie",
			"super_smoothie", "super_smoothie",
			"precise", "precision",
			"precision", "precision",
			"x-flame", "x_flame",
			"x_flame", "x_flame",
			"gummymorph", "gummy_morph",
			"morph", "gummy_morph",
			"gummy_morph", "gummy_morph",
			"gummyballer", "gummy_baller",
			"baller", "gummy_baller",
			"gummy_baller", "gummy_baller",
			"shower", "star_shower",
			"star_shower", "star_shower",
			"cocoinspire", "inspire_coconut",
			"coco_inspire", "inspire_coconut",
			"inspire_coconut", "inspire_coconut",
			"combo", "coconut_combo",
			"combo_coconut", "coconut_combo",
			"coconut_combo", "coconut_combo",
			"combo_buff", "combo_buff"
		)
		return alias_map.Has(name) ? alias_map[name] : name
	}

	static get_icon(name) {
		canon := this.normalize_name(name)
		for k in [canon, name] {
			if (bm.Has("icon", k) && bm["icon", k] > 0)
				return bm["icon", k]
			if (bm.Has("stat_icon", k) && bm["stat_icon", k] > 0)
				return bm["stat_icon", k]
			if (bm.Has("buff", k) && bm["buff", k] > 0)
				return bm["buff", k]
		}
		return 0
	}

	static calculate_color(passive_name, current_val) {
		try {
			canon := this.normalize_name(passive_name)
			warn_prefix_map := Map(
				"coconut_combo", "combo"
				, "combo", "combo"
				, "scorching_star", "scorch"
				, "scorch_star", "scorch"
				, "scorch", "scorch"
				, "x_flame", "x_flame"
				, "x-flame", "x_flame"
				, "gummy_star", "gummy"
				, "gummystar", "gummy"
				, "gummy_morph", "morph"
				, "gummymorph", "morph"
				, "gummy_baller", "baller"
				, "gummyballer", "baller"
				, "pop_star", "pop"
				, "popstar", "pop"
				, "star_shower", "shower"
				, "shower", "shower"
				, "inspire_coconut", "inspire"
				, "coco_inspire", "inspire"
			)

			reverse_warn_prefix_map := Map(
				"precise", "precise"
				, "precision", "precise"
				, "combo_buff", "combo_buff"
				, "supersmoothie", "smoothie"
				, "super_smoothie", "smoothie"
			)

			warn_prefix := ""
			is_reverse := false

			if (warn_prefix_map.Has(canon)) {
				warn_prefix := warn_prefix_map[canon]
			} else if (warn_prefix_map.Has(passive_name)) {
				warn_prefix := warn_prefix_map[passive_name]
			} else if (reverse_warn_prefix_map.Has(canon)) {
				warn_prefix := reverse_warn_prefix_map[canon]
				is_reverse := true
			} else if (reverse_warn_prefix_map.Has(passive_name)) {
				warn_prefix := reverse_warn_prefix_map[passive_name]
				is_reverse := true
			}

			max_val := 100
			if (this.caps.Has(canon)) {
				max_val := this.caps[canon]
			} else if (this.caps.Has(passive_name)) {
				max_val := this.caps[passive_name]
			} else if (canon == "precision" || passive_name == "precise") {
				max_val := 60
			} else if (canon == "super_smoothie" || passive_name == "supersmoothie") {
				max_val := 1200
			} else if (canon == "gummy_star" || passive_name == "gummystar") {
				max_val := 75
			} else if (canon == "pop_star" || passive_name == "popstar" || canon == "scorch_star" || passive_name == "scorch" || canon == "gummy_morph" || passive_name == "gummymorph" || passive_name == "combo_buff") {
				max_val := 30
			} else if (canon == "star_shower" || passive_name == "shower" || passive_name == "combo") {
				max_val := 40
			} else if (canon == "x_flame" || passive_name == "x-flame") {
				max_val := 25
			} else if (canon == "gummy_baller" || passive_name == "gummyballer" || passive_name == "baller" || canon == "gummy_baller_combo" || passive_name == "gummyballer_combo") {
				max_val := 1000
			}

			ratio := 0.0

			if (warn_prefix != "" && this.settings.Has("warns")) {
				warn_threshold := this.settings["warns"].Has(warn_prefix "_threshold") ? this.settings["warns"][warn_prefix "_threshold"] : 0
				is_enabled := this.settings["warns"].Has(warn_prefix "_enabled") ? this.settings["warns"][warn_prefix "_enabled"] : 0

				if (is_enabled && warn_threshold > 0) {
					if (is_reverse) {
						range := max_val - warn_threshold
						if (range <= 0) {
							range := 1
						}
						ratio := (current_val - warn_threshold) / range
					} else {
						ratio := current_val / warn_threshold
					}
				} else {
					ratio := current_val / max_val
				}
			} else {
				ratio := current_val / max_val
			}

			ratio := Max(0.0, Min(1.0, ratio))

			red_val := 0
			green_val := 0

			if (ratio <= 0.5) {
				red_val := 255
				green_val := Round(255 * (ratio / 0.5))
			} else {
				red_val := Round(255 * ((1.0 - ratio) / 0.5))
				green_val := 255
			}

			return Format("FF{:02X}{:02X}00", red_val, green_val)
		} catch {
			return "FFFFFFFF"
		}
	}

	static check_loop(*) {
		if (this.current_state != "running" || this.is_edit_mode || !this.settings["main"].Has("tracker_enabled") || !this.settings["main"]["tracker_enabled"]) {
			if (this.tooltip_gui && HasMethod(this.tooltip_gui, "Hide")) {
				this.tooltip_gui.Hide()
			}
			return
		}

		if (this.tooltip_gui.Zoom != this.settings["tracker"]["zoom"]) {
			this.save_setting_to_master("tracker", "zoom", this.tooltip_gui.Zoom)
		}

		win := Roblox.Get()
		is_roblox_detected := (IsObject(win) && win.is_ok)

		msg_queue := []
		passive_list := StrSplit(this.settings["tracker"]["passives"], "|")

		if (!is_roblox_detected) {
			this.recent_stacks.Clear()
			for _, c in this.cooldowns {
				c.last_not_found := 0
			}

			for passive_name in passive_list {
				if (passive_name == "") {
					continue
				}
				icon_bmp := this.get_icon(passive_name)
				msg_queue.Push([icon_bmp, { Text: ": N/A", Color: "FF777777" }])
			}

			if (msg_queue.Length == 0) {
				if (this.tooltip_gui && HasMethod(this.tooltip_gui, "Hide")) {
					this.tooltip_gui.Hide()
				}
				return
			}

			target_x := (this.last_target_x != 0) ? this.last_target_x : ((A_ScreenWidth // 2) + this.offset_x)
			target_y := (this.last_target_y != 0) ? this.last_target_y : ((A_ScreenHeight // 2) + this.offset_y)
			this.tooltip_gui.Show(msg_queue, target_x, target_y)
			return
		}

		if (!this.latest_buff_data.Has("passives")) {
			return
		}

		for passive_name in passive_list {
			if (passive_name == "") {
				continue
			}

			canon := this.normalize_name(passive_name)
			buff_info := this.get_standard_data(passive_name, this.latest_buff_data)
			is_active := buff_info["is_active"]

			msg_suffix := ""
			color_hex := "FFFFFFFF"

			cd_key := (canon != "" && this.cooldowns.Has(canon)) ? canon : (this.cooldowns.Has(passive_name) ? passive_name : "")

			if (!is_active) {
				msg_suffix := ": N/A"
				color_hex := "FF777777"

				if (cd_key != "") {
					cooldown_data := this.cooldowns[cd_key]
					if (cooldown_data.last_not_found != 0) {
						elapsed := QPC() - cooldown_data.last_not_found

						if (elapsed <= cooldown_data.duration) {
							active_rem := Round((cooldown_data.duration - elapsed) / 1000)
							msg_suffix := ": Active: " active_rem "s"
							color_hex := "FF4CAF50"
						} else if (elapsed > cooldown_data.duration) {
							cd_rem := Round((cooldown_data.cooldown - elapsed) / 1000)
							if (cd_rem <= 0) {
								msg_suffix := ": N/A"
								color_hex := "FF777777"
								cooldown_data.last_not_found := 0
							} else {
								msg_suffix := ": CD: " cd_rem "s"
								cd_total := (cooldown_data.cooldown > cooldown_data.duration) ? (cooldown_data.cooldown - cooldown_data.duration) / 1000 : 1
								ratio := Max(0, Min(1, cd_rem / cd_total))
								green_val := Round(255 * (1 - ratio))
								color_hex := Format("FFFF{:02X}00", green_val)
							}
						}
					}
				} else if (this.recent_stacks.Has(passive_name) || (canon != "" && this.recent_stacks.Has(canon))) {
					r_key := this.recent_stacks.Has(passive_name) ? passive_name : canon
					recent := this.recent_stacks[r_key]
					if (QPC() - recent.time < 1000) {
						msg_suffix := recent.suffix
						color_hex := this.calculate_color(r_key, recent.val)
					} else {
						this.recent_stacks.Delete(r_key)
					}
				}
			} else {
				if (cd_key != "") {
					this.cooldowns[cd_key].last_not_found := QPC()
				}

				num_val := 0
				is_time_only := (canon == "precision" || passive_name == "precise" || canon == "combo_buff" || passive_name == "combo_buff" || canon == "super_smoothie" || passive_name == "supersmoothie" || canon == "smoothie" || passive_name == "smoothie")
				if (is_time_only) {
					time_str := (buff_info.Has("time_left") && buff_info["time_left"] != "" && buff_info["time_left"] != "0s") ? buff_info["time_left"] : ""
					secs := buff_info.Has("raw_secs") ? buff_info["raw_secs"] : 0
					if (time_str == "" && this.latest_buff_data.Has("buffs") && this.latest_buff_data["buffs"].Has(passive_name) && this.latest_buff_data["buffs"][passive_name].Has("time_left")) {
						time_str := this.latest_buff_data["buffs"][passive_name]["time_left"]
						secs := this.latest_buff_data["buffs"][passive_name].Has("raw_secs") ? this.latest_buff_data["buffs"][passive_name]["raw_secs"] : 0
					}
					if (time_str == "" && canon != "" && this.latest_buff_data.Has("buffs") && this.latest_buff_data["buffs"].Has(canon) && this.latest_buff_data["buffs"][canon].Has("time_left")) {
						time_str := this.latest_buff_data["buffs"][canon]["time_left"]
						secs := this.latest_buff_data["buffs"][canon].Has("raw_secs") ? this.latest_buff_data["buffs"][canon]["raw_secs"] : 0
					}
					if (time_str == "" || time_str == "0s") {
						def_secs := (canon == "super_smoothie" || passive_name == "supersmoothie" || passive_name == "smoothie") ? 1200 : ((canon == "combo_buff" || passive_name == "combo_buff") ? 30 : 60)
						time_str := this.format_time(def_secs)
						secs := def_secs
					}
					msg_suffix := ": " time_str
					num_val := secs
				} else if (buff_info.Has("stacks")) {
					num_val := buff_info["stacks"]
					msg_suffix := ": " num_val
					cap_name := this.caps.Has(passive_name) ? passive_name : (this.caps.Has(canon) ? canon : "")
					if (cap_name != "") {
						msg_suffix .= " / " this.caps[cap_name]
					}
				} else if (buff_info.Has("time_left") && buff_info["time_left"] != "" && buff_info["time_left"] != "0s") {
					msg_suffix := ": " buff_info["time_left"]
					num_val := buff_info.Has("raw_secs") ? buff_info["raw_secs"] : 0
				} else {
					num_val := 1
					cap_name := this.caps.Has(passive_name) ? passive_name : (this.caps.Has(canon) ? canon : "")
					msg_suffix := (cap_name != "") ? (": 1 / " this.caps[cap_name]) : ": Active"
				}

				color_hex := this.calculate_color(passive_name, num_val)
				this.recent_stacks[passive_name] := { suffix: msg_suffix, val: num_val, time: QPC() }
				if (canon != "" && canon != passive_name)
					this.recent_stacks[canon] := this.recent_stacks[passive_name]
			}

			icon_bmp := this.get_icon(passive_name)
			msg_queue.Push([icon_bmp, { Text: msg_suffix, Color: color_hex }])
		}

		if (msg_queue.Length == 0) {
			if (this.tooltip_gui && HasMethod(this.tooltip_gui, "Hide")) {
				this.tooltip_gui.Hide()
			}
			return
		}

		this.last_target_x := (win.x + win.w // 2) + this.offset_x
		this.last_target_y := (win.y + win.h // 2) + this.offset_y
		this.tooltip_gui.Show(msg_queue, this.last_target_x, this.last_target_y)
	}

	static get_standard_data(passive_name, std_data) {
		canon := this.normalize_name(passive_name)
		keys := [canon, passive_name]
		if (canon == "precision" || passive_name == "precise") {
			keys := ["precise", "precision"]
		}
		if (canon == "super_smoothie")
			keys.Push("supersmoothie")
		if (canon == "gummy_star")
			keys.Push("gummystar")
		if (canon == "coconut_combo" || passive_name == "combo" || passive_name == "coconut_combo")
			keys.Push("coconut_combo", "combo", "combo_coconut")

		is_timer_buff := (canon == "precision" || passive_name == "precise" || canon == "super_smoothie" || passive_name == "supersmoothie" || canon == "combo_buff")
		cat_order := is_timer_buff ? ["buffs", "field_boosts"] : ["passives", "buffs", "field_boosts"]

		first_found := 0
		for k in keys {
			for cat in cat_order {
				if (std_data.Has(cat) && std_data[cat].Has(k)) {
					item := std_data[cat][k]
					if (item.Has("is_active") && item["is_active"])
						return item
					if (!first_found)
						first_found := item
				}
			}
		}
		if (first_found)
			return first_found

		if ((canon == "gummy_star" || passive_name == "gummystar") && std_data.Has("custom") && std_data["custom"].Has("gummy_pity")) {
			val := std_data["custom"]["gummy_pity"]
			return Map("is_active", val["is_active"], "stacks", val["pity_count"])
		}
		return Map("is_active", false, "stacks", 0)
	}

	static format_time(total_secs) {
		if (total_secs <= 60) {
			return total_secs "s"
		}

		mins := Floor(total_secs / 60)
		secs := Mod(total_secs, 60)

		if (secs > 0) {
			return mins "m " secs "s"
		}

		return mins "m"
	}

	static on_drag_end(w_param, l_param, msg, hwnd) {
		if (hwnd != this.tooltip_gui.hwnd) {
			return
		}

		win := Roblox.Get()
		if (!IsObject(win) || !win.is_ok) {
			return
		}

		WinGetPos(&gui_x, &gui_y, , , "ahk_id " this.tooltip_gui.hwnd)

		new_offset_x := gui_x - (win.x + win.w // 2)
		new_offset_y := gui_y - (win.y + win.h // 2)

		this.offset_x := new_offset_x
		this.offset_y := new_offset_y

		this.save_setting_to_master("tracker", "offset_x", new_offset_x)
		this.save_setting_to_master("tracker", "offset_y", new_offset_y)

		this.tooltip_gui._manualPos := false
	}

	static save_setting_to_master(section, key, val) {
		payload := Map(
			"action", "save_setting"
			, "section", section
			, "key", key
			, "value", val
		)
		try IPC.send_message("ahk_pid " this.master_pid, 1, payload)

		if (!this.settings.Has(section)) {
			this.settings[section] := Map()
		}
		this.settings[section][key] := val
	}

	static send_heartbeat(*) {
		if (this.master_pid && !ProcessExist(this.master_pid)) {
			ExitApp()
		}
		payload := Map(
			"action", "heartbeat"
			, "script", this.my_path
		)
		try IPC.send_message("ahk_pid " this.master_pid, 2, payload)
	}
}

buff_tracker.init()
