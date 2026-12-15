@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0BM-Tools.ps1" -Mode Update %*
set "result=%errorlevel%"
if not "%result%"=="0" pause
exit /b %result%
