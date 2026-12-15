#Requires AutoHotkey v2.0

class CursorLoadingBar {
	static gui_obj := ""
	static hwnd := 0
	static hbm := 0
	static hdc := 0
	static obm := 0
	static g := 0
	static pt_buf := Buffer(8, 0)

	static canvas_w := 172
	static canvas_h := 32
	static bar_w := 136
	static bar_h := 10

	static active := false
	static is_closing := false
	static is_aborting := false
	static target_progress := 0.08
	static current_progress := 0.0
	static scale_x := 0.0
	static alpha := 255
	static pulse_phase := 0.0
	static close_start_tick := 0
	static close_duration_ms := 180
	static timer_fn := ""

	static Start() {
		if (this.active)
			return

		this.is_closing := false
		this.is_aborting := false
		this.target_progress := 0.14
		this.current_progress := 0.10
		this.scale_x := 0.65
		this.alpha := 255
		this.pulse_phase := 0.0

		this.gui_obj := Gui("-Caption +E0x80000 +E0x08000000 +E0x20 +AlwaysOnTop +ToolWindow")
		this.gui_obj.Show("NA")
		this.hwnd := this.gui_obj.Hwnd

		this.hbm := CreateDIBSection(this.canvas_w, this.canvas_h)
		this.hdc := CreateCompatibleDC()
		this.obm := SelectObject(this.hdc, this.hbm)
		this.g := Gdip_GraphicsFromHDC(this.hdc)
		Gdip_SetSmoothingMode(this.g, 4)

		this.active := true
		this.timer_fn := ObjBindMethod(this, "_tick")
		SetTimer(this.timer_fn, 15)
		this._tick()
	}

	static SetProgress(val) {
		val := Max(0.0, Min(1.0, Number(val)))
		if (val > this.target_progress)
			this.target_progress := val
	}

	static Finish() {
		if (!this.active)
			return
		this.target_progress := 1.0
		this.current_progress := 1.0
		this.is_closing := true
		this.is_aborting := false
		this.close_start_tick := A_TickCount
		this.close_duration_ms := 240

		while (this.active && (A_TickCount - this.close_start_tick < this.close_duration_ms + 30)) {
			this._tick()
			Sleep(15)
		}
		this.Destroy()
	}

	static Abort() {
		if (!this.active)
			return
		this.is_closing := true
		this.is_aborting := true
		this.close_start_tick := A_TickCount
		this.close_duration_ms := 320

		while (this.active && (A_TickCount - this.close_start_tick < this.close_duration_ms + 30)) {
			this._tick()
			Sleep(15)
		}
		this.Destroy()
	}

	static _get_cursor_pos(&x, &y) {
		DllCall("GetCursorPos", "Ptr", this.pt_buf)
		cx := NumGet(this.pt_buf, 0, "Int")
		cy := NumGet(this.pt_buf, 4, "Int")

		vx := SysGet(76), vy := SysGet(77), vw := SysGet(78), vh := SysGet(79)
		x := cx - (this.canvas_w // 2)
		y := cy + 20

		if (x < vx + 4)
			x := vx + 4
		else if (x + this.canvas_w > vx + vw - 4)
			x := vx + vw - this.canvas_w - 4

		if (y + this.canvas_h > vy + vh - 4)
			y := cy - this.canvas_h - 12
		if (y < vy + 4)
			y := vy + 4
	}

	static _tick(*) {
		if (!this.active || !this.hwnd)
			return

		prev_delay := A_WinDelay
		SetWinDelay(-1)

		this.pulse_phase += 0.12
		if (this.pulse_phase > 6.283185)
			this.pulse_phase -= 6.283185

		if (!this.is_closing) {
			this.scale_x += (1.0 - this.scale_x) * 0.25
			if (this.scale_x > 0.995)
				this.scale_x := 1.0
			this.current_progress += (this.target_progress - this.current_progress) * 0.16
		} else {
			elapsed := A_TickCount - this.close_start_tick
			t := Min(1.0, Max(0.0, elapsed / this.close_duration_ms))
			eased := t * t * (3.0 - 2.0 * t)
			this.scale_x := Max(0.0, 1.0 - eased)
			this.alpha := Integer(Max(0, Round(255 * (1.0 - eased))))
			if (this.is_aborting) {
				this.current_progress := Max(0.0, this.current_progress * (1.0 - eased * 0.65))
			}
			if (t >= 1.0) {
				SetWinDelay(prev_delay)
				this.Destroy()
				return
			}
		}

		this._render()
		this._get_cursor_pos(&wx, &wy)
		try UpdateLayeredWindow(this.hwnd, this.hdc, wx, wy, this.canvas_w, this.canvas_h, this.alpha)
		SetWinDelay(prev_delay)
	}

	static _render() {
		Gdip_GraphicsClear(this.g, 0x00000000)

		cur_w := Max(12, Round(this.bar_w * this.scale_x))
		bx := (this.canvas_w - cur_w) / 2
		by := (this.canvas_h - this.bar_h) / 2
		r := this.bar_h / 2

		glow_color := this.is_aborting ? 0x38EF4444 : 0x3A974EC2
		glow_brush := Gdip_BrushCreateSolid(glow_color)
		Gdip_FillRoundedRectanglePath(this.g, glow_brush, bx - 3, by - 3, cur_w + 6, this.bar_h + 6, r + 3)
		Gdip_DeleteBrush(glow_brush)

		bg_brush := Gdip_BrushCreateSolid(0xF518191C)
		Gdip_FillRoundedRectanglePath(this.g, bg_brush, bx, by, cur_w, this.bar_h, r)
		Gdip_DeleteBrush(bg_brush)

		border_color := this.is_aborting ? 0xAAEF4444 : 0xAA974EC2
		border_pen := Gdip_CreatePen(border_color, 1)
		Gdip_DrawRoundedRectanglePath(this.g, border_pen, bx, by, cur_w, this.bar_h, r)
		Gdip_DeletePen(border_pen)

		pad := 2
		inner_w := Max(4, cur_w - pad * 2)
		inner_h := Max(2, this.bar_h - pad * 2)
		inner_r := inner_h / 2
		track_brush := Gdip_BrushCreateSolid(0xFF0E0F12)
		Gdip_FillRoundedRectanglePath(this.g, track_brush, bx + pad, by + pad, inner_w, inner_h, inner_r)
		Gdip_DeleteBrush(track_brush)

		fill_w := Max(inner_h, Round(inner_w * Max(0.14, this.current_progress)))
		if (fill_w > inner_w)
			fill_w := inner_w

		c1 := this.is_aborting ? 0xFF991B1B : 0xFF504099
		c2 := this.is_aborting ? 0xFFEF4444 : 0xFFB06AE0
		fill_brush := Gdip_CreateLineBrushFromRect(bx + pad, by + pad, fill_w, inner_h, c1, c2, 0, 1)
		Gdip_FillRoundedRectanglePath(this.g, fill_brush, bx + pad, by + pad, fill_w, inner_h, inner_r)
		Gdip_DeleteBrush(fill_brush)

		if (!this.is_closing && fill_w > 12) {
			norm := (Sin(this.pulse_phase) + 1.0) * 0.5
			shim_w := Max(10, Round(fill_w * 0.35))
			shim_x := bx + pad + (fill_w - shim_w) * norm
			shim_brush := Gdip_BrushCreateSolid(0x45FFFFFF)
			Gdip_SetClipRect(this.g, bx + pad, by + pad, fill_w, inner_h)
			Gdip_FillRoundedRectanglePath(this.g, shim_brush, shim_x, by + pad, shim_w, inner_h, inner_r)
			Gdip_ResetClip(this.g)
			Gdip_DeleteBrush(shim_brush)
		}
	}

	static Destroy() {
		if (!this.active && !this.hwnd)
			return
		this.active := false
		if (this.timer_fn) {
			try SetTimer(this.timer_fn, 0)
			this.timer_fn := ""
		}
		if (this.g) {
			try Gdip_DeleteGraphics(this.g)
			this.g := 0
		}
		if (this.hdc) {
			if (this.obm)
				try SelectObject(this.hdc, this.obm)
			if (this.hbm)
				try DeleteObject(this.hbm)
			try DeleteDC(this.hdc)
		}
		this.obm := 0
		this.hbm := 0
		this.hdc := 0
		if (this.gui_obj) {
			try this.gui_obj.Destroy()
			this.gui_obj := ""
		}
		this.hwnd := 0
	}
}