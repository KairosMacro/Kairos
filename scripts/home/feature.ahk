#Requires AutoHotkey v2.0

#Include "..\..\lib\state_manager.ahk"
#Include "..\..\lib\utils\config.ahk"

class HomeFeature {
    static Init(router) {
        config.Load()

        StateManager.RegisterSlice("home", Map("is_running", 0, "is_paused", 0,
            "presets", config.GetPresets(),
            "current_preset", config.currentPreset,
            "account_type", config.Get("main", "account_type", "Main"),
            "alt_macro_enabled", Integer(config.Get("main", "alt_macro_enabled", 0)),
            "tracker_enabled", Integer(config.Get("main", "tracker_enabled", 0)),
            "warns_enabled", Integer(config.Get("main", "warns_enabled", 0)),
            "boost_bar_enabled", Integer(config.Get("main", "boost_bar_enabled", 0)),
            "stat_monitor_enabled", Integer(config.Get("main", "stat_monitor_enabled", 0)),
            "key_alignment_enabled", Integer(config.Get("main", "key_alignment_enabled", 0)),
            "magnifier_enabled", Integer(config.Get("main", "magnifier_enabled", 0))
        ))

        router.Register("home:get_state", ObjBindMethod(this, "OnGetState"))
        router.Register("home:toggle_feature", ObjBindMethod(this, "OnToggleFeature"))
        router.Register("home:load_preset", ObjBindMethod(this, "OnLoadPreset"))
        router.Register("home:create_preset", ObjBindMethod(this, "OnCreatePreset"))
        router.Register("home:delete_preset", ObjBindMethod(this, "OnDeletePreset"))
        router.Register("home:export_config", ObjBindMethod(this, "OnExportConfig"))
        router.Register("home:import_config", ObjBindMethod(this, "OnImportConfig"))
        router.Register("home:set_account_type", ObjBindMethod(this, "OnSetAccountType"))
        router.Register("system:set_account_type", ObjBindMethod(this, "OnSetAccountType"))
    }

    static OnGetState(payload, meta) {
        return StateManager.Get("home")
    }

    static OnToggleFeature(payload, meta) {
        if (!payload.Has("feature"))
            throw Error("Missing 'feature' in payload")

        feat := payload["feature"]
        val := payload.Has("value") ? Integer(payload["value"]) : 0

        config.Set("main", feat, val)
        config.WriteIni()

        StateManager.Set("home", feat, val)

        if (IsSet(process_manager)) {
            try process_manager.broadcast_setting("main", feat, val)
        }

        return Map("feature", feat, "value", val, "success", true)
    }

    static OnLoadPreset(payload, meta) {
        presetName := payload.Has("name") ? payload["name"] : "config"
        config.SetPreset(presetName)

        if (IsSet(KairosUI)) {
            KairosUI.SyncAllSlices()
        } else {
            this._SyncConfigToState()
        }

        if (IsSet(kairos_main)) {
            try kairos_main.restart_modules()
        }

        return StateManager.Get("home")
    }

    static OnCreatePreset(payload, meta) {
        if (!payload.Has("name") || Trim(payload["name"]) == "")
            throw Error("Profile name cannot be empty.")

        presetName := Trim(payload["name"])
        presetName := RegExReplace(presetName, "[^\w\-]", "")
        if (presetName == "")
            throw Error("Invalid profile name.")
        if (StrLower(presetName) == "global")
            throw Error("Reserved profile name.")

        presetPath := A_WorkingDir "\settings\" presetName ".ini"
        if FileExist(presetPath)
            throw Error("Profile '" presetName "' already exists.")

        currPath := config.path
        if FileExist(currPath)
            FileCopy(currPath, presetPath, 1)
        else
            config.WriteIni()

        config.SetPreset(presetName)
        if (IsSet(KairosUI)) {
            KairosUI.SyncAllSlices()
        } else {
            this._SyncConfigToState()
        }

        if (IsSet(kairos_main)) {
            try kairos_main.restart_modules()
        }

        return StateManager.Get("home")
    }

    static OnDeletePreset(payload, meta) {
        if (!payload.Has("name"))
            throw Error("Missing profile name.")

        presetName := payload["name"]
        if (StrLower(presetName) == "config" || StrLower(presetName) == "global")
            throw Error("Cannot delete default profile.")

        presetPath := A_WorkingDir "\settings\" presetName ".ini"
        if FileExist(presetPath)
            FileDelete(presetPath)

        if (config.currentPreset == presetName) {
            config.SetPreset("config")
            if (IsSet(KairosUI)) {
                KairosUI.SyncAllSlices()
            } else {
                this._SyncConfigToState()
            }
            if (IsSet(kairos_main)) {
                try kairos_main.restart_modules()
            }
        } else {
            this._SyncConfigToState()
        }

        return StateManager.Get("home")
    }

    static OnExportConfig(payload, meta) {
        defaultName := config.currentPreset ".ini"
        selectedPath := FileSelect("S16", defaultName, "Export Profile Configuration", "Configuration Files (*.ini)")
        if (selectedPath == "")
            return Map("cancelled", true)

        if (!RegExMatch(selectedPath, "\.ini$"))
            selectedPath .= ".ini"

        FileCopy(config.path, selectedPath, 1)
        return Map("success", true, "path", selectedPath, "preset", config.currentPreset)
    }

    static OnImportConfig(payload, meta) {
        selectedPath := FileSelect("3", , "Import Profile Configuration", "Configuration Files (*.ini)")
        if (selectedPath == "" || !FileExist(selectedPath))
            return Map("cancelled", true)

        SplitPath(selectedPath, &outFileName, , , &outNameNoExt)
        if (StrLower(outNameNoExt) == "global")
            throw Error("Cannot import reserved file name.")

        destPath := A_WorkingDir "\settings\" outNameNoExt ".ini"
        FileCopy(selectedPath, destPath, 1)

        config.SetPreset(outNameNoExt)
        if (IsSet(KairosUI)) {
            KairosUI.SyncAllSlices()
        } else {
            this._SyncConfigToState()
        }

        if (IsSet(kairos_main)) {
            try kairos_main.restart_modules()
        }

        return StateManager.Get("home")
    }

    static OnSetAccountType(payload, meta) {
        accType := payload.Has("account_type") ? payload["account_type"] : "Main"
        config.Set("main", "account_type", accType)
        config.WriteIni()

        StateManager.Set("home", "account_type", accType)
        StateManager.Set("app", "account_type", accType)

        roleVal := (accType == "Main") ? 1 : 2
        StateManager.Set("communicator", "role", roleVal)
        StateManager.Set("communicator", "role_name", (roleVal == 1 ? "Main (Server)" : "Alt (Client)"))

        if (IsSet(KairosUI)) {
            KairosUI.SyncAllSlices()
        } else {
            this._SyncConfigToState()
        }

        if (IsSet(kairos_main)) {
            try kairos_main.switch_account_mode(accType)
        } else if (IsSet(process_manager)) {
            try process_manager.broadcast_setting("main", "account_type", accType)
        }

        return Map("account_type", accType, "success", true)
    }

    static _SyncConfigToState() {
        StateManager.Update("home", Map(
            "presets", config.GetPresets(),
            "current_preset", config.currentPreset,
            "account_type", config.Get("main", "account_type", "Main"),
            "alt_macro_enabled", Integer(config.Get("main", "alt_macro_enabled", 0)),
            "tracker_enabled", Integer(config.Get("main", "tracker_enabled", 0)),
            "warns_enabled", Integer(config.Get("main", "warns_enabled", 0)),
            "boost_bar_enabled", Integer(config.Get("main", "boost_bar_enabled", 0)),
            "stat_monitor_enabled", Integer(config.Get("main", "stat_monitor_enabled", 0)),
            "key_alignment_enabled", Integer(config.Get("main", "key_alignment_enabled", 0)),
            "magnifier_enabled", Integer(config.Get("main", "magnifier_enabled", 0))
        ))
    }
}
