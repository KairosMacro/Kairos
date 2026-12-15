#Requires AutoHotkey v2.0

#Include "utils\JSON.ahk"
#Include "utils\config.ahk"
#Include "state_manager.ahk"

class IpcRouter {
	_handlers := Map()
	_web := ""

	__New(webInstance := "") {
		if (webInstance)
			this.AttachWeb(webInstance)
		this._register_system_handlers()
		StateManager.Init(this)
	}

	AttachWeb(webInstance) {
		this._web := webInstance
		this._register_host_objects()
		try {
			this._web.NavigationStarting((*) => this._register_host_objects())
		}
	}

	_register_host_objects() {
		try this._web.AddHostObjectToScript("IpcDispatch", { func: (rawJson) => this.Dispatch(rawJson) })
		try this._web.AddHostObjectToScript("IpcRouter", { Dispatch: (rawJson) => this.Dispatch(rawJson), func: (rawJson) => this.Dispatch(rawJson) })
		try this._web.AddHostObjectToScript("drag", { func: (*) => this._web.DragWindow() })
		try this._web.AddHostObjectToScript("minimizeWindow", { func: (*) => this._web.Minimize() })
		try this._web.AddHostObjectToScript("closeWindow", { func: (*) => (IsSet(KairosUI) ? SetTimer(() => KairosUI.OnExit(), -1) : (this._web.Close(), ExitApp())) })
		try this._web.AddHostObjectToScript("openLink", { func: (url) => Run(url) })
		try this._web.AddHostObjectToScript("ahk", {
			Start: ((*) => this.Dispatch(JSON.stringify(Map("channel", "macro:start")))),
			Pause: ((*) => this.Dispatch(JSON.stringify(Map("channel", "macro:pause")))),
			Stop: ((*) => this.Dispatch(JSON.stringify(Map("channel", "macro:stop")))),
			OpenLink: ((url) => Run(url))
		})
	}

	Register(channel, handler) {
		this._handlers[channel] := handler
	}

	RegisterFeature(namespace, handlerMap) {
		for action, fn in handlerMap {
			fullChannel := InStr(action, ":") ? action : (namespace ":" action)
			this._handlers[fullChannel] := fn
		}
	}

	Dispatch(rawJson) {
		req_id := ""
		try {
			if (rawJson == "")
				return this._make_error("", "Empty payload received")

			packet := JSON.parse(rawJson, false, true)
			req_id := packet.Has("id") ? packet["id"] : ""
			channel := packet.Has("channel") ? packet["channel"] : ""
			payload := packet.Has("payload") ? packet["payload"] : Map()
			meta := Map("id", req_id, "type", packet.Has("type") ? packet["type"] : "action")

			if (channel == "")
				return this._reply(req_id, "error", "Missing 'channel' in packet")

			if !this._handlers.Has(channel)
				return this._reply(req_id, "error", "No handler registered for channel: " channel)

			handler := this._handlers[channel]
			result := handler.Call(payload, meta)

			return this._reply(req_id, "ok", result)
		} catch as err {
			errMsg := err.Message " at line " err.Line " in " err.File
			return this._reply(req_id, "error", errMsg)
		}
	}

	Broadcast(channel, payload := "") {
		if !this._web
			return
		pkt := Map(
			"type", "event",
			"channel", channel,
			"payload", (payload != "" ? payload : Map()),
			"timestamp", A_TickCount
		)
		try this._web.PostWebMessageAsJson(JSON.stringify(pkt))
	}

	SendState(sliceName, deltaMap) {
		if !this._web
			return
		pkt := Map(
			"type", "state:sync",
			"slice", sliceName,
			"data", deltaMap,
			"timestamp", A_TickCount
		)
		try this._web.PostWebMessageAsJson(JSON.stringify(pkt))
	}

	_reply(req_id, status, dataOrError) {
		resp := Map(
			"id", req_id,
			"type", "response",
			"status", status,
			(status == "ok" ? "data" : "message"), dataOrError,
			"timestamp", A_TickCount
		)
		jsonStr := JSON.stringify(resp)
		if (this._web && req_id != "") {
			try this._web.PostWebMessageAsJson(jsonStr)
		}
		return jsonStr
	}

	_make_error(req_id, message) {
		return this._reply(req_id, "error", message)
	}

	_register_system_handlers() {
		this.Register("system:ready", (payload, meta) => Map(
			"slices", StateManager.GetAll(),
			"app", Map(
				"name", "Kairos",
				"version", "1.0.0",
				"pid", DllCall("GetCurrentProcessId"),
				"comms_enabled", (IsSet(config) ? Integer(config.Get("communicator", "communication_enabled", 0)) : 0)
			)
		))

		_get_assets(payload, meta) {
			name := payload.Has("name") ? payload["name"] : ""
			htmlPath := "scripts\" name "\view.html"
			cssPath := "scripts\" name "\view.css"
			jsPath := "scripts\" name "\view.js"

			htmlContent := FileExist(htmlPath) ? FileRead(htmlPath, "UTF-8") : ""
			cssContent := FileExist(cssPath) ? FileRead(cssPath, "UTF-8") : ""
			jsContent := FileExist(jsPath) ? FileRead(jsPath, "UTF-8") : ""

			return Map("html", htmlContent, "css", cssContent, "js", jsContent)
		}
		this.Register("system:get_feature_assets", _get_assets)

		this.Register("system:drag", (payload, meta) => (
			this._web ? this._web.DragWindow() : 0,
			Map("dragged", true)
		))

		this.Register("window:notify_position", (payload, meta) => (
			this._web ? this._web.NotifyParentWindowPositionChanged() : 0,
			Map("status", "ok")
		))

		this.Register("system:minimize", (payload, meta) => (
			this._web ? this._web.Minimize() : 0,
			Map("minimized", true)
		))

		this.Register("system:close", (payload, meta) => (
			SetTimer(() => (IsSet(KairosUI) ? KairosUI.OnExit() : (this._web ? this._web.Close() : 0, ExitApp())), -10),
			Map("closing", true)
		))

		this.Register("system:ping", (payload, meta) => Map(
			"pong", true,
			"client_time", payload.Has("client_time") ? payload["client_time"] : 0,
			"server_tick", A_TickCount
		))

		this.Register("system:open_url", (payload, meta) => (
			payload.Has("url") ? Run(payload["url"]) : 0,
			Map("opened", true)
		))

		this.Register("system:clipboard_read", (payload, meta) => Map(
			"text", String(A_Clipboard)
		))
		this.Register("system:clipboard_write", (payload, meta) => (
			A_Clipboard := payload.Has("text") ? String(payload["text"]) : "",
			Map("status", "ok")
		))

		this.Register("system:set_account_type", (payload, meta) => (
			payload.Has("account_type") ? StateManager.Set("app", "account_type", payload["account_type"]) : "",
			Map("status", "ok")
		))

		this.Register("system:scrub_start", (payload, meta) => Map("status", "ok"))
		this.Register("system:scrub_stop", (payload, meta) => Map("status", "ok"))

		this.Register("macro:start", (payload, meta) => Map("action", "start", "status", "ok"))
		this.Register("macro:pause", (payload, meta) => Map("action", "pause", "status", "ok"))
		this.Register("macro:stop", (payload, meta) => Map("action", "stop", "status", "ok"))
	}
}