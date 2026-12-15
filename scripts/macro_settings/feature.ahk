#Requires AutoHotkey v2.0

#Include "..\..\lib\state_manager.ahk"
#Include "..\..\lib\utils\config.ahk"
#Include "*i ..\..\lib\utils\utility.ahk"
#Include "*i ..\..\lib\utils\bitmap_manager.ahk"

class MacroSettingsFeature {
    static Init(router) {
        config.Load()

        is_auto := (config.Get("detection", "auto_gpu_offset", 1) = 1 || config.Get("detection", "color_variance_offset", "auto") = "auto")
        ui_offset_setting := is_auto ? "auto" : String(config.Get("detection", "color_variance_offset", 0))

        if (is_auto) {
            gpu_vendor := StateManager.Get("system", "gpu_vendor", "")
            if (gpu_vendor == "") {
                gpu_info := DetectGPU()
                gpu_vendor := gpu_info.vendor
                StateManager.Set("system", "gpu_vendor", gpu_vendor)
                StateManager.Set("system", "gpu_name", gpu_info.name)
            }
            resolved_offset := (gpu_vendor == "AMD" || gpu_vendor == "Intel") ? 1 : 0
            StateManager.Set("detection", "color_variance_offset", resolved_offset)
        } else {
            cfg_off := config.Get("detection", "color_variance_offset", 0)
            StateManager.Set("detection", "color_variance_offset", IsNumber(cfg_off) ? Integer(cfg_off) : 0)
        }

        stateMap := Map(
            "start_hotkey", config.Get("main", "start_hotkey", "F1"),
            "pause_hotkey", config.Get("main", "pause_hotkey", "F2"),
            "stop_hotkey", config.Get("main", "stop_hotkey", "F3"),
            "always_on_top", Integer(config.Get("main", "always_on_top", 0)),
            "hide_on_run", Integer(config.Get("main", "hide_on_run", 1)),
            "advanced_mode", Integer(config.Get("main", "advanced_mode", 0)),
            "alignment_key", config.Get("key_alignment", "alignment_key", "e"),
            "color_variance_offset", ui_offset_setting,
            "capture_mode", config.Get("detection", "capture_mode", "wgc"),
            "show_capture_tooltip", Integer(config.Get("detection", "show_capture_tooltip", 0)),
            "polling_rate_hz", Integer(config.Get("detection", "polling_rate_hz", 60))
        )

        StateManager.RegisterSlice("macro_settings", stateMap)
        StateManager.RegisterSlice("settings", stateMap)

        detectionSlice := Map(
            "capture_mode", config.Get("detection", "capture_mode", "wgc"),
            "show_capture_tooltip", Integer(config.Get("detection", "show_capture_tooltip", 0)),
            "polling_rate_hz", Integer(config.Get("detection", "polling_rate_hz", 60)),
            "capture_latency_ms", 0.0,
            "scan_latency_ms", 0.0,
            "active_mode", "wgc"
        )
        StateManager.RegisterSlice("detection", detectionSlice)

        router.Register("macro_settings:get_state", ObjBindMethod(this, "OnGetState"))
        router.Register("macro_settings:update_setting", ObjBindMethod(this, "OnUpdateSetting"))
        router.Register("macro_settings:rebind_start", ObjBindMethod(this, "OnRebindStart"))
        router.Register("macro_settings:rebind_cancel", ObjBindMethod(this, "OnRebindCancel"))
        router.Register("macro_settings:set_hotkey", ObjBindMethod(this, "OnSetHotkey"))
        router.Register("macro_settings:get_processes", ObjBindMethod(this, "OnGetProcesses"))
        router.Register("macro_settings:restart_process", ObjBindMethod(this, "OnRestartProcess"))
        router.Register("macro_settings:cleanup_orphans", ObjBindMethod(this, "OnCleanupOrphans"))
        router.Register("macro_settings:get_macro_images", ObjBindMethod(this, "OnGetMacroImages"))
        router.Register("macro_settings:save_macro_images", ObjBindMethod(this, "OnSaveMacroImages"))
        router.Register("macro_settings:open_bitmap_folder", ObjBindMethod(this, "OnOpenBitmapFolder"))
        router.Register("macro_settings:reload_bitmaps", ObjBindMethod(this, "OnReloadBitmaps"))

        router.Register("settings:get_state", ObjBindMethod(this, "OnGetState"))
        router.Register("settings:update_setting", ObjBindMethod(this, "OnUpdateSetting"))
        router.Register("settings:rebind_start", ObjBindMethod(this, "OnRebindStart"))
        router.Register("settings:rebind_cancel", ObjBindMethod(this, "OnRebindCancel"))
        router.Register("settings:set_hotkey", ObjBindMethod(this, "OnSetHotkey"))
        router.Register("settings:get_processes", ObjBindMethod(this, "OnGetProcesses"))
        router.Register("settings:restart_process", ObjBindMethod(this, "OnRestartProcess"))
        router.Register("settings:cleanup_orphans", ObjBindMethod(this, "OnCleanupOrphans"))
        router.Register("settings:get_macro_images", ObjBindMethod(this, "OnGetMacroImages"))
        router.Register("settings:save_macro_images", ObjBindMethod(this, "OnSaveMacroImages"))
        router.Register("settings:open_bitmap_folder", ObjBindMethod(this, "OnOpenBitmapFolder"))
        router.Register("settings:reload_bitmaps", ObjBindMethod(this, "OnReloadBitmaps"))
    }

    static OnGetState(payload, meta) {
        return StateManager.Get("macro_settings")
    }

    static OnUpdateSetting(payload, meta) {
        if (!payload.Has("section") || !payload.Has("key") || !payload.Has("value"))
            throw Error("Missing section, key, or value in payload")

        sec := String(payload["section"])
        key := String(payload["key"])
        val := payload["value"]

        config.Set(sec, key, val)
        config.WriteIni()

        StateManager.Set("macro_settings", key, val)
        StateManager.Set("settings", key, val)
        if (sec == "detection")
            StateManager.Set("detection", key, val)

        if (sec == "detection" && key == "capture_mode") {
            notice_msg := ""
            if (val == "dxgi") {
                dxgi_ok := false
                try {
                    wincapture.init()
                    hr := DllCall("wincapture\dxgi_start", "uint")
                    if (hr == 0) {
                        dxgi_ok := true
                        DllCall("wincapture\dxgi_end", "uint")
                    }
                }
                if (!dxgi_ok) {
                    val := "wgc"
                    notice_msg := "DXGI Desktop Duplication is blocked by Windows in this session (active RDP session or display exclusivity). Automatically reverted to WGC (Recommended)."
                }
            }
            config.Set(sec, key, val)
            config.WriteIni()
            StateManager.Set("macro_settings", key, val)
            StateManager.Set("settings", key, val)
            StateManager.Set("detection", key, val)
            try PreferredCaptureMode := String(val)
            if (IsSet(process_manager)) {
                try process_manager.broadcast_setting("detection", "capture_mode", String(val))
            }
            return Map("status", "ok", "key", key, "value", val, "notice", notice_msg)
        }

        if (key == "always_on_top") {
            try {
                toggleVal := (Integer(val) == 1) ? 1 : 0
                appWeb := (IsSet(KairosUI) && HasProp(KairosUI, "Web")) ? KairosUI.Web : ((IsSet(KairosApp) && HasProp(KairosApp, "Web")) ? KairosApp.Web : "")
                if (appWeb && HasProp(appWeb, "Gui") && appWeb.Gui) {
                    WinSetAlwaysOnTop(toggleVal, appWeb.Gui.Hwnd)
                }
            }
        }

        if (sec == "detection" && key == "color_variance_offset") {
            if (val == "auto") {
                config.Set("detection", "auto_gpu_offset", 1)
                config.Set("detection", "color_variance_offset", "auto")
                config.WriteIni()
                gpu_vendor := StateManager.Get("system", "gpu_vendor", "")
                if (gpu_vendor == "") {
                    gpu_info := DetectGPU()
                    gpu_vendor := gpu_info.vendor
                    StateManager.Set("system", "gpu_vendor", gpu_vendor)
                    StateManager.Set("system", "gpu_name", gpu_info.name)
                }
                resolved := (gpu_vendor == "AMD" || gpu_vendor == "Intel") ? 1 : 0
                StateManager.Set("detection", "color_variance_offset", resolved)
                if (IsSet(process_manager)) {
                    try process_manager.broadcast_setting("detection", "color_variance_offset", resolved)
                }
            } else {
                config.Set("detection", "auto_gpu_offset", 0)
                intVal := IsNumber(val) ? Integer(val) : 0
                config.Set("detection", "color_variance_offset", intVal)
                config.WriteIni()
                StateManager.Set("detection", "color_variance_offset", intVal)
                if (IsSet(process_manager)) {
                    try process_manager.broadcast_setting("detection", "color_variance_offset", intVal)
                }
            }
        }

        if (sec == "detection" && key == "gpu_warning_dismissed") {
            StateManager.Set("system", "gpu_warning_dismissed", Integer(val))
        }

        if (IsSet(process_manager)) {
            try process_manager.broadcast_setting(sec, key, val)
        }

        return Map("status", "ok", "key", key, "value", val)
    }

    static OnRebindStart(payload, meta) {
        try Suspend(true)
        return Map("status", "ok", "suspended", true)
    }

    static OnRebindCancel(payload, meta) {
        try Suspend(false)
        return Map("status", "ok", "suspended", false)
    }

    static OnSetHotkey(payload, meta) {
        if (!payload.Has("action") || !payload.Has("key"))
            throw Error("Missing action or key in payload")

        act := String(payload["action"])
        keyVal := String(payload["key"])

        allHotkeys := Map(
            "start_hotkey", StateManager.Get("macro_settings", "start_hotkey", config.Get("main", "start_hotkey", "F1")),
            "pause_hotkey", StateManager.Get("macro_settings", "pause_hotkey", config.Get("main", "pause_hotkey", "F2")),
            "stop_hotkey", StateManager.Get("macro_settings", "stop_hotkey", config.Get("main", "stop_hotkey", "F3")),
            "alignment_key", StateManager.Get("macro_settings", "alignment_key", config.Get("key_alignment", "alignment_key", "e"))
        )

        for otherAct, otherKey in allHotkeys {
            if (otherAct != act && StrLower(otherKey) == StrLower(keyVal)) {
                try Suspend(false)
                throw Error("Hotkey '" keyVal "' is already in use by " StrReplace(otherAct, "_", " "))
            }
        }

        oldKey := StateManager.Get("macro_settings", act, "")
        if (oldKey != "") {
            try Hotkey(oldKey, "Off")
        }

        if (IsSet(kairos_main)) {
            try {
                if (act == "start_hotkey")
                    Hotkey(keyVal, ObjBindMethod(kairos_main, "on_start"), "On")
                else if (act == "pause_hotkey")
                    Hotkey(keyVal, ObjBindMethod(kairos_main, "on_pause"), "On")
                else if (act == "stop_hotkey")
                    Hotkey(keyVal, ObjBindMethod(kairos_main, "on_stop"), "On")
            }
        }

        sec := (act == "alignment_key") ? "key_alignment" : "main"
        config.Set(sec, act, keyVal)
        config.WriteIni()

        StateManager.Set("macro_settings", act, keyVal)
        StateManager.Set("settings", act, keyVal)

        if (IsSet(process_manager)) {
            try process_manager.broadcast_setting(sec, act, keyVal)
        }

        try Suspend(false)

        return Map("status", "ok", "action", act, "key", keyVal)
    }

    static is_module_enabled(path) {
        if InStr(path, "stat_monitor.ahk")
            return config.Get("main", "stat_monitor_enabled", 0)
        if InStr(path, "buff_warns.ahk")
            return config.Get("main", "warns_enabled", 0)
        if InStr(path, "buff_tracker.ahk")
            return config.Get("main", "tracker_enabled", 0)
        if InStr(path, "key_alignment.ahk")
            return config.Get("main", "key_alignment_enabled", 0)
        if InStr(path, "magnification.ahk")
            return config.Get("main", "magnifier_enabled", 0)
        if InStr(path, "boost_bar.ahk")
            return config.Get("main", "boost_bar_enabled", 1)
        if InStr(path, "alt_macro.ahk")
            return config.Get("main", "alt_macro_enabled", 0)
        return true
    }

    static OnGetProcesses(payload, meta) {
        modules := []
        tracked := Map()

        if (IsSet(process_manager) && HasProp(process_manager, "processes") && IsObject(process_manager.processes)) {
            for script_path, proc_info in process_manager.processes {
                tracked[script_path] := proc_info
            }
        }

        is_macro_running := false
        is_macro_paused := false
        if (IsSet(kairos_main) && HasProp(kairos_main, "is_running")) {
            is_macro_running := kairos_main.is_running
            is_macro_paused := kairos_main.is_paused
        } else {
            is_macro_running := (StateManager.Get("home", "is_running", 0) == 1)
            is_macro_paused := (StateManager.Get("home", "is_paused", 0) == 1)
        }

        account_type := Config.Get("main", "account_type", "Main")
        if (account_type == "Main") {
            all_known := [
                "scripts\scanner\buff_scanner.ahk",
                "scripts\stat_monitor\stat_monitor.ahk",
                "scripts\boost_bar\boost_bar.ahk",
                "scripts\tracker\buff_tracker.ahk",
                "scripts\warns\buff_warns.ahk",
                "scripts\home\key_alignment.ahk",
                "scripts\home\magnification.ahk",
                "scripts\comms\comms.ahk"
            ]
        } else {
            all_known := [
                "scripts\scanner\buff_scanner.ahk",
                "scripts\boost_bar\boost_bar.ahk",
                "scripts\alt\alt_macro.ahk",
                "scripts\comms\comms.ahk"
            ]
        }

        seen := Map()
        for idx, path in all_known {
            seen[path] := true
            name := SubStr(path, InStr(path, "\", , -1) + 1)
            pid := 0
            status := "Not Open"
            hb_text := "N/A"

            if (tracked.Has(path)) {
                pid := tracked[path].pid
                is_alive := (pid > 0 && ProcessExist(pid))
                if (is_alive) {
                    if (IsSet(process_manager) && HasProp(process_manager, "module_states") && process_manager.module_states.Has(path)) {
                        mod_st := StrLower(process_manager.module_states[path])
                        if (mod_st == "running")
                            status := "Running"
                        else if (mod_st == "paused")
                            status := "Paused"
                        else if (mod_st == "closed" || mod_st == "restarting")
                            status := "Closed"
                        else
                            status := "Idle"
                    } else if (is_macro_running) {
                        if (!MacroSettingsFeature.is_module_enabled(path)) {
                            status := "Idle"
                        } else if (is_macro_paused) {
                            status := "Paused"
                        } else {
                            status := "Running"
                        }
                    } else {
                        status := "Idle"
                    }
                } else {
                    status := "Not Open"
                }

                if (IsSet(process_manager) && HasProp(process_manager, "heartbeats") && process_manager.heartbeats.Has(path)) {
                    hb := process_manager.heartbeats[path]
                    now := IsSet(nowUnix) ? nowUnix() : (A_TickCount // 1000)
                    diff := now - hb
                    if (diff < 0)
                        diff := 0
                    hb_text := diff "s ago"
                }
            }

            modules.Push(Map(
                "name", name,
                "path", path,
                "pid", pid,
                "status", status,
                "heartbeat", hb_text
            ))
        }

        for path, proc_info in tracked {
            if (!seen.Has(path)) {
                if (account_type == "Main" && InStr(path, "alt_macro.ahk"))
                    continue
                if (account_type != "Main" && (InStr(path, "buff_tracker.ahk") || InStr(path, "buff_warns.ahk") || InStr(path, "key_alignment.ahk") || InStr(path, "magnification.ahk") || InStr(path, "stat_monitor.ahk")))
                    continue
                name := SubStr(path, InStr(path, "\", , -1) + 1)
                pid := proc_info.pid
                is_alive := (pid > 0 && ProcessExist(pid))
                if (is_alive) {
                    if (IsSet(process_manager) && HasProp(process_manager, "module_states") && process_manager.module_states.Has(path)) {
                        mod_st := StrLower(process_manager.module_states[path])
                        if (mod_st == "running")
                            status := "Running"
                        else if (mod_st == "paused")
                            status := "Paused"
                        else if (mod_st == "closed" || mod_st == "restarting")
                            status := "Closed"
                        else
                            status := "Idle"
                    } else if (is_macro_running) {
                        if (!MacroSettingsFeature.is_module_enabled(path)) {
                            status := "Idle"
                        } else if (is_macro_paused) {
                            status := "Paused"
                        } else {
                            status := "Running"
                        }
                    } else {
                        status := "Idle"
                    }
                } else {
                    status := "Not Open"
                }
                modules.Push(Map(
                    "name", name,
                    "path", path,
                    "pid", pid,
                    "status", status,
                    "heartbeat", "active"
                ))
            }
        }

        return Map(
            "status", "ok",
            "main_pid", ProcessExist(),
            "modules", modules
        )
    }

    static OnRestartProcess(payload, meta) {
        if (!payload.Has("path"))
            throw Error("Missing process path")
        target_path := String(payload["path"])

        if (!IsSet(process_manager) || !HasProp(process_manager, "processes"))
            throw Error("Process manager unavailable")

        account_type := Config.Get("main", "account_type", "Main")
        if (account_type == "Main" && InStr(target_path, "alt_macro.ahk"))
            throw Error("alt_macro.ahk is forbidden on Main account")
        if (account_type != "Main" && (InStr(target_path, "buff_tracker.ahk") || InStr(target_path, "buff_warns.ahk") || InStr(target_path, "key_alignment.ahk") || InStr(target_path, "magnification.ahk") || InStr(target_path, "stat_monitor.ahk")))
            throw Error(target_path " is forbidden on Alt account")

        new_pid := 0
        if (process_manager.processes.Has(target_path)) {
            old_pid := process_manager.processes[target_path].pid
            try {
                if (old_pid && ProcessExist(old_pid)) {
                    ProcessClose(old_pid)
                    ProcessWaitClose(old_pid, 1.5)
                }
            }
            params := process_manager.processes[target_path].params
            new_pid := process_manager.launch_script(target_path, params)
        } else {
            new_pid := process_manager.launch_script(target_path, ["1.0.0", account_type])
        }

        if (IsSet(kairos_main) && HasProp(kairos_main, "ready_modules") && kairos_main.ready_modules.Has(target_path)) {
            kairos_main.ready_modules[target_path] := false
        }

        if (IsSet(process_manager) && HasProp(process_manager, "module_states")) {
            process_manager.module_states[target_path] := "closed"
        }

        return Map("status", "ok", "path", target_path, "pid", new_pid)
    }

    static OnCleanupOrphans(payload, meta) {
        killed := 0
        main_pid := ProcessExist()
        valid_pids := Map(main_pid, true)

        if (IsSet(process_manager) && HasProp(process_manager, "processes")) {
            for path, info in process_manager.processes {
                if (info.pid > 0)
                    valid_pids[info.pid] := true
            }
        }

        try {
            wmi := ComObjGet("winmgmts:")
            for proc in wmi.ExecQuery("Select * From Win32_Process Where Name = 'AutoHotkey64.exe' or Name = 'AutoHotkey32.exe'") {
                pId := proc.ProcessId
                if (!valid_pids.Has(pId)) {
                    cmd := String(proc.CommandLine)
                    if (InStr(cmd, "Kairos") || InStr(cmd, "scripts\")) {
                        try ProcessClose(pId)
                        killed++
                    }
                }
            }
            for proc in wmi.ExecQuery("Select ProcessId, CommandLine, ParentProcessId From Win32_Process Where Name = 'msedgewebview2.exe'") {
                pId := proc.ProcessId
                parent_pid := proc.ParentProcessId
                cmd := String(proc.CommandLine)
                if (InStr(cmd, "AutoHotkey") || InStr(cmd, "EBWebView")) {
                    if (!ProcessExist(parent_pid)) {
                        try ProcessClose(pId)
                        killed++
                    }
                }
            }
        }
        return Map("status", "ok", "killed", killed)
    }

    static OnGetMacroImages(payload, meta) {
        config.Load()
        activeRaw := config.Get("bitmaps", "active_layers", "")
        activeLayers := []
        if (activeRaw != "") {
            for _, item in StrSplit(activeRaw, "|") {
                trimmed := Trim(item)
                if (trimmed != "" && StrLower(trimmed) != "default")
                    activeLayers.Push(trimmed)
            }
        }

        allPacks := (IsSet(bm) && HasProp(bm, "GetAvailableLayers")) ? bm.GetAvailableLayers() : []
        availableMap := Map()
        for _, pack in allPacks
            availableMap[StrLower(pack)] := pack

        validActiveLayers := []
        for _, pack in activeLayers {
            lower := StrLower(pack)
            if (availableMap.Has(lower))
                validActiveLayers.Push(availableMap[lower])
        }

        if (validActiveLayers.Length != activeLayers.Length) {
            activeLayers := validActiveLayers
            pipeStr := ""
            for i, item in activeLayers
                pipeStr .= (i == 1 ? "" : "|") . item

            config.Set("bitmaps", "active_layers", pipeStr)
            config.WriteIni()

            if (IsSet(bm) && HasProp(bm, "LoadLayersFromConfig"))
                bm.LoadLayersFromConfig()

            if (IsSet(process_manager)) {
                try process_manager.broadcast_setting("bitmaps", "active_layers", pipeStr)
                try process_manager.broadcast_reload_bitmaps()
            }
        }

        disabledPacks := []
        activeMap := Map()
        for _, pack in activeLayers
            activeMap[StrLower(pack)] := true

        for _, pack in allPacks {
            if (!activeMap.Has(StrLower(pack)))
                disabledPacks.Push(pack)
        }

        return Map(
            "active_layers", activeLayers,
            "disabled_packs", disabledPacks,
            "all_packs", allPacks
        )
    }

    static OnSaveMacroImages(payload, meta) {
        allPacks := (IsSet(bm) && HasProp(bm, "GetAvailableLayers")) ? bm.GetAvailableLayers() : []
        availableMap := Map()
        for _, pack in allPacks
            availableMap[StrLower(pack)] := pack

        activeLayers := []
        if (payload.Has("active_layers") && IsObject(payload["active_layers"])) {
            for _, item in payload["active_layers"] {
                trimmed := Trim(item)
                lower := StrLower(trimmed)
                if (trimmed != "" && lower != "default" && availableMap.Has(lower))
                    activeLayers.Push(availableMap[lower])
            }
        }

        pipeStr := ""
        for i, item in activeLayers {
            pipeStr .= (i == 1 ? "" : "|") . item
        }

        config.Set("bitmaps", "active_layers", pipeStr)
        config.WriteIni()

        if (IsSet(bm) && HasProp(bm, "LoadLayersFromConfig"))
            bm.LoadLayersFromConfig()

        if (IsSet(process_manager)) {
            try process_manager.broadcast_setting("bitmaps", "active_layers", pipeStr)
            try process_manager.broadcast_reload_bitmaps()
        }

        return this.OnGetMacroImages(payload, meta)
    }

    static OnOpenBitmapFolder(payload, meta) {
        base_dir := DirExist(A_WorkingDir "\assets\packs") ? (A_WorkingDir "\assets\packs") : (SubStr(A_LineFile, 1, InStr(A_LineFile, "\", , -3)) "assets\packs")
        if (!DirExist(base_dir))
            DirCreate(base_dir)
        Run('explorer.exe "' base_dir '"')
        return Map("status", "ok")
    }

    static OnReloadBitmaps(payload, meta) {
        if (IsSet(bm) && HasProp(bm, "LoadLayersFromConfig"))
            bm.LoadLayersFromConfig()
        if (IsSet(process_manager)) {
            try process_manager.broadcast_reload_bitmaps()
        }
        return this.OnGetMacroImages(payload, meta)
    }
}

SettingsFeature := MacroSettingsFeature