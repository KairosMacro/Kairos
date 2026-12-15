/*
PATTERN CUSTOM SETTINGS
padding_width := 6 | Left/Right sides padding (tiles) - Width
padding_height := 6 | Front/Back sides padding (tiles) - Height/Length
corner_secs := 10 | Seconds to spend in each corner
drift_comp := 5 | Extra tiles to push into wall to eliminate drift
ms_pause := 1500 | Pause between movements (ms)
*/

global padding_width := IsSet(padding_width) ? padding_width : (IsSet(Padding) ? Padding : 6)
global padding_height := IsSet(padding_height) ? padding_height : (IsSet(Padding) ? Padding : 6)
global corner_secs := IsSet(corner_secs) ? corner_secs : 10
global drift_comp := IsSet(drift_comp) ? drift_comp : 5
global ms_pause := IsSet(ms_pause) ? ms_pause : 1500

TravelWidth := Max(FieldWidth - (padding_width * 2), 2)
TravelHeight := Max(FieldHeight - (padding_height * 2), 2)
AlignWidth := (FieldWidth / 2) - padding_width
AlignHeight := (FieldHeight / 2) - padding_height

AltOffset := ["upper_left", "upper_right", "lower_left", "lower_right"][Mod(Max(IsSet(AltNumber) ? AltNumber : 1, 1) - 1, 4) + 1]

test := 0
set_phase := "upper_left"

allow_boostbar(0)
CurrentPhase := (IsSet(test) && test = 1) ? set_phase : AltOffset

if (index = 1) {
	setup_map := Map(
		"upper_left", [FwdKey, LeftKey, 3],
		"upper_right", [FwdKey, RightKey, -3],
		"lower_right", [BackKey, RightKey, -1],
		"lower_left", [BackKey, LeftKey, 1]
	)
	setup := setup_map[CurrentPhase]

	walk(AlignHeight, setup[1])
	walk(AlignWidth, setup[2])
	Rotate(setup[3])

	send "{" RotUp " 8}"
	loop 5
		send "{" ZoomOut "}"
	Sleep 100
}

field_alignments := Map(
	"pepper", Map(
		"upper_left", [{ dir: "back", dist: 2.25, axis: "height", when: "before" }, { dir: "right", dist: 5, axis: "width", when: "before" }, { dir: "back", dist: 2.25, axis: "height", when: "after" }, { dir: "right", dist: 5, axis: "width", when: "after" }],
		"upper_right", [{ dir: "right", dist: 2.75, axis: "height", when: "before" }, { dir: "back", dist: 4.425, axis: "width", when: "before" }, { dir: "right", dist: 2.75, axis: "height", when: "after" }, { dir: "back", dist: 4.425, axis: "width", when: "after" }]
	),
	"strawberry", Map(
		"upper_left", [{ dir: "back", dist: 0, axis: "height", when: "after" }, { dir: "right", dist: 0, axis: "width", when: "after" }],
		"upper_right", { dir: "right", dist: 0, axis: "width", when: "after" }
	),
	"spider", Map(
		"upper_left", [{ dir: "back", dist: 0, axis: "height", when: "before" }, { dir: "right", dist: 0, axis: "width", when: "before" }],
		"upper_right", [{ dir: "right", dist: 0, axis: "height", when: "before" }, { dir: "back", dist: 4, axis: "width", when: "before" }])
)

GetKey(dirName, opp := 0) {
	switch StrLower(dirName) {
		case "fwd", "w": return !opp ? FwdKey : BackKey
		case "back", "s": return !opp ? BackKey : FwdKey
		case "left", "a": return !opp ? LeftKey : RightKey
		case "right", "d": return !opp ? RightKey : LeftKey
		default: return dirName
	}
}

GetPad(cfg) {
	if cfg.HasOwnProp("pad")
		return cfg.pad
	if cfg.HasOwnProp("axis") {
		a := StrLower(cfg.axis)
		if (a = "width" || a = "w" || a = "x")
			return padding_width
		if (a = "height" || a = "length" || a = "h" || a = "y")
			return padding_height
	}
	return padding_height
}

Alignment(cfg) {
	rot := cfg.HasOwnProp("rot") ? cfg.rot : 1
	dist := cfg.HasOwnProp("dist") ? cfg.dist : 0
	pad := GetPad(cfg)
	Rotate(rot)
	walk(pad + dist + drift_comp, GetKey(cfg.dir))
	walk(dist + pad, GetKey(cfg.dir, 1))
	Rotate(-rot)
}

AlignStep(phase, timing) {
	f := StrLower(IsSet(field) ? field : "pepper")
	if !field_alignments.Has(f) || !field_alignments[f].Has(phase)
		return

	cfgs := field_alignments[f][phase]
	matching := []
	for cfg in (cfgs is Array ? cfgs : [cfgs]) {
		when := cfg.HasOwnProp("when") ? StrLower(cfg.when) : "before"
		if (when == timing || when == "both")
			matching.Push(cfg)
	}
	if (matching.Length == 0)
		return

	cur_rot := 0
	for cfg in matching {
		rot := cfg.HasOwnProp("rot") ? cfg.rot : 1
		dist := cfg.HasOwnProp("dist") ? cfg.dist : 0
		pad := GetPad(cfg)
		rot_diff := rot - cur_rot
		if (rot_diff != 0) {
			Rotate(rot_diff)
			cur_rot := rot
		}
		walk(pad + dist + drift_comp, GetKey(cfg.dir))
		walk(dist + pad, GetKey(cfg.dir, 1))
	}
	if (cur_rot != 0)
		Rotate(-cur_rot)
}

AlignBefore(phase) => AlignStep(phase, "before")
AlignAfter(phase) => AlignStep(phase, "after")
AlignWall(phase) => AlignBefore(phase)

dy_walk(dist, dirs*) {
	walk(dist, dirs*)
	sleep 150
}

Pattern(location := 0) {
	EnableShift(1)
	allow_boostbar(1)
	start_time := A_TickCount
	step := (IsSet(size) && size > 0) ? Max(size * 3, 3) : 3
	petal_delay := 200

	while ((A_TickCount - start_time) < corner_secs * 1000) {
		dy_walk(step, LeftKey)
		dy_walk(step, FwdKey)
		dy_walk(step, RightKey)
		dy_walk(step, BackKey)
		sleep petal_delay

		if ((A_TickCount - start_time) >= corner_secs * 1000)
			break

		dy_walk(step, BackKey)
		dy_walk(step, LeftKey)
		dy_walk(step, FwdKey)
		dy_walk(step, RightKey)
		sleep petal_delay

		if ((A_TickCount - start_time) >= corner_secs * 1000)
			break

		dy_walk(step, RightKey)
		dy_walk(step, BackKey)
		dy_walk(step, LeftKey)
		dy_walk(step, FwdKey)
		sleep petal_delay

		if ((A_TickCount - start_time) >= corner_secs * 1000)
			break

		dy_walk(step, FwdKey)
		dy_walk(step, RightKey)
		dy_walk(step, BackKey)
		dy_walk(step, LeftKey)
		sleep petal_delay
	}
	allow_boostbar(0)
	EnableShift(0)
}

Rotate(Count) {
	if (Count = 0)
		return
	Key := (Count > 0) ? RotRight : RotLeft
	loop Abs(Count) {
		send "{" Key " down}"
		sleep 50
		send "{" Key " up}"
		sleep 50
	}
}

AlternateCorner(&phase) {
	switch phase {
		case "upper_left":
			Rotate(-1)
			walk(TravelHeight, RightKey)
			Rotate(-1)
			phase := "lower_left"
		case "lower_left":
			Rotate(1)
			walk(TravelHeight, LeftKey)
			Rotate(1)
			phase := "upper_left"
		case "upper_right":
			Rotate(1)
			walk(TravelHeight, LeftKey)
			Rotate(1)
			phase := "lower_right"
		case "lower_right":
			Rotate(-1)
			walk(TravelHeight, RightKey)
			Rotate(-1)
			phase := "upper_right"
	}
}

loop 4 {
	AlignStep(CurrentPhase, "before")
	Pattern(CurrentPhase)
	AlignStep(CurrentPhase, "after")
	allow_boostbar(0)

	AlternateCorner(&CurrentPhase)
}
Sleep 100