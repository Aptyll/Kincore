# Kincore engine (x64 assembly, Direct3D 11)

First runnable milestone of the game itself: the low-poly BLOCKFORGE look from
`concept-art/lowpoly-blockforge/images/gameplay.png`, rendered live.

Target look: [`gameplay.png`](../concept-art/lowpoly-blockforge/images/gameplay.png).

## Run

Build (below), then run `build/kincore.exe` (Windows 10/11, any D3D11 GPU; falls back to WARP software
rendering if there is no GPU).

| Input | Action |
|---|---|
| Right-click (or hold) | Move there, or attack the enemy ship under the cursor |
| Q W E R | Abilities: Rail Shot, Phase Fold, Sensor Spike (aim at the enemy), Overcharge |
| Arrow keys | Pan the camera |
| Space (hold) | Center on your ship |
| Y | Toggle camera lock |
| F12 | Save a PNG screenshot into `screenshots/` |
| F2 | Move the window to the next monitor (remembered in `kincore.cfg`) |
| . | Performance overlay: frame time graph, CPU and GPU time per step, draws |
| ` or F1 | Developer console (type `help`) |
| Esc | Pause and settings menu (volumes, graphics quality, monitor, FPS counter, quit); closes the console first if it is open |

Console commands: `fps`, `ss 1|2|auto`, `speed <x>`, `god`, `nocd`, `heal`,
`kill`, `screenshot [file]`, `menu`, `clear`, `quit`. Log lines (`kincore_log.txt`) also show in the console.

Reading the performance overlay: `PRESENT` is where the CPU waits for the
driver to finish the frame, so a large `PRESENT` with tiny `UPDATE`/`SUBMIT`
means the GPU (or a software renderer) is the bottleneck. Under Wine the GPU
name is Wine's guess and is tagged `(WINE x.y)`.

Settings from the Esc menu are saved in `kincore.cfg` (one character per setting: monitor, master, music and effects volume in tens, graphics 0 auto / 1 fast / 2 sharp, FPS counter). There is no audio yet; the volumes are stored for when it lands.

Display baseline: renders at 1920x1080, paced to 60 fps (`RENDER_W`, `RENDER_H`, `TARGET_FPS` in `src/main.asm`), in a borderless window that covers the desktop. The measured frame rate is written to `kincore_log.txt` every 5 seconds.

Movement uses inertia: the hull turns at a limited rate and momentum carries
it, so ships drift and arc rather than snapping (World of Warships feel).
Tuning lives at the top of `src/game.asm` (`f_max_speed`, `f_turn_rate`,
`f_accel_k`, `f_decel`).

## Testing and screenshots

Command-line options (all optional, any order):

| Option | Effect |
|---|---|
| `--windowed` | 1280x720 borderless window instead of covering the monitor |
| `--res 1600x900` | Window size (implies windowed); the game still renders at 1920x1080 |
| `--monitor N` | Start on monitor N (0 = first) |
| `--frames N` | Exit after N frames |
| `--screenshot out.png` | Save a PNG of the last frame (frame 120 if `--frames` is not given) and exit |
| `--script file.txt` | Replay a script of console commands (below) |
| `--fixed` | Every frame advances exactly 1/60 s, so scripts replay the same on fast and slow machines |
| `--nolimit` | Do not wait for the 60 fps frame limiter |
| `--seed N` | Random seed (non-zero); the default seed is fixed, so runs are repeatable |
| `--exec "cmd"` | Run a console command at startup (up to 8), e.g. `--exec "fps" --exec "god"` |

F12 saves `screenshots\kincore_<date>_<time>_<n>.png`. Screenshots are the
rendered frame (1920x1080, HUD included), written as uncompressed PNG.

A script is a text file with one `<frame> <console command>` per line; `#`
starts a comment. Besides the normal console commands, scripts can fake input:
`rclick x y`, `mouse x y` (render pixels, 1920x1080) and `key q|w|e|r`.
See `dist/smoke.txt`:

```
2 god
5 rclick 1300 420
40 key q
60 screenshot smoke-attack.png
```

Example, one repeatable screenshot: `kincore.exe --windowed --fixed --script dist/smoke.txt --frames 200`.

Launchers in `dist/` (copy next to `kincore.exe`):

- `run.bat` / `stop.bat`: start or force-close the exe directly.
- `run-wsl.bat` / `stop-wsl.bat` / `shot-wsl.bat [file.png] [frames]`: the same through WSL + Wine, for PCs where Smart App Control blocks the unsigned exe.

Under Wine in the cloud rig: `env -i HOME=/root PATH=/usr/bin:/bin WINEPREFIX=/root/.wine64 DISPLAY=:99 /usr/lib/wine/wine64 kincore.exe --fixed --script ... --frames ...` (Xvfb on :99).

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
- Settings from the Esc menu are saved in `kincore.cfg` (one character per setting: monitor, master, music and effects volume in tens, graphics 0 auto / 1 fast / 2 sharp, FPS counter). There is no audio yet; the volumes are stored for when it lands.

Display baseline: 1080p at 60 fps.

## Not done yet

HUD, engine trails, dotted move path, range rings, combat, AI allies, minion
waves, the rest of the map (only the mid-lane scene from the concept is placed).
