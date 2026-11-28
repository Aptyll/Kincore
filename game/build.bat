@echo off
rem Build kincore.exe on Windows. Needs NASM and LLVM (lld-link, llvm-dlltool) on PATH:
rem   winget install NASM.NASM LLVM.LLVM
rem Node is only needed with --bake (re-export meshes from the concept builders).
setlocal
cd /d "%~dp0"
if not exist build mkdir build
if "%1"=="--bake" node tools\bake.js || exit /b 1
for %%n in (kernel32 user32 winmm d3d11 d3dcompiler_47) do llvm-dlltool -m i386:x86-64 -d lib\%%n.def -l build\%%n.lib || exit /b 1
for %%s in (main gfx game hud ui devhud shot menu data) do nasm -f win64 -I src/ -o build\%%s.obj src\%%s.asm || exit /b 1
lld-link /nologo /subsystem:windows /entry:start /nodefaultlib /out:build\kincore.exe build\main.obj build\gfx.obj build\game.obj build\hud.obj build\ui.obj build\devhud.obj build\shot.obj build\menu.obj build\data.obj build\kernel32.lib build\user32.lib build\winmm.lib build\d3d11.lib build\d3dcompiler_47.lib || exit /b 1
echo built build\kincore.exe
