# Kincore engine (x64 assembly, Direct3D 11)

First runnable milestone of the game itself: the low-poly BLOCKFORGE look from
`concept-art/lowpoly-blockforge/images/gameplay.png`, rendered live.

Target look: [`gameplay.png`](../concept-art/lowpoly-blockforge/images/gameplay.png).

## Run

Build (below), then run `build/kincore.exe` (Windows 10/11, any D3D11 GPU; falls back to WARP software
rendering if there is no GPU).

| Input | Action |
|---|---|
| Right-click (or hold) | Move the Lancer there |
| Arrow keys | Pan the camera |
| Space (hold) | Center on your ship |
| Y | Toggle camera lock |
| Esc | Quit |

Display baseline: renders at 1920x1080, paced to 60 fps (`RENDER_W`, `RENDER_H`, `TARGET_FPS` in `src/main.asm`), in a borderless window that covers the desktop. The measured frame rate is written to `kincore_log.txt` every 5 seconds.

Movement uses inertia: the hull turns at a limited rate and momentum carries
it, so ships drift and arc rather than snapping (World of Warships feel).
Tuning lives at the top of `src/game.asm` (`f_max_speed`, `f_turn_rate`,
`f_accel_k`, `f_decel`).

## Build

Needs NASM and LLVM (`lld-link`, `llvm-dlltool`). No C runtime, no Visual Studio.

- Windows: `build.bat`
- Linux / Git Bash: `./build.sh`

Add `--bake` to re-export meshes (needs Node).

## How it fits together

| File | Role |
|---|---|
| `src/main.asm` | Entry point, window, input, main loop |
| `src/game.asm` | Scene instances, ship movement, camera |
| `src/gfx.asm` | Direct3D 11 backend. The only file that knows about D3D |
| `src/kincore.hlsl` | Shaders, compiled at startup by `d3dcompiler_47.dll` |
| `src/data.asm` | Embeds the baked assets and the shader source |
| `tools/bake.js` | Runs the concept art's ship/world builders and writes `assets/kincore.kmsh` |

**The concept renderer is the visual spec.** `kincore.hlsl` is a GPU port of
`concept-art/lowpoly-blockforge/src/engine.js` (flat 4-band shading, ink
outlines from depth/object breaks, single-tap team rim light, facet creases,
hard projected shadows, 2x supersampling) and of `world.js` (deck plates, lanes,
breach walls, void). Geometry is not hand-copied: `bake.js` calls the same
`ships.js` builders, so the game and the concept art cannot drift apart.

Frame: shadow mask pass, geometry pass (colour + object/face/depth ids), one
composite pass (ground, outline, rim, crease), then a 2x2 downsample.

The renderer sits behind `gfx_init` / `gfx_render` and reads the instance table
and camera. Moving to OpenGL or a software renderer means replacing `gfx.asm`
and the shader file only.

## Decisions

- Graphics API: Direct3D 11.
- Game and engine code is x64 NASM assembly; shaders are HLSL (GPUs can't run
  x86) and tools / asset pipeline can be any language.
- Display baseline: 1080p at 60 fps.

## Not done yet

HUD, engine trails, dotted move path, range rings, combat, AI allies, minion
waves, the rest of the map (only the mid-lane scene from the concept is placed).
