/*
PATTERN CUSTOM SETTINGS
Padding := 4 | Field edge padding (tiles)
corner_secs := 10 | Seconds to spend in each corner
drift_comp := 3 | Extra tiles to push into wall to eliminate drift
*/

nowUnix() => DateDiff(A_NowUTC, "19700101000000", "Seconds")
GetUnixFactor() => Floor(nowUnix() // Max(corner_secs, 1))

global Padding := IsSet(Padding) ? Padding : 4
global corner_secs := IsSet(corner_secs) ? corner_secs : 10
global drift_comp := IsSet(drift_comp) ? drift_comp : 3

TravelWidth := Max(FieldWidth - (Padding * 2), 2)
TravelHeight := Max(FieldHeight - (Padding * 2), 2)
AlignWidth := (FieldWidth / 2) - Padding
AlignHeight := (FieldHeight / 2) - Padding

AltOffset := [0, 2, 1, 3][Mod(Max(IsSet(AltNumber) ? AltNumber : 1, 1) - 1, 4) + 1]

test := 0
set_phase := 1

allow_boostbar(0)
CurrentPhase := (IsSet(test) && test = 1) ? set_phase : AltOffset

if (index = 1) {

	setup := [
		[FwdKey, LeftKey, 3],
		[FwdKey, RightKey, -3],
		[BackKey, RightKey, -1],
		[BackKey, LeftKey, 1]
	][CurrentPhase + 1]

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
		1, [{ dir: "right", dist: 2.75, when: "before" }, { dir: "back", dist: 4.425, when: "before" }, { dir: "right", dist: 2.75, when: "after" }, { dir: "back", dist: 4.425, when: "after" }
		]
	),
	"spider", Map(
		0, { dir: "back", dist: 0, when: "after" },
		1, { dir: "right", dist: 0, when: "after" }
	)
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

Alignment(cfg) {
	rot := cfg.HasOwnProp("rot") ? cfg.rot : 1
	dist := cfg.HasOwnProp("dist") ? cfg.dist : 0
	Rotate(rot)
	walk(Padding + dist + drift_comp, GetKey(cfg.dir))
	walk(dist + Padding, GetKey(cfg.dir, 1))
	Rotate(-rot)
}

AlignStep(phase, timing) {
	f := StrLower(IsSet(field) ? field : "")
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
		rot_diff := rot - cur_rot
		if (rot_diff != 0) {
			Rotate(rot_diff)
			cur_rot := rot
		}
		walk(Padding + dist + drift_comp, GetKey(cfg.dir))
		walk(dist + Padding, GetKey(cfg.dir, 1))
	}
	if (cur_rot != 0)
		Rotate(-cur_rot)
}

AlignBefore(phase) => AlignStep(phase, "before")
AlignAfter(phase) => AlignStep(phase, "after")
AlignWall(phase) => AlignBefore(phase)

Pattern(location := 0) {
	EnableShift(1)
	allow_boostbar(1)
	start_time := A_TickCount

	while ((A_TickCount - start_time) < corner_secs * 1000) {
		for dir in [RightKey, LeftKey, LeftKey, RightKey] {
			walk(5, FwdKey)
			walk(1, dir)
			walk(5, BackKey)
			walk(1, dir)
		}
	}
	allow_boostbar(0)
}

Rotate(Count) {
	if (Count = 0)
		return
	Key := (Count > 0) ? RotRight : RotLeft
	loop Abs(Count) {
		while (IsSet(MoveSys) && MoveSys.is_paused && MoveSys.is_running)
			Sleep 50
		if (IsSet(MoveSys) && !MoveSys.is_running)
			break
		send "{" Key " down}"
		sleep 50
		send "{" Key " up}"
		sleep 50
	}
}

loop 4 {
	AlignBefore(CurrentPhase)
	Pattern(CurrentPhase)
	AlignAfter(CurrentPhase)
	allow_boostbar(0)
	Rotate(1)
	walk(Mod(CurrentPhase, 2) = 0 ? TravelWidth : TravelHeight, LeftKey)
	Rotate(1)
	CurrentPhase := Mod(CurrentPhase + 1, 4)
}
Sleep 100