@echo off
rem CompCleaner command-line build (x64 only).
rem Usage: build.cmd [Debug|Release]     (default: Release)
setlocal
set CFG=%1
if "%CFG%"=="" set CFG=Release
call "C:\Program Files (x86)\Embarcadero\Studio\23.0\bin\rsvars.bat"
cd /d "%~dp0"
rem cgrc (not brcc32): the old compiler does not understand PNG-compressed icons
cgrc CompCleaner.rc
if errorlevel 1 exit /b 1
msbuild CompCleaner.dproj /t:Build /p:Config=%CFG% /p:Platform=Win64 /nologo /v:m
if errorlevel 1 exit /b 2
echo.
echo Done: %CD%\Win64\%CFG%\CompCleaner.exe
