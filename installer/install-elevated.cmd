@echo off
setlocal EnableExtensions
title Win7 AMD APU Display Driver
cd /d "%~dp0"

fltmc.exe >nul 2>&1
if errorlevel 1 (
    echo Administrator permission is required.
    pause
    exit /b 1
)

if /i "%PROCESSOR_ARCHITECTURE%"=="AMD64" goto :arch_ok
if /i "%PROCESSOR_ARCHITEW6432%"=="AMD64" goto :arch_ok
echo This package requires 64-bit Windows 7.
pause
exit /b 1

:arch_ok

ver | findstr /c:"6.1." >nul
if errorlevel 1 (
    echo This one-click installer supports Windows 7 x64 only.
    echo No driver or boot settings have been changed.
    pause
    exit /b 1
)

set "AMD_ROOT=%SystemDrive%\AMD\Win7-AMD-APU-Fix"
set "AMD_PACKAGE=%AMD_ROOT%\Radeon-iCafe-21.11.1-Win7-64Bit-APU"
set "SIGNED_STAGE=%SystemRoot%\Temp\Win7-AMD-APU-Fix\amdkmdag.sys"
set "SYSTEM_DRIVER=%SystemRoot%\System32\drivers\amdkmdag.sys"

echo Preparing AMD display driver...
if not exist "%SystemRoot%\Temp\Win7-AMD-APU-Fix" mkdir "%SystemRoot%\Temp\Win7-AMD-APU-Fix"
copy /y "%~dp0amdkmdag.sys" "%SIGNED_STAGE%" >nul
if errorlevel 1 goto :failed

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0schedule-replace.ps1" -Source "%SIGNED_STAGE%" -Destination "%SYSTEM_DRIVER%"
if errorlevel 1 goto :failed

if not exist "%AMD_PACKAGE%\Setup.exe" (
    if not exist "%AMD_ROOT%" mkdir "%AMD_ROOT%"
    "%~dp07z.exe" x -y -o"%AMD_ROOT%" "%~dp0Radeon-iCafe-21.11.1-Win7-64Bit-APU.exe" >nul
    if errorlevel 1 goto :failed
)

echo Starting the normal AMD installer...
start /wait "" "%AMD_PACKAGE%\Setup.exe"

rem If the installer has already placed the driver, update the on-disk copy now.
rem The scheduled boot-time replacement also covers an immediate installer reboot.
if exist "%SYSTEM_DRIVER%" copy /y "%~dp0amdkmdag.sys" "%SYSTEM_DRIVER%" >nul 2>&1

echo.
echo Installation is ready. Restart Windows to finish.
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Add-Type -AssemblyName System.Windows.Forms; [void][System.Windows.Forms.MessageBox]::Show('Installation is ready. Restart Windows to finish.','Win7 AMD APU Display Driver',0,64)" >nul 2>&1
exit /b 0

:failed
echo.
echo Installation could not be completed.
pause
exit /b 1
