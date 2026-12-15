#Requires AutoHotkey v2.0

#Include "..\..\lib\state_manager.ahk"
#Include "..\..\lib\utils\config.ahk"

class CommsFeature {
    static Logs := []
    static Router := ""
    static WanInvite := ""

    static Init(router) {
        this.Router := router
        config.Load()

        topic := config.Get("communicator", "wan_topic", "")
        if (topic == "") {
            topic := "k_" Format("{:08X}{:08X}", Random(0, 0xFFFFFFFF), Random(0, 0xFFFFFFFF))
            config.Set("communicator", "wan_topic", topic)
            config.WriteIni()
        }

        lanToken := config.Get("communicator", "lan_token", "")
        if (lanToken == "") {
            lanToken := "t_" Format("{:08X}{:08X}", Random(0, 0xFFFFFFFF), Random(0, 0xFFFFFFFF))
            config.Set("communicator", "lan_token", lanToken)
            config.WriteIni()
        }

        accountType := config.Get("main", "account_type", "Main")
        roleVal := (accountType == "Main") ? 1 : 2
        localIp := this.GetLocalIP()
        commsEnabled := Integer(config.Get("communicator", "communication_enabled", 0))
        initialStatus := commsEnabled ? ((roleVal == 1) ? "Launching..." : "Connecting...") : "Disconnected"
        initialColor := commsEnabled ? "FFC107" : "6b7280"

        stateMap := Map(
            "communication_enabled", commsEnabled,
            "role", roleVal,
            "role_name", (roleVal == 1 ? "Main (Server)" : "Alt (Client)"),
            "main_ipc", Integer(config.Get("communicator", "main_ipc", 1)),
            "main_lan", Integer(config.Get("communicator", "main_lan", 1)),
            "main_wan", Integer(config.Get("communicator", "main_wan", 1)),
            "lan_port", config.Get("communicator", "lan_port", "8765"),
            "lan_token", lanToken,
            "local_ip", localIp,
            "wan_broker", config.Get("communicator", "broker_address", "broker.emqx.io"),
            "wan_port", config.Get("communicator", "wan_port", "1883"),
            "wan_topic", topic,
            "channel_token", topic,
            "status_text", initialStatus,
            "status_color", initialColor,
            "is_running", 0,
            "is_connected", 0,
            "main_id", config.Get("communicator", "main_id", "Main"),
            "alt_id", config.Get("communicator", "alt_id", "Alt_1"),
            "alt_mode", Integer(config.Get("communicator", "alt_mode", 1)),
            "allow_remote_control", Integer(config.Get("alt", "allow_remote_control", 1)),
            "allow_remote_start", Integer(config.Get("alt", "allow_remote_start", 1)),
            "allow_remote_pause", Integer(config.Get("alt", "allow_remote_pause", 1)),
            "allow_remote_stop", Integer(config.Get("alt", "allow_remote_stop", 1)),
            "close_roblox_on_remote_stop", Integer(config.Get("alt", "close_roblox_on_remote_stop", 0)),
            "alt_pipe_tx", config.Get("communicator", "alt_pipe_tx", "\\.\pipe\kairos_main_rx"),
            "alt_ip", config.Get("communicator", "alt_ip", ""),
            "alt_port", config.Get("communicator", "alt_port", "8765"),
            "alt_token", config.Get("communicator", "alt_token", ""),
            "alt_wan_broker", config.Get("communicator", "alt_wan_broker", "broker.emqx.io"),
            "alt_wan_port", config.Get("communicator", "alt_wan_port", "1883"),
            "alt_wan_topic", config.Get("communicator", "alt_wan_topic", ""),
            "alt_wan_rsa", config.Get("communicator", "alt_wan_rsa", "")
        )

        StateManager.RegisterSlice("communicator", stateMap)

        router.Register("comms:get_state", ObjBindMethod(this, "OnGetState"))
        router.Register("comms:update_setting", ObjBindMethod(this, "OnUpdateSetting"))
        router.Register("comms:generate_token", ObjBindMethod(this, "OnGenerateToken"))
        router.Register("comms:generate_lan_token", ObjBindMethod(this, "OnGenerateLanToken"))
        router.Register("comms:get_logs", ObjBindMethod(this, "OnGetLogs"))
        router.Register("comms:clear_logs", ObjBindMethod(this, "OnClearLogs"))
        router.Register("comms:get_wan_export", ObjBindMethod(this, "OnGetWanExport"))
        router.Register("comms:launch_alts", ObjBindMethod(this, "OnLaunchAlts"))
        router.Register("comms:pause_alts", ObjBindMethod(this, "OnPauseAlts"))
        router.Register("comms:stop_alts", ObjBindMethod(this, "OnStopAlts"))
        router.Register("comms:test_comms", ObjBindMethod(this, "OnTestComms"))
        router.Register("comms:test_buffs", ObjBindMethod(this, "OnTestBuffs"))
        router.Register("comms:inspect_buffs", ObjBindMethod(this, "OnInspectBuffs"))
    }

    static LogMessage(msg) {
        ts := FormatTime(A_Now, "HH:mm:ss")
        entry := "[" ts "] " msg
        this.Logs.Push(entry)
        if (this.Logs.Length > 200)
            this.Logs.RemoveAt(1)
        if (this.Router) {
            try this.Router.Broadcast("comms:log", Map("entry", entry))
        }
        return entry
    }

    static GetLocalIP() {
        try {
            addresses := SysGetIPAddresses()
            bestIp := "127.0.0.1"
            for _, addr in addresses {
                if (addr == "127.0.0.1" || InStr(addr, ":") || addr == "")
                    continue
                if (SubStr(addr, 1, 8) == "192.168.")
                    return addr
                if (SubStr(addr, 1, 3) == "10." && SubStr(addr, 1, 4) != "100.")
                    bestIp := addr
                else if (bestIp == "127.0.0.1" && SubStr(addr, 1, 4) != "100.")
                    bestIp := addr
            }
            if (bestIp != "127.0.0.1")
                return bestIp
            for _, addr in addresses {
                if (addr != "127.0.0.1" && !InStr(addr, ":") && addr != "")
                    return addr
            }
            return "127.0.0.1"
        } catch {
            return "127.0.0.1"
        }
    }

    static OnLaunchAlts(payload, meta) {
        if (IsSet(kairos_main))
            kairos_main.send_network_command("running")
        msg := this.LogMessage("[REMOTE] Sent LAUNCH signal to connected alts.")
        return Map("status", "ok", "action", "launch_alts", "log", msg)
    }

    static OnPauseAlts(payload, meta) {
        if (IsSet(kairos_main))
            kairos_main.send_network_command("paused")
        msg := this.LogMessage("[REMOTE] Sent PAUSE signal to connected alts.")
        return Map("status", "ok", "action", "pause_alts", "log", msg)
    }

    static OnStopAlts(payload, meta) {
        if (IsSet(kairos_main))
            kairos_main.send_network_command("stopped")
        msg := this.LogMessage("[REMOTE] Sent STOP signal to connected alts.")
        return Map("status", "ok", "action", "stop_alts", "log", msg)
    }

    static OnTestComms(payload, meta) {
        if (IsSet(process_manager)) {
            main_tag := config.Get("communicator", "main_id", "Main")
            test_payload := JSON.stringify(Map("action", "ping_test", "timestamp", A_TickCount, "sender", main_tag))
            for script_path, proc_info in process_manager.processes {
                if InStr(script_path, "comms.ahk") {
                    IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, Map("action", "send_network_message", "payload", test_payload))
                    break
                }
            }
        }
        msg := this.LogMessage("[TEST] Ping test sent across active channels.")
        return Map("status", "ok", "action", "test_comms", "log", msg)
    }

    static OnTestBuffs(payload, meta) {
        if (IsSet(process_manager)) {
            mock_data := Map("action", "sync_buff_data", "data", Map("mock_buff", 1), "timestamp", A_TickCount)
            mock_payload := JSON.stringify(mock_data)
            for script_path, proc_info in process_manager.processes {
                if InStr(script_path, "comms.ahk") {
                    IPC.send_message("ahk_class AutoHotkey ahk_pid " proc_info.pid, 1, Map("action", "send_network_message", "payload", mock_payload))
                    break
                }
            }
        }
        msg := this.LogMessage("[BUFF] Broadcasted mock buff sync packet.")
        return Map("status", "ok", "action", "test_buffs", "log", msg)
    }

    static OnInspectBuffs(payload, meta) {
        remote_info := (IsSet(kairos_main) && kairos_main.HasOwnProp("latest_remote_sender") && kairos_main.latest_remote_sender != "") 
            ? ("Peer " kairos_main.latest_remote_sender " synced @ " kairos_main.latest_remote_time)
            : "0 remote peers synced."
        msg := this.LogMessage("[BUFF] Inspecting active peer buff synchronization table... " remote_info)
        return Map("status", "ok", "action", "inspect_buffs", "log", msg)
    }

    static OnGetState(payload, meta) {
        return StateManager.Get("communicator")
    }

    static OnUpdateSetting(payload, meta) {
        if (!payload.Has("key") || !payload.Has("value"))
            throw Error("Missing key or value in payload")

        key := String(payload["key"])
        val := payload["value"]

        section := (SubStr(key, 1, 6) == "allow_" || key == "close_roblox_on_remote_stop") ? "alt" : "communicator"

        config.Set(section, key, val)
        config.WriteIni()

        StateManager.Set("communicator", key, val)
        if (section == "alt")
            StateManager.Set("alt", key, val)

        if (key == "communication_enabled") {
            is_main := (config.Get("main", "account_type", "Main") == "Main")
            if (Integer(val)) {
                StateManager.Set("communicator", "status_text", is_main ? "Launching..." : "Connecting...")
                StateManager.Set("communicator", "status_color", "FFC107")
            } else {
                StateManager.Set("communicator", "status_text", "Disconnected")
                StateManager.Set("communicator", "status_color", "6b7280")
                StateManager.Set("communicator", "is_connected", 0)
                StateManager.Set("communicator", "is_running", 0)
            }
        }

        if (IsSet(process_manager)) {
            try process_manager.broadcast_setting(section, key, val)
        }

        return Map("status", "ok", "key", key, "value", val)
    }

    static OnGenerateToken(payload, meta) {
        newToken := "k_" Format("{:08X}{:08X}", Random(0, 0xFFFFFFFF), Random(0, 0xFFFFFFFF))
        config.Set("communicator", "wan_topic", newToken)
        config.Set("communicator", "channel_token", newToken)
        config.WriteIni()

        StateManager.Set("communicator", "wan_topic", newToken)
        StateManager.Set("communicator", "channel_token", newToken)
        return Map("status", "ok", "token", newToken)
    }

    static OnGenerateLanToken(payload, meta) {
        newToken := "t_" Format("{:08X}{:08X}", Random(0, 0xFFFFFFFF), Random(0, 0xFFFFFFFF))
        config.Set("communicator", "lan_token", newToken)
        config.WriteIni()

        StateManager.Set("communicator", "lan_token", newToken)
        return Map("status", "ok", "token", newToken)
    }

    static OnGetLogs(payload, meta) {
        return Map("status", "ok", "logs", this.Logs)
    }

    static OnClearLogs(payload, meta) {
        this.Logs := []
        return Map("status", "ok")
    }

    static OnGetWanExport(payload, meta) {
        invite := this.WanInvite
        if (!IsObject(invite) || !ProcessExist(invite["router_pid"])
            || !config.Get("communicator", "communication_enabled", 0)
            || !config.Get("communicator", "main_wan", 0)
            || config.Get("main", "account_type", "Main") != "Main")
            throw Error("Enable Internet (WAN) on Main and wait for its router before copying.")

        wanMap := Map(
            "broker", invite["resolved_broker"],
            "port", invite["port"],
            "topic", invite["topic"],
            "rsa", invite["token"]
        )
        exportMap := Map(
            "v", 1,
            "wan", wanMap
        )
        jsonStr := JSON.stringify(exportMap)
        A_Clipboard := jsonStr
        return Map("status", "ok", "json", jsonStr)
    }
}
