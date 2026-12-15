#Requires AutoHotkey v2.0

OnError(kairos_global_error_handler)

kairos_global_error_handler(exception, mode) {
	time_str := FormatTime(A_Now, "yyyy-MM-dd HH:mm:ss")
	
	log := "====================`n"
	log .= "Time: " time_str "`n"
	log .= "Error: " exception.Message "`n"
	log .= "File: " exception.File "`n"
	log .= "Line: " exception.Line "`n"
	
	if (exception.Extra != "")
		log .= "Specifically: " exception.Extra "`n"
	log .= "Call Stack:`n" exception.Stack "`n"
	log .= "====================`n`n"
	
	error_dir := A_WorkingDir "\logs\errors"
	if !DirExist(error_dir)
		DirCreate(error_dir)
		
	script_name := StrReplace(A_ScriptName, ".ahk", "")
	
	try FileAppend(log, error_dir "\" script_name "_crash.txt")
	return 0
}

