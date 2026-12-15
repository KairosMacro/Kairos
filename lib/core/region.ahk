#Requires AutoHotkey v2.0

class region {
	static debug_box := ""

	static get_scale(hwnd := 0) {
		if (!hwnd && IsSet(roblox) && HasMethod(roblox, "get_hwnd"))
			hwnd := roblox.get_hwnd()
		if (!hwnd)
			return 1.0
		dpi := DllCall("User32\GetDpiForWindow", "Ptr", hwnd, "UInt")
		return (dpi > 0) ? (dpi / 96.0) : 1.0
	}

	; --- TOP HUD ---
	; 0 = exact (48 y-offset, 32 height), 1 = percentage & top buffs (30 y-offset, 50 height)
	static buff_region(win, mode := 0, scale := 1.0) {
		coords := [[48, 32], [30, 50]]
		y_off := win.y_offset + Round(coords[mode + 1][1] * scale)
		h := Round(coords[mode + 1][2] * scale)
		return win.x "|" win.y + y_off "|" win.w "|" h
	}

	static honey_region(win, scale := 1.0) => (win.x + (win.w // 2) - Round(241 * scale) "|" win.y + win.y_offset + Round(4 * scale) "|" Round(221 * scale) "|" Round(28 * scale))

	static pollen_region(win, scale := 1.0) => (win.x + (win.w // 2) + Round(59 * scale) "|" win.y + win.y_offset + Round(3 * scale) "|" Round(221 * scale) "|" Round(29 * scale))

	static bss_tabs_region(win, tab := 0, scale := 1.0) {
		coords := [ ; OFFSETS
			[0, 3, 46, 51], ; inv
			[53, 5, 48, 48], ; quests
			[110, 5, 48, 48], ; bees
			[168, 2, 45, 53], ; badges
			[218, 0, 56, 56], ; settings
			[275, 3, 54, 49] ; shop
		]
		y_off := win.y_offset + Round(76 * scale)
		if tab = 0 {
			return win.x + Round(6 * scale) "|" win.y + y_off "|" Round(329 * scale) "|" Round(56 * scale)
		} else { ; SELECTED
			return win.x + Round((6 + coords[tab][1]) * scale) "|" win.y + win.y_offset + Round((76 + coords[tab][2]) * scale) "|" Round(coords[tab][3] * scale) "|" Round(coords[tab][4] * scale)
		}
	}

	; ALL DEPENDS ON FIRST LAUNCH, so defaults to finding down to bottom window
	static bss_menu_region(win, scale := 1.0) => (win.x "|" win.y + win.y_offset + Round(146 * scale) "|" Round(322 * scale) "|" win.h - win.y_offset - Round(146 * scale))

	; --- BOTTOM HUD ---

	static passive_region(win, slot := 0, scale := 1.0) {
		base_x := win.x + (win.w // 2) - Round(257 * scale)
		base_y := win.y + win.h - Round(142 * scale)
		if slot = 0 {
			return base_x "|" base_y "|" Round(517 * scale) "|" Round(36 * scale)
		} else {
			slot -= 1
			return base_x + Round(slot * 40 * scale) "|" base_y "|" Round(36 * scale) "|" Round(36 * scale)
		}
	}

	static hotbar_region(win, slot := 0, scale := 1.0) {
		base_x := win.x + (win.w // 2) - Round(261 * scale)
		base_y := win.y + win.h - Round(102 * scale)
		if slot = 0 {
			return base_x "|" base_y "|" Round(517 * scale) "|" Round(68 * scale)
		} else {
			slot -= 1
			return base_x + Round(slot * 75 * scale) - (slot >= 3 ? Round(1 * scale) : 0) "|" base_y "|" Round(68 * scale) "|" Round(68 * scale)
		}
	}

	static npc_name_region(win, scale := 1.0) => (win.x + (win.w // 2) - Round(255 * scale) "|" win.y + win.h - Round(208 * scale) - Round((win.h * 0.2679) - 120.48) "|" Round(236 * scale) "|" Round(50 * scale))

	static npc_dialog_region(win, scale := 1.0) => (win.x + (win.w // 2) - Round(255 * scale) "|" win.y + win.h - Round(208 * scale) - Round((win.h * 0.2679) - 120.48) "|" Round(511 * scale) "|" Round(208 * scale))

	; --- MIDDLE HUD ---

	static prompt_region(win, e_button := 0, scale := 1.0) => (win.x + (win.w // 2) - Round(180 * scale) + (e_button ? 0 : Round(4 * scale)) "|" win.y + win.y_offset + Round(36 * scale) "|" Round(356 * scale) - (e_button ? 0 : Round(4 * scale)) "|" Round(66 * scale))

	static planter_prompt_region(win, scale := 1.0) => (win.x + (win.w // 2) - Round(218 * scale) "|" win.y + (win.h // 2) - Round(106 * scale) "|" Round(437 * scale) "|" Round(191 * scale))

	; --- MISC ---

	static chat_region(win) {

	}

	static gameplay_region(win) {

	}

	static show_region(input, is_visible := true) {
		if (!is_visible) {
			if (this.debug_box) {
				this.debug_box.Destroy()
				this.debug_box := ""
			}
			return
		}

		if this.debug_box {
			return
		}

		this.debug_box := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x20")
		this.debug_box.BackColor := "Red"
		WinSetTransparent(100, this.debug_box.Hwnd)
		a := StrSplit(input, "|")
		this.debug_box.Show("x" a[1] " y" a[2] " w" a[3] " h" a[4] " NoActivate")
	}
}