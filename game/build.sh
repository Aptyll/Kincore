#!/bin/sh
# Build kincore.exe with NASM + LLVM (lld-link, llvm-dlltool). Works on Linux
# and in Git Bash / MSYS on Windows. Run from the game/ directory.
set -e
cd "$(dirname "$0")"
mkdir -p build
if [ "$1" = "--bake" ] || [ ! -f assets/kincore.kmsh ]; then node tools/bake.js; fi
for d in lib/*.def; do
  n=$(basename "$d" .def)
  llvm-dlltool -m i386:x86-64 -d "$d" -l "build/$n.lib"
done
for s in main gfx game hud ui devhud shot menu data; do
  nasm -f win64 -I src/ -o "build/$s.obj" "src/$s.asm"
done
lld-link /nologo /subsystem:windows /entry:start /nodefaultlib /out:build/kincore.exe \
  build/main.obj build/gfx.obj build/game.obj build/hud.obj build/ui.obj build/devhud.obj build/shot.obj build/menu.obj build/data.obj \
  build/kernel32.lib build/user32.lib build/winmm.lib build/d3d11.lib build/d3dcompiler_47.lib
echo "built build/kincore.exe"
