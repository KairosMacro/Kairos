#Requires AutoHotkey v2.0

#Include "..\..\lib\state_manager.ahk"
#Include "..\..\lib\utils\config.ahk"

class TrackerFeature {
    static Init(router) {
        config.Load()

        passivesRaw := config.Get("tracker", "passives", "")
        stateMap := Map("passives", passivesRaw)

        StateManager.RegisterSlice("tracker", stateMap)

        router.Register("tracker:get_state", ObjBindMethod(this, "OnGetState"))
        router.Register("tracker:save_order", ObjBindMethod(this, "OnSaveOrder"))
        router.Register("tracker:toggle_passive", ObjBindMethod(this, "OnTogglePassive"))
    }

    static OnGetState(payload, meta) {
        return StateManager.Get("tracker")
    }

    static OnSaveOrder(payload, meta) {
        if (!payload.Has("passives"))
            throw Error("Missing passives in payload")

        passivesStr := String(payload["passives"])
        config.Set("tracker", "passives", passivesStr)
        config.WriteIni()

        StateManager.Set("tracker", "passives", passivesStr)

        if (IsSet(process_manager)) {
            try process_manager.broadcast_setting("tracker", "passives", passivesStr)
        }

        return Map("status", "ok", "passives", passivesStr)
    }

    static OnTogglePassive(payload, meta) {
        if (!payload.Has("key") || !payload.Has("value"))
            throw Error("Missing key or value in payload")

        key := String(payload["key"])
        val := Integer(payload["value"])

        current := config.Get("tracker", "passives", "")
        list := StrSplit(current, "|")
        newList := []

        for item in list {
            if (item != "" && item != key)
                newList.Push(item)
        }

        if (val)
            newList.Push(key)

        saveStr := ""
        for item in newList
            saveStr .= (A_Index > 1 ? "|" : "") item

        config.Set("tracker", "passives", saveStr)
        config.WriteIni()
        StateManager.Set("tracker", "passives", saveStr)

        if (IsSet(process_manager)) {
            try process_manager.broadcast_setting("tracker", "passives", saveStr)
        }

        return Map("status", "ok", "key", key, "value", val, "passives", saveStr)
    }
}
