exe_path32 := A_AhkPath
exe_path64 := (A_Is64bitOS && FileExist("scripts\bin\AutoHotkey64.exe")) ? (A_WorkingDir "\scripts\bin\AutoHotkey64.exe") : A_AhkPath

CloseScripts(hb := 0) {
	list := WinGetList("ahk_class AutoHotkey ahk_exe " exe_path32)
	if (exe_path32 != exe_path64)
		list.Push(WinGetList("ahk_class AutoHotkey ahk_exe " exe_path64)*)
	for hwnd in list
		if !((hwnd = A_ScriptHwnd) || ((hb = 1) && A_Args.Has(2) && (hwnd = A_Args[2])))
			try WinClose "ahk_id " hwnd
}

TCFBKey := FwdKey := "sc011" ; w
TCLRKey := LeftKey := "sc01e" ; a
AFCFBKey := BackKey := "sc01f" ; s
AFCLRKey := RightKey := "sc020" ; d
RotLeft := "sc033" ; ,
RotRight := "sc034" ; .
RotUp := "sc149" ; PgUp
RotDown := "sc151" ; PgDn
ZoomIn := "sc017" ; i
ZoomOut := "sc018" ; o
SC_E := "sc012" ; e
SC_R := "sc013" ; r
SC_L := "sc026" ; l
SC_Esc := "sc001" ; Esc
SC_Enter := "sc01c" ; Enter
SC_LShift := "sc02a" ; LShift
SC_Space := "sc039" ; Space
SC_1 := "sc002" ; 1
SC_Slash := "sc035" ; /
patternList := []

importPaths() {
	path_types := Map(
		"goto_booster", "gtb"
		, "goto_collector", "gtc"
		, "goto_field", "gtf"
		, "goto_planter", "gtp"
		, "goto_questgiver", "gtq"
		, "walk_from", "wf"
	)
	global paths := Map()
	paths.CaseSense := 0

	for folder_name, path_type in path_types {
		(paths[path_type] := Map()).CaseSense := 0
		loop files A_WorkingDir "\Paths\" folder_name "\" path_type "-*.ahk", "R" {
			name := StrReplace(StrReplace(A_LoopFileName, path_type "-"), ".ahk")
			contents := FileRead(A_LoopFilePath)
			paths[path_type][name] := contents
		}
	}
}

importPatterns()
{
	global patterns := Map()
	patterns.CaseSense := 0
	global patternlist := []

	imported := ""

	import := ""
	Loop Files A_WorkingDir "\patterns\*.ahk"
	{
		file := FileOpen(A_LoopFilePath, "r"), pattern := file.Read(), file.Close()
		if (SubStr(pattern, 1, 1) == Chr(0xFEFF))
			pattern := SubStr(pattern, 2)
		if RegexMatch(pattern, "im)patterns\[")
			MsgBox
		(
			"Pattern '" A_LoopFileName "' seems to be deprecated!
			This means the pattern will NOT work!
			Check for an updated version of the pattern
			or ask the creator to update it"
		), "Error", 0x40010 " T60"
		if !InStr(imported, imported_pattern := '("' (pattern_name := StrReplace(A_LoopFileName, "." A_LoopFileExt)) '")`r`n' pattern '`r`n`r`n')
		{
			script :=
			(
				'
							#NoTrayIcon
							#SingleInstance Off
							#Warn All, StdOut
				
							' KeyVars() '
				
							size:=1, reps:=1, facingcorner:=0
							FieldName:=FieldPattern:=FieldPatternSize:=FieldReturnType:=FieldSprinklerLoc:=FieldRotateDirection:=""
							FieldUntilPack:=FieldPatternReps:=FieldPatternShift:=FieldSprinklerDist:=FieldRotateTimes:=FieldDriftCheck:=FieldPatternInvertFB:=FieldPatternInvertLR:=FieldUntilMins:=0
							fieldWidth := 11
							fieldHeight := 9
							altNumber := 1
							index := 0
							field := ""
							MoveSys := ""
							walk(param1, param2?) => ""
							move(param1, param2?, param3?) => ""
							HyperSleep(param1) => ""
							Gdip_ImageSearch(*) => ""
							Gdip_BitmapFromBase64(*) => ""
							EnableShift(param1?) => ""
							gotoRamp() => ""
							gotoCannon() => ""
							Reset() => ""
							FieldDriftCompensate() => ""
							LocateSprinkler(*) => ""
							nm_CameraRotation(*) => ""
							allow_boostbar(param1?) => ""
							corner_secs := 10
							Padding := 4
				
							' pattern '
				
							'
			)

			temp_val := A_Temp "\~kairos_val_" A_Index "_" A_TickCount ".ahk"
			temp_err := A_Temp "\~kairos_err_" A_Index "_" A_TickCount ".txt"
			try FileDelete temp_val
			try FileDelete temp_err
			FileAppend script, temp_val, "UTF-8"

			rc := RunWait(A_ComSpec ' /c ""' exe_path64 '" /validate /ErrorStdOut "' temp_val '" 2>"' temp_err '""', , "Hide")
			err_output := FileExist(temp_err) ? Trim(FileRead(temp_err, "UTF-8")) : ""
			try FileDelete temp_val
			try FileDelete temp_err

			if (rc != 0 && err_output != "")
			{
				MsgBox
				(
					"Unable to import '" pattern_name "' pattern!
									Click 'OK' to continue loading the macro without this pattern installed, otherwise fix the error and reload the macro.
					
									The error found on loading is stated below:
									" err_output
				), "Unable to Import Pattern!", 0x40010 " T60"
				continue
			}
		}

		import .= imported_pattern
		patternlist.Push(pattern_name)
		patterns[pattern_name] := pattern
	}
}

KeyVars() {
	keys :=
	(
		'
		FwdKey:="' FwdKey '"
		LeftKey:="' LeftKey '"
		BackKey:="' BackKey '"
		RightKey:="' RightKey '"
		RotLeft:="' RotLeft '"
		RotRight:="' RotRight '"
		RotUp:="' RotUp '"
		RotDown:="' RotDown '"
		ZoomIn:="' ZoomIn '"
		ZoomOut:="' ZoomOut '"
		SC_E:="' SC_E '"
		SC_R:="' SC_R '"
		SC_L:="' SC_L '"
		SC_Esc:="' SC_Esc '"
		SC_Enter:="' SC_Enter '"
		SC_LShift:="' SC_LShift '"
		SC_Space:="' SC_Space '"
		SC_1:="' SC_1 '"
		TCFBKey:="' TCFBKey '"
		AFCFBKey:="' AFCFBKey '"
		TCLRKey:="' TCLRKey '"
		AFCLRKey:="' AFCLRKey '"
		'
	)
	return keys
}