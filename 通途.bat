@echo off
rem 双击 = 打通并打开 GitHub。带参数则透传，例如:  通途.bat hf
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tonglu.ps1" %*
if errorlevel 1 pause