#Requires AutoHotkey v2.0

#Include "..\..\lib\state_manager.ahk"
#Include "..\..\lib\utils\config.ahk"
#Include "..\..\lib\core\OCR.ahk"

class StatMonitorFeature {
	static cachedLanguages := ""

	static Init(router) {
		config.Load()

		stateMap := Map()
		stateMap["ocr_language"] := config.Get("stat_monitor", "ocr_language", config.Get("monitor", "ocr_language", "en-US"))
		stateMap["date_format"] := config.Get("stat_monitor", "date_format", "MMM d, yyyy")
		stateMap["auto_open_graph"] := Integer(config.Get("stat_monitor", "auto_open_graph", 0))
		stateMap["generate_all_buffs"] := Integer(config.Get("stat_monitor", "generate_all_buffs", 0))
		stateMap["export_format"] := config.Get("stat_monitor", "export_format", "csv")

		StateManager.RegisterSlice("stat_monitor", stateMap)

		router.Register("stat_monitor:get_state", ObjBindMethod(this, "OnGetState"))
		router.Register("stat_monitor:update_setting", ObjBindMethod(this, "OnUpdateSetting"))
		router.Register("stat_monitor:get_ocr_languages", ObjBindMethod(this, "OnGetOcrLanguages"))
		router.Register("stat_monitor:get_detectable_buffs", ObjBindMethod(this, "OnGetDetectableBuffs"))
		router.Register("stat_monitor:save_detectable_buffs", ObjBindMethod(this, "OnSaveDetectableBuffs"))
		router.Register("stat_monitor:generate_test_graph", ObjBindMethod(this, "OnGenerateTestGraph"))
		router.Register("stat_monitor:open_graphs_folder", ObjBindMethod(this, "OnOpenGraphsFolder"))
		router.Register("stat_monitor:force_draw_active", ObjBindMethod(this, "OnForceDrawActive"))
		router.Register("stat_monitor:redraw_file", ObjBindMethod(this, "OnRedrawFile"))
		router.Register("stat_monitor:copy_detected", ObjBindMethod(this, "OnCopyDetected"))
		router.Register("stat_monitor:toggle_debug_tooltip", ObjBindMethod(this, "OnToggleDebugTooltip"))
	}

	static OnGetState(payload, meta) {
		return StateManager.Get("stat_monitor")
	}

	static OnUpdateSetting(payload, meta) {
		if (!payload.Has("key") || !payload.Has("value"))
			throw Error("Missing key or value in payload")

		key := String(payload["key"])
		val := payload["value"]

		config.Set("stat_monitor", key, val)
		StateManager.Set("stat_monitor", key, val)

		if (IsSet(process_manager)) {
			try process_manager.broadcast_setting("stat_monitor", key, val)
			try process_manager.broadcast_setting("monitor", key, val)
		}

		return Map("status", "ok", "key", key, "value", val)
	}

	static OnGetOcrLanguages(payload, meta) {
		langs := this.GetInstalledOcrLanguages()
		return Map("status", "ok", "languages", langs)
	}

	static GetInstalledOcrLanguages() {
		if (this.cachedLanguages != "")
			return this.cachedLanguages

		langs := []
		try {
			langs_str := ocr("ShowAvailableLanguages")
			langs_arr := StrSplit(Trim(langs_str, "`n`r"), "`n")
			for _, lang in langs_arr {
				t := Trim(lang)
				if (t != "")
					langs.Push(t)
			}
		} catch {
		}

		if (langs.Length == 0)
			langs := ["en-US"]

		this.cachedLanguages := langs
		return langs
	}

	static OnGetDetectableBuffs(payload, meta) {
		buffMap := Map()
		if (config.Data.Has("detectable_buffs")) {
			for k, v in config.Data["detectable_buffs"] {
				buffMap[k] := Integer(v)
			}
		}
		return Map("status", "ok", "buffs", buffMap)
	}

	static OnSaveDetectableBuffs(payload, meta) {
		if (!payload.Has("buffs"))
			throw Error("Missing buffs map in payload")

		buffsRaw := payload["buffs"]
		buffsMap := Map()
		if (Type(buffsRaw) == "Map") {
			buffsMap := buffsRaw
		} else if (IsObject(buffsRaw)) {
			for k, v in buffsRaw.OwnProps()
				buffsMap[k] := v
		}

		if (!config.Data.Has("detectable_buffs"))
			config.Data["detectable_buffs"] := Map()

		for k, v in buffsMap {
			config.Data["detectable_buffs"][String(k)] := Integer(v)
		}
		config.WriteIni()

		if (IsSet(process_manager)) {
			try process_manager.broadcast_settings_batch("detectable_buffs", buffsMap)
		}
		return Map("status", "ok", "count", buffsMap.Count)
	}

	static OnGenerateTestGraph(payload, meta) {
		all_buffs := Integer(config.Get("stat_monitor", "generate_all_buffs", 0))
		dispatched := false
		if (IsSet(process_manager) && HasProp(process_manager, "processes")) {
			for script_path, proc_info in process_manager.processes {
				if InStr(script_path, "stat_monitor.ahk") {
					IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, Map("action", "generate_test_graph", "all_buffs", all_buffs))
					dispatched := true
				}
			}
		}
		return Map("status", "ok", "message", dispatched ? "Test graph generation requested." : "Stat Monitor process not active.")
	}

	static OnOpenGraphsFolder(payload, meta) {
		dateFolder := FormatTime(A_Now, "yyyy-MM-dd")
		dir := A_WorkingDir "\logs\stats\" dateFolder "\graphs"
		if !DirExist(dir) {
			if DirExist(A_WorkingDir "\logs\stats")
				dir := A_WorkingDir "\logs\stats"
			else
				DirCreate(dir)
		}
		Run(dir)
		return Map("status", "ok", "path", dir)
	}

	static OnForceDrawActive(payload, meta) {
		dispatched := false
		if (IsSet(process_manager) && HasProp(process_manager, "processes")) {
			for script_path, proc_info in process_manager.processes {
				if InStr(script_path, "stat_monitor.ahk") {
					IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, Map("action", "redraw_graph"))
					dispatched := true
				}
			}
		}
		return Map("status", "ok", "message", dispatched ? "Active graph redraw requested." : "Stat Monitor is not running.")
	}

	static OnRedrawFile(payload, meta) {
		defaultDir := A_WorkingDir "\logs\stats"
		selectedFile := FileSelect(1, defaultDir, "Select Stat Monitor Data File", "Data Files (*.csv; *.json)")
		if (!selectedFile)
			return Map("status", "cancelled")

		dispatched := false
		if (IsSet(process_manager) && HasProp(process_manager, "processes")) {
			for script_path, proc_info in process_manager.processes {
				if InStr(script_path, "stat_monitor.ahk") {
					IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, Map("action", "redraw_graph", "file_path", selectedFile))
					dispatched := true
				}
			}
		}
		if (!dispatched) {
			try {
				stat_monitor_script := A_WorkingDir "\scripts\stat_monitor\stat_monitor.ahk"
				Run('"' A_AhkPath '" "' stat_monitor_script '" /redraw "' selectedFile '"')
			}
		}
		return Map("status", "ok", "file", selectedFile)
	}

	static OnCopyDetected(payload, meta) {
		dispatched := false
		if (IsSet(process_manager) && HasProp(process_manager, "processes")) {
			for script_path, proc_info in process_manager.processes {
				if InStr(script_path, "stat_monitor.ahk") {
					IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, Map("action", "copy_detected"))
					dispatched := true
				}
			}
		}
		return Map("status", "ok", "message", dispatched ? "Copied detected buffs to clipboard." : "Stat Monitor is not running.")
	}

	static OnToggleDebugTooltip(payload, meta) {
		enabled := payload.Has("enabled") ? payload["enabled"] : true
		dispatched := false
		if (IsSet(process_manager) && HasProp(process_manager, "processes")) {
			for script_path, proc_info in process_manager.processes {
				if InStr(script_path, "stat_monitor.ahk") {
					IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, Map("action", "set_debug_tooltip", "enabled", enabled))
					dispatched := true
				}
			}
		}
		return Map("status", "ok", "enabled", enabled)
	}
}