@echo off
rem Start Kincore through WSL + Wine (for PCs where Smart App Control blocks the unsigned exe).
rem Any options are passed to the game, e.g.  run-wsl.bat --windowed --exec "fps"
cd /d "%~dp0"
start "Kincore" /min wsl.exe -d Ubuntu-24.04 -- wine ./kincore.exe %*
