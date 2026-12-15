#Requires AutoHotkey v2.0

#Include "..\..\lib\state_manager.ahk"
#Include "..\..\lib\utils\config.ahk"

class AltFeature {
    static Init(router) {
        config.Load()

        patterns := []
        Loop Files "Patterns\*.ahk" {
            name := RegExReplace(A_LoopFileName, "\.ahk$")
            patterns.Push(name)
        }
        if (patterns.Length == 0)
            patterns.Push("general_booster", "Stationary", "SnailDance")

        stateMap := Map(
            "move_speed", config.Get("alt", "move_speed", 29),
            "hive_slot", Integer(config.Get("alt", "hive_slot", 1)),
            "alt_number", Integer(config.Get("alt", "alt_number", 1)),
            "shift_lock", Integer(config.Get("alt", "shift_lock", 0)),
            "field_drift_comp", Integer(config.Get("alt", "field_drift_comp", 0)),
            "claim_hive", Integer(config.Get("alt", "claim_hive", 1)),
            "ignore_inactive_honey", Integer(config.Get("alt", "ignore_inactive_honey", 0)),
            "use_tool", Integer(config.Get("alt", "use_tool", 1)),
            "coco_catch", Integer(config.Get("alt", "coco_catch", 0)),
            "priv_server", config.Get("alt", "priv_server", ""),
            "default_field", config.Get("alt", "default_field", "pepper"),
            "pattern", config.Get("alt", "pattern", "general_booster"),
            "pattern_size", Integer(config.Get("alt", "pattern_size", 1)),
            "pattern_width", Integer(config.Get("alt", "pattern_width", 1)),
            "pattern_run_sync", Integer(config.Get("alt", "pattern_run_sync", 0)),
            "sprinkler_y", Float(config.Get("alt", "sprinkler_y", 0)),
            "sprinkler_x", Float(config.Get("alt", "sprinkler_x", 0)),
            "rot_lr_amount", Integer(config.Get("alt", "rot_lr_amount", 0)),
            "rot_lr_dir", config.Get("alt", "rot_lr_dir", "Right"),
            "camera_pitch", Integer(config.Get("alt", "camera_pitch", 4)),
            "patterns", patterns
        )

        StateManager.RegisterSlice("alt", stateMap)

        router.Register("alt:get_state", ObjBindMethod(this, "OnGetState"))
        router.Register("alt:update_setting", ObjBindMethod(this, "OnUpdateSetting"))
        router.Register("alt:test_join_private_server", ObjBindMethod(this, "OnTestJoinPrivateServer"))
        router.Register("alt:get_pattern_settings", ObjBindMethod(this, "OnGetPatternSettings"))
        router.Register("alt:save_pattern_settings", ObjBindMethod(this, "OnSavePatternSettings"))
    }

    static parse_pattern_settings(patternName) {
        patternFile := A_WorkingDir "\patterns\" patternName ".ahk"
        if !FileExist(patternFile) {
            patternFile := A_WorkingDir "\Patterns\" patternName ".ahk"
            if !FileExist(patternFile)
                return []
        }

        content := FileRead(patternFile, "UTF-8")
        settings := []

        if RegExMatch(content, "is)/\*+\s*PATTERN CUSTOM SETTINGS\s*([\s\S]*?)\*+/", &match) {
            for line in StrSplit(match[1], "`n", "`r") {
                line := Trim(line)
                if (line == "" || SubStr(line, 1, 1) == ";")
                    continue
                if RegExMatch(line, "i)^(\w+)\s*:=\s*([^|]+)\s*(?:\|\s*(.*))?$", &varMatch) {
                    k := Trim(varMatch[1])
                    defVal := Trim(varMatch[2])
                    desc := varMatch.Count >= 3 ? Trim(varMatch[3]) : k
                    curVal := config.Get("pattern_" patternName, k, defVal)
                    settings.Push(Map("key", k, "default", defVal, "desc", desc, "value", curVal))
                }
            }
        }
        return settings
    }

    static OnGetPatternSettings(payload, meta) {
        pName := payload.Has("pattern") ? String(payload["pattern"]) : config.Get("alt", "pattern", "general_booster")
        settings := this.parse_pattern_settings(pName)
        return Map("status", "ok", "pattern", pName, "settings", settings)
    }

    static OnSavePatternSettings(payload, meta) {
        if (!payload.Has("pattern") || !payload.Has("settings"))
            throw Error("Missing pattern or settings in payload")
        pName := String(payload["pattern"])
        settingsMap := payload["settings"]

        for k, v in settingsMap {
            config.Set("pattern_" pName, String(k), v)
        }
        config.WriteIni()
        return Map("status", "ok", "pattern", pName)
    }

    static OnGetState(payload, meta) {
        return StateManager.Get("alt")
    }

    static OnUpdateSetting(payload, meta) {
        if (!payload.Has("key") || !payload.Has("value"))
            throw Error("Missing key or value in payload")

        key := String(payload["key"])
        val := payload["value"]

        config.Set("alt", key, val)
        config.WriteIni()

        StateManager.Set("alt", key, val)

        if (IsSet(process_manager)) {
            try process_manager.broadcast_setting("alt", key, val)
        }

        return Map("status", "ok", "key", key, "value", val)
    }

    static OnTestJoinPrivateServer(payload, meta) {
        altState := StateManager.Get("alt")
        link := Trim(String(altState.Has("priv_server") ? altState["priv_server"] : ""))
        if (link == "")
            throw Error("Please enter a Private Server link or join code first!")

        alt_script := "scripts\alt\alt_macro.ahk"
        if (IsSet(process_manager) && process_manager.processes.Has(alt_script)) {
            alt_proc := process_manager.processes[alt_script]
            if (alt_proc.HasOwnProp("pid") && ProcessExist(alt_proc.pid)) {
                IPC.send_message("ahk_class AutoHotkey ahk_pid " alt_proc.pid, 1, Map("action", "test_join_server", "link", link))
                return Map("status", "ok", "link", link, "mode", "delegated")
            }
        }

        SetTimer(() => this.FallbackTestJoin(link), -10)
        return Map("status", "ok", "link", link, "mode", "direct")
    }

    static FallbackTestJoin(link) {
        try {
            roblox.close()
            roblox.join(link)
            loop 60 {
                if (roblox.get_hwnd()) {
                    roblox.activate()
                    break
                }
                Sleep(1000)
            }
        }
    }
}
