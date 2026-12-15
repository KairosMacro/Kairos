#Requires AutoHotkey v2.0

#Include "*i ..\..\assets\packs\default\buff_params.ahk"
#Include "*i ..\..\assets\packs\default\profile.ahk"

class bm {
	static bitmaps := Map()
	static buff_params := Map()
	static params => this.buff_params
	static loaded_pointers := []
	static active_layers := ["default"]
	static profile := Map()

	static __Item[cat, sub := ""] {
		get => (sub == "") ? this.bitmaps[cat] : this.bitmaps[cat][sub]
		set => (sub == "") ? (this.bitmaps[cat] := value) : (this.bitmaps[cat][sub] := value)
	}

	static Has(cat, sub := "") {
		if (sub == "")
			return this.bitmaps.Has(cat)
		return (this.bitmaps.Has(cat) && IsObject(this.bitmaps[cat]) && this.bitmaps[cat].Has(sub))
	}

	static Get(cat, sub := "", fallback := 0) {
		if (sub == "")
			return this.bitmaps.Has(cat) ? this.bitmaps[cat] : fallback
		if (this.bitmaps.Has(cat) && IsObject(this.bitmaps[cat]) && this.bitmaps[cat].Has(sub))
			return this.bitmaps[cat][sub]
		return fallback
	}

	static Init(layers := "") {
		this.bitmaps.CaseSense := false
		this.buff_params.CaseSense := false
		if (layers == "" || (IsObject(layers) && layers.Length == 1 && layers[1] == "default"))
			return this.LoadLayersFromConfig()
		return this.LoadLayers(layers)
	}

	static GetAvailableLayers() {
		base_dir := DirExist(A_WorkingDir "\assets\packs") ? (A_WorkingDir "\assets\packs\") : (SubStr(A_LineFile, 1, InStr(A_LineFile, "\", , -3)) "assets\packs\")
		available := []
		if (!DirExist(base_dir))
			return available
		loop files base_dir "*", "D" {
			folder_name := A_LoopFileName
			if (StrLower(folder_name) != "default")
				available.Push(folder_name)
		}
		return available
	}

	static LoadLayersFromConfig(raw_override := "") {
		raw := raw_override
		if (raw == "") {
			try {
				if (IsSet(Config)) {
					if (HasProp(Config, "Get"))
						raw := Config.Get("bitmaps", "active_layers", "")
					if (raw == "" && HasProp(Config, "Load")) {
						Config.Load()
						raw := Config.Get("bitmaps", "active_layers", "")
					}
				}
			}
		}
		if (raw == "") {
			ini_file := DirExist(A_WorkingDir "\settings") ? (A_WorkingDir "\settings\config.ini") : (SubStr(A_LineFile, 1, InStr(A_LineFile, "\", , -3)) "settings\config.ini")
			if (FileExist(ini_file)) {
				try raw := IniRead(ini_file, "bitmaps", "active_layers", "")
			}
		}

		layers := ["default"]
		if (raw != "") {
			packs := StrSplit(raw, "|")
			loop packs.Length {
				idx := packs.Length - A_Index + 1
				pName := Trim(packs[idx])
				if (pName != "" && StrLower(pName) != "default")
					layers.Push(pName)
			}
		}
		return this.LoadLayers(layers)
	}

	static LoadLayers(layers := ["default"]) {
		this.DisposeAll()

		(this.bitmaps := Map()).CaseSense := false
		(this.buff_params := Map()).CaseSense := false
		(this.profile := Map()).CaseSense := false

		if (IsSet(buff_params) && IsObject(buff_params)) {
			for k, v in buff_params
				this.buff_params[k] := v
		}
		if (IsSet(profile_data) && IsObject(profile_data)) {
			for k, v in profile_data
				this.profile[k] := v
		}

		this.active_layers := layers

		resolved_layers := []
		has_default := false
		for layer in layers {
			if (StrLower(layer) == "default")
				has_default := true
			resolved_layers.Push(layer)
		}
		if (!has_default)
			resolved_layers.InsertAt(1, "default")

		base_dir := DirExist(A_WorkingDir "\assets\packs") ? (A_WorkingDir "\assets\packs\") : (SubStr(A_LineFile, 1, InStr(A_LineFile, "\", , -3)) "assets\packs\")

		for layer in resolved_layers {
			layer_dir := base_dir . layer
			if (!DirExist(layer_dir))
				continue

			this._ScanAndLoadPNGs(layer_dir)
		}

		return this.bitmaps
	}

	static _ScanAndLoadPNGs(layer_dir) {
		loop files layer_dir "\*.png", "R" {
			full_path := A_LoopFileFullPath
			rel_path := SubStr(full_path, StrLen(layer_dir) + 2)

			parts := StrSplit(rel_path, "\")
			file_name := parts[parts.Length]
			key_name := SubStr(file_name, 1, -4)

			pBitmap := Gdip_CreateBitmapFromFile(full_path)
			if (!pBitmap)
				continue

			this.loaded_pointers.Push(pBitmap)

			parsed_key := IsInteger(key_name) ? Integer(key_name) : key_name

			if (parts.Length == 1) {
				this.bitmaps[parsed_key] := pBitmap
			} else if (parts.Length == 2) {
				cat := parts[1]
				if (cat = "hive" || cat = "spawn") {
					if (key_name = "night_beesmas" || key_name = "beesmas_day_honey" || key_name = "beesmas_night_meteor" || key_name = "night_honey" || key_name = "night_meteor" || key_name = "night_snow") {
						Gdip_DisposeImage(pBitmap)
						continue
					}
				}
				if (!this.bitmaps.Has(cat) || !IsObject(this.bitmaps[cat]))
					(this.bitmaps[cat] := Map()).CaseSense := false
				this.bitmaps[cat][parsed_key] := pBitmap

				is_icon_cat := (cat = "buff_icons" || cat = "stat_icon" || cat = "icon")
				is_detect_cat := (cat = "passives" || cat = "number_buffs" || cat = "on_off_buffs" || cat = "scaled_buffs" || cat = "stat_buff" || cat = "buff")

				if (cat = "field_boosts" || cat = "boost") {
					for alias_cat in ["field_boosts", "boost"] {
						if (!this.bitmaps.Has(alias_cat) || !IsObject(this.bitmaps[alias_cat]))
							(this.bitmaps[alias_cat] := Map()).CaseSense := false
						this.bitmaps[alias_cat][parsed_key] := pBitmap
					}
				} else if (is_icon_cat) {
					for alias_cat in ["buff_icons", "stat_icon", "icon"] {
						if (!this.bitmaps.Has(alias_cat) || !IsObject(this.bitmaps[alias_cat]))
							(this.bitmaps[alias_cat] := Map()).CaseSense := false
						this.bitmaps[alias_cat][parsed_key] := pBitmap
					}
					if (SubStr(key_name, -5) = "_bear") {
						color := SubStr(key_name, 1, -5)
						for alias_cat in ["buff_icons", "stat_icon", "icon"] {
							this.bitmaps[alias_cat][color] := pBitmap
							if (!this.bitmaps[alias_cat].Has("bear_morph") || !IsObject(this.bitmaps[alias_cat]["bear_morph"]))
								(this.bitmaps[alias_cat]["bear_morph"] := Map()).CaseSense := false
							this.bitmaps[alias_cat]["bear_morph"][color] := pBitmap
						}
					}
				} else if (is_detect_cat) {
					for alias_cat in ["stat_buff", "buff"] {
						if (!this.bitmaps.Has(alias_cat) || !IsObject(this.bitmaps[alias_cat]))
							(this.bitmaps[alias_cat] := Map()).CaseSense := false
						this.bitmaps[alias_cat][parsed_key] := pBitmap
					}
					if (SubStr(key_name, -5) = "_bear") {
						color := SubStr(key_name, 1, -5)
						this.bitmaps[cat][color] := pBitmap
						for alias_cat in ["stat_buff", "buff"]
							this.bitmaps[alias_cat][color] := pBitmap
					}
					if (key_name = "balloon_blessing" || key_name = "balloon_blessing_100") {
						if (!this.bitmaps.Has("scaled_buffs") || !IsObject(this.bitmaps["scaled_buffs"]))
							(this.bitmaps["scaled_buffs"] := Map()).CaseSense := false
						this.bitmaps["scaled_buffs"][parsed_key] := pBitmap
					}
				}

				target_cats := []
				if (is_icon_cat) {
					target_cats := ["buff_icons", "stat_icon", "icon"]
				} else if (is_detect_cat) {
					target_cats := [cat, "stat_buff", "buff"]
				} else if (cat = "field_boosts" || cat = "boost") {
					target_cats := ["field_boosts", "boost"]
				} else {
					target_cats := [cat]
				}

				if (key_name = "scorching_star" || key_name = "scorch_star" || key_name = "scorch") {
					for c_alias in target_cats {
						if (this.bitmaps.Has(c_alias) && IsObject(this.bitmaps[c_alias])) {
							this.bitmaps[c_alias]["scorching_star"] := pBitmap
							this.bitmaps[c_alias]["scorch_star"] := pBitmap
							this.bitmaps[c_alias]["scorch"] := pBitmap
						}
					}
				} else if (key_name = "precision" || key_name = "precise") {
					for c_alias in target_cats {
						if (this.bitmaps.Has(c_alias) && IsObject(this.bitmaps[c_alias])) {
							this.bitmaps[c_alias]["precision"] := pBitmap
							this.bitmaps[c_alias]["precise"] := pBitmap
						}
					}
				} else if (key_name = "super_smoothie" || key_name = "supersmoothie" || key_name = "smoothie") {
					for c_alias in target_cats {
						if (this.bitmaps.Has(c_alias) && IsObject(this.bitmaps[c_alias])) {
							this.bitmaps[c_alias]["super_smoothie"] := pBitmap
							this.bitmaps[c_alias]["supersmoothie"] := pBitmap
							this.bitmaps[c_alias]["smoothie"] := pBitmap
						}
					}
				} else if (key_name = "tabby_love" || key_name = "tabby_blessing" || key_name = "tabby_buffs") {
					for c_alias in target_cats {
						if (this.bitmaps.Has(c_alias) && IsObject(this.bitmaps[c_alias])) {
							this.bitmaps[c_alias]["tabby_love"] := pBitmap
							this.bitmaps[c_alias]["tabby_blessing"] := pBitmap
							this.bitmaps[c_alias]["tabby_buffs"] := pBitmap
						}
					}
				} else if (key_name = "gummy_star" || key_name = "gummystar") {
					for c_alias in target_cats {
						if (this.bitmaps.Has(c_alias) && IsObject(this.bitmaps[c_alias])) {
							this.bitmaps[c_alias]["gummy_star"] := pBitmap
							this.bitmaps[c_alias]["gummystar"] := pBitmap
							this.bitmaps[c_alias]["gummy_star_1"] := pBitmap
							this.bitmaps[c_alias]["gummy_star_2"] := pBitmap
						}
					}
				} else if (key_name = "guiding_star" || key_name = "guiding" || key_name = "guiding_star_passive") {
					for c_alias in target_cats {
						if (this.bitmaps.Has(c_alias) && IsObject(this.bitmaps[c_alias])) {
							this.bitmaps[c_alias]["guiding_star"] := pBitmap
							this.bitmaps[c_alias]["guiding"] := pBitmap
							this.bitmaps[c_alias]["guiding_star_passive"] := pBitmap
						}
					}
				} else if (key_name = "gummy_baller_combo" || key_name = "gummyballer_combo" || key_name = "gummyball_combo") {
					for c_alias in target_cats {
						if (this.bitmaps.Has(c_alias) && IsObject(this.bitmaps[c_alias])) {
							this.bitmaps[c_alias]["gummy_baller_combo"] := pBitmap
							this.bitmaps[c_alias]["gummyballer_combo"] := pBitmap
							this.bitmaps[c_alias]["gummyball_combo"] := pBitmap
						}
					}
				} else if (key_name = "tide_blessing") {
					for c_alias in target_cats {
						if (this.bitmaps.Has(c_alias) && IsObject(this.bitmaps[c_alias])) {
							this.bitmaps[c_alias]["tide_blessing"] := pBitmap
						}
					}
				} else if (key_name = "tide_power" || key_name = "tide_popper_buffs" || key_name = "tide_surge" || key_name = "tidal_surge") {
					for c_alias in target_cats {
						if (this.bitmaps.Has(c_alias) && IsObject(this.bitmaps[c_alias])) {
							this.bitmaps[c_alias]["tide_popper_buffs"] := pBitmap
							this.bitmaps[c_alias]["tide_power"] := pBitmap
							this.bitmaps[c_alias]["tide_surge"] := pBitmap
							this.bitmaps[c_alias]["tidal_surge"] := pBitmap
						}
					}
				} else if (key_name = "coconut_haste" || key_name = "coconut_haste_surge") {
					for c_alias in target_cats {
						if (this.bitmaps.Has(c_alias) && IsObject(this.bitmaps[c_alias])) {
							this.bitmaps[c_alias]["coconut_haste"] := pBitmap
							this.bitmaps[c_alias]["coconut_haste_surge"] := pBitmap
						}
					}
				} else if (key_name = "whirligig_boost" || key_name = "whilrigig_boost" || key_name = "whirligig" || key_name = "whilrigig") {
					for c_alias in target_cats {
						if (this.bitmaps.Has(c_alias) && IsObject(this.bitmaps[c_alias])) {
							this.bitmaps[c_alias]["whirligig_boost"] := pBitmap
							this.bitmaps[c_alias]["whirligig"] := pBitmap
						}
					}
				} else if (key_name = "pop_star" || key_name = "popstar" || key_name = "pop") {
					for c_alias in target_cats {
						if (this.bitmaps.Has(c_alias) && IsObject(this.bitmaps[c_alias])) {
							this.bitmaps[c_alias]["pop_star"] := pBitmap
							this.bitmaps[c_alias]["popstar"] := pBitmap
							this.bitmaps[c_alias]["pop"] := pBitmap
						}
					}
				} else if (key_name = "star_shower" || key_name = "shower") {
					for c_alias in target_cats {
						if (this.bitmaps.Has(c_alias) && IsObject(this.bitmaps[c_alias])) {
							this.bitmaps[c_alias]["star_shower"] := pBitmap
							this.bitmaps[c_alias]["shower"] := pBitmap
						}
					}
				} else if (key_name = "x_flame" || key_name = "x-flame") {
					for c_alias in target_cats {
						if (this.bitmaps.Has(c_alias) && IsObject(this.bitmaps[c_alias])) {
							this.bitmaps[c_alias]["x_flame"] := pBitmap
							this.bitmaps[c_alias]["x-flame"] := pBitmap
						}
					}
				} else if (key_name = "gummy_morph" || key_name = "gummymorph" || key_name = "morph") {
					for c_alias in target_cats {
						if (this.bitmaps.Has(c_alias) && IsObject(this.bitmaps[c_alias])) {
							this.bitmaps[c_alias]["gummy_morph"] := pBitmap
							this.bitmaps[c_alias]["gummymorph"] := pBitmap
							this.bitmaps[c_alias]["morph"] := pBitmap
						}
					}
				} else if (key_name = "gummy_baller" || key_name = "gummyballer" || key_name = "baller") {
					for c_alias in target_cats {
						if (this.bitmaps.Has(c_alias) && IsObject(this.bitmaps[c_alias])) {
							this.bitmaps[c_alias]["gummy_baller"] := pBitmap
							this.bitmaps[c_alias]["gummyballer"] := pBitmap
							this.bitmaps[c_alias]["baller"] := pBitmap
						}
					}
				} else if (key_name = "coconut_combo" || key_name = "combo" || key_name = "combo_coconut") {
					for c_alias in target_cats {
						if (this.bitmaps.Has(c_alias) && IsObject(this.bitmaps[c_alias])) {
							this.bitmaps[c_alias]["coconut_combo"] := pBitmap
							this.bitmaps[c_alias]["combo"] := pBitmap
							this.bitmaps[c_alias]["combo_coconut"] := pBitmap
						}
					}
				} else if (key_name = "combo_buff") {
					for c_alias in target_cats {
						if (this.bitmaps.Has(c_alias) && IsObject(this.bitmaps[c_alias])) {
							this.bitmaps[c_alias]["combo_buff"] := pBitmap
						}
					}
				} else if (key_name = "inspire_coconut" || key_name = "coco_inspire" || key_name = "cocoinspire") {
					for c_alias in target_cats {
						if (this.bitmaps.Has(c_alias) && IsObject(this.bitmaps[c_alias])) {
							this.bitmaps[c_alias]["inspire_coconut"] := pBitmap
							this.bitmaps[c_alias]["coco_inspire"] := pBitmap
							this.bitmaps[c_alias]["cocoinspire"] := pBitmap
						}
					}
				}
			} else if (parts.Length >= 3) {
				cat1 := parts[1]
				cat2 := parts[2]
				if (!this.bitmaps.Has(cat1) || !IsObject(this.bitmaps[cat1]))
					(this.bitmaps[cat1] := Map()).CaseSense := false
				if (!this.bitmaps[cat1].Has(cat2) || !IsObject(this.bitmaps[cat1][cat2]))
					(this.bitmaps[cat1][cat2] := Map()).CaseSense := false
				this.bitmaps[cat1][cat2][parsed_key] := pBitmap

				if (cat1 = "digits") {
					alias_key := "stat_digits_" cat2
					if (!this.bitmaps.Has(alias_key) || !IsObject(this.bitmaps[alias_key]))
						(this.bitmaps[alias_key] := Map()).CaseSense := false
					this.bitmaps[alias_key][parsed_key] := pBitmap
				} else if (SubStr(cat1, 1, 12) = "stat_digits_") {
					sub_digit := SubStr(cat1, 13)
					if (!this.bitmaps.Has("digits") || !IsObject(this.bitmaps["digits"]))
						(this.bitmaps["digits"] := Map()).CaseSense := false
					if (!this.bitmaps["digits"].Has(sub_digit) || !IsObject(this.bitmaps["digits"][sub_digit]))
						(this.bitmaps["digits"][sub_digit] := Map()).CaseSense := false
					this.bitmaps["digits"][sub_digit][parsed_key] := pBitmap
				} else if (cat1 = "buff_icons" || cat1 = "stat_icon" || cat1 = "icon") {
					for alias_cat in ["buff_icons", "stat_icon", "icon"] {
						if (!this.bitmaps.Has(alias_cat) || !IsObject(this.bitmaps[alias_cat]))
							(this.bitmaps[alias_cat] := Map()).CaseSense := false
						if (!this.bitmaps[alias_cat].Has(cat2) || !IsObject(this.bitmaps[alias_cat][cat2]))
							(this.bitmaps[alias_cat][cat2] := Map()).CaseSense := false
						this.bitmaps[alias_cat][cat2][parsed_key] := pBitmap
					}
				}
			}
		}
	}

	static DisposeAll() {
		for pBitmap in this.loaded_pointers {
			if (pBitmap) {
				try Gdip_DisposeImage(pBitmap)
			}
		}
		this.loaded_pointers := []
		(this.bitmaps := Map()).CaseSense := false
	}
}
