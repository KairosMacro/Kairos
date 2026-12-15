#Include "*i ..\utils\JSON.ahk"
#Requires AutoHotkey v2.0

class NetworkBridge {
	static BROKER_PIPE := "\\.\pipe\kairos_broker"
	static FAST_POLL_MS := 50
	static SLOW_POLL_MS := 1000
	static BUFFER_SIZE := 65536
	static MAX_PIPE_BYTES := 10485760

	static GENERIC_READ := 0x80000000
	static GENERIC_WRITE := 0x40000000
	static OPEN_EXISTING := 3
	static FILE_SHARE_READ_WRITE := 3
	static ERROR_BROKEN_PIPE := 109

	__New(custom_id := "", on_payload_callback := "", suffix := "", is_host := false) {
		this.is_connected := false
		this.is_ticking := false
		this.rx_handle := -1
		this.client_id := (custom_id != "") ? custom_id : ("Client_" DllCall("GetCurrentProcessId"))
		this.is_host := is_host
		this.on_payload := on_payload_callback
		this.broker_pipe_name := NetworkBridge.BROKER_PIPE suffix

		this.pipe_tx := "\\.\pipe\kairos_tx_" this.client_id
		this.pipe_rx := "\\.\pipe\kairos_rx_" this.client_id

		this.poll_timer := ObjBindMethod(this, "_network_tick")
		SetTimer(this.poll_timer, NetworkBridge.SLOW_POLL_MS)
	}

	_network_tick() {
		if (this.is_ticking)
			return
		this.is_ticking := true
		try {
			if this.is_connected {
				this._poll_receiver()
				return
			}
			this._attempt_connection()
		} finally {
			this.is_ticking := false
		}
	}

	_ping_broker() {
		json_string := '{"client_id": "' this.client_id '", "is_host": ' (this.is_host ? "true" : "false") '}'
		payload_length := StrPut(json_string, "UTF-8")
		payload_buffer := Buffer(payload_length, 0)
		StrPut(json_string, payload_buffer, "UTF-8")

		pipe_handle := DllCall("CreateFile"
			, "Str", this.broker_pipe_name
			, "UInt", NetworkBridge.GENERIC_WRITE
			, "UInt", 0
			, "Ptr", 0
			, "UInt", NetworkBridge.OPEN_EXISTING
			, "UInt", 0
			, "Ptr", 0
			, "Ptr")

		if (pipe_handle == -1)
			return false

		bytes_written := 0
		DllCall("WriteFile"
			, "Ptr", pipe_handle
			, "Ptr", payload_buffer
			, "UInt", payload_length - 1
			, "UIntP", &bytes_written
			, "Ptr", 0)
		DllCall("CloseHandle", "Ptr", pipe_handle)
		return true
	}

	_attempt_connection() {
		broker_success := this._ping_broker()
		if !broker_success
			return

		pipe_ready := DllCall("WaitNamedPipe", "Str", this.pipe_rx, "UInt", 100)
		if !pipe_ready
			return

		this.rx_handle := DllCall("CreateFile"
			, "Str", this.pipe_rx
			, "UInt", NetworkBridge.GENERIC_READ
			, "UInt", NetworkBridge.FILE_SHARE_READ_WRITE
			, "Ptr", 0
			, "UInt", NetworkBridge.OPEN_EXISTING
			, "UInt", 0
			, "Ptr", 0
			, "Ptr")

		if (this.rx_handle != -1) {
			this.is_connected := true
			SetTimer(this.poll_timer, NetworkBridge.FAST_POLL_MS)
			if this.on_payload
				this.on_payload.Call("SYSTEM", "Connected to Python pipe subsystem.")
		}
	}

	_disconnect() {
		if (this.rx_handle != -1) {
			DllCall("CloseHandle", "Ptr", this.rx_handle)
			this.rx_handle := -1
		}
		this.is_connected := false
		SetTimer(this.poll_timer, NetworkBridge.SLOW_POLL_MS)
		if this.on_payload
			this.on_payload.Call("SYSTEM", "Pipe disconnected. Attempting reconnect...")
	}

	_poll_receiver() {
		bytes_available := 0
		read_success := DllCall("PeekNamedPipe"
			, "Ptr", this.rx_handle
			, "Ptr", 0
			, "UInt", 0
			, "Ptr", 0
			, "UIntP", &bytes_available
			, "Ptr", 0)

		if !read_success {
			if (A_LastError == NetworkBridge.ERROR_BROKEN_PIPE)
				this._disconnect()
			return
		}

		if (bytes_available > 0)
			this._read_payload(bytes_available)
	}

	_read_payload(byte_count) {
		if (byte_count <= 0 || byte_count > NetworkBridge.MAX_PIPE_BYTES) {
			if (this.on_payload)
				this.on_payload.Call("SYSTEM", "Pipe read aborted: invalid byte count (" byte_count ").")
			this._disconnect()
			return
		}

		try {
			payload_buffer := Buffer(byte_count + 1, 0)
			bytes_read := 0

			ok := DllCall("ReadFile"
				, "Ptr", this.rx_handle
				, "Ptr", payload_buffer
				, "UInt", byte_count
				, "UIntP", &bytes_read
				, "Ptr", 0)
			if (!ok || bytes_read == 0)
				return

			raw_string := StrGet(payload_buffer, bytes_read, "UTF-8")
		} catch as err {
			if (this.on_payload)
				this.on_payload.Call("SYSTEM", "Pipe read error: " err.Message)
			this._disconnect()
			return
		}
		Loop Parse raw_string, "`n", "`r" {
			chunk := Trim(A_LoopField)
			if (chunk == "")
				continue
			
			if InStr(chunk, "}{") {
				chunk := RegExReplace(chunk, "\}\s*\{", "}`n{")
				Loop Parse chunk, "`n" {
					sub_json := Trim(A_LoopField)
					if (sub_json != "" && this.on_payload) {
						if InStr(sub_json, '"sender_id": "' this.client_id '"')
							continue
						this.on_payload.Call("INBOUND", sub_json)
					}
				}
			} else {
				if this.on_payload {
					if InStr(chunk, '"sender_id": "' this.client_id '"')
						continue
					this.on_payload.Call("INBOUND", chunk)
				}
			}
		}
	}

	send_message(command_name, message_text) {
		if !this.is_connected
			return false

		msg_obj := Map(
			"command", command_name,
			"sender_id", this.client_id,
			"timestamp", A_TickCount,
			"data", Map("text", message_text)
		)
		json_string := JSON.stringify(msg_obj)
		payload_length := StrPut(json_string, "UTF-8")
		payload_buffer := Buffer(payload_length, 0)
		StrPut(json_string, payload_buffer, "UTF-8")

		retry_count := 0
		pipe_handle := -1
		while (retry_count < 10) {
			pipe_handle := DllCall("CreateFile"
				, "Str", this.pipe_tx
				, "UInt", NetworkBridge.GENERIC_WRITE
				, "UInt", 0
				, "Ptr", 0
				, "UInt", NetworkBridge.OPEN_EXISTING
				, "UInt", 0
				, "Ptr", 0
				, "Ptr")
			if (pipe_handle != -1)
				break
			Sleep(10)
			retry_count++
		}

		if (pipe_handle == -1)
			return false

		bytes_written := 0
		DllCall("WriteFile"
			, "Ptr", pipe_handle
			, "Ptr", payload_buffer
			, "UInt", payload_length - 1
			, "UIntP", &bytes_written
			, "Ptr", 0)
		DllCall("CloseHandle", "Ptr", pipe_handle)
		return true
	}

	stop() {
		SetTimer(this.poll_timer, 0)
		this.send_message("SYSTEM_DISCONNECT", "")
		if (this.rx_handle != -1) {
			DllCall("CloseHandle", "Ptr", this.rx_handle)
			this.rx_handle := -1
		}
		this.is_connected := false
	}
}