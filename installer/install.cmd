@echo off
setlocal
set "APU_ELEVATED=%~dp0install-elevated.cmd"

if defined PROCESSOR_ARCHITEW6432 (
    "%WINDIR%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath $env:APU_ELEVATED -Verb RunAs -Wait"
) else (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath $env:APU_ELEVATED -Verb RunAs -Wait"
)
exit /b %errorlevel%
