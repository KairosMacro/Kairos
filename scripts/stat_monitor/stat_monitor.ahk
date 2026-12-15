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
#Include "..\..\lib\core\OCR.ahk"
#Include "..\..\lib\core\detector.ahk"
#Include "..\..\lib\core\region.ahk"

if !(pToken := Gdip_Startup()) {
	throw Error("GDI+ failed to start, exiting script.")
}

#Include "..\..\lib\utils\bitmap_manager.ahk"
bm.Init()

TraySetIcon "Assets\Images\Kairos.ico"

class stat_monitor {
	static version := "1.0.0"
	static os_ver := "n/a"

	static buff_groups := Map(
		"boost_red", "boost"
		, "boost_blue", "boost"
		, "boost_white", "boost"
		, "focus", "crit"
		, "precision", "crit"
		, "pollen_mark", "mark"
		, "honey_mark", "mark"
		, "tide_power", "tide_surge"
		, "tide_surge", "tide_surge"
	)
	static field_list := [
		"sunflower", "dandelion", "mushroom", "blue_flower", "clover",
		"spider", "bamboo", "strawberry", "pineapple", "stump",
		"cactus", "pumpkin", "pine_tree", "rose", "mountain_top",
		"coconut", "pepper"
	]
	static field_map := Map(
		"sunflower", 1, "dandelion", 1, "mushroom", 1, "blue_flower", 1, "blueflower", 1, "clover", 1,
		"spider", 1, "bamboo", 1, "strawberry", 1, "pineapple", 1, "stump", 1,
		"cactus", 1, "pumpkin", 1, "pine_tree", 1, "pinetree", 1, "rose", 1, "mountain_top", 1, "mountaintop", 1,
		"coconut", 1, "pepper", 1
	)
	static preferred_order := [
		"boost_red", "boost_blue", "boost_white",
		"focus", "precision",
		"pollen_mark", "honey_mark",
		"tide_power", "tide_surge"
	]
	static wall_buffs := Map(
		"balloon_blessing", 1
		, "bubble_bloat", 1
		, "tide_blessing", 1
		, "clock", 1
		, "mondo", 1
		, "comforting", 1
		, "motivating", 1
		, "satisfying", 1
		, "refreshing", 1
		, "invigorating", 1
		, "tabby_blessing", 1
		, "polar_power", 1
		, "science_enhancement", 1
		, "sticker_stack", 1
		, "festive_nymph", 1
		, "puffshroom_blessing", 1
		, "robo_party", 1
		, "galentine", 1
		, "honeyday", 1
	)
	static buff_limits := Map(
		"comforting", 100
		, "motivating", 100
		, "satisfying", 100
		, "refreshing", 100
		, "invigorating", 100
		, "sticker_stack", 300
		, "balloon_blessing", 100
		, "puffshroom_blessing", 100
		, "robo_party", 100
		, "cool_breeze", 100
		, "festive_nymph", 250
		, "map_corruption", 100
		, "reindeer_guidance", 10
		, "dark_heat", 100
		, "clock", 5
		, "mondo", 10
		, "boost_red", 10
		, "boost_blue", 10
		, "boost_white", 10
		, "focus", 10
		, "haste", 10
		, "precision", 10
		, "bomb", 10
		, "inspire", 50
		, "rage", 4
		, "balloon_aura", 10
		, "coconut_combo", 100
		, "pollen_mark", 3
		, "honey_mark", 3
		, "precise_mark", 3
		, "bubble_bloat", 6
		, "tide_blessing", 1.2
		, "flame_heat", 2
		, "tabby_blessing", 1000
		, "polar_power", 9999
		, "science_enhancement", 35
		, "tide_power", 500
		, "tide_surge", 100
		, "gummyballer_combo", 1000
		, "mechsquito_toxin", 10
		, "x_flame", 25
		, "shower", 40
		, "star_shower", 40
		, "boost_sunflower", 4, "boost_dandelion", 4, "boost_mushroom", 4, "boost_blue_flower", 4, "boost_blueflower", 4, "boost_clover", 4
		, "boost_spider", 4, "boost_bamboo", 4, "boost_strawberry", 4, "boost_pineapple", 4, "boost_stump", 4
		, "boost_cactus", 4, "boost_pumpkin", 4, "boost_pine_tree", 4, "boost_pinetree", 4, "boost_rose", 4, "boost_mountain_top", 4, "boost_mountaintop", 4
		, "boost_coconut", 4, "boost_pepper", 4
		, "wind_sunflower", 15, "wind_dandelion", 15, "wind_mushroom", 15, "wind_blue_flower", 15, "wind_blueflower", 15, "wind_clover", 15
		, "wind_spider", 15, "wind_bamboo", 15, "wind_strawberry", 15, "wind_pineapple", 15, "wind_stump", 15
		, "wind_cactus", 15, "wind_pumpkin", 15, "wind_pine_tree", 15, "wind_pinetree", 15, "wind_rose", 15, "wind_mountain_top", 15, "wind_mountaintop", 15
		, "wind_coconut", 15, "wind_pepper", 15
	)
	static active_render_order := [
		"GENERAL"
		, "boost"
		, "haste"
		, "crit"
		, "bomb"
		, "balloon_aura"
		, "inspire"
		, "reindeer_guidance"
		, "cool_breeze"
		, "map_corruption"
		, "coconut_combo"
		, "mechsquito_toxin"
		, "mark"
		, "BLUE"
		, "tide_surge"
		, "RED"
		, "rage"
		, "precise_mark"
		, "dark_heat"
		, "flame_heat"
		, "WHITE"
		, "gummyballer_combo"
		, "FIELDS"
		, "sunflower"
		, "dandelion"
		, "mushroom"
		, "blue_flower"
		, "blueflower"
		, "clover"
		, "spider"
		, "bamboo"
		, "strawberry"
		, "pineapple"
		, "stump"
		, "cactus"
		, "pumpkin"
		, "pine_tree"
		, "pinetree"
		, "rose"
		, "mountain_top"
		, "mountaintop"
		, "coconut"
		, "pepper"
	]
	static onoff_render_order := [
		"--- BUFFS ---"
		, "melody"
		, "morph"
		, "bear_morph"
		, "beesmas_repentance"
		, "baby_love"
		, "beesmas_cheer"
		, "clouds"
		, "festive_mark"
		, "flame_fuel"
		, "tabby_love"
		, "puppy_love"
		, "unlimited_gumdrops"
		, "festive_blessing"
		, "whirligig_boost"
		, "haste_plus"
		, "bomb_sync_red"
		, "bomb_sync_blue"
		, "ant_challenge"
		, "--- ITEMS ---"
		, "jellybean_sharing"
		, "stinger"
		, "marshmallow_bee"
		, "super_smoothie"
		, "purple_potion"
		, "glue"
		, "tropical_drink"
		, "oil"
		, "enzyme"
		, "extract_blue"
		, "extract_red"
		, "--- PASSIVES ---"
		, "pop_star"
		, "scorch_star"
		, "scorching_star"
		, "gummy_star"
		, "star_shower"
		, "shower"
		, "combo_coconut"
		, "star_saw"
		, "x_flame"
		, "x-flame"
		, "inspire_coconut"
		, "petal_storm"
		, "coconut_haste"
		, "coconut_haste_surge"
		, "emergency_coconut_shield"
		, "haste_pulser"
		, "focus_pulser"
		, "bubble_bombs"
		, "diamond_drain"
		, "ignite"
		, "coin_scatter"
	]
	static wall_render_order := [
		"balloon_blessing"
		, "bubble_bloat"
		, "tide_blessing"
		, "clock"
		, "mondo"
		, "comforting"
		, "motivating"
		, "satisfying"
		, "refreshing"
		, "invigorating"
		, "tabby_blessing"
		, "polar_power"
		, "science_enhancement"
	]
	static buff_colors := Map(
		"boost_red", 0xFFE46156
		, "boost_blue", 0xFF56A4E4
		, "boost_white", 0xFFFFFFFF
		, "focus", 0xFF22FF06
		, "haste", 0xFFF0F0F0
		, "bomb", 0xFFA0A0A0
		, "balloon_aura", 0xFF3350C3
		, "inspire", 0xFFF5F616
		, "precision", 0xFF8F4EB4
		, "reindeer_guidance", 0xFFCC2C2C
		, "pollen_mark", 0xFFFFE994
		, "honey_mark", 0xFFFFD119
		, "precise_mark", 0xFF8F4EB4
		, "festive_mark", 0xFF3D713B
		, "pop_star", 0xFF0096FF
		, "popstar", 0xFF0096FF
		, "shower", 0xFF00E5FF
		, "star_shower", 0xFF00E5FF
		, "x_flame", 0xFFE53935
		, "melody", 0xFFF0F0F0
		, "bear_morph", 0xFFB26F3E
		, "baby_love", 0xFF8CE3F4
		, "jellybean_sharing", 0xFFF8CCFD
		, "guiding_star", 0xFFF3ECEC
		, "guiding_star_field", 0xFFF3ECEC
		, "bag", 0x9656A4E4
		, "oil", 0xFFFEC650
		, "super_smoothie", 0xFFFEC650
		, "bomb_sync_red", 0xFFE74C3C
		, "bomb_sync_blue", 0xFF3498DB
		, "festive_blessing", 0xFF17B62E
		, "beesmas_cheer", 0xFF17B62E
		, "tabby_love", 0xFFF99D28
		, "clouds", 0xFFECF0F1
		, "flame_fuel", 0xFFCF2013
		, "flame_heat", 0xFFCF1F14
		, "stinger", 0xFFFF0100
		, "enzyme", 0xFFFEC650
		, "extract_red", 0xFFFEC650
		, "extract_blue", 0xFFFEC650
		, "glue", 0xFFFEC650
		, "tropical_drink", 0xFFFEC650
		, "purple_potion", 0xFFFEC650
		, "marshmallow_bee", 0xFFFEC650
		, "rage", 0xFFE77B0B
		, "clock", 0xFFE2AC35
		, "mondo", 0xFFD4AC0D
		, "map_corruption", 0xFFEC19EB
		, "cool_breeze", 0xFFAED6F1
		, "sticker_stack", 0xFFD9D9D9
		, "puffshroom_blessing", 0xFFBE9A68
		, "robo_party", 0xFF3DA341
		, "dark_heat", 0xFF8F4EB4
		, "coconut_combo", 0xFF88633E
		, "balloon_blessing", 0xFF3350C3
		, "festive_nymph", 0xFF47AC53
		, "scorching_star", 0xFFFF3400
		, "scorch", 0xFFFF3400
		, "gummy_star", 0xFFF191FF
		, "gummystar", 0xFFF191FF
		, "bubble_bloat", 0xFF4880CC
		, "tide_blessing", 0xFF91C2FD
		, "tabby_blessing", 0xFFF99D28
		, "polar_power", 0xFF86EBFF
		, "science_enhancement", 0xFFF4A90D
		, "puppy_love", 0xFFFCDD86
		, "coconut_haste_surge", 0xFF96794C
		, "emergency_coconut_shield", 0xFF96794C
		, "unlimited_gumdrops", 0xFFFF76F4
		, "haste_pulser", 0xFF1A5DE9
		, "focus_pulser", 0xFFE51612
		, "bubble_bombs", 0xFF97E9E8
		, "diamond_drain", 0xFFBBFFF6
		, "ignite", 0xFFED8C00
		, "coin_scatter", 0xFFEDD25A
		, "coconut_haste", 0xFF9B7B53
		, "inspire_coconut", 0xFFFFE020
		, "petal_storm", 0xFFDCDCDC
		, "combo_coconut", 0xFFC8C8C8
		, "star_saw", 0xFFD4D4D1
		, "whirligig_boost", 0xFFB89063
		, "haste_plus", 0xFFEDDB4C
		, "field_winds", 0xFFC2CFD4
		, "ant_challenge", 0xFF50A330
		, "galentine", 0xFFFFFFFF
		, "honeyday", 0xFF17B62E
		, "beesmas_repentance", 0xFF21B14C
		, "tide_power", 0xFF91C2FD
		, "tide_surge", 0xFF1565C0
		, "gummyballer_combo", 0xFF5EFFCA
		, "mechsquito_toxin", 0xFFFFCC00
		, "boost_sunflower", 0xFFD3C056, "boost_dandelion", 0xFFD3C056, "boost_mushroom", 0xFFD3C056, "boost_blue_flower", 0xFFD3C056, "boost_blueflower", 0xFFD3C056
		, "boost_clover", 0xFFD3C056, "boost_spider", 0xFFD3C056, "boost_bamboo", 0xFFD3C056, "boost_strawberry", 0xFFD3C056
		, "boost_pineapple", 0xFFD3C056, "boost_stump", 0xFFD3C056, "boost_cactus", 0xFFD3C056, "boost_pumpkin", 0xFFD3C056
		, "boost_pine_tree", 0xFFD3C056, "boost_pinetree", 0xFFD3C056, "boost_rose", 0xFFD3C056, "boost_mountain_top", 0xFFD3C056, "boost_mountaintop", 0xFFD3C056, "boost_coconut", 0xFFD3C056
		, "boost_pepper", 0xFFD3C056
		, "wind_sunflower", 0xFFC2CFD4, "wind_dandelion", 0xFFC2CFD4, "wind_mushroom", 0xFFC2CFD4, "wind_blue_flower", 0xFFC2CFD4, "wind_blueflower", 0xFFC2CFD4
		, "wind_clover", 0xFFC2CFD4, "wind_spider", 0xFFC2CFD4, "wind_bamboo", 0xFFC2CFD4, "wind_strawberry", 0xFFC2CFD4
		, "wind_pineapple", 0xFFC2CFD4, "wind_stump", 0xFFC2CFD4, "wind_cactus", 0xFFC2CFD4, "wind_pumpkin", 0xFFC2CFD4
		, "wind_pine_tree", 0xFFC2CFD4, "wind_pinetree", 0xFFC2CFD4, "wind_rose", 0xFFC2CFD4, "wind_mountain_top", 0xFFC2CFD4, "wind_mountaintop", 0xFFC2CFD4, "wind_coconut", 0xFFC2CFD4
		, "wind_pepper", 0xFFC2CFD4
	)
	static bear_colors := Map(
		"brown", 0xFF987042,
		"black", 0xFF3D4144,
		"panda", 0xFFADAAA1,
		"polar", 0xFFEFEDE9,
		"gummy", 0xFFE193F8,
		"science", 0xFFD5921E,
		"mother", 0xFFDAC364
	)

	static master_pid := ""
	static my_path := "scripts\stat_monitor\stat_monitor.ahk"
	static loop_interval := 1000
	static WM_EXITSIZEMOVE := 0x0232
	static startup_timer := 0

	static current_state := "stopped"
	static settings := Map("main", Map("stat_monitor_enabled", 0), "monitor", Map(), "stat_monitor", Map())

	static latest_buff_data := Map()
	static known_passives := Map()
	static logs := []
	static passive_tracking := Map()
	static passive_configs := Map(
		"scorch_star", { duration: 45000, limit: 30, type: "star" },
		"scorching_star", { duration: 45000, limit: 30, type: "star" },
		"pop_star", { duration: 45000, limit: 30, type: "star" },
		"popstar", { duration: 45000, limit: 30, type: "star" },
		"gummy_star", { duration: 45000, limit: 75, type: "star" },
		"gummystar", { duration: 45000, limit: 75, type: "star" },
		"star_shower", { duration: 45000, limit: 40, type: "star" },
		"shower", { duration: 45000, limit: 40, type: "star" },
		"guiding_star", { duration: 600000, limit: 250, type: "star" },
		"guiding", { duration: 600000, limit: 250, type: "star" },
		"x_flame", { duration: 10000, limit: 25, type: "burst" },
		"x-flame", { duration: 10000, limit: 25, type: "burst" },
		"combo", { duration: 10000, limit: 40, type: "burst" },
		"coconut_combo", { duration: 10000, limit: 40, type: "burst" },
		"inspire_coconut", { duration: 10000, limit: 5, type: "countdown" },
		"cocoinspire", { duration: 10000, limit: 5, type: "countdown" },
		"petal_storm", { duration: 10000, limit: 30, type: "burst" },
		"bubble_bombs", { duration: 10000, limit: 25, type: "burst" },
		"diamond_drain", { duration: 15000, limit: 30, type: "burst" },
		"ignite", { duration: 15000, limit: 15, type: "burst" },
		"coin_scatter", { duration: 10000, limit: 20, type: "burst" },
		"haste_pulser", { duration: 10000, limit: 10, type: "burst" },
		"focus_pulser", { duration: 10000, limit: 10, type: "burst" },
		"emergency_coconut_shield", { duration: 10000, limit: 1, type: "burst" },
		"coconut_haste_surge", { duration: 2000, limit: 10, type: "burst" },
		"star_saw", { duration: 30000, limit: 3, type: "star" },
		"gummy_morph", { duration: 10000, limit: 30, type: "morph" }
	)

	static ocr_enabled := true
	static ocr_language := ""

	static use_12h_format := true

	static GetTimeZoneAbbr() {
		tzi := Buffer(172, 0)
		ret := DllCall("GetTimeZoneInformation", "Ptr", tzi)
		nameOffset := (ret == 2) ? 88 : 4
		tzName := StrGet(tzi.Ptr + nameOffset, 32, "UTF-16")
		abbr := ""
		Loop Parse tzName, " "
			abbr .= SubStr(A_LoopField, 1, 1)
		return abbr
	}

	static GetUTCOffset() {
		minDiff := DateDiff(A_Now, A_NowUTC, "Minutes")
		hours := minDiff // 60
		mins := Mod(Abs(minDiff), 60)
		sign := (minDiff >= 0) ? "+" : "-"
		return "UTC" sign Format("{:02}", Abs(hours)) ":" Format("{:02}", mins)
	}

	static check_func := ObjBindMethod(this, "check_loop")
	static heartbeat_func := ObjBindMethod(this, "send_heartbeat")

	static detector := unset
	static show_debug_tooltip := false
	static debug_tooltip_func := ObjBindMethod(this, "UpdateDebugTooltip")

	static init() {
		if (A_Args.Length >= 2 && A_Args[1] = "/redraw") {
			this.RedrawFromFile(A_Args[2])
			ExitApp()
		}

		this.detector := detection()
		if (A_Args.Length > 0) {
			this.master_pid := A_Args[1]
		}
		if (A_Args.Length > 1) {
			this.version := A_Args[2]
		}

		if (this.master_pid) {
			SetTimer(this.heartbeat_func, 2000)
		}

		roblox.start_tracker()

		IPC.init(ObjBindMethod(this, "handle_command"))
		OnExit((*) => this.cleanup())
		this.startup_timer := ObjBindMethod(this, "request_startup_settings")
		SetTimer(this.startup_timer, 250)
		this.request_startup_settings()

		try this.init_ocr()
		try {
			for objItem in ComObjGet("winmgmts:").ExecQuery("SELECT * FROM Win32_OperatingSystem")
				this.os_ver := Trim(StrReplace(StrReplace(StrReplace(StrReplace(objItem.Caption, "Microsoft"), "Майкрософт"), "مايكروسوفت"), "微软"))
		}
	}

	static init_ocr() {
		this.ocr_enabled := true
		this.ocr_language := ""
		for k, v in Map("Windows.Globalization.Language", "{9B0252AC-0C27-44F8-B792-9793FB66C63E}", "Windows.Graphics.Imaging.BitmapDecoder", "{438CCB26-BCEF-4E95-BAD6-23A822E58D01}", "Windows.Media.Ocr.OcrEngine", "{5BFFA85A-3384-3540-9940-699120D428A8}") {
			CreateHString(k, &hString)
			GUID := Buffer(16)
			DllCall("ole32\CLSIDFromString", "WStr", v, "Ptr", GUID)
			result := DllCall("Combase.dll\RoGetActivationFactory", "Ptr", hString, "Ptr", GUID, "PtrP", &pClass := 0)
			DeleteHString(hString)
			if (result != 0) {
				this.ocr_enabled := false
				return
			}
		}
		list := ocr("ShowAvailableLanguages")
		for lang in ["en-", "ko"] {
			Loop Parse list, "`n", "`r" {
				if (InStr(A_LoopField, lang) = 1) {
					this.ocr_language := A_LoopField
					break 2
				}
			}
		}
		if (this.ocr_language = "") {
			if ((this.ocr_language := SubStr(list, 1, InStr(list, "`n") - 1)) = "") {
				this.ocr_enabled := false
			}
		}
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

		if (action == "exit") {
			if (this.is_enabled() && (this.current_state != "stopped" || this.logs.Length > 0))
				this.stop()
			ExitApp()
			return
		}

		if (action == "set_state") {
			if (!data.Has("state"))
				return

			switch data["state"] {
				case "running", "start":
					if (this.is_enabled())
						this.start()
				case "resumed":
					if (this.is_enabled())
						(this.current_state == "paused") ? this.resume() : this.start()
				case "stopped", "stop":
					this.stop()
				case "paused":
					this.pause()
				case "toggle":
					(this.current_state == "running") ? this.stop() : (this.is_enabled() ? this.start() : 0)
			}
			return
		}

		if (action == "apply_startup_settings") {
			if (this.startup_timer) {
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

		if (action == "generate_test_graph") {
			all_buffs := data.Has("all_buffs") ? data["all_buffs"] : false
			this.GenerateData(all_buffs)
			this.DrawGraph(, true)
			return
		}

		if (action == "redraw_graph") {
			if (data.Has("file_path") && data["file_path"] != "") {
				this.RedrawFromFile(data["file_path"])
			} else {
				if (this.logs.Length > 1) {
					this.DrawGraph(, true, true)
				}
			}
			return
		}

		if (action == "copy_detected") {
			buffs := Map()
			try this.DetectTopBuffs(buffs)
			try this.DetectPassives(buffs)
			static ignored_aliases := Map(
				"scorch", 1,
				"scorching_star", 1,
				"x-flame", 1,
				"popstar", 1,
				"shower", 1,
				"gummymorph", 1,
				"gummyballer", 1,
				"gummystar", 1,
				"cocoinspire", 1,
				"supersmoothie", 1
			)
			if (this.latest_buff_data.Has("passives")) {
				for pName, pData in this.latest_buff_data["passives"] {
					if (ignored_aliases.Has(pName))
						continue
					if (pData.Has("is_active") && pData["is_active"]) {
						stk := (pData.Has("stacks") && pData["stacks"] > 0) ? pData["stacks"] : 1
						if (!buffs.Has(pName) || buffs[pName] <= 0)
							buffs[pName] := stk
					}
				}
			}
			if (this.latest_buff_data.Has("buffs")) {
				for bName, bData in this.latest_buff_data["buffs"] {
					if (bName == "precision")
						continue
					if (bData.Has("is_active") && bData["is_active"]) {
						if (!buffs.Has(bName) || buffs[bName] <= 0)
							buffs[bName] := (bName == "super_smoothie") ? 1 : (bData.Has("percent") ? bData["percent"] : 1)
					}
				}
			}
			if (this.latest_buff_data.Has("field_boosts")) {
				for fName, fData in this.latest_buff_data["field_boosts"] {
					if (fData.Has("is_active") && fData["is_active"])
						buffs[fName] := fData.Has("percent") ? fData["percent"] : 1
				}
			}
			txt := ""
			activeMap := Map()
			for k, v in buffs {
				if (IsObject(v))
					continue
				if (IsNumber(v) && v > 0) {
					activeMap[k] := v
					if (k == "bear_morph") {
						bTypes := (buffs.Has("bear_morph_types") && IsObject(buffs["bear_morph_types"])) ? buffs["bear_morph_types"] : []
						typesStr := ""
						for t in bTypes {
							typesStr .= (typesStr != "" ? ", " : "") t
						}
						label := typesStr != "" ? "bear_morph (" typesStr ")" : "bear_morph"
						txt .= label ": " v "`n"
					} else {
						txt .= k ": " v "`n"
					}
				}
			}
			A_Clipboard := JSON.stringify(activeMap, 1)
			win := Roblox.Get()
			tipX := (IsObject(win) && win.is_ok) ? win.x + 10 : 10
			tipY := (IsObject(win) && win.is_ok) ? win.y + win.y_offset + 90 : 10
			if (txt != "")
				ToolTip("[Stat Monitor Debugger]`n" txt "`n(Copied JSON to Clipboard!)", tipX, tipY)
			else
				ToolTip("[Stat Monitor Debugger]`nNo buffs detected.`n(Clipboard Cleared)", tipX, tipY)
			SetTimer(() => ToolTip(), -4000)
			return
		}

		if (action == "set_debug_tooltip" || action == "toggle_debug_tooltip") {
			enabled := data.Has("enabled") ? data["enabled"] : !this.show_debug_tooltip
			this.SetDebugTooltip(enabled)
			return
		}

		if (action == "update_setting") {
			section := data["section"]
			key := data["key"]
			value := data["value"]

			if (!this.settings.Has(section)) {
				this.settings[section] := Map()
			}
			this.settings[section][key] := value
			if (section == "main" && key == "stat_monitor_enabled") {
				if (!value && this.current_state == "running") {
					this.stop()
				} else if (value && this.current_state != "running") {
					this.start()
				}
			}
			if (section == "bitmaps" && IsSet(bm) && HasProp(bm, "LoadLayersFromConfig"))
				bm.LoadLayersFromConfig(key == "active_layers" ? value : "")
			return
		}

		if (action == "reload_bitmaps") {
			if (IsSet(bm) && HasProp(bm, "LoadLayersFromConfig"))
				bm.LoadLayersFromConfig()
			return
		}

		if (action == "update_settings_batch") {
			section := data["section"]
			settings_map := data["settings"]
			if (!this.settings.Has(section)) {
				this.settings[section] := Map()
			}
			for k, v in settings_map {
				this.settings[section][k] := v
			}
			return
		}
	}

	static get_monitor_setting(key, defaultVal := "") {
		if (this.settings.Has("stat_monitor") && this.settings["stat_monitor"].Has(key))
			return this.settings["stat_monitor"][key]
		if (this.settings.Has("monitor") && this.settings["monitor"].Has(key))
			return this.settings["monitor"][key]
		return defaultVal
	}

	static should_auto_open() {
		return this.get_monitor_setting("auto_open_graph", 0)
	}

	static is_enabled() {
		account_type := this.settings.Has("main") && this.settings["main"].Has("account_type") ? this.settings["main"]["account_type"] : "Main"
		if (account_type != "Main")
			return false
		return (this.settings.Has("main") && this.settings["main"].Has("stat_monitor_enabled") && Integer(this.settings["main"]["stat_monitor_enabled"]))
	}

	static start() {
		if (!this.is_enabled())
			return

		if (this.current_state == "running")
			return
		this.current_state := "running"

		this.last_valid_honey := -1
		this.suspect_honey := -1
		this.suspect_count := 0
		this.cumulative_spent := 0
		this.logs := []
		this.known_passives := Map()
		this.scanStartTime := A_TickCount
		this.realTime := A_Now

		SetTimer(this.check_func, this.loop_interval)
	}

	static stop() {
		if (this.current_state == "stopped" && this.logs.Length == 0)
			return
		this.current_state := "stopped"
		SetTimer(this.check_func, 0)
		this.passive_tracking.Clear()
		this.known_passives.Clear()
		if (this.is_enabled()) {
			if (this.logs.Length == 0)
				try this.check_loop()
			if (this.logs.Length == 1)
				this.logs.Push(this.logs[1].Clone())
			if (this.logs.Length >= 2) {
				try {
					this.DrawGraph(, this.should_auto_open())
				} catch {
					try this.ExportData()
				}
			} else if (this.logs.Length > 0) {
				try this.ExportData()
			}
		}
		this.logs := []
	}

	static pause() {
		if (this.current_state == "paused")
			return
		this.current_state := "paused"
		SetTimer(this.check_func, 0)
	}

	static resume() {
		if (!this.is_enabled())
			return
		if (this.current_state == "running")
			return
		this.current_state := "running"
		SetTimer(this.check_func, this.loop_interval)
	}

	static cleanup() {
		this.stop()
		SetTimer(this.debug_tooltip_func, 0)
		ToolTip()
	}

	static SetDebugTooltip(enabled) {
		this.show_debug_tooltip := enabled
		if (this.show_debug_tooltip) {
			this.ShowDetectionTooltip()
			SetTimer(this.debug_tooltip_func, 1000)
		} else {
			SetTimer(this.debug_tooltip_func, 0)
			ToolTip()
		}
	}

	static UpdateDebugTooltip(*) {
		if (this.show_debug_tooltip && this.current_state != "running") {
			this.ShowDetectionTooltip()
		}
	}

	static ShowDetectionTooltip(buffs := unset) {
		if (!IsSet(buffs)) {
			buffs := Map()
			try this.DetectTopBuffs(buffs)
			try this.DetectPassives(buffs)
			static ignored_aliases := Map(
				"scorch", 1,
				"scorching_star", 1,
				"x-flame", 1,
				"popstar", 1,
				"shower", 1,
				"gummymorph", 1,
				"gummyballer", 1,
				"gummystar", 1,
				"cocoinspire", 1,
				"supersmoothie", 1
			)
			if (this.latest_buff_data.Has("passives")) {
				for pName, pData in this.latest_buff_data["passives"] {
					if (ignored_aliases.Has(pName))
						continue
					if (pData.Has("is_active") && pData["is_active"]) {
						stk := (pData.Has("stacks") && pData["stacks"] > 0) ? pData["stacks"] : 1
						if (!buffs.Has(pName) || buffs[pName] <= 0)
							buffs[pName] := stk
					}
				}
			}
			if (this.latest_buff_data.Has("buffs")) {
				for bName, bData in this.latest_buff_data["buffs"] {
					if (bName == "precision")
						continue
					if (bData.Has("is_active") && bData["is_active"]) {
						if (!buffs.Has(bName) || buffs[bName] <= 0)
							buffs[bName] := (bName == "super_smoothie") ? 1 : (bData.Has("percent") ? bData["percent"] : 1)
					}
				}
			}
			if (this.latest_buff_data.Has("field_boosts")) {
				for fName, fData in this.latest_buff_data["field_boosts"] {
					if (fData.Has("is_active") && fData["is_active"])
						buffs[fName] := fData.Has("percent") ? fData["percent"] : 1
				}
			}
		}
		txt := ""
		count := 0
		for k, v in buffs {
			if (IsObject(v))
				continue
			if (IsNumber(v) && v > 0) {
				if (k == "bear_morph") {
					bTypes := (buffs.Has("bear_morph_types") && IsObject(buffs["bear_morph_types"])) ? buffs["bear_morph_types"] : []
					typesStr := ""
					for t in bTypes {
						typesStr .= (typesStr != "" ? ", " : "") t
					}
					label := typesStr != "" ? "bear_morph (" typesStr ")" : "bear_morph"
					txt .= label ": " v "`n"
				} else {
					txt .= k ": " v "`n"
				}
				count++
			}
		}
		if (!this.show_debug_tooltip)
			return
		win := Roblox.Get()
		tipX := (IsObject(win) && win.is_ok) ? win.x + 10 : 10
		tipY := (IsObject(win) && win.is_ok) ? win.y + win.y_offset + 110 : 10
		header := "[Stat Monitor Detection] (" count " active)`n"
		ToolTip(header (txt != "" ? txt : "No buffs detected."), tipX, tipY)
	}

	static check_loop(*) {
		if (this.current_state != "running" || !this.is_enabled()) {
			if (this.current_state == "running")
				this.stop()
			return
		}

		win := Roblox.Get()
		if (!IsObject(win) || !win.is_ok || !this.latest_buff_data.Has("passives")) {
			return
		}

		this.TakeSnapshot()
	}

	static TakeSnapshot() {
		snapshot := Map()
		snapshot["time"] := A_TickCount

		snapshot["bag"] := this.DetectBag()
		raw_honey := this.DetectHoney()
		snapshot["raw_honey"] := raw_honey

		filtered_honey := this.FilterHoney(raw_honey)
		snapshot["honey"] := filtered_honey
		snapshot["offset"] := this.cumulative_spent

		snapshot["honey_sec"] := this.CalculateHoneyRate(filtered_honey)

		snapshot["buffs"] := Map()

		scanner_passives := Map()
		now_t := A_TickCount
		if (this.latest_buff_data.Has("passives")) {
			static buff_aliases := Map(
				"popstar", "pop_star",
				"scorch", "scorch_star",
				"scorching_star", "scorch_star",
				"gummystar", "gummy_star",
				"guiding", "guiding_star",
				"x-flame", "x_flame",
				"shower", "star_shower",
				"gummymorph", "gummy_morph",
				"gummyballer", "gummy_baller",
				"cocoinspire", "inspire_coconut",
				"coco_inspire", "inspire_coconut",
				"coconut_haste", "coconut_haste_surge"
			)

			for buffName, data in this.latest_buff_data["passives"] {
				canonName := buff_aliases.Has(buffName) ? buff_aliases[buffName] : buffName
				if (canonName == "coconut_haste")
					continue

				icon_found := (data.Has("is_active") && data["is_active"])
				if (icon_found) {
					val := (data.Has("stacks") ? data["stacks"] : 1)
					if (!scanner_passives.Has(canonName) || val > scanner_passives[canonName])
						scanner_passives[canonName] := val
				}
			}

			if (this.latest_buff_data.Has("buffs")) {
				for buffName, buffData in this.latest_buff_data["buffs"] {
					if (buffName == "precision")
						continue
					if (buffData.Has("is_active") && buffData["is_active"])
						snapshot["buffs"][buffName] := buffData.Has("percent") ? buffData["percent"] : (buffData.Has("stacks") ? buffData["stacks"] : 1)
				}
			}
			if (this.latest_buff_data.Has("field_boosts")) {
				for buffName, buffData in this.latest_buff_data["field_boosts"] {
					if (buffData.Has("is_active") && buffData["is_active"])
						snapshot["buffs"][buffName] := buffData.Has("percent") ? buffData["percent"] : (buffData.Has("stacks") ? buffData["stacks"] : 1)
				}
			}
		}

		try this.DetectTopBuffs(snapshot["buffs"])
		try this.DetectPassives(snapshot["buffs"], true, scanner_passives)

		for trackName, track in this.passive_tracking {
			if (!snapshot["buffs"].Has(trackName) && track.confirmed && now_t < track.active_until) {
				snapshot["buffs"][trackName] := 1
			}
		}

		if (this.show_debug_tooltip) {
			this.ShowDetectionTooltip(snapshot["buffs"])
		}

		this.logs.Push(snapshot)

		payload := Map(
			"action", "stat_monitor_update",
			"script", this.my_path,
			"data", snapshot
		)
		try IPC.send_message("ahk_pid " this.master_pid, 1, payload)

		now_tick := A_TickCount
		if (this.HasOwnProp("scanStartTime") && this.scanStartTime > 0 && (now_tick - this.scanStartTime >= 3600000)) {
			if (this.is_enabled() && this.logs.Length > 0) {
				this.DrawGraph(, false)
			}
			this.logs := []
			this.cumulative_spent := 0
			this.last_valid_honey := -1
			this.suspect_honey := -1
			this.suspect_count := 0
			this.scanStartTime := now_tick
			this.realTime := A_Now
		}
	}

	static is_buff_enabled(buff_name) {
		if (!this.settings.Has("detectable_buffs"))
			return true

		db := this.settings["detectable_buffs"]
		name := StrLower(Trim(buff_name))

		static aliases := Map(
			"popstar", "pop_star",
			"pop_star", "popstar",
			"scorch", "scorching_star",
			"scorching_star", "scorch",
			"scorch_star", "scorching_star",
			"gummystar", "gummy_star",
			"gummy_star", "gummystar",
			"guiding", "guiding_star",
			"guiding_star", "guiding",
			"shower", "star_shower",
			"star_shower", "shower",
			"x-flame", "x_flame",
			"x_flame", "x-flame",
			"morph", "bear_morph",
			"bear_morph", "morph",
			"supersmoothie", "super_smoothie",
			"super_smoothie", "supersmoothie",
			"gummyball_combo", "gummy_baller",
			"gummy_baller", "gummyballer_combo",
			"gummyballer_combo", "gummy_baller",
			"gummyballer", "gummy_baller",
			"combo_coconut", "coconut_combo",
			"combo", "coconut_combo",
			"coconut_combo", "combo",
			"gummymorph", "gummy_morph",
			"gummy_morph", "gummymorph",
			"coconut_haste", "coconut_haste_surge",
			"coconut_haste_surge", "coconut_haste",
			"wealth_clock", "clock",
			"mondo_chick", "mondo",
			"field_corruption", "map_corruption",
			"brown", "brown_bear",
			"brown_bear", "brown",
			"black", "black_bear",
			"black_bear", "black",
			"panda", "panda_bear",
			"panda_bear", "panda",
			"polar", "polar_bear",
			"polar_bear", "polar",
			"gummy", "gummy_bear",
			"gummy_bear", "gummy",
			"science", "science_bear",
			"science_bear", "science",
			"mother", "mother_bear",
			"mother_bear", "mother"
		)

		if (db.Has(name)) {
			val := db[name]
			if (val != 0 && val != "0")
				return true
			if (aliases.Has(name) && db.Has(aliases[name])) {
				alias_val := db[aliases[name]]
				return (alias_val != 0 && alias_val != "0")
			}
			return false
		}

		if (aliases.Has(name)) {
			alias_key := aliases[name]
			if (db.Has(alias_key)) {
				val := db[alias_key]
				return (val != 0 && val != "0")
			}
		}

		if (SubStr(name, -5) == "_bear" || (aliases.Has(name) && SubStr(aliases[name], -5) == "_bear")) {
			if (db.Has("bear_morph")) {
				val := db["bear_morph"]
				return (val != 0 && val != "0")
			}
			if (db.Has("morph")) {
				val := db["morph"]
				return (val != 0 && val != "0")
			}
		}

		if (SubStr(name, 1, 6) == "boost_" && this.field_map.Has(SubStr(name, 7))) {
			fName := SubStr(name, 7)
			fAlt := StrReplace(fName, "_", "")
			if (db.Has("boost") && (db["boost"] == 0 || db["boost"] == "0"))
				return false
			if (db.Has(fName)) {
				val := db[fName]
				return (val != 0 && val != "0")
			} else if (db.Has(fAlt)) {
				val := db[fAlt]
				return (val != 0 && val != "0")
			}
			return true
		}
		if (SubStr(name, 1, 5) == "wind_" && this.field_map.Has(SubStr(name, 6))) {
			fName := SubStr(name, 6)
			fAlt := StrReplace(fName, "_", "")
			if (db.Has(fName)) {
				val := db[fName]
				return (val != 0 && val != "0")
			} else if (db.Has(fAlt)) {
				val := db[fAlt]
				return (val != 0 && val != "0")
			}
			return true
		}

		if (this.buff_groups.Has(name)) {
			grp := this.buff_groups[name]
			if (db.Has(grp)) {
				val := db[grp]
				return (val != 0 && val != "0")
			}
		}

		return true
	}

	static DetectTopBuffs(buffs_map) {
		win := Roblox.Get()
		if (!IsObject(win) || !win.is_ok)
			return

		if win.w <= 500
			return

		pBMTop := Gdip_BitmapFromScreen(win.x "|" win.y + win.y_offset + 30 "|" win.w "|" 50)
		if (!pBMTop)
			return

		; --------------------
		; STANDARD ON/OFF BUFFS (TOP)
		; --------------------
		onOffList := ["oil", "super_smoothie", "bomb_sync_red", "bomb_sync_blue"
			, "festive_blessing", "beesmas_cheer", "clouds"
			, "baby_love", "festive_mark", "flame_fuel", "guiding_star_field"
			, "stinger", "enzyme", "extract_red", "extract_blue"
			, "glue", "tropical_drink", "purple_potion", "marshmallow_bee"
			, "jellybean_sharing", "puppy_love", "whirligig_boost", "haste_plus", "ant_challenge"
			, "galentine", "honeyday", "beesmas_repentance", "unlimited_gumdrops"]
		for index, buffName in onOffList {
			if (!this.is_buff_enabled(buffName)) {
				buffs_map[buffName] := 0
				continue
			}
			if (!bm.Has("stat_buff", buffName))
				continue
			rules := bm.params.Has(buffName) ? bm.params[buffName] : { y1: 30, y2: 50, var: 0, dir: 6 }
			x1 := rules.HasProp("x1") ? rules.x1 : 0
			x2 := rules.HasProp("x2") ? rules.x2 : 0
			if (Gdip_ImageSearch(pBMTop, bm["stat_buff", buffName], &loc, x1, rules.y1, x2, rules.y2, rules.var, , rules.dir) = 1) {
				buffs_map[buffName] := 1
			} else {
				if (!buffs_map.Has(buffName))
					buffs_map[buffName] := 0
			}
		}

		; --------------------
		; BEAR MORPHS
		; --------------------
		bearActive := 0
		activeBears := []
		bearList := ["brown", "black", "panda", "polar", "gummy", "science", "mother"]
		rules := bm.params.Has("morph") ? bm.params["morph"] : { y1: 0, y2: 0, var: 8, dir: 2 }
		for index, bear in bearList {
			if (!this.is_buff_enabled(bear "_bear") && !this.is_buff_enabled(bear))
				continue
			pBmp := bm.Has("stat_buff", bear) ? bm["stat_buff", bear] : (bm.Has("stat_buff", bear "_bear") ? bm["stat_buff", bear "_bear"] : 0)
			if (!pBmp)
				continue
			if (Gdip_ImageSearch(pBMTop, pBmp, &loc, 0, rules.y1, 0, rules.y2, rules.var, , rules.dir) = 1) {
				bearActive := 1
				activeBears.Push(bear)
			}
		}
		buffs_map["bear_morph"] := bearActive
		if (bearActive) {
			buffs_map["bear_morph_types"] := activeBears
		}

		; --------------------
		; FIELD BOOSTS & WINDS
		; --------------------
		isWind := (c) => ((((c) & 0x00FF0000) >= 0x00a60000 && ((c) & 0x00FF0000) <= 0x00cf0000) && (((c) & 0x0000FF00) >= 0x0000b200 && ((c) & 0x0000FF00) <= 0x0000db00) && (((c) & 0x000000FF) >= 0x000000b8 && ((c) & 0x000000FF) <= 0x000000e1))
		isBooster := (c) => ((((c) & 0x00FF0000) >= 0x00b80000 && ((c) & 0x00FF0000) <= 0x00e10000) && (((c) & 0x0000FF00) >= 0x0000a400 && ((c) & 0x0000FF00) <= 0x0000cd00) && (((c) & 0x000000FF) >= 0x0000003a && ((c) & 0x000000FF) <= 0x00000063))

		claimed_field_slots := []
		fieldList := ["Sunflower", "Dandelion", "Mushroom", "Blue Flower", "Clover", "Spider", "Bamboo", "Strawberry", "Pineapple", "Stump", "Cactus", "Pumpkin", "Pine Tree", "Rose", "Mountain Top", "Coconut", "Pepper"]

		for _, rawFieldName in fieldList {
			fieldName := StrLower(StrReplace(rawFieldName, " ", "_"))
			foundBoostMult := 0
			foundWindMult := 0

			if (!this.is_buff_enabled("boost_" fieldName) && !this.is_buff_enabled("wind_" fieldName) && !this.is_buff_enabled(fieldName)) {
				buffs_map["boost_" fieldName] := 0
				buffs_map["wind_" fieldName] := 0
				continue
			}

			searchX := 0
			loop 3 {
				hitX := 0
				hitVariant := -1
				for variant in [1, 0, 3] {
					boostKey := fieldName "_" variant
					if (!bm.Has("boost", boostKey))
						continue
					fRules := bm.params.Has("field_" fieldName) ? bm.params["field_" fieldName] : { var: 35, var3: 50 }
					varAmt := (variant = 3) ? (fRules.HasOwnProp("var3") ? fRules.var3 : fRules.var) : fRules.var
					if (Gdip_ImageSearch(pBMTop, bm["boost", boostKey], &loc, searchX, 0, 0, 50, varAmt) = 1) {
						cx := Integer(SubStr(loc, 1, InStr(loc, ",") - 1))
						if (hitX = 0 || cx < hitX) {
							hitX := cx
							hitVariant := variant
						}
					}
				}
				if (hitX = 0)
					break
				slotLeft := Floor(hitX / 38) * 38
				slot_claimed := false
				for cf in claimed_field_slots {
					if (slotLeft >= cf.x1 && slotLeft <= cf.x2) {
						slot_claimed := true
						break
					}
				}
				if (slot_claimed) {
					searchX := slotLeft + 38
					continue
				}
				p1 := Gdip_GetPixel(pBMTop, slotLeft + 2, 43)
				p2 := Gdip_GetPixel(pBMTop, slotLeft + 35, 43)
				p3 := Gdip_GetPixel(pBMTop, hitX, 43)
				isB := isBooster(p1) || isBooster(p2) || isBooster(p3)
				isW := isWind(p1) || isWind(p2) || isWind(p3)
				if (isB && foundBoostMult = 0) {
					claimed_field_slots.Push({ x1: slotLeft, x2: slotLeft + 37 })
					foundBoostMult := this.detector.ReadDigits(pBMTop, Max(0, slotLeft - 2), 20, Min(win.w, slotLeft + 40), 48, "x_left", "boost_" fieldName, 1, 4)
					if (foundBoostMult > 4) {
						foundBoostMult := (foundBoostMult // 10 <= 4 && foundBoostMult // 10 > 0) ? foundBoostMult // 10 : 4
					}
					if (foundBoostMult <= 0)
						foundBoostMult := 1
				} else if (isW && foundWindMult = 0) {
					claimed_field_slots.Push({ x1: slotLeft, x2: slotLeft + 37 })
					foundWindMult := this.detector.ReadDigits(pBMTop, Max(0, slotLeft - 2), 20, Min(win.w, slotLeft + 40), 48, "x_left", "wind_" fieldName, 1, 15)
					if (foundWindMult > 15) {
						foundWindMult := (foundWindMult // 10 <= 15 && foundWindMult // 10 > 0) ? foundWindMult // 10 : 15
					}
					if (foundWindMult <= 0)
						foundWindMult := 1
				}
				searchX := slotLeft + 38
				if (foundBoostMult > 0 && foundWindMult > 0)
					break
			}
			buffs_map["boost_" fieldName] := foundBoostMult
			buffs_map["wind_" fieldName] := foundWindMult
		}

		; --------------------
		; STANDARD BUFFS (DIGITS) "1x - 999x"
		; --------------------
		static buff_limits := Map(
			"focus", 10, "bomb", 10, "rage", 4, "inspire", 50, "balloon_aura", 10, "clock", 5
			, "honey_mark", 3, "pollen_mark", 3, "precise_mark", 3, "reindeer_guidance", 10
			, "mondo", 10, "map_corruption", 100, "cool_breeze", 100, "precision", 10
			, "tide_power", 500, "tide_surge", 100, "sticker_stack", 300, "puffshroom_blessing", 100
			, "robo_party", 100, "dark_heat", 100, "coconut_combo", 100, "combo_buff", 100, "festive_nymph", 250
			, "gummy_baller", 1000, "gummyballer_combo", 1000, "tabby_love", 1000, "tabby_blessing", 1000
			, "balloon_blessing", 100, "haste", 10, "boost_red", 10, "boost_blue", 10, "boost_white", 10
			, "mechsquito_toxin", 10, "science_enhancement", 35, "polar_power", 9999
		)
		claimed_slots := []

		; --------------------
		; BLESSING (1x- 100x) - scan before balloon_aura and claim slot
		; --------------------
		balloon := 0
		if (this.is_buff_enabled("balloon_blessing")) {
			rules := bm.params.Has("balloon_blessing") ? bm.params["balloon_blessing"] : { y1: 20, y2: 50, var: 21, dir: 6 }
			if (bm.Has("stat_buff", "balloon_blessing")) {
				searchX := 0
				loop 20 {
					if (Gdip_ImageSearch(pBMTop, bm["stat_buff", "balloon_blessing"], &loc, searchX, rules.y1, 0, rules.y2, rules.var, , rules.dir) != 1)
						break
					x := Integer(SubStr(loc, 1, InStr(loc, ",") - 1))
					skipTo := 0
					for _, slot in claimed_field_slots {
						if (x >= slot.x1 && x <= slot.x2) {
							skipTo := slot.x2 + 1
							break
						}
					}
					if (skipTo > 0) {
						if (skipTo >= win.w)
							break
						searchX := skipTo
						continue
					}
					slotLeft := Floor(x / 38) * 38
					bg := Gdip_GetPixel(pBMTop, slotLeft + 2, 20)
					if (((bg >> 8) & 0xFF) >= 230) {
						if (slotLeft + 38 >= win.w)
							break
						searchX := slotLeft + 38
						continue
					}
					hasBlueBalloon := false
					for _, pt in [[12, 16], [16, 18], [18, 22], [14, 24]] {
						bp := Gdip_GetPixel(pBMTop, slotLeft + pt[1], pt[2])
						br := (bp >> 16) & 0xFF
						bb := bp & 0xFF
						if (bb > 140 && bb - br > 50) {
							hasBlueBalloon := true
							break
						}
					}
					if (!hasBlueBalloon) {
						if (slotLeft + 38 >= win.w)
							break
						searchX := slotLeft + 38
						continue
					}
					claimed_slots.Push(slotLeft + 10)
					balloon := this.detector.ReadDigits(pBMTop, slotLeft, 15, Min(win.w, slotLeft + 38), 46, "x_left", "balloon_blessing", 1, 100)
					if (balloon > 100) {
						balloon := (balloon // 10 <= 100 && balloon // 10 > 0) ? balloon // 10 : 100
					}
					if (balloon <= 0)
						balloon := 1
					break
				}
			}
		}
		if (balloon > 0)
			buffs_map["balloon_blessing"] := balloon
		else if (!buffs_map.Has("balloon_blessing"))
			buffs_map["balloon_blessing"] := 0

		digitList := ["focus", "bomb", "rage", "inspire", "balloon_aura", "clock"
			, "pollen_mark", "honey_mark", "precise_mark", "reindeer_guidance"
			, "mondo", "map_corruption", "cool_breeze", "precision", "combo_buff", "sticker_stack"
			, "puffshroom_blessing", "robo_party", "dark_heat", "coconut_combo", "festive_nymph"
			, "polar_power", "science_enhancement", "mechsquito_toxin", "gummy_baller"]
		for index, buffName in digitList {
			if (!this.is_buff_enabled(buffName)) {
				if (!buffs_map.Has(buffName))
					buffs_map[buffName] := 0
				continue
			}
			rules := bm.params.Has(buffName) ? bm.params[buffName] : { y1: 30, y2: 50, var: 0, dir: 6 }
			x1 := rules.HasProp("x1") ? rules.x1 : 0
			x2 := rules.HasProp("x2") ? rules.x2 : 0
			foundIcon := false
			if (buffName == "gummy_baller") {
				for _, gbKey in ["gummy_baller", "gummy_baller_combo"] {
					if (bm.Has("stat_buff", gbKey) && Gdip_ImageSearch(pBMTop, bm["stat_buff", gbKey], &loc, x1, rules.y1, x2, rules.y2, rules.var, , rules.dir) = 1) {
						foundIcon := true
						break
					}
				}
			} else {
				pBmp := bm.Has("number_buffs", buffName) ? bm["number_buffs", buffName] : (bm.Has("stat_buff", buffName) ? bm["stat_buff", buffName] : 0)
				if (!pBmp)
					continue
				foundIcon := (Gdip_ImageSearch(pBMTop, pBmp, &loc, x1, rules.y1, x2, rules.y2, rules.var, , rules.dir) = 1)
			}
			if (foundIcon) {
				x := Integer(SubStr(loc, 1, InStr(loc, ",") - 1))

				is_claimed := false
				for slot_x in claimed_slots {
					if (Abs(x - slot_x) < 16) {
						is_claimed := true
						break
					}
				}
				if (is_claimed) {
					if (!buffs_map.Has(buffName))
						buffs_map[buffName] := 0
					continue
				}
				claimed_slots.Push(x)

				slotLeft := Floor(x / 38) * 38
				xStart := (buffName == "gummy_baller") ? Max(0, x - 5) : Max(0, slotLeft - 4)
				xEnd := (buffName == "gummy_baller") ? Min(win.w, x + 38) : Min(win.w, slotLeft + 40)
				numMode := (buffName == "map_corruption") ? "pct_right" : "x_left"
				maxRange := buff_limits.Has(buffName) ? buff_limits[buffName] : 0
				val := this.detector.ReadDigits(pBMTop, xStart, 20, xEnd, 48, numMode, buffName, maxRange > 0 ? 1 : 0, maxRange)
				if (buff_limits.Has(buffName)) {
					limit := buff_limits[buffName]
					if (val > limit) {
						if (val // 10 > 0 && val // 10 <= limit)
							val := val // 10
						else
							val := limit
					}
				}
				buffs_map[buffName] := val > 0 ? val : 1
			} else {
				if (!buffs_map.Has(buffName))
					buffs_map[buffName] := 0
			}
		}

		; --------------------
		; SPECIAL BUFFS (DIGITS) Haste / Melody / Coconut Haste (Top)
		; --------------------
		haste := 0, melody := 0, cocoHaste := 0
		if (this.is_buff_enabled("haste") || this.is_buff_enabled("melody") || this.is_buff_enabled("coconut_haste")) {
			searchX := 0
			rules := bm.params.Has("haste") ? bm.params["haste"] : { y1: 30, y2: 50, var: 0, dir: 6 }
			mel := bm.params.Has("melody") ? bm.params["melody"] : { y1: 15, y2: 40, var: 12 }

			loop 3 {
				if (bm.Has("stat_buff", "haste") && Gdip_ImageSearch(pBMTop, bm["stat_buff", "haste"], &loc, searchX, rules.y1, 0, rules.y2, rules.var, , rules.dir) = 1) {
					x := Integer(SubStr(loc, 1, InStr(loc, ",") - 1))
					if (bm.Has("stat_buff", "melody") && Gdip_ImageSearch(pBMTop, bm["stat_buff", "melody"], , x + 2, mel.y1, x + 34, mel.y2, mel.var) = 1) {
						melody := 1
					} else if (haste = 0) {
						haste := this.detector.ReadDigits(pBMTop, x + 6, 15, x + 38, 50, "x_left", "haste", 1, 10)
						if (haste > 10) {
							haste := (haste // 10 <= 10 && haste // 10 > 0) ? haste // 10 : 10
						}
					} else {
						cocoHaste := 1
					}
					searchX := x + 44
				} else {
					break
				}
			}
		}
		if (haste > 0)
			buffs_map["haste"] := haste
		else if (!buffs_map.Has("haste"))
			buffs_map["haste"] := 0

		buffs_map["melody"] := melody
		buffs_map["coconut_haste"] := cocoHaste

		; --------------------
		; TABBY BLESSING / TABBY LOVE
		; --------------------
		tabbyBlessing := 0, tabbyLove := 0
		if (this.is_buff_enabled("tabby_blessing") || this.is_buff_enabled("tabby_love")) {
			tabbyBmp := bm.Has("stat_buff", "tabby_blessing") ? bm["stat_buff", "tabby_blessing"] : (bm.Has("stat_buff", "tabby_love") ? bm["stat_buff", "tabby_love"] : 0)
			if (tabbyBmp) {
				rules := bm.params.Has("tabby_blessing") ? bm.params["tabby_blessing"] : { y1: 30, y2: 50, var: 6, dir: 6 }
				searchX := 0
				loop 2 {
					if (Gdip_ImageSearch(pBMTop, tabbyBmp, &loc, searchX, rules.y1, 0, rules.y2, rules.var, , rules.dir) = 1) {
						x := Integer(SubStr(loc, 1, InStr(loc, ",") - 1))
						if (tabbyBlessing = 0) {
							slotLeft := Floor(x / 38) * 38
							val := this.detector.ReadDigits(pBMTop, Max(0, slotLeft - 4), 20, Min(win.w, slotLeft + 40), 48, "x_left", "tabby_blessing", 1, 1000)
							if (val > 1000) {
								val := (val // 10 > 0 && val // 10 <= 1000) ? val // 10 : 1000
							}
							tabbyBlessing := val > 0 ? val : 1
						} else {
							tabbyLove := 1
						}
						searchX := x + 40
					} else {
						break
					}
				}
			}
		}
		buffs_map["tabby_blessing"] := tabbyBlessing
		buffs_map["tabby_love"] := tabbyLove

		; --------------------
		; TIDE BLESSING / TIDE POWER / TIDAL SURGE
		; --------------------
		tideBlessing := 0, tidePower := 0, tideSurge := 0
		tideBlessingX := -1
		if (this.is_buff_enabled("tide_blessing") && bm.Has("stat_buff", "tide_blessing")) {
			rules := bm.params.Has("tide_blessing") ? bm.params["tide_blessing"] : { y1: 30, y2: 50, var: 15, dir: 7 }
			if (Gdip_ImageSearch(pBMTop, bm["stat_buff", "tide_blessing"], &loc, 0, rules.y1, 0, rules.y2, rules.var, , rules.dir) = 1) {
				tx := Integer(SubStr(loc, 1, InStr(loc, ",") - 1))
				pProbe := Gdip_CreateBitmap(36, 1)
				Gdip_SetPixel(pProbe, 0, 0, 0xff91c2fd)
				Gdip_SetPixel(pProbe, 35, 0, 0xff91c2fd)
				s := Gdip_ImageSearch(pBMTop, pProbe, &pLoc, Max(0, tx - 16), 6, Min(win.w, tx + 36), 44)
				Gdip_DisposeImage(pProbe)
				if (s = 1) {
					py := Integer(SubStr(pLoc, InStr(pLoc, ",") + 1))
					tideBlessing := Round(1.01 + 0.19 * (44.3 - py) / 38, 2)
					tideBlessingX := tx
				}
			}
		}
		if (this.is_buff_enabled("tide_power") || this.is_buff_enabled("tide_surge")) {
			static pBM_tide := 0
			static tide_prev := 0
			static is_surge := 0
			static surge_grace := 0
			static build_lock := 0
			static tide_bug := 0

			if (!pBM_tide) {
				pBM_tide := Gdip_CreateBitmap(10, 1)
				Loop 10 {
					Gdip_SetPixel(pBM_tide, A_Index - 1, 0, 0xff91c2fd)
				}
			}

			searchX := 0
			foundSlotX := -1
			blessSlotX := (tideBlessingX >= 0) ? Floor(tideBlessingX / 38) * 38 : -1

			tRules := bm.params.Has("tide_blessing") ? bm.params["tide_blessing"] : { y1: 20, y2: 45, var: 15, dir: 7 }
			hasTideNeedle := bm.Has("stat_buff", "tide_blessing")
			Loop 4 {
				hit := hasTideNeedle
					? Gdip_ImageSearch(pBMTop, bm["stat_buff", "tide_blessing"], &loc, searchX, tRules.y1, 0, tRules.y2, tRules.var, , 6)
					: Gdip_ImageSearch(pBMTop, pBM_tide, &loc, searchX, 15, 0, 48, 1, , 6)
				if (hit = 1) {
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
			is_percent := false
			if (foundSlotX >= 0) {
				surgeVal := this.detector.ReadDigits(pBMTop, Max(0, foundSlotX - 2), 20, Min(win.w, foundSlotX + 38), 48, "pct_right", "tide_surge", 1, 100)
				if (surgeVal > 0 && surgeVal <= 100) {
					val := surgeVal
					is_percent := true
				} else {
					val := this.detector.ReadDigits(pBMTop, Max(0, foundSlotX - 2), 20, Min(win.w, foundSlotX + 38), 48, "x_left", "tide_power", 1, 500)
				}
				if (val = 0 && tide_prev > 1 && ++tide_bug <= 5)
					val := tide_prev
				else
					tide_bug := 0
			}

			now := A_TickCount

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
				pTopCenter := Gdip_GetPixel(pBMTop, foundSlotX + 18, 12)
				b_val := pTopCenter & 0xFF
				g_val := (pTopCenter >> 8) & 0xFF
				r_val := (pTopCenter >> 16) & 0xFF
				if ((r_val + g_val + b_val) < 380)
					is_shade_present := true
			}

			if (foundSlotX >= 0) {
				if (is_percent || ((is_surge || is_shade_present) && val <= 100)) {
					if (val > 100) {
						val := (val // 10 > 0 && val // 10 <= 100) ? val // 10 : 100
					}
					tideSurge := val > 0 ? val : 1
				} else {
					if (val > 500) {
						val := (val // 10 > 0 && val // 10 <= 500) ? val // 10 : 500
					}
					tidePower := val > 0 ? val : 1
				}
			}

			if (!this.is_buff_enabled("tide_power"))
				tidePower := 0
			if (!this.is_buff_enabled("tide_surge"))
				tideSurge := 0
		}
		buffs_map["tide_blessing"] := tideBlessing
		buffs_map["tide_power"] := tidePower
		buffs_map["tide_surge"] := tideSurge

		; --------------------
		; SPECIAL BUFFS (DIGITS) Red / Blue / White Boost
		; --------------------
		red := 0, blue := 0, white := 0
		if (this.is_buff_enabled("boost_red") || this.is_buff_enabled("boost_blue") || this.is_buff_enabled("boost_white") || this.is_buff_enabled("boost")) {
			searchX := win.w
			rules := bm.params.Has("boost") ? bm.params["boost"] : { y1: 30, y2: 50, var: 0, dir: 7 }

			loop 3 {
				if (bm.Has("stat_buff", "boost") && Gdip_ImageSearch(pBMTop, bm["stat_buff", "boost"], &loc, 0, rules.y1, searchX, rules.y2, rules.var, , rules.dir) = 1) {
					x := Integer(SubStr(loc, 1, InStr(loc, ",") - 1))
					y := Integer(SubStr(loc, InStr(loc, ",") + 1))
					r_red := bm.params.Has("boost_red") ? bm.params["boost_red"] : { var: 20, trans: "", dir: 1, instances: 2 }
					r_blue := bm.params.Has("boost_blue") ? bm.params["boost_blue"] : { var: 20, trans: "", dir: 1, instances: 2 }

					isRed := bm.Has("stat_buff", "boost_red") ? Gdip_ImageSearch(pBMTop, bm["stat_buff", "boost_red"], , x - 30, 15, x - 4, 34, r_red.var, r_red.trans, r_red.dir, r_red.instances) : 0
					isBlue := bm.Has("stat_buff", "boost_blue") ? Gdip_ImageSearch(pBMTop, bm["stat_buff", "boost_blue"], , x - 30, 15, x - 4, 34, r_blue.var, r_blue.trans, r_blue.dir, r_blue.instances) : 0

					val := this.detector.ReadDigits(pBMTop, x - 30, 15, x + 8, 50, "auto")
					if (val > 10) {
						val := (val // 10 <= 10 && val // 10 > 0) ? val // 10 : 10
					}
					if (isRed = 2) {
						if (this.is_buff_enabled("boost_red"))
							red := val
					} else if (isBlue = 2) {
						if (this.is_buff_enabled("boost_blue"))
							blue := val
					} else {
						if (this.is_buff_enabled("boost_white"))
							white := val
					}
					searchX := x - (2 * y - 53)
				} else {
					break
				}
			}
		}

		if (red > 0)
			buffs_map["boost_red"] := red
		else if (!buffs_map.Has("boost_red"))
			buffs_map["boost_red"] := 0

		if (blue > 0)
			buffs_map["boost_blue"] := blue
		else if (!buffs_map.Has("boost_blue"))
			buffs_map["boost_blue"] := 0

		if (white > 0)
			buffs_map["boost_white"] := white
		else if (!buffs_map.Has("boost_white"))
			buffs_map["boost_white"] := 0

		; --------------------
		; SCALING Y30 to Y50
		; --------------------
		scalingList := ["flame_heat", "bubble_bloat", "comforting", "motivating", "satisfying", "refreshing", "invigorating"]
		for index, buffName in scalingList {
			if (!this.is_buff_enabled(buffName)) {
				if (!buffs_map.Has(buffName))
					buffs_map[buffName] := 0
				continue
			}
			if (!bm.Has("stat_buff", buffName))
				continue
			rules := bm.params.Has(buffName) ? bm.params[buffName] : bm.params.Has("scaling") ? bm.params["scaling"] : { y1: 30, y2: 50, var: 0, dir: 6 }
			if (Gdip_ImageSearch(pBMTop, bm["stat_buff", buffName], &loc, 0, rules.y1, 0, rules.y2, rules.var, , rules.dir) = 1) {
				x := Integer(SubStr(loc, 1, InStr(loc, ",") - 1))
				val := this.ReadScaleFill(pBMTop, bm["stat_buff", buffName], x, buffName)
				buffs_map[buffName] := val
			} else {
				if (!buffs_map.Has(buffName))
					buffs_map[buffName] := 0
			}
		}

		Gdip_DisposeImage(pBMTop)
	}

	static UpdatePassiveState(canonName, icon_found, val, now_t) {
		static passive_aliases := Map(
			"popstar", "pop_star",
			"scorch", "scorch_star",
			"scorching_star", "scorch_star",
			"gummystar", "gummy_star",
			"shower", "star_shower",
			"guiding", "guiding_star",
			"x-flame", "x_flame",
			"cocoinspire", "inspire_coconut",
			"coco_inspire", "inspire_coconut",
			"inspire_coconuts", "inspire_coconut",
			"coconut_haste", "coconut_haste_surge",
			"coconut_combo", "combo",
			"combo_coconut", "combo"
		)
		if (passive_aliases.Has(canonName))
			canonName := passive_aliases[canonName]

		if (!this.passive_configs.Has(canonName))
			return icon_found ? 1 : 0

		cfg := this.passive_configs[canonName]
		if (!this.passive_tracking.Has(canonName)) {
			this.passive_tracking[canonName] := {
				val: 0,
				was_building: false,
				first_miss: 0,
				active_until: 0,
				last_icon: 0,
				seen_count: 0,
				confirmed: false
			}
		}
		track := this.passive_tracking[canonName]

		if (track.confirmed && now_t < track.active_until) {
			if (!icon_found)
				return true
			if (val <= 0 || val == track.val)
				return true
			track.active_until := 0
		}

		if (icon_found) {
			track.last_icon := now_t
			track.first_miss := 0
			track.seen_count++
			if (track.seen_count >= 2) {
				track.confirmed := true
				this.known_passives[canonName] := true
			}

			if (track.confirmed && cfg.type == "countdown" && track.val >= cfg.limit && val < cfg.limit) {
				track.active_until := now_t + cfg.duration
				track.was_building := false
				track.val := val
				return true
			}

			track.was_building := true
			track.val := (val > 0) ? val : (track.val > 0 ? track.val : 1)
			return false
		}

		if (!track.confirmed) {
			track.was_building := false
			track.val := 0
			track.seen_count := 0
			track.first_miss := 0
			return false
		}

		if (!track.was_building || track.val <= 0)
			return false

		goal := cfg.limit
		threshold := (goal > 0) ? Round(goal * 0.90) : 0
		is_near_goal := (goal > 0 && track.val >= threshold)

		if (is_near_goal) {
			track.active_until := now_t + cfg.duration
			track.was_building := false
			track.val := 0
			track.first_miss := 0
			return true
		}

		if (track.first_miss == 0)
			track.first_miss := now_t

		if (now_t - track.first_miss <= 500) {
			return false
		}

		track.was_building := false
		track.val := 0
		track.first_miss := 0
		return false
	}

	static DetectPassives(buffs_map, update_active_engine := false, scanner_passives := unset) {
		win := Roblox.Get()
		if (!IsObject(win) || !win.is_ok)
			return

		if win.w <= 500
			return

		scale := (IsSet(region) && HasMethod(region, "get_scale")) ? region.get_scale() : 1.0

		pBMBottom := Gdip_BitmapFromScreen(IsSet(region) ? region.passive_region(win, 0, scale) : (win.x + (win.w // 2) - 257 "|" win.y + win.h - 142 "|517|36"))
		if (!pBMBottom)
			return

		passiveList := [
			"scorch_star", "x_flame", "pop_star", "gummy_morph", "star_shower"
			, "coconut_combo", "combo", "gummy_star", "guiding_star", "bubble_bombs", "diamond_drain"
			, "ignite", "coin_scatter", "inspire_coconut", "petal_storm"
			, "star_saw", "coconut_haste_surge", "emergency_coconut_shield", "haste_pulser", "focus_pulser"
		]

		now_t := A_TickCount
		for _, pName in passiveList {
			if (!this.is_buff_enabled(pName))
				continue

			icon_found := false
			val := 0

			if (IsSet(scanner_passives) && IsObject(scanner_passives) && scanner_passives.Has(pName)) {
				icon_found := true
				val := scanner_passives[pName]
			} else {
				pBmp := 0
				if (bm.Has("passives", pName)) {
					pBmp := bm["passives", pName]
				} else if (bm.Has("stat_buff", pName)) {
					pBmp := bm["stat_buff", pName]
				} else if (bm.Has("buff", pName)) {
					pBmp := bm["buff", pName]
				}

				if (pBmp && Gdip_ImageSearch(pBMBottom, pBmp, &loc, 0, 0, 0, 0, 30, , 1) = 1) {
					icon_found := true
					x := Integer(SubStr(loc, 1, InStr(loc, ",") - 1))
					slot_idx := Floor(x / 40)
					slot_x := (slot_idx * 40) + 8

					if (pName != "gummy_star") {
						try {
							pLimit := (this.passive_configs.Has(pName) && this.passive_configs[pName].HasOwnProp("limit")) ? this.passive_configs[pName].limit : 0
							pLeft := (pName == "diamond_drain") ? slot_x + 15 : ((pName == "guiding_star") ? Max(0, slot_x - 2) : slot_x + 8)
							pRight := (pName == "guiding_star") ? slot_x + 40 : slot_x + 36
							pBot := (pName == "guiding_star") ? 39 : 34
							val := this.detector.ReadDigits(pBMBottom, pLeft, 20, pRight, pBot, "passive", pName, 0, pLimit)
						}
					}
					if (this.passive_configs.Has(pName)) {
						cfg := this.passive_configs[pName]
						if (cfg.HasOwnProp("limit") && val > cfg.limit) {
							sVal := String(val)
							if (SubStr(sVal, 1, 1) == "1" && StrLen(sVal) > 1) {
								stripped := Integer(SubStr(sVal, 2))
								if (stripped <= cfg.limit)
									val := stripped
							}
						}
					}
					; Passives default to 0 when no digits are present (unlike top-bar buffs which default to 1x)
					if (val < 0)
						val := 0
				}
			}

			if (update_active_engine) {
				is_active := this.UpdatePassiveState(pName, icon_found, val, now_t)
				buffs_map[pName] := is_active ? 1 : 0
			} else if (icon_found) {
				buffs_map[pName] := val
			} else {
				if (!buffs_map.Has(pName))
					buffs_map[pName] := 0
			}
		}

		Gdip_DisposeImage(pBMBottom)
	}

	static ReadScaleFill(pBitmap, bitmap, x, buffName) {
		if (buffName = "tide_blessing") {
			pProbe := Gdip_CreateBitmap(36, 1)
			Gdip_SetPixel(pProbe, 0, 0, 0xff91c2fd)
			Gdip_SetPixel(pProbe, 35, 0, 0xff91c2fd)
			color_off := (IsSet(this) && IsObject(this.detector)) ? this.detector.GetColorVarianceOffset() : 0
			s := Gdip_ImageSearch(pBitmap, pProbe, &loc, Max(0, x - 16), 6, x + 36, 44, 10 + color_off)
			Gdip_DisposeImage(pProbe)
			if (s = 1) {
				y := Integer(SubStr(loc, InStr(loc, ",") + 1))
				return Round(1.01 + 0.19 * (44.3 - y) / 38, 2)
			}
			return 0
		}

		slot_left := Max(0, Floor(x / 38) * 38)
		lx := slot_left + 1
		rx := slot_left + 36

		color_diff(c1, c2) {
			return Abs(((c1 >> 16) & 0xFF) - ((c2 >> 16) & 0xFF))
				+ Abs(((c1 >> 8) & 0xFF) - ((c2 >> 8) & 0xFF))
				+ Abs((c1 & 0xFF) - (c2 & 0xFF))
		}
		color_lum(c) {
			return ((c >> 16) & 0xFF) + ((c >> 8) & 0xFF) + (c & 0xFF)
		}

		; Locate actual bottom edge of the tile in [41..46]
		y_bot := 43
		yy := 46
		while (yy >= 41) {
			cl := Gdip_GetPixel(pBitmap, lx, yy)
			cr := Gdip_GetPixel(pBitmap, rx, yy)
			if (color_lum(cl) >= 220 && color_diff(cl, cr) <= 45) {
				cl_below := Gdip_GetPixel(pBitmap, lx, yy + 1)
				if (color_diff(cl, cl_below) > 30) {
					y_bot := yy
					break
				}
			}
			yy -= 1
		}

		base_y := y_bot
		ref_l := Gdip_GetPixel(pBitmap, lx, base_y)
		ref_r := Gdip_GetPixel(pBitmap, rx, base_y)

		; If bottom row is dimmed/darkened or left/right edges disagree, bar is near empty
		is_dim := (buffName = "flame_heat")
			? (((ref_l >> 16) & 0xFF) < 160 || ((ref_r >> 16) & 0xFF) < 160)
			: (color_lum(ref_l) < 320 || color_lum(ref_r) < 320)
		if (is_dim || color_diff(ref_l, ref_r) > 55) {
			if (buffName = "bubble_bloat" || buffName = "flame_heat")
				return 1
			return 0
		}

		row_top := Max(0, y_bot - 37)
		measure_edge(cx, ref_c) {
			last_y := base_y
			gaps := 0
			cy := base_y
			while (cy >= row_top) {
				c := Gdip_GetPixel(pBitmap, cx, cy)
				if (color_diff(c, ref_c) <= 42) {
					last_y := cy
					gaps := 0
				} else if (++gaps > 1) {
					break
				}
				cy -= 1
			}
			return y_bot - last_y + 1
		}

		h_l := measure_edge(lx, ref_l)
		h_r := measure_edge(rx, ref_r)

		; Both edges must agree (like Aurex nectar.cpp); if not, fall back to left edge for numbered bars
		if (Abs(h_l - h_r) > 3 && !(buffName = "bubble_bloat" || buffName = "flame_heat"))
			return 0

		h := (buffName = "bubble_bloat" || buffName = "flame_heat") ? h_l : Min(h_l, h_r)
		fillRatio := Min(1.0, Max(0.0, h / 36.0))
		if (buffName = "bubble_bloat") {
			return Round(fillRatio * 5 + 1, 2)
		} else if (buffName = "flame_heat") {
			return Round(1 + fillRatio, 2)
		} else {
			return Round(fillRatio * 100)
		}
	}

	static last_valid_honey := -1
	static suspect_honey := -1
	static suspect_count := 0
	static cumulative_spent := 0

	static FilterHoney(raw_honey) {
		if (raw_honey == 0) {
			return this.last_valid_honey == -1 ? 0 : this.last_valid_honey
		}

		if (this.last_valid_honey == -1) {
			this.last_valid_honey := raw_honey
			return raw_honey
		}

		is_spike := raw_honey > (this.last_valid_honey * 1.05)
		is_drop := raw_honey < (this.last_valid_honey * 0.98)

		if (is_spike || is_drop) {
			diff_from_suspect := Abs(raw_honey - this.suspect_honey)
			if (this.suspect_honey != -1 && diff_from_suspect < (raw_honey * 0.05)) {
				this.suspect_count++
			} else {
				this.suspect_honey := raw_honey
				this.suspect_count := 1
			}

			if (this.suspect_count >= 5) {
				if (this.suspect_honey < this.last_valid_honey) {
					this.cumulative_spent += (this.last_valid_honey - this.suspect_honey)
				}
				this.last_valid_honey := this.suspect_honey
				this.suspect_honey := -1
				this.suspect_count := 0
				return this.last_valid_honey
			} else {
				return this.last_valid_honey
			}
		} else {
			this.last_valid_honey := raw_honey
			this.suspect_honey := -1
			this.suspect_count := 0
			return raw_honey
		}
	}

	static CalculateHoneyRate(current_honey) {
		if (this.logs.Length < 2)
			return 0

		lookback := Min(this.logs.Length, 10)
		past_snap := this.logs[this.logs.Length - lookback + 1]

		past_total := past_snap["honey"] + past_snap["offset"]
		current_total := current_honey + this.cumulative_spent

		time_diff := (A_TickCount - past_snap["time"]) / 1000.0
		if (time_diff <= 0)
			return 0

		return Round((current_total - past_total) / time_diff)
	}

	static DetectBag() {
		win := Roblox.Get()
		if !IsObject(win) || !win.is_ok
			return 0

		pX := win.x + (win.w // 2) + 61
		pY := win.y + win.y_offset + 6
		bag_color := PixelGetColor(pX, pY)

		if (bag_color = 0xF70017) {
			return 100
		}

		R := bag_color & 0xFF0000
		GB := bag_color & 0x00FFFF

		; 5% - 45%
		if (R <= 0x690000) {
			; 5% - 20%
			if (R <= 0x4B0000) {
				if (R > 0x410000 && R <= 0x420000 && GB > 0x00FC85 && GB <= 0x00FF80)
					return 5
				if (R > 0x420000 && R <= 0x440000 && GB > 0x00F984 && GB <= 0x00FE85)
					return 10
				if (R > 0x440000 && R <= 0x470000 && GB > 0x00F582 && GB <= 0x00FB84)
					return 15
				if (R > 0x470000 && R <= 0x4B0000 && GB > 0x00F080 && GB <= 0x00F782)
					return 20
			} else { ; 25% - 45%
				if (R > 0x4B0000 && R <= 0x4F0000 && GB > 0x00EA7D && GB <= 0x00F280)
					return 25
				if (R > 0x4F0000 && R <= 0x550000 && GB > 0x00E37A && GB <= 0x00EC7D)
					return 30
				if (R > 0x550000 && R <= 0x5B0000 && GB > 0x00DA76 && GB <= 0x00E57A)
					return 35
				if (R > 0x5B0000 && R <= 0x620000 && GB > 0x00D072 && GB <= 0x00DC76)
					return 40
				if (R > 0x620000 && R <= 0x690000 && GB > 0x00C66D && GB <= 0x00D272)
					return 45
			}
		} else { ; 50% - 100%
			if (R <= 0x9C0000) { ; 50% - 70%
				if (R > 0x690000 && R <= 0x720000 && GB > 0x00BA68 && GB <= 0x00C86D)
					return 50
				if (R > 0x720000 && R <= 0x7B0000 && GB > 0x00AD62 && GB <= 0x00BC68)
					return 55
				if (R > 0x7B0000 && R <= 0x850000 && GB > 0x009E5C && GB <= 0x00AF62)
					return 60
				if (R > 0x850000 && R <= 0x900000 && GB > 0x008F55 && GB <= 0x00A05C)
					return 65
				if (R > 0x900000 && R <= 0x9C0000 && GB > 0x007E4E && GB <= 0x009155)
					return 70
			} else { ; 75% - 100%
				if (R > 0x9C0000 && R <= 0xA90000 && GB > 0x006C46 && GB <= 0x00804E)
					return 75
				if (R > 0xA90000 && R <= 0xB60000 && GB > 0x005A3F && GB <= 0x006E46)
					return 80
				if (R > 0xB60000 && R <= 0xC40000 && GB > 0x004637 && GB <= 0x005D3F)
					return 85
				if (R > 0xC40000 && R <= 0xD30000 && GB > 0x00322E && GB <= 0x004A37)
					return 90
				if (GB <= 0x00342E)
					return 95
				if (R >= 0xE00000 && GB > 0x001000 && GB <= 0x002427)
					return 100
			}
		}
		return 0
	}

	static DetectHoney() {
		win := Roblox.Get()
		if (!IsObject(win) || !win.is_ok || win.w <= 500 || !this.ocr_enabled)
			return 0

		pBMScreen := Gdip_BitmapFromScreen(win.x + (win.w // 2) - 241 "|" win.y + win.y_offset "|140|36")
		pEffect := Gdip_CreateEffect(5, -80, 30)
		detected := Map()
		loop 25 {
			i := A_Index
			loop 2 {
				pBMRes := Gdip_ResizeBitmap(pBMScreen, ((A_Index = 1) ? (250 + i * 20) : (750 - i * 20)), 36 + i * 4, 2)
				Gdip_BitmapApplyEffect(pBMRes, pEffect)
				hBM := Gdip_CreateHBITMAPFromBitmap(pBMRes)

				Gdip_DisposeImage(pBMRes)

				pIRandomAccessStream := HBitmapToRandomAccessStream(hBM)
				DllCall("DeleteObject", "Ptr", hBM)

				try rawText := ocr(pIRandomAccessStream, this.ocr_language)
				catch
					rawText := ""

				cleanText := RegExReplace(StrReplace(StrReplace(StrReplace(StrReplace(rawText, "o", "0"), "i", "1"), "l", "1"), "a", "4"), "\D")
				v := (StrLen(cleanText) > 0) ? Integer(cleanText) : 0
				if (v > 0) {
					detected[v] := detected.Has(v) ? detected[v] + 1 : 1
					if (detected[v] >= 3) {
						Gdip_DisposeImage(pBMScreen)
						Gdip_DisposeEffect(pEffect)
						DllCall("psapi.dll\EmptyWorkingSet", "UInt", -1)
						return v
					}
				}
			}
		}
		Gdip_DisposeImage(pBMScreen)
		Gdip_DisposeEffect(pEffect)
		DllCall("psapi.dll\EmptyWorkingSet", "UInt", -1)

		current_honey := 0
		for k, val in detected
			if (val > 2 && k > current_honey)
				current_honey := k
		return current_honey
	}

	static save_setting_to_master(section, key, value) {
		payload := Map(
			"action", "update_setting"
			, "section", section
			, "key", key
			, "value", value
		)
		try IPC.send_message("ahk_pid " this.master_pid, 1, payload)
	}

	static send_heartbeat(*) {
		if (this.master_pid && !ProcessExist(this.master_pid)) {
			ExitApp()
		}
		payload := Map("action", "heartbeat", "script", this.my_path)
		try IPC.send_message("ahk_pid " this.master_pid, 2, payload)
	}

	static GenerateData(all_buffs := false) {
		simulate_glitch := true
		glitch_chance := 0.1

		simulate_spending := true
		spend_frequency := 30 ; minutes

		massive_gains := true
		gains_frequency := 10 ; minutes


		no_mercy := true

		if (no_mercy) {
			glitch_chance := 20
			spend_frequency := 1
			gains_frequency := 5
		}

		this.logs := []
		startTime := this.scanStartTime := A_TickCount
		this.realTime := A_Now

		onOffList := ["oil", "super_smoothie", "bomb_sync_red", "bomb_sync_blue", "festive_blessing", "beesmas_cheer",
			"tabby_love", "clouds", "baby_love", "festive_mark", "flame_fuel", "guiding_star", "stinger", "enzyme",
			"extract_red", "extract_blue", "glue", "tropical_drink", "purple_potion", "marshmallow_bee", "jellybean_sharing",
			"bear_morph", "melody", "pop_star", "scorch_star", "gummy_star", "star_shower", "x_flame",
			"puppy_love", "coconut_haste_surge", "emergency_coconut_shield", "unlimited_gumdrops",
			"haste_pulser", "focus_pulser", "bubble_bombs", "diamond_drain", "ignite", "coin_scatter",
			"coconut_haste", "inspire_coconut", "petal_storm", "combo_coconut", "star_saw",
			"whirligig_boost", "haste_plus", "ant_challenge", "galentine", "honeyday", "beesmas_repentance"]

		digitList := ["focus", "bomb", "rage", "inspire", "balloon_aura", "clock", "pollen_mark", "honey_mark",
			"precise_mark", "reindeer_guidance", "mondo", "map_corruption", "cool_breeze", "precision", "sticker_stack",
			"puffshroom_blessing", "robo_party", "dark_heat", "coconut_combo", "balloon_blessing", "haste", "boost_red",
			"boost_blue", "boost_white", "festive_nymph", "bubble_bloat", "tide_blessing", "flame_heat",
			"tabby_blessing", "polar_power", "tide_power", "tide_surge", "gummyballer_combo", "mechsquito_toxin"]

		genOnOff := []
		genDigit := []
		randomPeaks := Map()

		for i in onOffList {
			if (all_buffs || Random(0, 2) = 1)
				genOnOff.Push(i)
		}

		for i in digitList {
			if (all_buffs || Random(0, 1) = 1) {
				genDigit.Push(i)
				limit := this.buff_limits.Has(i) ? this.buff_limits[i] : 10
				randomPeaks[i] := (limit < 10 && limit > 0 && limit != Round(limit)) ? Round(Random(limit * 0.2, limit), 2) : Round(Random(1, limit))
			}
		}

		numBoosts := all_buffs ? this.field_list.Length : Random(0, 5)
		shuffledBoosts := this.field_list.Clone()
		if (!all_buffs) {
			loop shuffledBoosts.Length {
				r := Random(1, shuffledBoosts.Length)
				tmp := shuffledBoosts[A_Index]
				shuffledBoosts[A_Index] := shuffledBoosts[r]
				shuffledBoosts[r] := tmp
			}
		}
		loop numBoosts {
			fName := shuffledBoosts[A_Index]
			bName := "boost_" fName
			genDigit.Push(bName)
			randomPeaks[bName] := Round(Random(1, 4))
		}

		windMults := Map()
		numWinds := all_buffs ? this.field_list.Length : Random(0, 4)
		shuffledWinds := this.field_list.Clone()
		if (!all_buffs) {
			loop shuffledWinds.Length {
				r := Random(1, shuffledWinds.Length)
				tmp := shuffledWinds[A_Index]
				shuffledWinds[A_Index] := shuffledWinds[r]
				shuffledWinds[r] := tmp
			}
		}
		loop numWinds {
			fName := shuffledWinds[A_Index]
			wName := "wind_" fName
			genOnOff.Push(wName)
			startM := Random(1, 10)
			chgM := Random(startM, 15)
			windMults[wName] := { start: startM, changed: chgM }
		}

		static_buffs := ["comforting", "motivating", "satisfying", "refreshing", "invigorating"]
		for i, bName in static_buffs {
			limit := this.buff_limits.Has(bName) ? this.buff_limits[bName] : 100
			randomPeaks[bName] := Round(Random(20, limit))
		}

		startHoney := this.sessionStartHoney := Random(100000000000, 999999999999) * 10
		last_truth := startHoney
		mega_error := 0

		com := Random(0, 100)
		mot := Random(0, 100)
		sat := Random(0, 100)
		ref := Random(0, 100)
		inv := Random(0, 100)

		stack := Random(1, 290)
		blessing := Random(1, 100)
		clock := Random(1, 5)
		mondo := Random(1, 10)
		puff := Random(1, 100)
		flake := Random(1, 100)
		robo := Random(1, 100)
		nymph := Random(1, 100)
		bloat := Round(Random(1.0, 6.0), 2)
		tide := Round(Random(1.0, 1.2), 2)

		loop 3600 {
			tick := A_Index

			gain := (Mod(tick, 100) < 50) ? Random(100000000, 999999999) : Random(1000000000, 10000000000)

			if (massive_gains) {
				boost_window := 45
				if (Mod(tick, gains_frequency * 60) < boost_window) {
					gain *= 100
				}
			}

			current_honey_truth := last_truth + gain

			if (simulate_spending && Mod(tick, spend_frequency * 60) = 0) {
				spentPercent := Random(40, 70) / 100
				spentAmount := Integer(current_honey_truth * spentPercent)
				current_honey_truth -= spentAmount
			}

			last_truth := current_honey_truth
			raw_honey := current_honey_truth

			if (simulate_glitch) {
				if (tick = 500)
					mega_error := 30

				if (mega_error > 0) {
					raw_honey := 0
					mega_error--
				} else if (Random(0.0, 100.0) <= glitch_chance) {
					chaosType := Random(1, 3)
					if (chaosType = 1)
						raw_honey := 0
					else if (chaosType = 2)
						raw_honey := Integer(raw_honey / Random(5, 10))
					else if (chaosType = 3)
						raw_honey := raw_honey * Random(2, 5)
				}
			}

			buffs := Map()

			for i, buffName in genOnOff {
				cycleLength := 40 + Mod(i * 13, 60)
				uptime := cycleLength * 0.6
				offset := i * 7
				isActive := Mod(tick + offset, cycleLength) < uptime ? 1 : 0
				if (SubStr(buffName, 1, 5) == "wind_") {
					if (isActive) {
						wM := windMults.Has(buffName) ? windMults[buffName] : { start: 3, changed: 7 }
						mult := (Mod(tick + offset, cycleLength) > (uptime * 0.5)) ? wM.changed : wM.start
						buffs[buffName] := mult
					} else {
						buffs[buffName] := 0
					}
				} else {
					buffs[buffName] := isActive
				}
				if (isActive && buffName == "bear_morph") {
					types := ["brown", "black", "panda", "polar", "gummy", "science", "mother"]
					typeIndex := Mod(Floor(tick / 200), 7) + 1
					buffs["bear_morph_types"] := [types[typeIndex]]
				}
			}

			hasTide := false
			for i, buffName in genDigit {
				if (buffName == "tide_power" || buffName == "tide_surge") {
					hasTide := true
					continue
				}

				randomPeak := randomPeaks[buffName]

				waveSpeed := 10 + Mod(i * 3, 30)
				offset := i * 5
				sineValue := Sin((tick + offset) / waveSpeed)

				limit := this.buff_limits.Has(buffName) ? this.buff_limits[buffName] : 10
				if (limit < 10 && limit > 0 && limit != Round(limit)) {
					val := Round(((sineValue + 1) / 2) * randomPeak, 2)
				} else {
					val := Round(((sineValue + 1) / 2) * randomPeak)
				}

				if (val < 0)
					val := 0
				if (val > limit)
					val := limit
				buffs[buffName] := val
			}

			if (hasTide) {
				cycleLen := 140
				chargeTicks := 115
				tickInCycle := Mod(tick, cycleLen)

				if (tickInCycle < chargeTicks) {
					ratio := tickInCycle / chargeTicks
					jitter := Sin(tick / 4) * 8
					pVal := Round((ratio * 500) + jitter)
					if (pVal < 0)
						pVal := 0
					if (pVal > 500)
						pVal := 500
					buffs["tide_power"] := pVal
					buffs["tide_surge"] := 0
				} else {
					surgeElapsed := tickInCycle - chargeTicks
					surgeRatio := 1 - (surgeElapsed / (cycleLen - chargeTicks))
					sVal := Round(surgeRatio * 100)
					if (sVal < 0)
						sVal := 0
					buffs["tide_power"] := 0
					buffs["tide_surge"] := sVal
				}
			}

			static_buffs := ["comforting", "motivating", "satisfying", "refreshing", "invigorating"]
			for i, bName in static_buffs {
				randomPeak := randomPeaks[bName]
				waveSpeed := 15 + (i * 5)
				sineValue := Sin((tick + (i * 10)) / waveSpeed)
				buffs[bName] := Round(((sineValue + 1) / 2) * randomPeak)
			}

			snapshot := Map()
			snapshot["time"] := startTime + (tick * 1000)
			snapshot["raw_honey"] := raw_honey
			snapshot["bag"] := Round(Mod(tick, 60) * (100 / 60), 2)
			snapshot["buffs"] := buffs
			this.logs.Push(snapshot)
		}
	}

	static DrawGraph(path?, shouldOpen?, keepData := false) {
		if (this.logs.Length < 2) {
			return
		}

		for i, snap in this.logs {
			if (i > 5)
				break
			if (!snap.Has("honey"))
				snap["honey"] := snap["raw_honey"]
		}

		for index, snap in this.logs {
			if index <= 5
				continue

			past_honey := this.logs[index - 1]["honey"]
			present_raw := snap["raw_honey"]

			is_drop := present_raw < past_honey
			is_spike := present_raw > past_honey * 1.5

			if (is_drop || is_spike) {
				future_max := 0
				future_min := present_raw
				future_count := 0

				loop 120 {
					idx := index + A_Index
					if (idx > this.logs.Length)
						break
					f_val := this.logs[idx]["raw_honey"]
					if (f_val > future_max)
						future_max := f_val
					if (f_val < future_min)
						future_min := f_val
					future_count++
				}

				is_glitch := false
				if (is_drop && (future_max > (past_honey * 0.9) || future_count < 10))
					is_glitch := true
				else if (is_spike && (future_min < (past_honey * 1.2) || future_count < 10))
					is_glitch := true

				if (is_glitch) {
					snap["honey"] := past_honey
					continue
				}
			}
			snap["honey"] := present_raw
		}

		recalculated_spend := 0
		for index, snap in this.logs {
			if (index > 10) {
				diff := snap["honey"] - this.logs[index - 1]["honey"]
				if (diff < 0)
					recalculated_spend += Abs(diff)
			}
			snap["offset"] := recalculated_spend
		}

		for index, snap in this.logs {
			if (index = 1) {
				snap["honey_sec"] := 0
				snap["raw_honey_sec"] := 0
				continue
			}
			prevSnap := this.logs[index - 1]

			currentTotal := snap["honey"] + (snap.Has("offset") ? snap["offset"] : 0)
			prevTotal := prevSnap["honey"] + (prevSnap.Has("offset") ? prevSnap["offset"] : 0)
			timeDiff := (snap["time"] - prevSnap["time"]) / 1000

			if (timeDiff > 0)
				snap["raw_honey_sec"] := (currentTotal - prevTotal) / timeDiff
			else
				snap["raw_honey_sec"] := 0
		}

		for index, snap in this.logs {
			if (index <= 5) {
				snap["honey_sec"] := snap["raw_honey_sec"]
				continue
			}
			past_rate := this.logs[index - 1]["honey_sec"]
			present_rate := snap["raw_honey_sec"]

			if (present_rate > past_rate * 5 && past_rate > 0) {
				future_sum := 0
				future_count := 0

				loop 5 {
					idx := index + A_Index
					if (idx > this.logs.Length)
						break
					future_sum += this.logs[idx]["raw_honey_sec"]
					future_count++
				}
				if (future_count > 0) {
					future_avg := future_sum / future_count
					if (future_avg < present_rate * 0.5) {
						snap["honey_sec"] := past_rate
						continue
					}
				}
			}
			snap["honey_sec"] := present_rate
		}

		maxGain := 0
		peakHoney := 0
		baseHoney := (this.HasOwnProp("sessionStartHoney") && this.sessionStartHoney > 0) ? this.sessionStartHoney : this.logs[1]["honey"]

		for index, snap in this.logs {
			currentGain := (snap["honey"] + snap["offset"]) - baseHoney
			if (currentGain > maxGain)
				maxGain := currentGain

			sum := 0
			count := 0
			loop 10 {
				checkIdx := index - A_Index + 1
				if (checkIdx > 0) {
					sum += this.logs[checkIdx]["honey_sec"]
					count++
				}
			}
			snap["honey_sec_smoothed"] := count > 0 ? sum / count : snap["honey_sec"]
			if (snap["honey_sec_smoothed"] > peakHoney)
				peakHoney := snap["honey_sec_smoothed"]
		}

		canvasW := 800
		canvasH := 600
		padding := 10

		hasHoney := false
		activeDigitGroups := Map()
		activeOnOffBuffs := Map()
		activeFields := Map()

		static buff_aliases := Map(
			"popstar", "pop_star",
			"scorch", "scorch_star",
			"scorching_star", "scorch_star",
			"x-flame", "x_flame",
			"shower", "star_shower",
			"gummymorph", "gummy_morph",
			"gummyballer", "gummy_baller",
			"gummystar", "gummy_star"
		)
		for _, snapshot in this.logs {
			if (snapshot.Has("buffs") && IsObject(snapshot["buffs"])) {
				for aliasKey, canonKey in buff_aliases {
					if (snapshot["buffs"].Has(aliasKey)) {
						if (!snapshot["buffs"].Has(canonKey))
							snapshot["buffs"][canonKey] := snapshot["buffs"][aliasKey]
						snapshot["buffs"].Delete(aliasKey)
					}
				}
			}
		}

		for index, snapshot in this.logs {
			if (snapshot["honey"] > 0 || snapshot["bag"] > 0) {
				hasHoney := true
			}

			for buff, val in snapshot["buffs"] {
				if (val) {
					if (this.wall_buffs.Has(buff))
						continue
					if (SubStr(buff, 1, 6) == "boost_" && this.field_map.Has(SubStr(buff, 7))) {
						rawField := SubStr(buff, 7)
						fName := (rawField == "blueflower") ? "blue_flower" : (rawField == "pinetree") ? "pine_tree" : (rawField == "mountaintop") ? "mountain_top" : rawField
						if (!activeFields.Has(fName))
							activeFields[fName] := { hasBoost: false, hasWind: false, boostPeak: 0, windPeak: 0, boostSum: 0, boostCount: 0, windSum: 0, windCount: 0 }
						fInfo := activeFields[fName]
						fInfo.hasBoost := true
						if (val > fInfo.boostPeak)
							fInfo.boostPeak := val
						fInfo.boostSum += val
						fInfo.boostCount++
						continue
					}
					if (SubStr(buff, 1, 5) == "wind_" && this.field_map.Has(SubStr(buff, 6))) {
						rawField := SubStr(buff, 6)
						fName := (rawField == "blueflower") ? "blue_flower" : (rawField == "pinetree") ? "pine_tree" : (rawField == "mountaintop") ? "mountain_top" : rawField
						if (!activeFields.Has(fName))
							activeFields[fName] := { hasBoost: false, hasWind: false, boostPeak: 0, windPeak: 0, boostSum: 0, boostCount: 0, windSum: 0, windCount: 0 }
						fInfo := activeFields[fName]
						fInfo.hasWind := true
						if (val > fInfo.windPeak)
							fInfo.windPeak := val
						fInfo.windSum += val
						fInfo.windCount++
						continue
					}
					if (this.IsOnOff(buff)) {
						activeOnOffBuffs[buff] := true
					} else if (this.IsDigit(buff)) {
						groupName := this.buff_groups.Has(buff) ? this.buff_groups[buff] : buff
						if (!activeDigitGroups.Has(groupName))
							activeDigitGroups[groupName] := Map()
						activeDigitGroups[groupName][buff] := true
					}
				}
			}
		}

		leftPanelW := 1800
		rightPanelW := 440
		padding := 20

		orderedOnOffBuffs := []
		tempBuffs := activeOnOffBuffs.Clone()
		if (this.HasOwnProp("onoff_render_order")) {
			for index, expectedBuff in this.onoff_render_order {
				if (SubStr(expectedBuff, 1, 3) == "---") {
					hasAny := false
					lookIdx := index + 1
					while (lookIdx <= this.onoff_render_order.Length) {
						nextBuff := this.onoff_render_order[lookIdx]
						if (SubStr(nextBuff, 1, 3) == "---")
							break
						if (tempBuffs.Has(nextBuff)) {
							hasAny := true
							break
						}
						lookIdx++
					}
					if (hasAny)
						orderedOnOffBuffs.Push(expectedBuff)
					continue
				}
				if (tempBuffs.Has(expectedBuff)) {
					orderedOnOffBuffs.Push(expectedBuff)
					tempBuffs.Delete(expectedBuff)
				}
			}
		}
		for buffName, isActive in tempBuffs {
			orderedOnOffBuffs.Push(buffName)
		}
		actualCount := 0
		headerCount := 0
		for _, bName in orderedOnOffBuffs {
			if (SubStr(bName, 1, 3) == "---")
				headerCount++
			else
				actualCount++
		}
		onOffCount := orderedOnOffBuffs.Length
		onOffHeight := actualCount > 0 ? (actualCount * 40) + (headerCount * 15) + 40 : 0

		groupCount := activeDigitGroups.Count
		bagHeight := 200
		honeyHeight := 200
		sectionH := 120

		currentY := padding

		honeyRect := {}
		bagRect := {}
		groupRects := []
		bottomRect := {}

		if (hasHoney) {
			honeyRect := { x: padding, y: currentY, w: leftPanelW, h: honeyHeight }
			bagRect := { x: padding, y: currentY, w: leftPanelW, h: honeyHeight }
			currentY += honeyHeight + padding

			formattedPeak := this.FormatNumber(peakHoney)
		}

		hasActiveFields := false
		for fName, fInfo in activeFields {
			if (fInfo.hasBoost || fInfo.hasWind) {
				hasActiveFields := true
				break
			}
		}

		hasGuiding := false
		for snap in this.logs {
			if ((snap["buffs"].Has("guiding_star") && snap["buffs"]["guiding_star"] > 0) || (snap["buffs"].Has("guiding") && snap["buffs"]["guiding"] > 0)) {
				hasGuiding := true
				break
			}
		}

		if (groupCount > 0 || hasActiveFields || hasGuiding) {
			for index, expectedGroup in this.active_render_order {
				if (expectedGroup == "FIELDS") {
					if (hasActiveFields || hasGuiding) {
						groupRects.Push({ type: "header", name: "FIELDS", rect: { x: padding, y: currentY, w: leftPanelW, h: 15 } })
						currentY += 15 + padding

						if (hasGuiding) {
							dynH := 36
							groupRects.Push({ type: "guiding_timeline", rect: { x: padding, y: currentY, w: leftPanelW, h: dynH } })
							currentY += dynH + padding
						}

						for fName in this.field_list {
							if (activeFields.Has(fName)) {
								fInfo := activeFields[fName]
								if (fInfo.hasBoost || fInfo.hasWind) {
									dynH := (fInfo.hasBoost && fInfo.hasWind) ? 84 : (fInfo.hasBoost ? 70 : 60)
									groupRects.Push({ type: "field", fieldName: fName, fieldData: fInfo, rect: { x: padding, y: currentY, w: leftPanelW, h: dynH } })
									currentY += dynH + padding
								}
							}
						}
					}
					continue
				}

				if (this.field_map.Has(expectedGroup))
					continue

				if (expectedGroup == "GENERAL" || expectedGroup == "RED" || expectedGroup == "BLUE" || expectedGroup == "WHITE") {
					hasAny := false
					lookIdx := index + 1
					while (lookIdx <= this.active_render_order.Length) {
						nextGroup := this.active_render_order[lookIdx]
						if (nextGroup == "GENERAL" || nextGroup == "RED" || nextGroup == "BLUE" || nextGroup == "WHITE" || nextGroup == "FIELDS")
							break
						if (activeDigitGroups.Has(nextGroup)) {
							hasAny := true
							break
						}
						lookIdx++
					}
					if (hasAny) {
						groupRects.Push({ type: "header", name: expectedGroup, rect: { x: padding, y: currentY, w: leftPanelW, h: 15 } })
						currentY += 15 + padding
					}
					continue
				}

				if (activeDigitGroups.Has(expectedGroup)) {
					buffsInGroup := activeDigitGroups[expectedGroup]
					peak := this.GetGroupPeak(buffsInGroup)
					scaleVal := peak < 1 ? 1 : peak
					desiredH := scaleVal * (110 / 10)
					if (desiredH > 110)
						desiredH := 110
					iconSize := Min(64, Max(40, desiredH))
					extraAvgH := (buffsInGroup.Count > 1) ? 14 : 0
					dynH := Max(desiredH + 20, iconSize + 44 + extraAvgH)

					groupRects.Push({ name: expectedGroup, rect: { x: padding, y: currentY, w: leftPanelW, h: dynH }, buffs: buffsInGroup })
					currentY += dynH + padding
					activeDigitGroups.Delete(expectedGroup)
				}
			}
			for leftoverGroup, buffsInGroup in activeDigitGroups {
				peak := this.GetGroupPeak(buffsInGroup)
				scaleVal := peak < 1 ? 1 : peak
				desiredH := scaleVal * (110 / 10)
				if (desiredH > 110)
					desiredH := 110
				iconSize := Min(64, Max(40, desiredH))
				extraAvgH := (buffsInGroup.Count > 1) ? 14 : 0
				dynH := Max(desiredH + 20, iconSize + 44 + extraAvgH)

				groupRects.Push({ name: leftoverGroup, rect: { x: padding, y: currentY, w: leftPanelW, h: dynH }, buffs: buffsInGroup })
				currentY += dynH + padding
			}
		}
		if (onOffCount > 0) {
			bottomRect := { x: padding, y: currentY, w: leftPanelW, h: onOffHeight }
			currentY += onOffHeight + padding
		}

		lastSnap := this.logs[this.logs.Length]
		passiveCount := 0
		for buffName, val in lastSnap["buffs"]
			if (val && this.wall_buffs.Has(buffName) && !(buffName ~= "comforting|motivating|satisfying|refreshing|invigorating") && bm.Has("stat_icon", buffName))
				passiveCount++

		passiveRows := Ceil(passiveCount / 4)
		minRightPanelH := 1050 + (passiveRows * 112) + (padding * 2)

		canvasW := leftPanelW + rightPanelW + (padding * 3)
		canvasH := currentY

		if (canvasH < minRightPanelH)
			canvasH := minRightPanelH
		rightRect := { x: leftPanelW + (padding * 2), y: padding, w: rightPanelW, h: canvasH - (padding * 2) }

		pBitmapCanvas := Gdip_CreateBitmap(canvasW, canvasH)
		pGraphic := Gdip_GraphicsFromImage(pBitmapCanvas)
		Gdip_SetSmoothingMode(pGraphic, 4)

		pBrushBg := Gdip_BrushCreateSolid(0xFF101010)
		Gdip_FillRoundedRectangle(pGraphic, pBrushBg, 0, 0, canvasW, canvasH, 15)
		Gdip_DeleteBrush(pBrushBg)

		if (honeyRect.HasOwnProp("x")) {
			graphLeftOffset := 120
			topPadding := 60

			hInner := { x: honeyRect.x + graphLeftOffset, y: honeyRect.y + topPadding, w: honeyRect.w - graphLeftOffset, h: honeyRect.h - topPadding }
			bInner := { x: bagRect.x + graphLeftOffset, y: bagRect.y + topPadding, w: bagRect.w - graphLeftOffset, h: bagRect.h - topPadding }

			centerX := hInner.x + (hInner.w / 2)
			Gdip_TextToGraphics(pGraphic, "Honey/Sec", "s22 Right Bold cFFFFD119 x" (centerX - 180) " y" (honeyRect.y + 15), "Segoe UI", 160)
			Gdip_TextToGraphics(pGraphic, "-", "s22 Center Bold cFFAAAAAA x" (centerX - 20) " y" (honeyRect.y + 15), "Segoe UI", 40)
			Gdip_TextToGraphics(pGraphic, "Capacity", "s22 Left Bold cFF56A4E4 x" (centerX + 20) " y" (honeyRect.y + 15), "Segoe UI", 160)

			Gdip_TextToGraphics(pGraphic, "100%", "s18 Right cFF56A4E4 x" 0 " y" (honeyRect.y + 35), "Segoe UI", graphLeftOffset - 8)
			Gdip_TextToGraphics(pGraphic, formattedPeak " honey/s", "s18 Right cFFFFD119 x" 0 " y" (honeyRect.y + 65), "Segoe UI", graphLeftOffset - 8)

			this.DrawLineGraphWithGradient(pGraphic, bInner, "bag", this.buff_colors["bag"], false, 0, 2)
			this.DrawLineGraphWithGradient(pGraphic, hInner, "honey_sec_smoothed", 0xFFFCB130, false, 0, 0)

			pPenGrid := Gdip_CreatePen(0x40FFFFFF, 1)
			Gdip_DrawLine(pGraphic, pPenGrid, hInner.x, hInner.y, hInner.x + hInner.w, hInner.y)
			Gdip_DeletePen(pPenGrid)
		}
		for item in groupRects {
			if (item.HasOwnProp("type") && item.type == "header") {
			} else if (item.HasOwnProp("type") && item.type == "guiding_timeline") {
				this.DrawGuidingTimelineRow(pGraphic, item.rect)
			} else if (item.HasOwnProp("type") && item.type == "field") {
				this.DrawFieldRow(pGraphic, item.rect, item.fieldName, item.fieldData)
			} else {
				this.DrawMidGraph(pGraphic, item.rect, item.name, item.buffs)
			}
		}
		if (bottomRect.HasOwnProp("x")) {
			this.DrawBottomGraph(pGraphic, bottomRect, orderedOnOffBuffs)
		}
		this.DrawRightPanel(pGraphic, rightRect)

		if (!IsSet(path)) {
			dateFolder := FormatTime(A_Now, "yyyy-MM-dd")
			timeStr := FormatTime(A_Now, "HH-mm-ss")
			dirPath := A_WorkingDir "\logs\stats\" dateFolder "\graphs"
			if !DirExist(dirPath)
				DirCreate(dirPath)
			path := dirPath "\graph_" timeStr ".png"
		}

		try {
			this.ExportData(path)
		} catch as exportErr {
			try FileAppend(FormatTime(A_Now, "yyyy-MM-dd HH:mm:ss") " - ExportData error: " exportErr.Message "`n" exportErr.Stack "`n", A_WorkingDir "\logs\stats\export_error.log", "UTF-8")
		}

		Gdip_SaveBitmapToFile(pBitmapCanvas, path, 100)
		Gdip_DeleteGraphics(pGraphic)
		Gdip_DisposeImage(pBitmapCanvas)

		if (!IsSet(shouldOpen))
			shouldOpen := this.should_auto_open()

		if (shouldOpen)
			try Run(path)

		if (!keepData) {
			this.logs := []
			this.cumulative_spent := 0
			this.last_valid_honey := -1
			this.suspect_honey := -1
			this.suspect_count := 0
		}
	}

	static RedrawFromFile(filePath) {
		if (!FileExist(filePath))
			return
		try {
			content := FileRead(filePath, "UTF-8")
			parsedLogs := []

			SplitPath filePath, &fileName, &fileDir, &fileExt
			if (fileExt = "csv") {
				lines := StrSplit(content, "`n", "`r")
				if (lines.Length < 2)
					return
				headers := StrSplit(lines[1], ",")
				buffCols := []
				loop headers.Length - 6 {
					buffCols.Push(headers[A_Index + 6])
				}
				loop lines.Length - 1 {
					line := lines[A_Index + 1]
					if (line == "")
						continue
					parts := StrSplit(line, ",")
					if (parts.Length < 6)
						continue
					s := Map()
					s["time"] := IsNumber(parts[1]) ? Number(parts[1]) : 0
					s["bag"] := IsNumber(parts[2]) ? Number(parts[2]) : 0
					s["raw_honey"] := IsNumber(parts[3]) ? Number(parts[3]) : 0
					s["honey"] := IsNumber(parts[4]) ? Number(parts[4]) : 0
					s["offset"] := IsNumber(parts[5]) ? Number(parts[5]) : 0
					s["honey_sec"] := IsNumber(parts[6]) ? Number(parts[6]) : 0
					bMap := Map()
					loop buffCols.Length {
						idx := A_Index + 6
						if (idx <= parts.Length && parts[idx] != "") {
							val := parts[idx]
							if (InStr(val, ";") || buffCols[A_Index] == "bear_morph_types") {
								bMap[buffCols[A_Index]] := StrSplit(val, ";")
							} else if (IsNumber(val)) {
								bMap[buffCols[A_Index]] := Number(val)
							} else {
								bMap[buffCols[A_Index]] := val
							}
						}
					}
					s["buffs"] := bMap
					parsedLogs.Push(s)
				}
			} else {
				parsedLogs := JSON.parse(content)
			}

			if (!IsObject(parsedLogs) || parsedLogs.Length < 2)
				return

			oldLogs := this.logs
			oldRealTime := this.HasOwnProp("realTime") ? this.realTime : ""
			this.realTime := ""
			this.logs := parsedLogs

			graphName := RegExReplace(RegExReplace(fileName, "^data_", "graph_"), "\.(csv|json)$", ".png")
			parentDir := RegExReplace(fileDir, "[\\/]data$", "")
			graphsDir := parentDir "\graphs"
			if !DirExist(graphsDir)
				DirCreate(graphsDir)
			outGraphPath := graphsDir "\" graphName

			this.DrawGraph(outGraphPath, true, true)
			this.logs := oldLogs
			if (oldRealTime != "")
				this.realTime := oldRealTime
		}
	}

	static ExportData(basePath?) {
		if (this.logs.Length = 0)
			return

		export_format := this.get_monitor_setting("export_format", "csv")

		if (!IsSet(basePath)) {
			dateFolder := FormatTime(A_Now, "yyyy-MM-dd")
			timeStr := FormatTime(A_Now, "HH-mm-ss")
			dirPath := A_WorkingDir "\logs\stats\" dateFolder "\data"
			if !DirExist(dirPath)
				DirCreate(dirPath)
			finalPath := dirPath "\data_" timeStr "." export_format
		} else {
			finalPath := StrReplace(StrReplace(basePath, "\graphs\", "\data\"), "graph_", "data_")
			finalPath := StrReplace(finalPath, ".png", "." export_format)
			SplitPath finalPath, &fileName, &fileDir
			if !DirExist(fileDir)
				DirCreate(fileDir)
		}

		if (export_format == "csv") {
			activeBuffs := Map()
			for _, snap in this.logs {
				if (snap.Has("buffs") && IsObject(snap["buffs"])) {
					for bKey, bVal in snap["buffs"] {
						if (IsNumber(bVal) ? bVal > 0 : (IsObject(bVal) ? bVal.Length > 0 : bVal != ""))
							activeBuffs[bKey] := true
					}
				}
			}
			buffCols := []
			for bName in activeBuffs
				buffCols.Push(bName)

			out := "time,bag,raw_honey,honey,offset,honey_sec"
			for _, bName in buffCols
				out .= "," bName
			out .= "`n"

			for _, snap in this.logs {
				bagVal := snap.Has("bag") ? (IsFloat(snap["bag"]) ? Round(snap["bag"], 2) : snap["bag"]) : 0
				out .= (snap.Has("time") ? snap["time"] : 0) ","
					. bagVal ","
					. (snap.Has("raw_honey") ? snap["raw_honey"] : 0) ","
					. (snap.Has("honey") ? snap["honey"] : 0) ","
					. (snap.Has("offset") ? snap["offset"] : 0) ","
					. (snap.Has("honey_sec") ? snap["honey_sec"] : 0)
				bMap := snap.Has("buffs") && IsObject(snap["buffs"]) ? snap["buffs"] : Map()
				for _, bName in buffCols {
					val := bMap.Has(bName) ? bMap[bName] : ""
					if (IsObject(val)) {
						strVal := ""
						for _, item in val
							strVal .= item ";"
						val := RTrim(strVal, ";")
					} else if (IsFloat(val)) {
						val := Round(val, 2)
					}
					out .= "," val
				}
				out .= "`n"
			}
		} else if (export_format == "json") {
			compactLogs := []
			for _, snap in this.logs {
				cSnap := Map()
				for k, v in snap {
					if (k == "buffs" && IsObject(v)) {
						cBuffs := Map()
						for bKey, bVal in v {
							if (IsNumber(bVal) ? bVal > 0 : bVal != "" && bVal != [])
								cBuffs[bKey] := bVal
						}
						cSnap["buffs"] := cBuffs
					} else {
						cSnap[k] := v
					}
				}
				compactLogs.Push(cSnap)
			}
			out := JSON.stringify(compactLogs)
		} else {
			out := "RAW DATA OF DETECTION `n====================`n"
			for index, snap in this.logs {
				out .= "Time: " snap["time"] " | Honey: " snap["honey"] " (" snap["raw_honey"] ") | Bag: " snap["bag"] "%`n"
				out .= "Buffs: "
				buffCount := 0
				for buff, val in snap["buffs"] {
					strVal := val
					if (Type(val) == "Array") {
						arrStr := ""
						for _, v in val
							arrStr .= v ","
						strVal := RTrim(arrStr, ",")
					}
					if (IsNumber(strVal) ? strVal > 0 : strVal != "") {
						out .= buff ": " strVal ", "
						buffCount++
					}
				}
				if (buffCount > 0)
					out := RTrim(out, ", ")
				else
					out .= "None"
				out .= "`n--------------------`n"
			}
		}

		if FileExist(finalPath)
			FileDelete(finalPath)
		FileAppend(out, finalPath, "UTF-8")
	}

	static GetGroupPeak(groupBuffs) {
		actualPeak := 0
		groupMax := 0
		for buffName, isActive in groupBuffs {
			limit := this.buff_limits.Has(buffName) ? this.buff_limits[buffName] : 10
			if (limit > groupMax)
				groupMax := limit

			peak := 0
			for index, snap in this.logs {
				val := snap["buffs"].Has(buffName) ? snap["buffs"][buffName] : 0
				if (val > limit)
					val := limit
				if (val > peak)
					peak := val
			}
			if (peak > actualPeak)
				actualPeak := peak
		}
		return actualPeak
	}

	static GetGroupAvg(groupBuffs) {
		bestAvg := 0
		for buffName, isActive in groupBuffs {
			limit := this.buff_limits.Has(buffName) ? this.buff_limits[buffName] : 1000
			sum := 0
			count := 0
			for index, snap in this.logs {
				val := snap["buffs"].Has(buffName) ? snap["buffs"][buffName] : 0
				if (val > 0) {
					if (val > limit)
						val := limit
					sum += val
					count++
				}
			}
			if (count > 0) {
				avgVal := sum / count
				if (avgVal > bestAvg)
					bestAvg := avgVal
			}
		}
		return bestAvg
	}

	static GetGroupBuffAverages(groupBuffs) {
		buffAvgs := []
		processed := Map()
		for _, bName in this.preferred_order {
			if (groupBuffs.Has(bName)) {
				this._AddBuffAvg(buffAvgs, bName)
				processed[bName] := true
			}
		}
		for bName, _ in groupBuffs {
			if (!processed.Has(bName))
				this._AddBuffAvg(buffAvgs, bName)
		}
		return buffAvgs
	}

	static _AddBuffAvg(buffAvgs, buffName) {
		limit := this.buff_limits.Has(buffName) ? this.buff_limits[buffName] : 1000
		sum := 0
		count := 0
		for index, snap in this.logs {
			val := snap["buffs"].Has(buffName) ? snap["buffs"][buffName] : 0
			if (val > 0) {
				if (val > limit)
					val := limit
				sum += val
				count++
			}
		}
		if (count > 0) {
			avgVal := sum / count
			roundedAvg := Round(avgVal, 1)
			unitStr := (buffName == "tide_surge") ? "%" : "x"
			strVal := (SubStr(String(roundedAvg), -1) = ".0" ? Integer(roundedAvg) : roundedAvg) unitStr
			colorHex := this.buff_colors.Has(buffName) ? this.buff_colors[buffName] : 0xFFFFFFFF
			buffAvgs.Push({ name: buffName, avg: avgVal, str: strVal, color: colorHex })
		}
	}

	static DrawGuidingTimelineRow(pGraphic, rect) {
		iconColW := 90
		totalOffset := 120
		graphX := rect.x + totalOffset
		graphW := rect.w - totalOffset - 20
		logCount := this.logs.Length
		if (logCount < 2)
			return
		segmentW := graphW / (logCount - 1)

		iconSize := 28
		iconX := rect.x + (iconColW - iconSize) // 2
		iconY := rect.y + (rect.h - iconSize) // 2

		drawIcon := 0
		if (bm.Has("buff_icons", "guiding_star") && bm["buff_icons", "guiding_star"] > 0)
			drawIcon := bm["buff_icons", "guiding_star"]
		else if (bm.Has("stat_icon", "guiding_star") && bm["stat_icon", "guiding_star"] > 0)
			drawIcon := bm["stat_icon", "guiding_star"]
		else if (bm.Has("icon", "guiding_star") && bm["icon", "guiding_star"] > 0)
			drawIcon := bm["icon", "guiding_star"]
		else if (bm.Has("stat_icon", "guiding_star_passive") && bm["stat_icon", "guiding_star_passive"] > 0)
			drawIcon := bm["stat_icon", "guiding_star_passive"]

		if (drawIcon) {
			Gdip_DrawImage(pGraphic, drawIcon, iconX, iconY, iconSize, iconSize)
		} else {
			if (bm.Has("stat_icon", "warning"))
				Gdip_DrawImage(pGraphic, bm["stat_icon", "warning"], iconX, iconY, iconSize, iconSize)
		}

		barH := 20
		barY := rect.y + (rect.h - barH) // 2
		barColor := this.buff_colors.Has("guiding_star") ? this.buff_colors["guiding_star"] : 0xFFF3ECEC

		pBrush := Gdip_BrushCreateSolid(barColor)
		isDrawing := false
		startX := 0

		for index, snap in this.logs {
			val := (snap["buffs"].Has("guiding_star") && snap["buffs"]["guiding_star"] > 0) ? snap["buffs"]["guiding_star"] : ((snap["buffs"].Has("guiding") && snap["buffs"]["guiding"] > 0) ? snap["buffs"]["guiding"] : 0)
			currentX := graphX + ((index - 1) * segmentW)
			if (val) {
				if (!isDrawing) {
					isDrawing := true
					startX := currentX
				}
			} else {
				if (isDrawing) {
					isDrawing := false
					Gdip_FillRectangle(pGraphic, pBrush, startX, barY, currentX - startX, barH)
				}
			}
		}
		if (isDrawing) {
			Gdip_FillRectangle(pGraphic, pBrush, startX, barY, (graphX + graphW) - startX, barH)
		}
		Gdip_DeleteBrush(pBrush)

		pPenGrid := Gdip_CreatePen(0x25FFFFFF, 1)
		Gdip_DrawLine(pGraphic, pPenGrid, graphX, rect.y + rect.h, graphX + graphW, rect.y + rect.h)
		Gdip_DeletePen(pPenGrid)
	}

	static DrawFieldRow(pGraphic, rect, fieldName, fData) {
		iconColW := 90
		totalOffset := 120
		graphX := rect.x + totalOffset
		graphW := rect.w - totalOffset - 20
		logCount := this.logs.Length
		if (logCount < 2)
			return
		segmentW := graphW / (logCount - 1)

		iconSize := 40
		iconX := rect.x + (iconColW / 2) - (iconSize / 2)

		avgH := 14
		gap1 := 5
		gap2 := 5
		peakH := 16
		totalBlockH := avgH + gap1 + iconSize + gap2 + peakH

		blockStartY := rect.y + (rect.h / 2) - (totalBlockH / 2)
		avgY := blockStartY
		iconY := avgY + avgH + gap1
		peakY := iconY + iconSize + gap2

		avgStr := ""
		if (fData.hasBoost && fData.boostCount > 0) {
			bAvg := Round(fData.boostSum / fData.boostCount, 1)
			avgStr := "avg " (SubStr(String(bAvg), -1) = ".0" ? Integer(bAvg) : bAvg) "x"
		} else if (fData.hasWind && fData.windCount > 0) {
			wAvg := Round(fData.windSum / fData.windCount, 1)
			avgStr := "avg " (SubStr(String(wAvg), -1) = ".0" ? Integer(wAvg) : wAvg) "x"
		}
		if (avgStr != "") {
			Gdip_TextToGraphics(pGraphic, avgStr, "s10 Center Bold cFFAAAAAA x" rect.x " y" avgY, "Segoe UI", iconColW)
		}

		fIcon := this.GetFieldIcon(fieldName)
		if (fIcon) {
			Gdip_DrawImage(pGraphic, fIcon, iconX, iconY, iconSize, iconSize)
		} else {
			if (bm.Has("stat_icon", "warning"))
				Gdip_DrawImage(pGraphic, bm["stat_icon", "warning"], iconX, iconY, iconSize, iconSize)
			buffText := StrReplace(fieldName, "_", " ")
			Gdip_TextToGraphics(pGraphic, buffText, "s11 Center Bold cFFFFFFFF x" rect.x " y" (iconY + (iconSize / 2) - 10), "Segoe UI", iconColW)
		}

		peakStr := ""
		if (fData.hasBoost) {
			bPeak := fData.boostPeak > 0 ? fData.boostPeak : 4
			peakStr := "x0 - " bPeak
		} else if (fData.hasWind) {
			wPeak := fData.windPeak > 0 ? fData.windPeak : 15
			peakStr := "x0 - " wPeak
		}
		if (peakStr != "") {
			Gdip_TextToGraphics(pGraphic, peakStr, "s13 Center Bold cFF888888 x" rect.x " y" peakY, "Segoe UI", iconColW)
		}

		boostBuff := "boost_" fieldName
		windBuff := "wind_" fieldName
		altBoostBuff := "boost_" StrReplace(fieldName, "_", "")
		altWindBuff := "wind_" StrReplace(fieldName, "_", "")

		if (fData.hasBoost && fData.hasWind) {
			boostH := 44
			windH := 18
			gapBetween := 6
			totalGraphH := boostH + gapBetween + windH
			graphStartY := rect.y + (rect.h / 2) - (totalGraphH / 2)
			boostY := graphStartY
			windY := boostY + boostH + gapBetween
			scaleVal := 4

			pPenGrid := Gdip_CreatePen(0x30FFFFFF, 1)
			Gdip_DrawLine(pGraphic, pPenGrid, graphX, boostY, graphX + graphW, boostY)
			Gdip_DeletePen(pPenGrid)

			boostColor := this.buff_colors.Has(boostBuff) ? this.buff_colors[boostBuff] : (this.buff_colors.Has(altBoostBuff) ? this.buff_colors[altBoostBuff] : 0xFFD3C056)
			transColor := (boostColor & 0x00FFFFFF) | 0x60000000
			bBrush := Gdip_CreateLinearGrBrushFromRect(graphX, boostY, graphW, boostH, transColor, 0x00000000)
			bPen := Gdip_CreatePen(boostColor, 2)

			loop logCount - 1 {
				idx := A_Index + 1
				prevSnap := this.logs[idx - 1]
				currSnap := this.logs[idx]

				x1 := graphX + ((idx - 2) * segmentW)
				x2 := graphX + ((idx - 1) * segmentW)

				v1 := prevSnap["buffs"].Has(boostBuff) ? prevSnap["buffs"][boostBuff] : (prevSnap["buffs"].Has(altBoostBuff) ? prevSnap["buffs"][altBoostBuff] : 0)
				v2 := currSnap["buffs"].Has(boostBuff) ? currSnap["buffs"][boostBuff] : (currSnap["buffs"].Has(altBoostBuff) ? currSnap["buffs"][altBoostBuff] : 0)
				if (v1 < 0)
					v1 := 0
				if (v1 > scaleVal)
					v1 := scaleVal
				if (v2 < 0)
					v2 := 0
				if (v2 > scaleVal)
					v2 := scaleVal

				y1 := boostY + boostH - ((v1 / scaleVal) * boostH)
				y2 := boostY + boostH - ((v2 / scaleVal) * boostH)

				pts := [[x1, y1], [x2, y2], [x2, boostY + boostH], [x1, boostY + boostH]]
				Gdip_FillPolygon(pGraphic, bBrush, pts)
				Gdip_DrawLine(pGraphic, bPen, x1, y1, x2, y2)
			}
			Gdip_DeleteBrush(bBrush)
			Gdip_DeletePen(bPen)

			windColor := this.buff_colors.Has(windBuff) ? this.buff_colors[windBuff] : (this.buff_colors.Has(altWindBuff) ? this.buff_colors[altWindBuff] : 0xFFC2CFD4)
			this.DrawWindTimelineBar(pGraphic, graphX, windY, graphW, windH, segmentW, windBuff, windColor, 10)

		} else if (fData.hasBoost) {
			boostH := 46
			boostY := rect.y + (rect.h / 2) - (boostH / 2)
			scaleVal := 4

			pPenGrid := Gdip_CreatePen(0x30FFFFFF, 1)
			Gdip_DrawLine(pGraphic, pPenGrid, graphX, boostY, graphX + graphW, boostY)
			Gdip_DeletePen(pPenGrid)

			boostColor := this.buff_colors.Has(boostBuff) ? this.buff_colors[boostBuff] : (this.buff_colors.Has(altBoostBuff) ? this.buff_colors[altBoostBuff] : 0xFFD3C056)
			transColor := (boostColor & 0x00FFFFFF) | 0x60000000
			bBrush := Gdip_CreateLinearGrBrushFromRect(graphX, boostY, graphW, boostH, transColor, 0x00000000)
			bPen := Gdip_CreatePen(boostColor, 2)

			loop logCount - 1 {
				idx := A_Index + 1
				prevSnap := this.logs[idx - 1]
				currSnap := this.logs[idx]

				x1 := graphX + ((idx - 2) * segmentW)
				x2 := graphX + ((idx - 1) * segmentW)

				v1 := prevSnap["buffs"].Has(boostBuff) ? prevSnap["buffs"][boostBuff] : (prevSnap["buffs"].Has(altBoostBuff) ? prevSnap["buffs"][altBoostBuff] : 0)
				v2 := currSnap["buffs"].Has(boostBuff) ? currSnap["buffs"][boostBuff] : (currSnap["buffs"].Has(altBoostBuff) ? currSnap["buffs"][altBoostBuff] : 0)
				if (v1 < 0)
					v1 := 0
				if (v1 > scaleVal)
					v1 := scaleVal
				if (v2 < 0)
					v2 := 0
				if (v2 > scaleVal)
					v2 := scaleVal

				y1 := boostY + boostH - ((v1 / scaleVal) * boostH)
				y2 := boostY + boostH - ((v2 / scaleVal) * boostH)

				pts := [[x1, y1], [x2, y2], [x2, boostY + boostH], [x1, boostY + boostH]]
				Gdip_FillPolygon(pGraphic, bBrush, pts)
				Gdip_DrawLine(pGraphic, bPen, x1, y1, x2, y2)
			}
			Gdip_DeleteBrush(bBrush)
			Gdip_DeletePen(bPen)

		} else if (fData.hasWind) {
			windH := 24
			windY := rect.y + (rect.h / 2) - (windH / 2)
			windColor := this.buff_colors.Has(windBuff) ? this.buff_colors[windBuff] : (this.buff_colors.Has(altWindBuff) ? this.buff_colors[altWindBuff] : 0xFFC2CFD4)
			this.DrawWindTimelineBar(pGraphic, graphX, windY, graphW, windH, segmentW, windBuff, windColor, 12)
		}
	}

	static DrawWindTimelineBar(pGraphic, graphX, barY, graphW, barH, segmentW, windBuff, windColor, fontSize := 10) {
		pBrush := Gdip_BrushCreateSolid(windColor)
		windEvents := []
		lastVal := 0
		isDrawing := false
		startX := 0
		altWind := "wind_" StrReplace(SubStr(windBuff, 6), "_", "")

		for index, snap in this.logs {
			val := snap["buffs"].Has(windBuff) ? snap["buffs"][windBuff] : (snap["buffs"].Has(altWind) ? snap["buffs"][altWind] : 0)
			currentX := graphX + ((index - 1) * segmentW)
			if (val) {
				if (!isDrawing) {
					isDrawing := true
					startX := currentX
					lastVal := val
					windEvents.Push({ x: currentX, val: val, changed: false })
				} else if (val != lastVal) {
					lastVal := val
					windEvents.Push({ x: currentX, val: val, changed: true })
				}
			} else {
				if (isDrawing) {
					isDrawing := false
					Gdip_FillRectangle(pGraphic, pBrush, startX, barY, currentX - startX, barH)
					lastVal := 0
				}
			}
		}
		if (isDrawing) {
			Gdip_FillRectangle(pGraphic, pBrush, startX, barY, (graphX + graphW) - startX, barH)
		}
		Gdip_DeleteBrush(pBrush)

		for ev in windEvents {
			if (ev.changed) {
				pPenDiv := Gdip_CreatePen(0x80000000, 2)
				Gdip_DrawLine(pGraphic, pPenDiv, ev.x, barY, ev.x, barY + barH)
				Gdip_DeletePen(pPenDiv)
			}
			textStr := "x" ev.val
			textX := ev.x + 3
			textY := barY + (barH / 2) - (fontSize - 2)
			Gdip_TextToGraphics(pGraphic, textStr, "s" fontSize " Left Bold cFF000000 x" (textX + 1) " y" (textY + 1), "Segoe UI", 50)
			Gdip_TextToGraphics(pGraphic, textStr, "s" fontSize " Left Bold cFF000000 x" (textX - 1) " y" (textY - 1), "Segoe UI", 50)
			Gdip_TextToGraphics(pGraphic, textStr, "s" fontSize " Left Bold cFF000000 x" (textX + 1) " y" (textY - 1), "Segoe UI", 50)
			Gdip_TextToGraphics(pGraphic, textStr, "s" fontSize " Left Bold cFF000000 x" (textX - 1) " y" (textY + 1), "Segoe UI", 50)
			Gdip_TextToGraphics(pGraphic, textStr, "s" fontSize " Left Bold cFFFFFFFF x" textX " y" textY, "Segoe UI", 50)
		}
	}

	static DrawMidGraph(pGraphic, rect, groupName, groupBuffs) {
		iconColW := 90
		totalOffset := 120

		actualPeak := this.GetGroupPeak(groupBuffs)

		scaleVal := actualPeak
		if (scaleVal < 1)
			scaleVal := 1

		fullMaxH := 110
		desiredH := scaleVal * (fullMaxH / 10)
		if (desiredH > fullMaxH)
			desiredH := fullMaxH

		buffAvgs := this.GetGroupBuffAverages(groupBuffs)
		avgCount := buffAvgs.Length

		iconSize := Min(50, Max(36, desiredH - 6))
		iconX := rect.x + (iconColW / 2) - (iconSize / 2)

		avgH := (avgCount > 1) ? 26 : (avgCount == 1 ? 14 : 0)
		gap1 := 5
		gap2 := 5
		peakH := 16
		totalBlockH := avgH + gap1 + iconSize + gap2 + peakH

		blockStartY := rect.y + (rect.h / 2) - (totalBlockH / 2)
		avgY := blockStartY
		iconY := avgY + avgH + gap1
		peakY := iconY + iconSize + gap2

		if (avgCount == 1) {
			avgStr := "avg " buffAvgs[1].str
			Gdip_TextToGraphics(pGraphic, avgStr, "s10 Center Bold cFFAAAAAA x" rect.x " y" avgY, "Segoe UI", iconColW)
		} else if (avgCount > 1) {
			Gdip_TextToGraphics(pGraphic, "avg", "s9 Center Bold cFFAAAAAA x" rect.x " y" avgY, "Segoe UI", iconColW)
			valY := avgY + 12
			fSize := (avgCount >= 3) ? 9 : 10

			commaRc := Gdip_TextToGraphics(pGraphic, ", ", "s" fSize " Bold NoWrap", "Segoe UI", 500, 50, 1)
			wComma := Float(StrSplit(commaRc, "|")[3])

			totalW := 0
			for idx, bInfo in buffAvgs {
				bRc := Gdip_TextToGraphics(pGraphic, bInfo.str, "s" fSize " Bold NoWrap", "Segoe UI", 500, 50, 1)
				bInfo.w := Float(StrSplit(bRc, "|")[3])
				totalW += bInfo.w + (idx < avgCount ? wComma : 0)
			}

			currX := rect.x + (iconColW - totalW) / 2
			for idx, bInfo in buffAvgs {
				cStr := Format("c{:08X}", bInfo.color)
				Gdip_TextToGraphics(pGraphic, bInfo.str, "s" fSize " Left Bold " cStr " NoWrap x" currX " y" valY, "Segoe UI", 200, 20)
				currX += bInfo.w
				if (idx < avgCount) {
					Gdip_TextToGraphics(pGraphic, ", ", "s" fSize " Left Bold cFFAAAAAA NoWrap x" currX " y" valY, "Segoe UI", 200, 20)
					currX += wComma
				}
			}
		}

		subIcons := []
		for bName in this.preferred_order {
			if (groupBuffs.Has(bName)) {
				bIcon := 0
				if (bm.Has("stat_icon", bName) && bm["stat_icon", bName] > 0)
					bIcon := bm["stat_icon", bName]
				else if (bm.Has("icon", bName) && bm["icon", bName] > 0)
					bIcon := bm["icon", bName]
				if (bIcon)
					subIcons.Push(bIcon)
			}
		}

		if (subIcons.Length >= 2) {
			subSize := Min(34, iconSize - 4)
			gap := 4
			totalW := (subIcons.Length * subSize) + ((subIcons.Length - 1) * gap)
			subStartX := rect.x + (iconColW - totalW) / 2
			subY := iconY + (iconSize - subSize) / 2
			for i, sIcon in subIcons {
				Gdip_DrawImage(pGraphic, sIcon, subStartX + ((i - 1) * (subSize + gap)), subY, subSize, subSize)
			}
		} else {
			midIcon := 0
			if (subIcons.Length == 1)
				midIcon := subIcons[1]
			else if (bm.Has("stat_icon", groupName) && bm["stat_icon", groupName] > 0)
				midIcon := bm["stat_icon", groupName]
			else if (bm.Has("icon", groupName) && bm["icon", groupName] > 0)
				midIcon := bm["icon", groupName]
			else if (fIcon := this.GetFieldIcon(groupName))
				midIcon := fIcon
			else if (InStr(groupName, "tide") && bm.Has("stat_icon", "tide_blessing") && bm["stat_icon", "tide_blessing"] > 0)
				midIcon := bm["stat_icon", "tide_blessing"]

			if (midIcon) {
				Gdip_DrawImage(pGraphic, midIcon, iconX, iconY, iconSize, iconSize)
			} else {
				if (bm.Has("stat_icon", "warning")) {
					Gdip_DrawImage(pGraphic, bm["stat_icon", "warning"], iconX, iconY, iconSize, iconSize)
				}
				buffText := StrReplace(groupName, "_", " ")
				Gdip_TextToGraphics(pGraphic, buffText, "s11 Center Bold cFF000000 x" (rect.x + 1) " y" (iconY + (iconSize / 2) - 10), "Segoe UI", iconColW)
				Gdip_TextToGraphics(pGraphic, buffText, "s11 Center Bold cFF000000 x" (rect.x - 1) " y" (iconY + (iconSize / 2) - 12), "Segoe UI", iconColW)
				Gdip_TextToGraphics(pGraphic, buffText, "s11 Center Bold cFF000000 x" (rect.x + 1) " y" (iconY + (iconSize / 2) - 12), "Segoe UI", iconColW)
				Gdip_TextToGraphics(pGraphic, buffText, "s11 Center Bold cFF000000 x" (rect.x - 1) " y" (iconY + (iconSize / 2) - 10), "Segoe UI", iconColW)
				Gdip_TextToGraphics(pGraphic, buffText, "s11 Center Bold cFFFFFFFF x" rect.x " y" (iconY + (iconSize / 2) - 11), "Segoe UI", iconColW)
			}
		}

		Gdip_TextToGraphics(pGraphic, "x0 - " actualPeak, "s13 Center Bold cFF888888 x" rect.x " y" peakY, "Segoe UI", iconColW)

		centerY := rect.y + (rect.h / 2)
		innerRect := { x: rect.x + totalOffset, y: centerY - (desiredH / 2), w: rect.w - totalOffset - 20, h: desiredH }

		pPenGrid := Gdip_CreatePen(0x40FFFFFF, 1)
		Gdip_DrawLine(pGraphic, pPenGrid, innerRect.x, innerRect.y, innerRect.x + innerRect.w, innerRect.y)
		Gdip_DeletePen(pPenGrid)

		brushes := Map()
		pens := Map()
		for buffName, isActive in groupBuffs {
			colorHex := this.buff_colors.Has(buffName) ? this.buff_colors[buffName] : 0xFFFFFFFF
			transColor := (colorHex & 0x00FFFFFF) | 0x60000000
			brushes[buffName] := Gdip_CreateLinearGrBrushFromRect(innerRect.x, innerRect.y, innerRect.w, innerRect.h, transColor, 0x00000000)
			pens[buffName] := Gdip_CreatePen(colorHex, 2)
		}

		logCount := this.logs.Length
		segmentW := innerRect.w / (logCount - 1)

		loop logCount - 1 {
			idx := A_Index + 1
			prevSnap := this.logs[idx - 1]
			currSnap := this.logs[idx]

			x1 := innerRect.x + ((idx - 2) * segmentW)
			x2 := innerRect.x + ((idx - 1) * segmentW)

			segments := []
			for buffName, isActive in groupBuffs {
				v1 := prevSnap["buffs"].Has(buffName) ? prevSnap["buffs"][buffName] : 0
				v2 := currSnap["buffs"].Has(buffName) ? currSnap["buffs"][buffName] : 0
				if (v1 <= 0 && v2 <= 0)
					continue

				r1 := 0.0
				r2 := 0.0

				if (buffName == "tide_power") {
					if (v1 > 0 && v2 == 0 && currSnap["buffs"].Has("tide_surge") && currSnap["buffs"]["tide_surge"] > 0)
						continue
					r1 := (v1 < 0) ? 0 : ((v1 > scaleVal) ? 1.0 : (v1 / scaleVal))
					r2 := (v2 < 0) ? 0 : ((v2 > scaleVal) ? 1.0 : (v2 / scaleVal))
				} else if (buffName == "tide_surge") {
					if (v1 == 0 && v2 > 0 && prevSnap["buffs"].Has("tide_power") && prevSnap["buffs"]["tide_power"] > 0)
						r1 := 1.0
					else
						r1 := (v1 < 0) ? 0 : ((v1 > 100) ? 1.0 : (v1 / 100.0))
					r2 := (v2 < 0) ? 0 : ((v2 > 100) ? 1.0 : (v2 / 100.0))
				} else {
					r1 := (v1 < 0) ? 0 : ((v1 > scaleVal) ? 1.0 : (v1 / scaleVal))
					r2 := (v2 < 0) ? 0 : ((v2 > scaleVal) ? 1.0 : (v2 / scaleVal))
				}

				y1 := innerRect.y + innerRect.h - (r1 * innerRect.h)
				y2 := innerRect.y + innerRect.h - (r2 * innerRect.h)

				segments.Push({ name: buffName, y1: y1, y2: y2, avg: (r1 + r2) / 2, v1: v1, v2: v2 })
			}

			sortedSegments := []
			for i, seg in segments {
				inserted := false
				for j, s in sortedSegments {
					if (seg.avg > s.avg) {
						sortedSegments.InsertAt(j, seg)
						inserted := true
						break
					}
				}
				if (!inserted)
					sortedSegments.Push(seg)
			}

			for i, seg in sortedSegments {
				pts := [[x1, seg.y1], [x2, seg.y2], [x2, innerRect.y + innerRect.h], [x1, innerRect.y + innerRect.h]]
				Gdip_FillPolygon(pGraphic, brushes[seg.name], pts)
				Gdip_DrawLine(pGraphic, pens[seg.name], x1, seg.y1, x2, seg.y2)
			}
		}

		for buffName, b in brushes
			Gdip_DeleteBrush(b)
		for buffName, p in pens
			Gdip_DeletePen(p)
	}

	static DrawBottomGraph(pGraphic, rect, orderedBuffs) {
		if (this.logs.Length < 2)
			return

		onOffCount := orderedBuffs.Length
		if (onOffCount = 0)
			return

		rowHeight := 40
		iconColW := 90
		totalOffset := 120

		logCount := this.logs.Length
		graphW := rect.w - totalOffset - 20
		segmentW := (rect.w - totalOffset) / (logCount - 1)

		rowY := rect.y + 40
		for index, buffName in orderedBuffs {
			if (SubStr(buffName, 1, 3) == "---") {
				rowY += 15
				continue
			}

			drawH := rowHeight - 4

			iconSize := Min(56, rowHeight - 4)
			iconX := rect.x + (iconColW / 2) - (iconSize / 2)
			iconY := rowY + (rowHeight / 2) - (iconSize / 2)

			drawIcon := 0
			if (buffName == "bear_morph") {
				latestTypes := []
				for index, snap in this.logs {
					if (snap["buffs"].Has("bear_morph_types") && snap["buffs"]["bear_morph_types"].Length > 0)
						latestTypes := snap["buffs"]["bear_morph_types"]
				}
				bType := (latestTypes.Length > 0) ? latestTypes[1] : "brown"
				bearKey := InStr(bType, "_bear") ? bType : (bType "_bear")
				if (bm.Has("buff_icons", bearKey) && bm["buff_icons", bearKey] > 0) {
					drawIcon := bm["buff_icons", bearKey]
				} else if (bm.Has("buff_icons", "brown_bear") && bm["buff_icons", "brown_bear"] > 0) {
					drawIcon := bm["buff_icons", "brown_bear"]
				} else if (latestTypes.Length > 0 && bm.Has("stat_icon", "bear_morph") && bm["stat_icon"]["bear_morph"].Has(latestTypes[1])) {
					drawIcon := bm["stat_icon"]["bear_morph"][latestTypes[1]]
				} else if (bm.Has("stat_icon", "bear_morph") && bm["stat_icon"]["bear_morph"].Has("brown")) {
					drawIcon := bm["stat_icon"]["bear_morph"]["brown"]
				}
			} else {
				canon := (buffName == "scorching_star" || buffName == "scorch") ? "scorch_star" : (buffName == "shower") ? "star_shower" : (buffName == "popstar") ? "pop_star" : (buffName == "gummystar") ? "gummy_star" : (buffName == "supersmoothie") ? "super_smoothie" : (buffName == "coconut_haste") ? "coconut_haste_surge" : buffName
				if (buffName == "guiding_star_field" && bm.Has("buff_icons", buffName) && bm["buff_icons", buffName] > 0) {
					drawIcon := bm["buff_icons", buffName]
				} else if (bm.Has("stat_icon", canon) && bm["stat_icon", canon] > 0) {
					drawIcon := bm["stat_icon", canon]
				} else if (bm.Has("stat_icon", buffName) && bm["stat_icon", buffName] > 0) {
					drawIcon := bm["stat_icon", buffName]
				} else if (bm.Has("icon", canon) && bm["icon", canon] > 0) {
					drawIcon := bm["icon", canon]
				} else if (bm.Has("icon", buffName) && bm["icon", buffName] > 0) {
					drawIcon := bm["icon", buffName]
				} else if (fIcon := this.GetFieldIcon(buffName)) {
					drawIcon := fIcon
				}
			}

			if (drawIcon) {
				Gdip_DrawImage(pGraphic, drawIcon, iconX, iconY, iconSize, iconSize)
			} else {
				if (bm.Has("stat_icon", "warning")) {
					Gdip_DrawImage(pGraphic, bm["stat_icon", "warning"], iconX, iconY, iconSize, iconSize)
				}
				buffText := StrReplace(buffName, "_", " ")
				Gdip_TextToGraphics(pGraphic, buffText, "s11 Center Bold cFF000000 x" (rect.x + 1) " y" (iconY + (iconSize / 2) - 10), "Segoe UI", iconColW)
				Gdip_TextToGraphics(pGraphic, buffText, "s11 Center Bold cFF000000 x" (rect.x - 1) " y" (iconY + (iconSize / 2) - 12), "Segoe UI", iconColW)
				Gdip_TextToGraphics(pGraphic, buffText, "s11 Center Bold cFF000000 x" (rect.x + 1) " y" (iconY + (iconSize / 2) - 12), "Segoe UI", iconColW)
				Gdip_TextToGraphics(pGraphic, buffText, "s11 Center Bold cFF000000 x" (rect.x - 1) " y" (iconY + (iconSize / 2) - 10), "Segoe UI", iconColW)
				Gdip_TextToGraphics(pGraphic, buffText, "s11 Center Bold cFFFFFFFF x" rect.x " y" (iconY + (iconSize / 2) - 11), "Segoe UI", iconColW)
			}

			isDrawing := false
			startX := 0
			lastTypeStr := ""
			lastTypeArr := []

			if (buffName == "bear_morph") {
				for index, snap in this.logs {
					val := snap["buffs"].Has(buffName) ? snap["buffs"][buffName] : 0
					currentX := rect.x + totalOffset + ((index - 1) * segmentW)

					bTypes := []
					if (snap["buffs"].Has("bear_morph_types"))
						bTypes := snap["buffs"]["bear_morph_types"]
					else if (snap["buffs"].Has("bear_morph_type"))
						bTypes := [snap["buffs"]["bear_morph_type"]]
					else
						bTypes := ["brown"]

					bTypeStr := ""
					for _, b in bTypes
						bTypeStr .= b ","

					if (val) {
						if (!isDrawing) {
							isDrawing := true
							startX := currentX
							lastTypeStr := bTypeStr
							lastTypeArr := bTypes
						} else if (bTypeStr != lastTypeStr) {
							hSplit := drawH / lastTypeArr.Length
							for i, bear in lastTypeArr {
								cHex := this.bear_colors.Has(bear) ? this.bear_colors[bear] : 0xFFB26F3E
								pB := Gdip_BrushCreateSolid(cHex)
								Gdip_FillRectangle(pGraphic, pB, startX, rowY + ((i - 1) * hSplit), currentX - startX, hSplit)
								Gdip_DeleteBrush(pB)
							}
							startX := currentX
							lastTypeStr := bTypeStr
							lastTypeArr := bTypes
						}
					} else {
						if (isDrawing) {
							isDrawing := false
							hSplit := drawH / lastTypeArr.Length
							for i, bear in lastTypeArr {
								cHex := this.bear_colors.Has(bear) ? this.bear_colors[bear] : 0xFFB26F3E
								pB := Gdip_BrushCreateSolid(cHex)
								Gdip_FillRectangle(pGraphic, pB, startX, rowY + ((i - 1) * hSplit), currentX - startX, hSplit)
								Gdip_DeleteBrush(pB)
							}
						}
					}
				}
				if (isDrawing) {
					hSplit := drawH / lastTypeArr.Length
					for i, bear in lastTypeArr {
						cHex := this.bear_colors.Has(bear) ? this.bear_colors[bear] : 0xFFB26F3E
						pB := Gdip_BrushCreateSolid(cHex)
						Gdip_FillRectangle(pGraphic, pB, startX, rowY + ((i - 1) * hSplit), (rect.x + totalOffset + graphW) - startX, hSplit)
						Gdip_DeleteBrush(pB)
					}
				}
			} else if (SubStr(buffName, 1, 5) = "wind_") {
				colorHex := this.buff_colors.Has(buffName) ? this.buff_colors[buffName] : 0xFFC2CFD4
				pBrush := Gdip_BrushCreateSolid(colorHex)
				windEvents := []
				lastVal := 0

				for index, snap in this.logs {
					val := snap["buffs"].Has(buffName) ? snap["buffs"][buffName] : 0
					currentX := rect.x + totalOffset + ((index - 1) * segmentW)
					if (val) {
						if (!isDrawing) {
							isDrawing := true
							startX := currentX
							lastVal := val
							windEvents.Push({ x: currentX, val: val, changed: false })
						} else if (val != lastVal) {
							lastVal := val
							windEvents.Push({ x: currentX, val: val, changed: true })
						}
					} else {
						if (isDrawing) {
							isDrawing := false
							Gdip_FillRectangle(pGraphic, pBrush, startX, rowY, currentX - startX, drawH)
							lastVal := 0
						}
					}
				}
				if (isDrawing) {
					Gdip_FillRectangle(pGraphic, pBrush, startX, rowY, (rect.x + totalOffset + graphW) - startX, drawH)
				}
				Gdip_DeleteBrush(pBrush)

				for ev in windEvents {
					if (ev.changed) {
						pPenDiv := Gdip_CreatePen(0x80000000, 2)
						Gdip_DrawLine(pGraphic, pPenDiv, ev.x, rowY, ev.x, rowY + drawH)
						Gdip_DeletePen(pPenDiv)
					}
					textStr := "x" ev.val
					textX := ev.x + 4
					textY := rowY + (drawH / 2) - 10
					Gdip_TextToGraphics(pGraphic, textStr, "s13 Left Bold cFF000000 x" (textX + 1) " y" (textY + 1), "Segoe UI", 60)
					Gdip_TextToGraphics(pGraphic, textStr, "s13 Left Bold cFF000000 x" (textX - 1) " y" (textY - 1), "Segoe UI", 60)
					Gdip_TextToGraphics(pGraphic, textStr, "s13 Left Bold cFF000000 x" (textX + 1) " y" (textY - 1), "Segoe UI", 60)
					Gdip_TextToGraphics(pGraphic, textStr, "s13 Left Bold cFF000000 x" (textX - 1) " y" (textY + 1), "Segoe UI", 60)
					Gdip_TextToGraphics(pGraphic, textStr, "s13 Left Bold cFFFFFFFF x" textX " y" textY, "Segoe UI", 60)
				}
			} else {
				colorHex := this.buff_colors.Has(buffName) ? this.buff_colors[buffName] : 0xFFFFFFFF
				pBrush := Gdip_BrushCreateSolid(colorHex)
				for index, snap in this.logs {
					val := snap["buffs"].Has(buffName) ? snap["buffs"][buffName] : 0
					currentX := rect.x + totalOffset + ((index - 1) * segmentW)
					if (val) {
						if (!isDrawing) {
							isDrawing := true
							startX := currentX
						}
					} else {
						if (isDrawing) {
							isDrawing := false
							Gdip_FillRectangle(pGraphic, pBrush, startX, rowY, currentX - startX, drawH)
						}
					}
				}
				if (isDrawing) {
					Gdip_FillRectangle(pGraphic, pBrush, startX, rowY, (rect.x + totalOffset + graphW) - startX, drawH)
				}
				Gdip_DeleteBrush(pBrush)
			}
			rowY += rowHeight
		}
	}

	static DrawRightPanel(pGraphic, rect) {
		if (this.logs.Length = 0)
			return

		lastSnap := this.logs[this.logs.Length]

		pBrushBg := Gdip_BrushCreateSolid(0xFF161616)
		Gdip_FillRoundedRectangle(pGraphic, pBrushBg, rect.x, rect.y, rect.w, rect.h, 20)
		Gdip_DeleteBrush(pBrushBg)

		Gdip_TextToGraphics(pGraphic, "Current Stats", "s32 Center Bold cFFFFFFFF x" rect.x " y" rect.y + 20, "Segoe UI", rect.w)

		currentY := rect.y + 80
		iconSize := 64
		padding := 20

		currentY += this.DrawSessionBlock(pGraphic, rect, currentY)
		pPenLineSession := Gdip_CreatePen(0xFF555555, 2)
		Gdip_DrawLine(pGraphic, pPenLineSession, rect.x + 20, currentY, rect.x + rect.w - 20, currentY)
		Gdip_DeletePen(pPenLineSession)
		currentY += 20

		Gdip_TextToGraphics(pGraphic, "STATIC BUFFS", "s24 Center Bold cFFAAAAAA x" rect.x " y" currentY, "Segoe UI", rect.w)
		currentY += 50

		iconW := 83
		spacing := 18
		maxPerRow := 4

		activeStaticBuffs := []
		seenStatic := Map()
		for _, snap in this.logs {
			if (snap.Has("buffs") && IsObject(snap["buffs"])) {
				for buffName, val in snap["buffs"] {
					if (!val || !this.wall_buffs.Has(buffName) || seenStatic.Has(buffName))
						continue
					if (buffName ~= "comforting|motivating|satisfying|refreshing|invigorating")
						continue
					seenStatic[buffName] := true
					activeStaticBuffs.Push(buffName)
				}
			}
		}

		totalItems := activeStaticBuffs.Length
		if (totalItems > 0) {
			rowIndex := 0
			while ((rowIndex * maxPerRow) < totalItems) {
				itemsInRow := Min(maxPerRow, totalItems - (rowIndex * maxPerRow))
				rowWidth := (itemsInRow * iconW) + ((itemsInRow - 1) * spacing)
				startX := rect.x + (rect.w / 2) - (rowWidth / 2)
				gridX := startX

				loop itemsInRow {
					itemIdx := (rowIndex * maxPerRow) + A_Index
					buffName := activeStaticBuffs[itemIdx]
					peakVal := 0
					valCounts := Map()
					for index, snap in this.logs {
						v := snap["buffs"].Has(buffName) ? snap["buffs"][buffName] : 0
						if (v > 0)
							valCounts[v] := (valCounts.Has(v) ? valCounts[v] : 0) + 1
					}
					for v, count in valCounts {
						if ((count >= 2 || this.logs.Length <= 3) && v > peakVal)
							peakVal := v
					}
					textStr := ""
					if (buffName == "polar_power" && (peakVal == 1 || peakVal >= 9999))
						textStr := ">= 10k"
					else if (this.isDigit(buffName))
						textStr := "x" (IsFloat(peakVal) ? Round(peakVal, 2) : peakVal)
					else if (!this.IsOnOff(buffName))
						textStr := (IsFloat(peakVal) ? Round(peakVal, 2) : peakVal) "%"

					rIcon := 0
					canon := (buffName == "scorching_star" || buffName == "scorch") ? "scorch_star" : (buffName == "shower") ? "star_shower" : (buffName == "popstar") ? "pop_star" : (buffName == "gummystar") ? "gummy_star" : (buffName == "supersmoothie") ? "super_smoothie" : (buffName == "coconut_haste") ? "coconut_haste_surge" : buffName
					if (bm.Has("stat_icon", canon) && bm["stat_icon", canon] > 0) {
						rIcon := bm["stat_icon", canon]
					} else if (bm.Has("stat_icon", buffName) && bm["stat_icon", buffName] > 0) {
						rIcon := bm["stat_icon", buffName]
					} else if (bm.Has("icon", canon) && bm["icon", canon] > 0) {
						rIcon := bm["icon", canon]
					} else if (bm.Has("icon", buffName) && bm["icon", buffName] > 0) {
						rIcon := bm["icon", buffName]
					} else if (fIcon := this.GetFieldIcon(buffName)) {
						rIcon := fIcon
					}

					if (rIcon) {
						Gdip_DrawImage(pGraphic, rIcon, gridX, currentY, iconW, iconW)
					} else {
						if (bm.Has("stat_icon", "warning")) {
							Gdip_DrawImage(pGraphic, bm["stat_icon", "warning"], gridX, currentY, iconW, iconW)
						}
						buffText := StrReplace(buffName, "_", " ")
						Gdip_TextToGraphics(pGraphic, buffText, "s11 Center Bold cFF000000 x" (gridX - 9) " y" (currentY + (iconW / 2) - 12), "Segoe UI", iconW + 20)
						Gdip_TextToGraphics(pGraphic, buffText, "s11 Center Bold cFF000000 x" (gridX - 11) " y" (currentY + (iconW / 2) - 14), "Segoe UI", iconW + 20)
						Gdip_TextToGraphics(pGraphic, buffText, "s11 Center Bold cFF000000 x" (gridX - 9) " y" (currentY + (iconW / 2) - 14), "Segoe UI", iconW + 20)
						Gdip_TextToGraphics(pGraphic, buffText, "s11 Center Bold cFF000000 x" (gridX - 11) " y" (currentY + (iconW / 2) - 12), "Segoe UI", iconW + 20)
						Gdip_TextToGraphics(pGraphic, buffText, "s11 Center Bold cFFFFFFFF x" (gridX - 10) " y" (currentY + (iconW / 2) - 13), "Segoe UI", iconW + 20)
					}

					if (textStr != "") {
						fSize := (StrLen(textStr) >= 6) ? 16 : 18
						Gdip_TextToGraphics(pGraphic, textStr, "s" fSize " Center Bold cFFFFFFFF x" (gridX - 10) " y" (currentY + iconW + 4), "Segoe UI", iconW + 20)
					}
					gridX += iconW + spacing
				}
				currentY += iconW + 40
				rowIndex++
			}
		}

		currentY += 15
		pPenLine3 := Gdip_CreatePen(0xFF555555, 2)
		Gdip_DrawLine(pGraphic, pPenLine3, rect.x + 20, currentY, rect.x + rect.w - 20, currentY)
		Gdip_DeletePen(pPenLine3)
		currentY += 20

		Gdip_TextToGraphics(pGraphic, "NECTARS", "s24 Center Bold cFFAAAAAA x" rect.x " y" currentY, "Segoe UI", rect.w)
		currentY += 60
		currentY += this.DrawNectarRings(pGraphic, rect, currentY)

		currentY += 20
		pPenLine4 := Gdip_CreatePen(0xFF555555, 2)
		Gdip_DrawLine(pGraphic, pPenLine4, rect.x + 20, currentY, rect.x + rect.w - 20, currentY)
		Gdip_DeletePen(pPenLine4)
		currentY += 30

		if (this.HasOwnProp("realTime") && this.realTime != "")
			timeRef := this.realTime
		else
			timeRef := A_Now

		format_str := this.get_monitor_setting("date_format", "MMM d, yyyy")
		dateStr := FormatTime(A_Now, format_str)
		ocrStatus := this.ocr_enabled ? "Enabled (" this.ocr_language ")" : "Disabled"
		ver := "v" this.version

		Gdip_TextToGraphics(pGraphic, "StatMonitor - Kairos " ver, "s23 Bold cffdbb35d x" (rect.x + 20) " y" currentY, "Segoe UI", rect.w - 40)
		currentY += 40

		if (this.use_12h_format) {
			tzAbbr := this.GetTimeZoneAbbr()
			utcOffset := this.GetUTCOffset()

			startTime12 := FormatTime(timeRef, "hh:mm tt")
			endTime12 := FormatTime(A_Now, "hh:mm tt")
			if (tzAbbr != "") {
				endTime12 .= " (" tzAbbr ")"
			}

			startTime24 := FormatTime(timeRef, "HH:mm")
			endTime24 := FormatTime(A_Now, "HH:mm")

			currentX := rect.x + 20
			Gdip_TextToGraphics(pGraphic, "(" dateStr ")", "s23 Bold cffc540c5 x" (currentX) " y" currentY, "Segoe UI", rect.w - 40)
			currentY += 30

			currentX := rect.x + 20
			startW := StrSplit(Gdip_TextToGraphics(pGraphic, startTime12, "s23 Bold cff5d70db x" (currentX) " y" currentY, "Segoe UI", rect.w - 40), "|")[3], currentX += startW
			arrowW := StrSplit(Gdip_TextToGraphics(pGraphic, " -> ", "s23 Bold cffc7c7c7 x" (currentX) " y" currentY, "Segoe UI", rect.w - 40), "|")[3], currentX += arrowW
			Gdip_TextToGraphics(pGraphic, endTime12, "s23 Bold cff4f52e2 x" (currentX) " y" currentY, "Segoe UI", rect.w - 40 - startW - arrowW)
			currentY += 30

			currentX := rect.x + 20
			startW24 := StrSplit(Gdip_TextToGraphics(pGraphic, startTime24, "s16 Bold cff5d70db x" (currentX) " y" currentY, "Segoe UI", rect.w - 40), "|")[3], currentX += startW24
			arrowW24 := StrSplit(Gdip_TextToGraphics(pGraphic, " -> ", "s16 Bold cffc7c7c7 x" (currentX) " y" currentY, "Segoe UI", rect.w - 40), "|")[3], currentX += arrowW24
			endW24 := StrSplit(Gdip_TextToGraphics(pGraphic, endTime24, "s16 Bold cff4f52e2 x" (currentX) " y" currentY, "Segoe UI", rect.w - 40 - startW24 - arrowW24), "|")[3], currentX += endW24
			Gdip_TextToGraphics(pGraphic, " (" utcOffset ")", "s16 Bold cffc7c7c7 x" (currentX) " y" currentY, "Segoe UI", rect.w - 40)
		} else {
			startTime := FormatTime(timeRef, "HH:mm:ss")
			endTime := FormatTime(A_Now, "HH:mm:ss")

			currentX := rect.x + 20
			Gdip_TextToGraphics(pGraphic, "(" dateStr ")", "s23 Bold cffc540c5 x" (currentX) " y" currentY, "Segoe UI", rect.w - 40)
			currentY += 30

			currentX := rect.x + 20
			startW := StrSplit(Gdip_TextToGraphics(pGraphic, startTime, "s23 Bold cff5d70db x" (currentX) " y" currentY, "Segoe UI", rect.w - 40), "|")[3], currentX += startW
			arrowW := StrSplit(Gdip_TextToGraphics(pGraphic, "->", "s23 Bold cffc7c7c7 x" (currentX) " y" currentY, "Segoe UI", rect.w - 40), "|")[3], currentX += arrowW
			endW := StrSplit(Gdip_TextToGraphics(pGraphic, endTime, "s23 Bold cff4f52e2 x" (currentX) " y" currentY, "Segoe UI", rect.w - 40 - startW - arrowW), "|")[3], currentX += endW
		}

		currentY += 30
		col := this.ocr_enabled ? "cff44e4c1" : "cffaf2626"
		Gdip_TextToGraphics(pGraphic, "OCR: ", "s23 Bold cff943eb9 x" (rect.x + 20) " y" currentY, "Segoe UI", rect.w - 40)
		Gdip_TextToGraphics(pGraphic, ocrStatus, "s23 Bold " col " x" (rect.x + 85) " y" currentY, "Segoe UI", rect.w - 120)
		currentY += 30
		Gdip_TextToGraphics(pGraphic, "WIN VER: " this.os_ver, "s23 Bold cff5e5e5e x" (rect.x + 20) " y" currentY, "Segoe UI", rect.w - 40)
		currentY += 30
		if (bm.Has("stat_icon", "watermark") && bm["stat_icon", "watermark"]) {
			Gdip_GetImageDimensions(bm["stat_icon", "watermark"], &imgW, &imgH)
			if (imgW > 0 && imgH > 0) {
				scaleFactor := Max(400 // imgW, 400 // imgH)
				Gdip_DrawImage(pGraphic, bm["stat_icon", "watermark"], rect.x + (rect.w / 2) - 200, currentY, imgW * scaleFactor, imgH * scaleFactor // 2)
			}
		}
	}

	static DrawNectarRings(pGraphic, rect, startY) {
		static nectars := ["comforting", "motivating", "satisfying", "refreshing", "invigorating"]
		static colors := Map(
			"comforting", 0xFF7E9EB3,
			"motivating", 0xFF937DB3,
			"satisfying", 0xFFB398A7,
			"refreshing", 0xFF78B375,
			"invigorating", 0xFFB35951
		)
		ringSize := 65
		penWidth := 9
		ringY := startY

		totalRingsWidth := 5 * ringSize
		remainingSpace := rect.w - totalRingsWidth
		spacing := remainingSpace / 6

		for index, nectar in nectars {
			peakVal := 0
			valCounts := Map()
			for i, snap in this.logs {
				v := snap["buffs"].Has(nectar) ? snap["buffs"][nectar] : 0
				if (v > 0)
					valCounts[v] := (valCounts.Has(v) ? valCounts[v] : 0) + 1
			}
			for v, count in valCounts {
				if ((count >= 2 || this.logs.Length <= 3) && v > peakVal)
					peakVal := v
			}
			val := peakVal
			hex := colors[nectar]
			trans := (hex & 0x00FFFFFF) | 0x40000000

			ringX := rect.x + (spacing * index) + (ringSize * (index - 1))

			pPenBg := Gdip_CreatePen(trans, penWidth)
			Gdip_DrawArc(pGraphic, pPenBg, ringX, ringY, ringSize, ringSize, 0, 360)
			Gdip_DeletePen(pPenBg)

			if (val > 0) {
				pPenVal := Gdip_CreatePen(hex, penWidth)
				sweepAngle := (val / 100) * 360
				Gdip_DrawArc(pGraphic, pPenVal, ringX, ringY, ringSize, ringSize, -90, sweepAngle)
				Gdip_DeletePen(pPenVal)
			}

			iconSize := 36
			iconX := ringX + (ringSize - iconSize) // 2
			iconY := ringY + (ringSize - iconSize) // 2
			if (bm.Has("stat_icon", nectar) && bm["stat_icon", nectar] > 0) {
				Gdip_DrawImage(pGraphic, bm["stat_icon", nectar], iconX, iconY, iconSize, iconSize)
			}

			Gdip_TextToGraphics(pGraphic, val "%", "s15 Center Bold cFFFFFFFF x" ringX " y" (ringY + ringSize + 6), "Segoe UI", ringSize)
		}
		return ringSize + 35
	}

	static DrawSessionBlock(pGraphic, rect, startY) {
		lastSnap := this.logs[this.logs.Length]
		currentHoney := lastSnap["honey"]

		startHoney := (this.HasOwnProp("sessionStartHoney") && this.sessionStartHoney > 0) ? this.sessionStartHoney : this.logs[1]["honey"]
		offset := lastSnap.Has("offset") ? lastSnap["offset"] : 0
		sessionHoney := (currentHoney + offset) - startHoney
		if (sessionHoney < 0)
			sessionHoney := 0

		if (this.HasOwnProp("realTime") && this.realTime != "") {
			elapseSecs := DateDiff(A_Now, this.realTime, "Seconds")
		} else if (this.logs.Length >= 2 && this.logs[this.logs.Length].Has("time") && this.logs[1].Has("time")) {
			elapseSecs := Abs(this.logs[this.logs.Length]["time"] - this.logs[1]["time"]) // 1000
		} else if (this.HasOwnProp("scanStartTime") && this.scanStartTime > 0) {
			elapseSecs := (A_TickCount - this.scanStartTime) // 1000
		} else {
			elapseSecs := 0
		}

		h := elapseSecs // 3600
		m := Mod(elapseSecs // 60, 60)
		s := Mod(elapseSecs, 60)
		timeStr := Format("{:02}:{:02}:{:02}", h, m, s)

		Gdip_TextToGraphics(pGraphic, "SESSION", "s24 Center Bold cFFAAAAAA x" rect.x " y" startY, "Segoe UI", rect.w)
		currentY := startY + 45

		leftPad := rect.x + 20
		rightW := rect.w - 40
		rowSpacing := 35
		graphHeight := 250

		Gdip_TextToGraphics(pGraphic, "Current Honey:", "s20 Bold cFFFFFFFF x" leftPad " y" currentY, "Segoe UI")
		Gdip_TextToGraphics(pGraphic, this.FormatNumber(currentHoney), "s20 Bold Right cFFFFFFFF x" leftPad " y" currentY, "Segoe UI", rightW)
		currentY += rowSpacing

		Gdip_TextToGraphics(pGraphic, "Session Honey:", "s20 Bold cFF41FF80 x" leftPad " y" currentY, "Segoe UI")
		Gdip_TextToGraphics(pGraphic, "+" this.FormatNumber(sessionHoney), "s20 Bold Right cFF41FF80 x" leftPad " y" currentY, "Segoe UI", rightW)
		currentY += rowSpacing

		totalSpent := lastSnap.Has("offset") ? lastSnap["offset"] : 0
		if (totalSpent > 0) {
			Gdip_TextToGraphics(pGraphic, "Honey Spent:", "s20 Bold cFFFF0000 x" leftPad " y" currentY, "Segoe UI")
			Gdip_TextToGraphics(pGraphic, "-" this.FormatNumber(totalSpent), "s20 Bold Right cFFFF0000 x" leftPad " y" currentY, "Segoe UI", rightW)
			currentY += rowSpacing
		}

		Gdip_TextToGraphics(pGraphic, "Session Time:", "s20 Bold cFF56A4E4 x" leftPad " y" currentY, "Segoe UI")
		Gdip_TextToGraphics(pGraphic, timeStr, "s20 Bold Right cFF56A4E4 x" leftPad " y" currentY, "Segoe UI", rightW)
		currentY += rowSpacing

		Gdip_TextToGraphics(pGraphic, "Elapse Honey Gains", "s20 Bold cffa3a3a3 x" leftPad " y" currentY, "Segoe UI")
		currentY += 30

		graphBg := Gdip_BrushCreateSolid(0x66000000)
		Gdip_FillRoundedRectangle(pGraphic, graphBg, leftPad, currentY, rightW, graphHeight, 10)
		Gdip_DeleteBrush(graphBg)
		if (this.logs.Length > 1) {
			baseHoney := (this.HasOwnProp("sessionStartHoney") && this.sessionStartHoney > 0) ? this.sessionStartHoney : this.logs[1]["honey"]

			maxGain := 0
			for index, entry in this.logs {
				offset := entry.Has("offset") ? entry["offset"] : 0
				gain := (entry["honey"] + offset) - baseHoney

				if (gain < 0)
					gain := 0
				if (gain > maxGain)
					maxGain := gain
			}
			if (maxGain = 0)
				maxGain := 1
			labelX := leftPad
			labelW := 55
			padding := 10

			levels := [1.0, 0.75, 0.5, 0.25, 0.0]
			for i, percent in levels {
				val := maxGain * percent
				textVal := this.FormatNumber(val)
				labelY := (currentY + padding) + ((1 - percent) * (graphHeight - (padding * 2))) - 10
				Gdip_TextToGraphics(pGraphic, textVal, "s14 Bold Right cFFAAAAAA x" labelX " y" labelY, "Segoe UI", labelW)
			}

			gX := leftPad + labelW + 5
			gW := rightW - labelW - padding - 5
			gH := graphHeight - (padding * 2)
			bottomY := currentY + graphHeight - 10

			linePoints := []
			polyPoints := []

			polyPoints.Push([gX, bottomY])
			lastValidGain := 0
			for index, entry in this.logs {
				x := gX + ((index - 1) / (this.logs.Length - 1) * gW)
				offset := entry.Has("offset") ? entry["offset"] : 0
				gain := (entry["honey"] + offset) - baseHoney

				if (gain < 0 || (gain < lastValidGain && (lastValidGain - gain) > (maxGain * 0.1)))
					gain := lastValidGain
				else
					lastValidGain := gain

				y := bottomY - ((gain / maxGain) * gH)
				if (y < currentY + padding)
					y := currentY + padding
				if (y > bottomY)
					y := bottomY
				linePoints.Push([x, y])
				polyPoints.Push([x, y])
			}
			polyPoints.Push([gX + gW, bottomY])

			pBrush := Gdip_CreateLineBrushFromRect(gX, currentY, gW, graphHeight, 0x6000FF00, 0x00000000, 1)
			Gdip_FillPolygon(pGraphic, pBrush, polyPoints)
			Gdip_DeleteBrush(pBrush)

			pPen := Gdip_CreatePen(0xFF41FF80, 2)
			Gdip_DrawLines(pGraphic, pPen, linePoints)
			Gdip_DeletePen(pPen)
		}
		return (currentY + graphHeight + 20) - startY
	}

	static FormatNumber(num) {
		if (num >= 1000000000000000)
			return Round(num / 1000000000000000, 2) "q"
		else if (num >= 1000000000000)
			return Round(num / 1000000000000, 2) "t"
		else if (num >= 1000000000)
			return Round(num / 1000000000, 2) "b"
		else if (num >= 1000000)
			return Round(num / 1000000, 2) "m"
		else if (num >= 1000)
			return Round(num / 1000, 2) "k"
		else
			return num
	}

	static DrawLineGraphWithGradient(pGraphic, rect, dataKey, colorHex, isBuff := true, forcedMax := 0, drawPhase := 0) {
		if (this.logs.Length < 2)
			return

		maxVal := forcedMax
		if (maxVal = 0) {
			for index, snap in this.logs {
				val := isBuff ? (snap["buffs"].Has(dataKey) ? snap["buffs"][dataKey] : 0) : (snap.Has(dataKey) ? snap[dataKey] : 0)
				if (val > maxVal)
					maxVal := val
			}
			if (maxVal = 0)
				maxVal := 10
		}

		points := []
		logCount := this.logs.Length
		points.Push([rect.x, rect.y + rect.h])

		for index, snap in this.logs {
			val := isBuff ? (snap["buffs"].Has(dataKey) ? snap["buffs"][dataKey] : 0) : (snap.Has(dataKey) ? snap[dataKey] : 0)
			if (val < 0)
				val := 0
			if (val > maxVal)
				val := maxVal
			xPos := rect.x + ((index - 1) * (rect.w / (logCount - 1)))
			yPos := rect.y + rect.h - ((val / maxVal) * rect.h)
			points.Push([xPos, yPos])
		}
		points.Push([rect.x + rect.w, rect.y + rect.h])

		if (drawPhase = 0 || drawPhase = 1) {
			transColor := (colorHex & 0x00FFFFFF) | 0x60000000
			pBrush := Gdip_CreateLinearGrBrushFromRect(rect.x, rect.y, rect.w, rect.h, transColor, 0x00000000)
			Gdip_FillPolygon(pGraphic, pBrush, points)
			Gdip_DeleteBrush(pBrush)
		}

		if (drawPhase = 0 || drawPhase = 2) {
			points.RemoveAt(1)
			points.Pop()

			pPen := Gdip_CreatePen(colorHex, 2)
			Gdip_DrawLines(pGraphic, pPen, points)
			Gdip_DeletePen(pPen)
		}
	}

	static GetFieldCleanName(name) {
		clean := name
		if (SubStr(clean, 1, 6) = "boost_")
			clean := SubStr(clean, 7)
		else if (SubStr(clean, 1, 5) = "wind_")
			clean := SubStr(clean, 6)
		clean := StrLower(Trim(clean))
		return clean
	}

	static GetFieldIcon(name) {
		clean := this.GetFieldCleanName(name)
		snake := (clean == "blueflower") ? "blue_flower" : (clean == "pinetree") ? "pine_tree" : (clean == "mountaintop") ? "mountain_top" : clean
		squash := StrReplace(clean, "_", "")

		candidates := [snake, clean, squash]
		for c in candidates {
			if (bm.Has("stat_icon", c) && bm["stat_icon", c] > 0)
				return bm["stat_icon", c]
			if (bm.Has("boost")) {
				for suffix in ["_0", "_1", "_3", "0", "1", "3", ""] {
					key := c suffix
					if (bm.Has("boost", key) && bm["boost", key] > 0)
						return bm["boost", key]
				}
			}
		}
		return 0
	}

	static IsOnOff(buffName) {
		if (SubStr(buffName, 1, 5) = "wind_")
			return true

		static onOffList := Map("melody", 1, "morph", 1, "bear_morph", 1, "oil", 1, "super_smoothie", 1,
			"bomb_sync_red", 1, "bomb_sync_blue", 1, "festive_blessing", 1, "beesmas_cheer", 1, "tabby_love", 1,
			"clouds", 1, "baby_love", 1, "festive_mark", 1, "flame_fuel", 1, "guiding_star", 1, "stinger", 1,
			"enzyme", 1, "extract_red", 1, "extract_blue", 1, "glue", 1, "tropical_drink", 1, "purple_potion", 1,
			"marshmallow_bee", 1, "jellybean_sharing", 1, "pop_star", 1, "popstar", 1, "scorch_star", 1, "scorching_star", 1, "scorch", 1, "gummy_star", 1, "gummystar", 1, "star_shower", 1, "shower", 1, "x_flame", 1, "x-flame", 1,
			"puppy_love", 1, "coconut_haste_surge", 1, "emergency_coconut_shield", 1, "unlimited_gumdrops", 1,
			"haste_pulser", 1, "focus_pulser", 1, "bubble_bombs", 1, "diamond_drain", 1, "ignite", 1, "coin_scatter", 1,
			"coconut_haste", 1, "inspire_coconut", 1, "petal_storm", 1, "combo_coconut", 1, "star_saw", 1, "guiding_star_field", 1,
			"whirligig_boost", 1, "haste_plus", 1, "ant_challenge", 1, "galentine", 1, "honeyday", 1, "beesmas_repentance", 1)
		return onOffList.Has(buffName)
	}

	static isDigit(buffName) {
		if (SubStr(buffName, 1, 6) = "boost_")
			return true

		static digitList := Map("focus", 1, "bomb", 1, "rage", 1, "inspire", 1, "balloon_aura", 1, "clock", 1,
			"pollen_mark", 1, "honey_mark", 1, "precise_mark", 1, "reindeer_guidance", 1, "mondo", 1, "map_corruption", 1,
			"cool_breeze", 1, "precision", 1, "sticker_stack", 1, "puffshroom_blessing", 1, "robo_party", 1,
			"dark_heat", 1, "coconut_combo", 1, "balloon_blessing", 1, "haste", 1, "boost_red", 1, "boost_blue", 1,
			"boost_white", 1, "boost", 1, "flame_heat", 1, "bubble_bloat", 1, "comforting", 1, "motivating", 1, "satisfying", 1,
			"refreshing", 1, "invigorating", 1, "tide_blessing", 1, "festive_nymph", 1,
			"tabby_blessing", 1, "polar_power", 1, "science_enhancement", 1, "tide_power", 1, "tide_surge", 1, "gummyballer_combo", 1, "mechsquito_toxin", 1)
		return digitList.Has(buffName)
	}


}

if (A_IsCompiled || A_LineFile == A_ScriptFullPath)
	stat_monitor.init()