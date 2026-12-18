@echo off
rem The dedicated server on Windows: see run.sh. Set GODOT to godot.exe if it is not on the PATH.
cd /d "%~dp0.."
if "%GODOT%"=="" set GODOT=godot
"%GODOT%" --headless --path . -- --server %*
