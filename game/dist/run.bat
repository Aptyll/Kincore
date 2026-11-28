@echo off
rem Start Kincore directly (needs a signed exe or Smart App Control off)
cd /d "%~dp0"
start "" kincore.exe %*
