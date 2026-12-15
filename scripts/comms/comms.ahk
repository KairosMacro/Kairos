#Requires AutoHotkey v2.0
#SingleInstance Force
#Include "..\..\lib\core\logger.ahk"
#MaxThreads 255
#Warn VarUnset, Off
#NoTrayIcon

#Include "..\..\lib\core\network_bridge.ahk"
#Include "..\..\lib\utils\config.ahk"
#Include "..\..\lib\core\IPC.ahk"
#Include "..\..\lib\utils\JSON.ahk"
#include "..\..\lib\core\process_manager.ahk"
#Include "..\..\lib\utils\utility.ahk"

SetWorkingDir A_ScriptDir "\..\.."
config.Load()

class comms_module {
	static python_dir := A_ScriptDir "\..\bin\python"
	static python_exe := A_ScriptDir "\..\bin\python\runtime\pythonw.exe"
	static main_script := A_ScriptDir "\..\bin\python\main.py"
	static python_pid := 0
	static master_pid := ""
	static account_type := "Main"
	static my_path := "scripts\comms\comms.ahk"
	static bridge := ""

	static startup_timer := 0
	static last_log_size := 0
	static log_dir := A_ScriptDir "\..\..\logs\comms"
	static my_log_file := ""

	static read_python_log() {
		log_file := this.my_log_file ? this.my_log_file : (this.log_dir "\python_out.log")
		if !FileExist(log_file)
			return

		try {
			file_obj := FileOpen(log_file, "r-d")
			if !file_obj
				return

			current_size := file_obj.Length
			if (current_size > this.last_log_size) {
				file_obj.Pos := this.last_log_size
				new_text := file_obj.Read()
				this.last_log_size := current_size

				loop parse new_text, "`n", "`r"
				{
					if (Trim(A_LoopField) != "") {
						IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "comms_log", "level", "PY", "source", "STDOUT", "text", Trim(A_LoopField)))
						if (InStr(A_LoopField, "[ERROR]")) {
							err_msg := RegExReplace(A_LoopField, "^.*?\[ERROR\]\s*", "")
							IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "comms_status", "status", "Error - " err_msg, "color", "FF1E1E"))
						} else if (InStr(A_LoopField, "[STATUS] Router initialized")) {
							if (this.account_type == "Main") {
								IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "comms_status", "status", "Running", "color", "28A745"))
							}
						}
					}
				}
			}
			file_obj.Close()
		}
	}

	static init() {
		if (A_Args.Length > 0)
			this.master_pid := A_Args[1]
		if (A_Args.Length >= 3)
			this.account_type := A_Args[3]
		else
			this.account_type := Config.Get("main", "account_type", "Main")

		OnExit(ObjBindMethod(this, "kill_router"))
		IPC.init(ObjBindMethod(this, "handle_command"))

		this.startup_timer := ObjBindMethod(this, "request_startup_settings")
		SetTimer(this.startup_timer, 250)

		this.reboot_timer := ObjBindMethod(this, "perform_reboot")
		SetTimer(ObjBindMethod(this, "send_heartbeat"), 2000)
	}

	static perform_reboot() {
		config.Load()
		c := Config.Data.Has("communicator") ? Config.Data["communicator"] : Map()
		this.kill_router()
		if (Config.Get("communicator", "communication_enabled", 0))
			this.start_router(c)
	}

	static request_startup_settings() {
		IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "request_startup_settings", "script", this.my_path, "pid", ProcessExist()))
	}

	static send_heartbeat() {
		if (this.master_pid && !ProcessExist(this.master_pid)) {
			this.kill_router()
			ExitApp()
		}
		try IPC.send_message("ahk_pid " this.master_pid, 2, Map("action", "heartbeat", "script", this.my_path))
	}

	static handle_command(data) {
		if (!data.Has("action"))
			return

		switch data["action"] {
			case "apply_startup_settings":
				SetTimer(this.startup_timer, 0)
				this.apply_settings(data["settings"])
				ready_payload := Map("action", "module_ready", "script", this.my_path)
				SetTimer(ObjBindMethod(IPC, "send_message", "ahk_pid " this.master_pid, 1, ready_payload), -1)
			case "update_setting":
				if (data["section"] == "communicator") {
					should_restart := false
					if (data["key"] == "communication_enabled") {
						should_restart := true
					} else if (Config.Get("communicator", "communication_enabled", 0)) {
						is_main := (Config.Get("main", "account_type", "Main") == "Main")
						if (is_main) {
							if (data["key"] ~= "^(main_ipc|main_lan|main_wan)$")
								should_restart := true
							else if (Config.Get("communicator", "main_lan", 0) && data["key"] ~= "^(lan_port|lan_token)$")
								should_restart := true
							else if (Config.Get("communicator", "main_wan", 0) && data["key"] ~= "^(broker_address|wan_port|wan_topic)$")
								should_restart := true
						} else {
							if (data["key"] == "alt_mode")
								should_restart := true
							else if (Config.Get("communicator", "alt_mode", 2) == 2 && data["key"] ~= "^(alt_ip|alt_port|alt_token)$")
								should_restart := true
							else if (Config.Get("communicator", "alt_mode", 2) == 3 && data["key"] ~= "^(alt_wan_broker|alt_wan_port|alt_wan_topic|alt_wan_rsa)$")
								should_restart := true
						}
					}
					if (should_restart) {
						SetTimer(this.reboot_timer, -250)
					}
				} else if (data["section"] == "main" && data["key"] == "account_type") {
					this.account_type := data["value"]
					config.Load()
					c := Config.Data.Has("communicator") ? Config.Data["communicator"] : Map()
					if (c.Has("communication_enabled") && c["communication_enabled"]) {
						this.kill_router()
						this.start_router(c)
					}
				}
			case "send_network_message":
				if (this.bridge && Type(this.bridge) != "String") {
					this.bridge.send_message("broadcast", data["payload"])
				}
			case "sync_buff_data":
				if (!data.Has("network_source") && this.bridge && Type(this.bridge) != "String" && (Config.Get("communicator", "role", 1) == 1 || this.account_type == "Main")) {
					this.bridge.send_message("broadcast", JSON.stringify(data))
				}
			case "request_status":
				if (this.python_pid && ProcessExist(this.python_pid)) {
					is_main := (this.account_type == "Main")
					IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "comms_status", "status", is_main ? "Running" : "Connecting...", "color", is_main ? "28A745" : "FFC107"))
				} else if (this.bridge) {
					IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "comms_status", "status", "Connected", "color", "28A745"))
				} else {
					IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "comms_status", "status", "Disconnected", "color", "8B0000"))
				}
			case "exit":
				SetTimer(() => ExitApp(), -1)
				return
		}
	}

	static apply_settings(settings) {
		if (settings.Has("main") && settings["main"].Has("account_type")) {
			this.account_type := settings["main"]["account_type"]
			Config.Set("main", "account_type", this.account_type)
		}
		if (!settings.Has("communicator"))
			return

		c := settings["communicator"]
		if (c.Has("account_type")) {
			this.account_type := c["account_type"]
			Config.Set("main", "account_type", this.account_type)
		}
		enabled := c.Has("communication_enabled") ? c["communication_enabled"] : 0

		if (enabled) {
			this.start_router(c)
		} else {
			this.kill_router()
		}
	}


	static start_router(c) {
		if (this.python_pid) {
			if ProcessExist(this.python_pid)
				return
		}

		if (this.bridge && Type(this.bridge) != "String") {
			try this.bridge.stop()
			this.bridge := ""
		}

		if !DirExist(this.log_dir)
			try DirCreate(this.log_dir)

		for check_dir in [this.log_dir, A_ScriptDir] {
			Loop Files, check_dir "\python_out_*.log" {
				if RegExMatch(A_LoopFileName, "python_out_(\d+)\.log", &match) {
				old_pid := Integer(match[1])
				if (!ProcessExist(old_pid)) {
					try FileDelete(A_LoopFileFullPath)
				}
			}
		}
	}

		my_pid := DllCall("GetCurrentProcessId")
		is_main := (this.account_type == "Main")

		if (is_main) {
			host_val := 1
			lan_val := c.Has("main_lan") ? c["main_lan"] : 1
			wan_val := c.Has("main_wan") ? c["main_wan"] : 0
			ipc_val := c.Has("main_ipc") ? c["main_ipc"] : 1

			port_val := c.Has("lan_port") ? c["lan_port"] : "4269"
			ip_val := ""
			token_val := c.Has("lan_token") ? c["lan_token"] : ""
			broker_val := c.Has("broker_address") ? c["broker_address"] : "broker.hivemq.com"
			topic_val := c.Has("wan_topic") ? c["wan_topic"] : ""
			suffix_val := "_main"
			spawn_python := (lan_val || wan_val || ipc_val)
		} else {
			alt_mode := c.Has("alt_mode") ? c["alt_mode"] : 2
			broker_val := ""
			topic_val := ""
			host_val := 0

			if (alt_mode == 1) {
				suffix_val := "_main"
				spawn_python := false
			} else if (alt_mode == 2) {
				lan_val := 1
				wan_val := 0
				ipc_val := 0
				port_val := c.Has("alt_port") ? c["alt_port"] : "4269"
				ip_val := c.Has("alt_ip") ? c["alt_ip"] : ""
				token_val := c.Has("alt_token") ? c["alt_token"] : ""
				suffix_val := "_alt_" my_pid
				spawn_python := true
			} else {
				lan_val := 0
				wan_val := 1
				ipc_val := 0
				port_val := c.Has("alt_wan_port") ? c["alt_wan_port"] : "1883"
				ip_val := ""
				token_val := c.Has("alt_wan_rsa") ? c["alt_wan_rsa"] : ""
				broker_val := c.Has("alt_wan_broker") ? c["alt_wan_broker"] : "broker.hivemq.com"
				topic_val := c.Has("alt_wan_topic") ? c["alt_wan_topic"] : ""
				suffix_val := "_alt_" my_pid
				spawn_python := true
			}
		}

		if (spawn_python) {
			this.my_log_file := this.log_dir "\python_out_" my_pid ".log"
			if FileExist(this.my_log_file)
				try FileDelete(this.my_log_file)
			this.last_log_size := 0

			alt_num := Config.Get("alt", "alt_number", 1)
			comm_main_id := Config.Get("communicator", "main_id", "Main")
			comm_alt_id := Config.Get("communicator", "alt_id", "")
			clean_main_tag := RegExReplace(comm_main_id != "" ? comm_main_id : "Main", "[^A-Za-z0-9_-]", "")
			clean_alt_tag := RegExReplace(comm_alt_id != "" ? comm_alt_id : ("Alt_" alt_num), "[^A-Za-z0-9_-]", "")
			client_id_val := host_val ? clean_main_tag : (clean_alt_tag "_" my_pid)
			cli_args := " --host " host_val " --lan " lan_val " --wan " wan_val " --ipc " ipc_val " --port " port_val " --ip `"" ip_val "`" --token `"" token_val "`" --suffix `"" suffix_val "`" --broker `"" broker_val "`" --topic `"" topic_val "`" --client-id `"" client_id_val "`" --parent " my_pid " --log `"" this.my_log_file "`""

			Run("`"" this.python_exe "`" `"" this.main_script "`" " cli_args, this.python_dir, "Hide", &pid)
			this.python_pid := pid

			IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "comms_log", "level", "INFO", "source", "AHK_UI", "text", "Spawned Python Router [PID: " pid "]"))
			init_status := is_main ? "Launching..." : "Connecting..."
			IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "comms_status", "status", init_status, "color", "FFC107"))
			SetTimer(ObjBindMethod(this, "read_python_log"), 500)
		} else {
			IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "comms_status", "status", "Connected", "color", "28A745"))
		}

		if !this.bridge {
			comm_main_id := Config.Get("communicator", "main_id", "Main")
			comm_alt_id := Config.Get("communicator", "alt_id", "")
			clean_tag := host_val ? (comm_main_id != "" ? comm_main_id : "Main") : (comm_alt_id != "" ? comm_alt_id : "Alt")
			clean_tag := RegExReplace(clean_tag, "[^A-Za-z0-9_-]", "")
			this.bridge := NetworkBridge(clean_tag "_" my_pid suffix_val, ObjBindMethod(this, "handle_network_inbound"), suffix_val, is_main)
		}
	}

	static handle_network_inbound(event_type, raw_payload) {
		if (event_type == "INBOUND") {
			IPC.send_message("ahk_pid " this.master_pid, 1, Map(
				"action", "network_message_received",
				"payload", raw_payload
			))
		} else if (event_type == "SYSTEM") {
			IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "comms_log", "level", "SYSTEM", "source", "AHK", "text", raw_payload))
			if (InStr(raw_payload, "disconnected")) {
				IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "comms_status", "status", "Disconnected", "color", "8B0000"))
			} else if (InStr(raw_payload, "Connected to Python pipe subsystem.")) {
				if (this.account_type == "Main") {
					IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "comms_status", "status", "Running", "color", "28A745"))
				}
			}
		}
	}

	static kill_router(*) {
		if (this.bridge && Type(this.bridge) != "String") {
			try this.bridge.stop()
		}
		this.bridge := ""

		IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "comms_log", "level", "INFO", "source", "AHK_UI", "text", "Router terminated."))
		if (this.python_pid) {
			SetTimer(ObjBindMethod(this, "read_python_log"), 0)
			this.read_python_log()
			if ProcessExist(this.python_pid) {
				ProcessWaitClose(this.python_pid, 1)
				if ProcessExist(this.python_pid)
					ProcessClose(this.python_pid)
			}
			this.python_pid := 0
			if (this.my_log_file && FileExist(this.my_log_file)) {
				try FileDelete(this.my_log_file)
			}
			IPC.send_message("ahk_pid " this.master_pid, 1, Map("action", "comms_status", "status", "Disconnected", "color", "8B0000"))
		}
	}
}

comms_module.init()
