#Requires AutoHotkey v2.0

(profile_data := Map()).CaseSense := false
profile_data["name"] := "default"
profile_data["display_name"] := "Default (Classic Font)"

profile_data["digits"] := Map(
	"mini", {
		priority: [4, 7, 2, 1, 8, 5, 6, 9, 0, 3],
		var: 0,
		x_anchor: { width: 6, x_offset: 0, y_offset: 4 },
		glyphs: Map(
			0, { width: 6, x_offset: 0, y_offset: 2 },
			1, { width: 3, x_offset: 1, y_offset: 0 },
			2, { width: 6, x_offset: 0, y_offset: 4 },
			3, { width: 6, x_offset: 4, y_offset: 2 },
			4, { width: 6, x_offset: 0, y_offset: 0 },
			5, { width: 6, x_offset: 0, y_offset: 0 },
			6, { width: 6, x_offset: 0, y_offset: 1 },
			7, { width: 6, x_offset: 0, y_offset: 0 },
			8, { width: 6, x_offset: 0, y_offset: 2 },
			9, { width: 6, x_offset: 0, y_offset: 2 }
		)
	},
	"tiny", {
		priority: [8, 0, 6, 9, 4, 7, 2, 3, 5, 1],
		var: 0,
		glyphs: Map(0, 6, 1, 1, 2, 5, 3, 4, 4, 6, 5, 5, 6, 5, 7, 6, 8, 5, 9, 5)
	},
	"big", {
		priority: [8, 0, 6, 9, 4, 7, 2, 3, 5, 1],
		var: 0,
		glyphs: Map(0, 8, 1, 2, 2, 7, 3, 7, 4, 8, 5, 7, 6, 8, 7, 8, 8, 8, 9, 8)
	},
	"passive", {
		priority: [8, 0, 6, 9, 4, 7, 2, 3, 5, 1],
		var: 6,
		glyphs: Map(0, 7, 1, 2, 2, 6, 3, 6, 4, 7, 5, 6, 6, 7, 7, 7, 8, 7, 9, 7)
	}
)