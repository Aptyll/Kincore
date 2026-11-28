@echo off
rem Take one screenshot and exit: shot-wsl.bat [file.png] [frames]
cd /d "%~dp0"
set OUT=%~1
if "%OUT%"=="" set OUT=shot.png
set FR=%~2
if "%FR%"=="" set FR=120
wsl.exe -d Ubuntu-24.04 -- wine ./kincore.exe --windowed --fixed --frames %FR% --screenshot "%OUT%"
echo saved %OUT%
