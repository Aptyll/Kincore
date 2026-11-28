@echo off
rem Close Kincore started with run-wsl.bat
wsl.exe -d Ubuntu-24.04 -- pkill -f kincore.exe
