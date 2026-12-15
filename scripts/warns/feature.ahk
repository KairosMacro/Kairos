#Requires AutoHotkey v2.0

#Include "..\..\lib\state_manager.ahk"
#Include "..\..\lib\utils\config.ahk"
#Include "..\..\lib\utils\audio.ahk"

class WarnsFeature {
    static SoundPlayer := 0

    static WarnKeys := [
        "precise", "smoothie", "pop", "scorch", "shower",
        "morph", "gummy", "baller", "combo", "combo_buff", "x_flame"
    ]

    static DefaultAudioMap := Map(
        "precise", "assets\audio\precision.mp3",
        "smoothie", "assets\audio\smoothie.mp3",
        "gummy", "assets\audio\gummy_star.mp3",
        "pop", "assets\audio\pop_star.mp3",
        "scorch", "assets\audio\scorch_star.mp3",
        "shower", "assets\audio\shower.mp3",
        "morph", "assets\audio\gummy_morph.mp3",
        "baller", "assets\audio\baller.mp3",
        "combo", "assets\audio\coco_combo.mp3",
        "combo_buff", "assets\audio\fred.mp3",
        "x_flame", "assets\audio\x_flame.mp3"
    )

    static ResolveAudioPath(filePath) {
        if (filePath == "")
            return ""

        filePath := StrReplace(filePath, "/", "\")
        if FileExist(filePath)
            return filePath
        if FileExist(A_WorkingDir "\" filePath)
            return A_WorkingDir "\" filePath

        fileName := RegExReplace(filePath, ".*\\")
        if FileExist(A_WorkingDir "\assets\audio\" fileName)
            return A_WorkingDir "\assets\audio\" fileName

        snakeCase := StrLower(RegExReplace(fileName, "([a-z])([A-Z])", "$1_$2"))
        if FileExist(A_WorkingDir "\assets\audio\" snakeCase)
            return A_WorkingDir "\assets\audio\" snakeCase

        return ""
    }

    static Init(router) {
        config.Load()

        stateMap := Map()
        needsSave := false
        for key in this.WarnKeys {
            stateMap[key "_enabled"] := Integer(config.Get("warns", key "_enabled", 0))
            stateMap[key "_threshold"] := Integer(config.Get("warns", key "_threshold", 25))
            stateMap[key "_volume"] := Integer(config.Get("warns", key "_volume", 25))
            stateMap[key "_play_once"] := Integer(config.Get("warns", key "_play_once", 1))

            curSound := config.Get("warns", key "_sound_file", "")
            resolved := this.ResolveAudioPath(curSound)
            if (resolved == "") {
                defFile := this.DefaultAudioMap.Has(key) ? this.DefaultAudioMap[key] : "assets\audio\precision.mp3"
                resolved := this.ResolveAudioPath(defFile)
            }
            if (resolved != "") {
                relPath := InStr(resolved, A_WorkingDir "\") ? SubStr(resolved, StrLen(A_WorkingDir "\") + 1) : resolved
                if (relPath != curSound) {
                    config.Set("warns", key "_sound_file", relPath)
                    needsSave := true
                }
                stateMap[key "_sound_file"] := relPath
            } else {
                stateMap[key "_sound_file"] := curSound
            }
        }
        if (needsSave)
            config.WriteIni()

        orderRaw := config.Get("warns", "order", "precise|smoothie|gummy|pop|scorch|shower|morph|baller|combo|combo_buff|x_flame")
        stateMap["order"] := orderRaw

        StateManager.RegisterSlice("warns", stateMap)

        router.Register("warns:get_state", ObjBindMethod(this, "OnGetState"))
        router.Register("warns:update_setting", ObjBindMethod(this, "OnUpdateSetting"))
        router.Register("warns:save_order", ObjBindMethod(this, "OnSaveOrder"))
        router.Register("warns:browse_sound", ObjBindMethod(this, "OnBrowseSound"))
        router.Register("warns:test_sound", ObjBindMethod(this, "OnTestSound"))
    }

    static OnSaveOrder(payload, meta) {
        if (!payload.Has("order"))
            throw Error("Missing order in payload")

        orderStr := String(payload["order"])
        config.Set("warns", "order", orderStr)
        config.WriteIni()

        StateManager.Set("warns", "order", orderStr)

        if (IsSet(process_manager)) {
            try process_manager.broadcast_setting("warns", "order", orderStr)
        }

        return Map("status", "ok", "order", orderStr)
    }

    static OnGetState(payload, meta) {
        return StateManager.Get("warns")
    }

    static OnUpdateSetting(payload, meta) {
        if (!payload.Has("key") || !payload.Has("value"))
            throw Error("Missing key or value in payload")

        key := String(payload["key"])
        val := payload["value"]

        config.Set("warns", key, val)
        config.WriteIni()

        StateManager.Set("warns", key, val)

        if (IsSet(process_manager)) {
            try process_manager.broadcast_setting("warns", key, val)
        }

        return Map("status", "ok", "key", key, "value", val)
    }

    static OnBrowseSound(payload, meta) {
        warnKey := payload.Has("key") ? String(payload["key"]) : ""
        currentFile := config.Get("warns", warnKey "_sound_file", "")

        initialDir := FileExist(currentFile) ? RegExReplace(currentFile, "\\[^\\]+$") : A_WorkingDir "\Assets\Audio"
        chosen := FileSelect(1, initialDir, "Select Sound for " warnKey, "Audio Files (*.mp3; *.wav)")
        if (chosen == "")
            return Map("cancelled", true)

        if InStr(chosen, A_WorkingDir "\")
            chosen := SubStr(chosen, StrLen(A_WorkingDir "\") + 1)

        config.Set("warns", warnKey "_sound_file", chosen)
        config.WriteIni()
        StateManager.Set("warns", warnKey "_sound_file", chosen)

        if (IsSet(process_manager)) {
            try process_manager.broadcast_setting("warns", warnKey "_sound_file", chosen)
        }

        return Map("status", "ok", "path", chosen)
    }

    static OnTestSound(payload, meta) {
        warnKey := payload.Has("key") ? String(payload["key"]) : ""
        vol := payload.Has("volume") ? Integer(payload["volume"]) : Integer(config.Get("warns", warnKey "_volume", 25))
        if (vol <= 0)
            return Map("status", "ok", "skipped", true, "reason", "volume is zero")
        filePath := config.Get("warns", warnKey "_sound_file", "")
        resolved := this.ResolveAudioPath(filePath)

        if (resolved == "" && this.DefaultAudioMap.Has(warnKey))
            resolved := this.ResolveAudioPath(this.DefaultAudioMap[warnKey])

        if (resolved == "" || !FileExist(resolved)) {
            fallback := "C:\Windows\Media\Windows Critical Stop.wav"
            resolved := FileExist(fallback) ? fallback : "*16"
        }

        try {
            if (FileExist(resolved)) {
                this.SoundPlayer := Audio(resolved)
                this.SoundPlayer.Play(vol)
            } else {
                SoundPlay(resolved)
            }
        } catch {
            try SoundPlay(resolved)
        }

        return Map("status", "ok", "played", resolved, "volume", vol)
    }
}
