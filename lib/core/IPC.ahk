class IPC {
	static command_callback := ""

	static init(callback_func := "") {
		if (callback_func)
			this.command_callback := callback_func
		OnMessage(0x004A, ObjBindMethod(this, "receive_message"))
	}

	static receive_message(wParam, lParam, msg, hwnd) {
		try {
			string_address := NumGet(lParam + 2 * A_PtrSize, "Ptr")
			payload := StrGet(string_address)
			parsed_payload := json.parse(payload)

			if (wParam == 1 && this.command_callback) {
				this.command_callback.Call(parsed_payload)
			} else if (wParam == 2) {
				this.route_heartbeat(parsed_payload)
			}
			return 1
		} catch {
			return 0
		}
	}

	static send_message(target_script, w_param, payload_obj) {
		json_string := json.stringify(payload_obj)

		copy_data_struct := Buffer(3 * A_PtrSize)
		size_in_bytes := (StrLen(json_string) + 1) * 2
		NumPut("Ptr", size_in_bytes, "Ptr", StrPtr(json_string), copy_data_struct, A_PtrSize)

		if (InStr(target_script, "ahk_pid") && !InStr(target_script, "ahk_class")) {
			target_script := "ahk_class AutoHotkey " target_script
		}

		DetectHiddenWindows true
		prev_match := A_TitleMatchMode
		SetTitleMatchMode 2
		try
			return SendMessage(0x004A, w_param, copy_data_struct, , target_script, , , , 1000)
		catch
			return -1
		finally {
			SetTitleMatchMode prev_match
			DetectHiddenWindows false
		}
	}

	static route_heartbeat(data) {
		if (IsSet(process_manager)) {
			process_manager.update_heartbeat(data["script"])
		}
		return 1
	}
}