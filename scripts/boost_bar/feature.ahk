#Requires AutoHotkey v2.0

#Include "..\..\lib\state_manager.ahk"
#Include "..\..\lib\utils\config.ahk"

class BoostBarFeature {
    static Init(router) {
        config.Load()

        stateMap := Map()
        Loop 7 {
            i := A_Index
            stateMap["slot_active_" i] := Integer(config.Get("boost_bar", "slot_active_" i, 0))
            stateMap["slot_timer_" i] := Integer(config.Get("boost_bar", "slot_timer_" i, 100))
            stateMap["slot_timer_unit_" i] := config.Get("boost_bar", "slot_timer_unit_" i, "ms")
            stateMap["slot_mode_" i] := config.Get("boost_bar", "slot_mode_" i, "Timer")
            qid := config.Get("boost_bar", "slot_queue_id_" i, "jellybeans")
            handle := config.Get("boost_bar", "slot_network_handle_" i, "jellybeans")
            if (qid == "")
                qid := "jellybeans"
            if (handle == "")
                handle := "jellybeans"
            stateMap["slot_queue_id_" i] := qid
            stateMap["slot_network_handle_" i] := handle
        }
        stateMap["slot_unit_timer"] := config.Get("boost_bar", "slot_unit_timer", "ms")
        stateMap["show_when_active"] := Integer(config.Get("boost_bar", "show_when_active", 1))
        stateMap["hide_when_running"] := Integer(config.Get("boost_bar", "hide_when_running", 0))
        stateMap["pattern_sync_timeout"] := Integer(config.Get("boost_bar", "pattern_sync_timeout", config.Get("communicator", "pattern_sync_timeout", 10)))
        stateMap["delay_main_start_until_alts"] := Integer(config.Get("boost_bar", "delay_main_start_until_alts", config.Get("communicator", "delay_main_start_until_alts", 0)))
        stateMap["comms_style"] := config.Get("boost_bar", "comms_style", "Dweet")

        StateManager.RegisterSlice("boost_bar", stateMap)

        router.Register("boost_bar:get_state", ObjBindMethod(this, "OnGetState"))
        router.Register("boost_bar:update_setting", ObjBindMethod(this, "OnUpdateSetting"))
        router.Register("boost_bar:set_slot_mode", ObjBindMethod(this, "OnSetSlotMode"))
    }

    static OnGetState(payload, meta) {
        return StateManager.Get("boost_bar")
    }

    static OnUpdateSetting(payload, meta) {
        if (!payload.Has("key") || !payload.Has("value"))
            throw Error("Missing key or value in payload")

        key := String(payload["key"])
        val := payload["value"]

        config.Set("boost_bar", key, val)
        config.WriteIni()

        StateManager.Set("boost_bar", key, val)

        if (IsSet(process_manager)) {
            try process_manager.broadcast_setting("boost_bar", key, val)
        }

        return Map("status", "ok", "key", key, "value", val)
    }

    static OnSetSlotMode(payload, meta) {
        if (!payload.Has("slot") || !payload.Has("mode"))
            throw Error("Missing slot or mode in payload")

        slotNum := Integer(payload["slot"])
        modeStr := String(payload["mode"])

        key := "slot_mode_" slotNum
        config.Set("boost_bar", key, modeStr)
        config.WriteIni()

        StateManager.Set("boost_bar", key, modeStr)

        if (IsSet(process_manager)) {
            try process_manager.broadcast_setting("boost_bar", key, modeStr)
        }

        return Map("status", "ok", "slot", slotNum, "mode", modeStr)
    }
}
