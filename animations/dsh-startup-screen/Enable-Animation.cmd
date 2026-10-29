@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\Switch-Animation.ps1" -Variant "dsh-startup-screen"
if errorlevel 1 pause
