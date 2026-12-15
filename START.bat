@echo off

REM implement auto-extraction if the script is run from a zip file (exporting to desktop), ask for permission from the user to extract.
REM if the user agrees, extract the zip file to the desktop and run the script from there. If the user declines, exit the script.

cd /d "%~dp0"

if exist "scripts\kairos_macro.ahk" (
	if exist "scripts\bin\AutoHotkey64.exe" (
		start "" "%~dp0scripts\bin\AutoHotkey64.exe" "%~dp0scripts\kairos_macro.ahk"
		exit
	)
)
