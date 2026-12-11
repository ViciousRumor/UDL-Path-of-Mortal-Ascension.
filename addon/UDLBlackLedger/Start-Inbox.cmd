@echo off
powershell.exe -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0Watch-Inbox.ps1"
if errorlevel 1 pause
