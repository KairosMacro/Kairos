class process_manager {
	static processes := Map()
	static module_states := Map()
	static crash_logs := Map()
	static heartbeats := Map()
	static max_crashes := 5
	static time_window := 60
	static ping_timeout := 20
	static launch_buffer := 30
	static is_shutting_down := false

	static launch_script(script_path, params := [], use_32_bit := false) {
		if (this.is_locked_out(script_path))
			return -3

		account_type := Config.Get("main", "account_type", "Main")
		if (account_type == "Main" && InStr(script_path, "alt_macro.ahk"))
			return -4
		if (account_type != "Main" && (InStr(script_path, "buff_tracker.ahk") || InStr(script_path, "buff_warns.ahk") || InStr(script_path, "key_alignment.ahk") || InStr(script_path, "magnification.ahk") || InStr(script_path, "stat_monitor.ahk")))
			return -4

		exe_path := use_32_bit ? A_WorkingDir "\scripts\bin\AutoHotkey32.exe" : A_WorkingDir "\scripts\bin\AutoHotkey64.exe"
		target_script := A_WorkingDir "\" script_path

		if !FileExist(exe_path)
			return -1
		if !FileExist(target_script)
			return -2

		vars := ""
		for _, param in params
			vars .= '"' (param = "" ? "" : param) '" '

		main_pid := ProcessExist()
		Run('"' exe_path '" "' target_script '" "' main_pid '" ' vars, , , &new_pid)

		this.processes[script_path] := { pid: new_pid, params: params }
		this.heartbeats[script_path] := nowUnix() + this.launch_buffer
		return new_pid
	}

	static stop_script(script_path) {
		pid := 0
		if (this.processes.Has(script_path)) {
			pid := this.processes[script_path].pid
			this.processes.Delete(script_path)
		}
		if (this.heartbeats.Has(script_path))
			this.heartbeats.Delete(script_path)

		if (pid && ProcessExist(pid)) {
			try IPC.send_message("ahk_class AutoHotkey ahk_pid " pid, 1, Map("action", "exit"))
			waited := 0
			while (ProcessExist(pid) && waited < 200) {
				Sleep(15)
				waited += 15
			}
			if (ProcessExist(pid)) {
				try ProcessClose(pid)
			}
		}

		if (!pid || ProcessExist(pid)) {
			try {
				main_pid := ProcessExist()
				wmi := ComObjGet("winmgmts:")
				for proc in wmi.ExecQuery("Select ProcessId, CommandLine From Win32_Process Where Name = 'AutoHotkey64.exe' or Name = 'AutoHotkey32.exe'") {
					if (proc.ProcessId == main_pid)
						continue
					if InStr(String(proc.CommandLine), script_path) {
						try ProcessClose(proc.ProcessId)
					}
				}
			}
		}
		return (pid > 0)
	}

	static handle_crash(script_path) {
		now := nowUnix()
		if !this.crash_logs.Has(script_path)
			this.crash_logs[script_path] := []
		this.crash_logs[script_path].Push(now)

		if (this.is_locked_out(script_path))
			return 0

		stored_params := this.processes.Has(script_path) ? this.processes[script_path].params : []
		new_pid := this.launch_script(script_path, stored_params)
		if (new_pid > 0 && IsSet(kairos_main) && HasProp(kairos_main, "is_running") && kairos_main.is_running) {
			st := kairos_main.is_paused ? "paused" : "running"
			SetTimer(() => IPC.send_message("ahk_class AutoHotkey ahk_pid " new_pid, 1, Map("action", "set_state", "state", st)), -500)
		}
	}

	static is_locked_out(script_path) {
		if !this.crash_logs.Has(script_path)
			return false

		now := nowUnix()
		recent_crashes := []

		for _, timestamp in this.crash_logs[script_path]
			if (now - timestamp <= this.time_window)
				recent_crashes.Push(timestamp)

		this.crash_logs[script_path] := recent_crashes
		return recent_crashes.Length >= this.max_crashes
	}

	static update_heartbeat(script_path) {
		this.heartbeats[script_path] := nowUnix()
	}

	static check_heartbeats() {
		if (this.is_shutting_down)
			return

		now := nowUnix()

		for script_path, last_ping in this.heartbeats.Clone() {
			if (this.processes.Has(script_path) && !ProcessExist(this.processes[script_path].pid)) {
				this.heartbeats.Delete(script_path)
				this.handle_crash(script_path)
				continue
			}
			if (now - last_ping > this.ping_timeout) {
				if this.processes.Has(script_path)
					try ProcessClose(this.processes[script_path].pid)
				this.heartbeats.Delete(script_path)
				this.handle_crash(script_path)
			}
		}
	}

	static broadcast_state(state_string) {
		payload := Map("action", "set_state", "state", state_string)
		for script_path, process_info in this.processes {
			is_enabled := true
			if (state_string == "running" || state_string == "resumed") {
				account_type := Config.Get("main", "account_type", "Main")
				if InStr(script_path, "stat_monitor.ahk")
					is_enabled := (account_type == "Main" && Config.Get("main", "stat_monitor_enabled", 0))
				else if InStr(script_path, "buff_warns.ahk")
					is_enabled := (account_type == "Main" && Config.Get("main", "warns_enabled", 0))
				else if InStr(script_path, "buff_tracker.ahk")
					is_enabled := (account_type == "Main" && Config.Get("main", "tracker_enabled", 0))
				else if InStr(script_path, "key_alignment.ahk")
					is_enabled := (account_type == "Main" && Config.Get("main", "key_alignment_enabled", 0))
				else if InStr(script_path, "magnification.ahk")
					is_enabled := (account_type == "Main" && Config.Get("main", "magnifier_enabled", 0))
				else if InStr(script_path, "boost_bar.ahk")
					is_enabled := Config.Get("main", "boost_bar_enabled", 1)
				else if InStr(script_path, "alt_macro.ahk")
					is_enabled := (account_type != "Main" && Config.Get("main", "alt_macro_enabled", 0))

				if (!is_enabled) {
					this.module_states[script_path] := "idle"
					continue
				}
				this.module_states[script_path] := "running"
			} else if (state_string == "paused") {
				this.module_states[script_path] := "paused"
			} else {
				this.module_states[script_path] := "idle"
			}
			IPC.send_message("ahk_class AutoHotkey ahk_pid " process_info.pid, 1, payload)
		}
	}

	static broadcast_setting(section, key, val) {
		payload := Map(
			"action", "update_setting",
			"section", section,
			"key", key,
			"value", val
		)
		for script_path, process_info in this.processes
			IPC.send_message("ahk_class AutoHotkey ahk_pid " process_info.pid, 1, payload)
	}
	static broadcast_settings_batch(section, settings_map) {
		payload := Map(
			"action", "update_settings_batch",
			"section", section,
			"settings", settings_map
		)
		for script_path, process_info in this.processes
			IPC.send_message("ahk_class AutoHotkey ahk_pid " process_info.pid, 1, payload)
	}

	static broadcast_reload_bitmaps() {
		payload := Map("action", "reload_bitmaps")
		for script_path, process_info in this.processes
			IPC.send_message("ahk_class AutoHotkey ahk_pid " process_info.pid, 1, payload)
	}


	static kill_all(silent := false) {
		static is_killing := false
		if is_killing
			return
		is_killing := true
		this.is_shutting_down := true
		try SetTimer(ObjBindMethod(this, "check_heartbeats"), 0)

		closing_gui := ""
		log_edit := ""

		if (!silent) {
			try {
				if (this.processes.Count > 0) {
					closing_gui := Gui("-Caption +AlwaysOnTop +Border +ToolWindow", "Kairos - Cleaning Up")
				closing_gui.BackColor := "18191c"
				try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", closing_gui.Hwnd, "int", 20, "int*", 1, "int", 4)
				try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", closing_gui.Hwnd, "int", 19, "int*", 1, "int", 4)

				closing_gui.MarginX := 16
				closing_gui.MarginY := 14

				closing_gui.SetFont("s12 Bold cFFFFFF", "Segoe UI")
				closing_gui.Add("Text", "w350 h25 Center 0x200 Background18191c", "Cleaning up processes...")

				closing_gui.SetFont("s8 c949ba4", "Segoe UI")
				closing_gui.Add("Text", "w350 h15 Center Background18191c", "Shutting down modules safely...")

				closing_gui.SetFont("s9 cdbdee1", "Consolas")
				log_edit := closing_gui.Add("Edit", "w350 h150 ReadOnly Background111214 cdbdee1 -E0x200", "Sending exit signals...`r`n")
				try DllCall("uxtheme\SetWindowTheme", "ptr", log_edit.Hwnd, "str", "DarkMode_Explorer", "ptr", 0)

					closing_gui.Show("NoActivate")
				}
			}
		}

		try {
			if (this.processes.Count > 0) {
				payload := Map("action", "exit")
				for script_path, process_info in this.processes {
					try IPC.send_message("ahk_class AutoHotkey ahk_pid " process_info.pid, 1, payload)
				}

				closed_scripts := Map()
				start_time := A_TickCount
				while (A_TickCount - start_time < 3500) {
					all_closed := true
					for script_path, process_info in this.processes {
						if ProcessExist(process_info.pid) {
							all_closed := false
						} else if (!closed_scripts.Has(script_path)) {
							closed_scripts[script_path] := true
							if (log_edit) {
								try {
									log_edit.Value .= "Closed: " script_path "`r`n"
									SendMessage(0x0115, 7, 0, log_edit.hwnd)
								}
							}
						}
					}
					if (all_closed)
						break
					Sleep 10
				}

				for script_path, process_info in this.processes {
					if ProcessExist(process_info.pid) {
						if (log_edit) {
							try {
								log_edit.Value .= "Force Killed: " script_path "`r`n"
								SendMessage(0x0115, 7, 0, log_edit.hwnd)
							}
						}
						if !DirExist("logs")
							try DirCreate("logs")
						try FileAppend(A_Now " - HANGING SCRIPT: " script_path " (PID " process_info.pid ")`n", "logs\kill_hangs.txt")
						try ProcessClose(process_info.pid)
						if ProcessExist(process_info.pid)
							try RunWait("taskkill /F /T /PID " process_info.pid, , "Hide")
					} else if (!closed_scripts.Has(script_path)) {
						closed_scripts[script_path] := true
						if (log_edit) {
							try {
								log_edit.Value .= "Closed: " script_path "`r`n"
								SendMessage(0x0115, 7, 0, log_edit.hwnd)
							}
						}
					}
				}

				if (log_edit) {
					try {
						log_edit.Value .= "Cleanup Complete!`r`n"
						SendMessage(0x0115, 7, 0, log_edit.hwnd)
					}
				}
			}
		} catch as err {
			for script_path, process_info in this.processes {
				try {
					if ProcessExist(process_info.pid) {
						ProcessClose(process_info.pid)
						if ProcessExist(process_info.pid)
							RunWait("taskkill /F /T /PID " process_info.pid, , "Hide")
					}
				}
			}
		}

		try {
			main_pid := ProcessExist()
			wmi := ComObjGet("winmgmts:")
			for proc in wmi.ExecQuery("Select * From Win32_Process Where ParentProcessId = " main_pid) {
				try {
					for grand_child in wmi.ExecQuery("Select * From Win32_Process Where ParentProcessId = " proc.ProcessId) {
						try ProcessClose(grand_child.ProcessId)
					}
					ProcessClose(proc.ProcessId)
				}
			}
			for proc in wmi.ExecQuery("Select * From Win32_Process Where Name like 'python%'") {
				try {
					if InStr(proc.CommandLine, "kairos_comms.py")
						ProcessClose(proc.ProcessId)
				}
			}
		}

		try {
			this.processes.Clear()
			this.heartbeats.Clear()
			if (closing_gui) {
				closing_gui.Destroy()
			}
		}
		is_killing := false
	}
}