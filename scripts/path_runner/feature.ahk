#Requires AutoHotkey v2.0

#Include "..\..\lib\state_manager.ahk"
#Include "..\..\lib\utils\config.ahk"
#Include "..\..\lib\core\path_runner.ahk"

class PathRunnerFeature {
    static FieldSize := Map(
        "sunflower", { width: 33, height: 20 },
        "dandelion", { width: 36, height: 18 },
        "mushroom", { width: 32, height: 23 },
        "blueflower", { width: 43, height: 17 },
        "clover", { width: 29, height: 26 },
        "strawberry", { width: 22, height: 26 },
        "spider", { width: 28, height: 26 },
        "bamboo", { width: 39, height: 18 },
        "pineapple", { width: 33, height: 23 },
        "stump", { width: 11, height: 9 },
        "cactus", { width: 33, height: 18 },
        "pumpkin", { width: 33, height: 17 },
        "pinetree", { width: 31, height: 23 },
        "rose", { width: 31, height: 20 },
        "mountaintop", { width: 24, height: 28 },
        "pepper", { width: 27, height: 21 },
        "coconut", { width: 30, height: 21 }
    )

    static Init(router) {
        config.Load()

        stateMap := Map()
        stateMap["category"] := config.Get("path_runner", "category", "Patterns")
        stateMap["selected_file"] := config.Get("path_runner", "selected_file", "general_booster.ahk")
        stateMap["default_field"] := config.Get("path_runner", "default_field", config.Get("alt", "default_field", "pepper"))
        stateMap["move_speed"] := config.Get("path_runner", "move_speed", config.Get("alt", "move_speed", 29))
        stateMap["pattern_size"] := Integer(config.Get("path_runner", "pattern_size", config.Get("alt", "pattern_size", 1)))
        stateMap["pattern_width"] := Integer(config.Get("path_runner", "pattern_width", config.Get("alt", "pattern_width", 1)))
        stateMap["sprinkler_location"] := config.Get("path_runner", "sprinkler_location", "Center")
        stateMap["sprinkler_distance"] := Integer(config.Get("path_runner", "sprinkler_distance", 1))
        stateMap["rot_lr_amount"] := Integer(config.Get("path_runner", "rot_lr_amount", config.Get("alt", "rot_lr_amount", 0)))
        stateMap["rot_lr_dir"] := config.Get("path_runner", "rot_lr_dir", config.Get("alt", "rot_lr_dir", "Right"))
        stateMap["camera_pitch"] := Integer(config.Get("path_runner", "camera_pitch", config.Get("alt", "camera_pitch", 4)))
        stateMap["alt_number"] := Integer(config.Get("path_runner", "alt_number", config.Get("alt", "alt_number", 1)))
        stateMap["shift_lock"] := Integer(config.Get("path_runner", "shift_lock", config.Get("alt", "shift_lock", 0)))
        stateMap["use_tool"] := Integer(config.Get("path_runner", "use_tool", config.Get("alt", "use_tool", 1)))
        stateMap["simulate_field_setup"] := Integer(config.Get("path_runner", "simulate_field_setup", 0))
        stateMap["loops"] := Integer(config.Get("path_runner", "loops", 1))
        stateMap["runner_status"] := "Idle - Ready to run"

        StateManager.RegisterSlice("path_runner", stateMap)

        router.Register("path_runner:get_state", ObjBindMethod(this, "OnGetState"))
        router.Register("path_runner:update_setting", ObjBindMethod(this, "OnUpdateSetting"))
        router.Register("path_runner:get_files", ObjBindMethod(this, "OnGetFiles"))
        router.Register("path_runner:run_file", ObjBindMethod(this, "OnRunFile"))
        router.Register("path_runner:stop_file", ObjBindMethod(this, "OnStopFile"))
        router.Register("path_runner:pause_file", ObjBindMethod(this, "OnPauseFile"))
        router.Register("path_runner:get_field_dims", ObjBindMethod(this, "OnGetFieldDims"))
        router.Register("path_runner:get_pattern_settings", ObjBindMethod(this, "OnGetPatternSettings"))
        router.Register("path_runner:save_pattern_settings", ObjBindMethod(this, "OnSavePatternSettings"))
    }

    static OnGetState(payload, meta) {
        return StateManager.Get("path_runner")
    }

    static OnUpdateSetting(payload, meta) {
        if (!payload.Has("key") || !payload.Has("value"))
            throw Error("Missing key or value in payload")

        key := String(payload["key"])
        val := payload["value"]

        config.Set("path_runner", key, val)
        config.WriteIni()

        StateManager.Set("path_runner", key, val)

        if (IsSet(process_manager)) {
            try process_manager.broadcast_setting("path_runner", key, val)
        }

        return Map("status", "ok", "key", key, "value", val)
    }

    static OnGetFiles(payload, meta) {
        cat := payload.Has("category") ? String(payload["category"]) : "Patterns"
        files := []
        dir := ""

        if InStr(cat, "Patterns") {
            dir := A_WorkingDir "\patterns"
            Loop Files dir "\*.ahk"
                files.Push(A_LoopFileName)
        } else if InStr(cat, "Goto Field") {
            dir := A_WorkingDir "\paths\goto_field"
            Loop Files dir "\*.ahk"
                files.Push(A_LoopFileName)
        } else if InStr(cat, "All Paths") {
            dir := A_WorkingDir "\paths"
            Loop Files dir "\*.ahk", "R" {
                relPath := StrReplace(A_LoopFileFullPath, dir "\", "")
                files.Push(relPath)
            }
        }

        return Map("status", "ok", "files", files)
    }

    static OnGetFieldDims(payload, meta) {
        field := payload.Has("field") ? String(payload["field"]) : "pepper"
        f := StrLower(StrReplace(field, " "))
        dims := this.FieldSize.Has(f) ? this.FieldSize[f] : { width: 30, height: 20 }
        return Map("status", "ok", "width", dims.width, "height", dims.height)
    }

    static status_timer := 0

    static CheckRunnerStatus() {
        if (!Path.IsRunning()) {
            if (PathRunnerFeature.status_timer) {
                SetTimer(PathRunnerFeature.status_timer, 0)
                PathRunnerFeature.status_timer := 0
            }
            StateManager.Set("path_runner", "runner_status", "Idle - Ready to run")
        }
    }

    static ResolveFilePath(cat, selected_file) {
        if InStr(cat, "Patterns")
            targetDir := A_WorkingDir "\patterns\"
        else if InStr(cat, "Goto Field")
            targetDir := A_WorkingDir "\paths\goto_field\"
        else
            targetDir := A_WorkingDir "\paths\"

        f := targetDir selected_file
        if FileExist(f)
            return f
        if !RegExMatch(f, "i)\.ahk$") && FileExist(f ".ahk")
            return f ".ahk"
        return ""
    }

    static OnRunFile(payload, meta) {
        cat := StateManager.Get("path_runner", "category", "Patterns")
        selected_file := StateManager.Get("path_runner", "selected_file", "general_booster.ahk")
        filePath := this.ResolveFilePath(cat, selected_file)
        if (!filePath || !FileExist(filePath))
            throw Error("File not found: " selected_file)

        content := FileRead(filePath, "UTF-8")
        loops := Integer(StateManager.Get("path_runner", "loops", 1))
        simSetup := Integer(StateManager.Get("path_runner", "simulate_field_setup", 0))

        if !Path.Run(content, selected_file, , loops, simSetup, "path_runner")
            throw Error("Failed to start path runner process: " (Path.last_error || "Unknown error"))

        StateManager.Set("path_runner", "runner_status", "Running: " selected_file)
        if (!this.status_timer) {
            this.status_timer := ObjBindMethod(this, "CheckRunnerStatus")
        }
        SetTimer(this.status_timer, 500)
        return Map("status", "ok", "message", "Started " selected_file)
    }

    static OnStopFile(payload, meta) {
        if (this.status_timer) {
            SetTimer(this.status_timer, 0)
            this.status_timer := 0
        }
        Path.End()
        try Click("up")
        StateManager.Set("path_runner", "runner_status", "Idle - Ready to run")
        return Map("status", "ok", "message", "Stopped path execution")
    }

    static OnPauseFile(payload, meta) {
        if !Path.IsRunning()
            return Map("status", "ok", "message", "Not running")

        currentStatus := StateManager.Get("path_runner", "runner_status", "")
        if InStr(currentStatus, "Paused") {
            Path.Resume()
            StateManager.Set("path_runner", "runner_status", "Running: " StateManager.Get("path_runner", "selected_file", ""))
        } else {
            Path.Pause()
            StateManager.Set("path_runner", "runner_status", "Paused")
        }
        return Map("status", "ok", "message", "Toggled pause")
    }

    static parse_pattern_settings(patternName) {
        patternName := RegExReplace(patternName, "\.ahk$")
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
        pName := RegExReplace(pName, "\.ahk$")
        settings := this.parse_pattern_settings(pName)
        return Map("status", "ok", "pattern", pName, "settings", settings)
    }

    static OnSavePatternSettings(payload, meta) {
        if (!payload.Has("pattern") || !payload.Has("settings"))
            throw Error("Missing pattern or settings in payload")
        pName := RegExReplace(String(payload["pattern"]), "\.ahk$")
        settingsMap := payload["settings"]

        for k, v in settingsMap {
            config.Set("pattern_" pName, String(k), v)
            if (IsSet(process_manager)) {
                try process_manager.broadcast_setting("pattern_" pName, String(k), v)
            }
        }
        config.WriteIni()
        return Map("status", "ok", "pattern", pName)
    }
}
