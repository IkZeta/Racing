@echo off
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0Rafaga.ps1" -Mode Install
pause
