@echo off
rem Symbol Picker - double-click to start it.
rem Each time, this makes (or refreshes) the Symbol Picker shortcut in this folder and in the Start menu,
rem then starts Symbol Picker from it. After the first run you can use the shortcut, the Start menu or
rem a pinned taskbar button instead: they start Symbol Picker without a console window.
rem The execution-policy bypass applies to Symbol Picker's own run only; no Windows settings are changed.
rem If Symbol Picker doesn't open, run   "Symbol Picker.cmd" debug   to start it in this window and see any errors.
setlocal
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if /i "%~1"=="debug" (
    "%PS%" -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0Symbol-Picker.ps1"
    pause
    exit /b
)
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0New-SymbolPickerShortcut.ps1" -Launch
if errorlevel 1 pause
