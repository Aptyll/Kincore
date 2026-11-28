# 8. Tech

[Back to GDD](../GDD.md) · ✅ decided · 🟡 proposal · ⚠️ tension

## Decided ✅

- **Direct3D 11.**
- **Game and engine code: x64 NASM assembly, no C runtime.** Only Windows system DLLs.
- **Shaders: HLSL** (compiled at startup by `d3dcompiler_47.dll` today).
- **Tools and asset pipeline: any language** (currently Node for `tools/bake.js`).
- **1080p at 60 fps** baseline.

Current state: see [`game/README.md`](../../game/README.md). Files: `main.asm` (window, input, loop), `game.asm` (instances, movement, camera), `gfx.asm` (the only D3D file), `kincore.hlsl`, `data.asm`.

## Architecture plan 🟡

### Fixed-timestep simulation

- Simulation runs at a **fixed 30 Hz tick**; rendering interpolates at 60 fps.
- The sim is **deterministic** for a given exe: fixed tick, seeded RNG (xorshift), no reads of wall-clock time inside sim code, and floats only via scalar SSE in a fixed order.
- This buys three things the AI plan needs: **headless batch matches**, **replays** (seed + inputs), and reproducible bug reports.
- Headless mode: `kincore.exe --sim <seed> <count>` runs matches with no window or D3D and writes logs.

### Module layout (growing from today's files)

| File | Role |
|---|---|
| `main.asm` | Entry, window, input, main loop (exists) |
| `gfx.asm` | D3D11 backend (exists) |
| `game.asm` | Today: scene and movement. Will split into the files below |
| `sim.asm` | Tick, entity tables, movement with inertia, collisions |
| `combat.asm` | Weapons, projectiles, damage, abilities, buffs |
| `ai.asm` | Perception, utility scoring, tactics. Reads baked weight tables |
| `match.asm` | Waves, structures, jungle, economy, levels, win/lose |
| `ui.asm` | HUD and menus, bitmap-font text |
| `meta.asm` | Runs, hub state, save/load |
| `audio.asm` | XAudio2 wrapper |

### Data layout

- **Entities as structure-of-arrays tables** with fixed capacity (for example 10 ships, 128 drones, 512 projectiles). Fits assembly well: index arithmetic, no pointers to chase, SIMD-friendly.
- **No heap churn.** One `VirtualAlloc` arena at startup, split into fixed regions; a per-frame scratch arena reset each frame.
- **All tunables are data.** Hull, weapon, module, item, drone, AI weight and economy tables are authored as JSON (or similar) and baked by a tool into a binary blob embedded by `data.asm`, like meshes today. Balancing never requires editing assembly. A dev build can hot-reload the blob from disk.

### Text

Fonts (Inter Display, JetBrains Mono) are baked by a tool into a bitmap atlas plus glyph table. Check both fonts' licences (both are SIL OFL, which allows embedding; confirm before shipping).

<a id="audio"></a>

## Audio 🟡
⚠️ T1: orchestral music is large, and writing a compressed-audio decoder in assembly is a big job. Plan: **let Windows decode.**

| Need | Approach | Why |
|---|---|---|
| Playback and mixing | **XAudio2** (`xaudio2_9.dll`, ships with Windows 10/11) | COM interface, callable from asm like D3D11, no CRT |
| Music | **xWMA**, decoded natively by XAudio2 | About 10x smaller than PCM. No decoder code on our side |
| Sound effects | **MS-ADPCM** or PCM, also native in XAudio2 | Small, low-latency |
| Fallback for music | **Media Foundation** source reader (AAC/MP3) to PCM, streamed into XAudio2 | If xWMA tooling is a problem |

Uncertainty, honestly: the xWMA encoder (`xWMAEncode`) came with the old DirectX SDK and may be awkward to obtain today. Needs a short spike before audio work starts. Media Foundation is the safe fallback and is also a system DLL.

Size estimate: 30 min of music at ~96 kbps is ~22 MB, plus a few MB of SFX. Fine as separate files next to the exe or packed into one data file.

## Performance budget 🟡

At 1080p/60 (16.6 ms frame), worst case 10 ships, ~60 drones, 12 structures, ~200 projectiles:

| Part | Budget |
|---|---|
| Sim tick (30 Hz, amortised) | 2 ms |
| AI (spread across ticks) | 2 ms |
| CPU render submission | 2 ms |
| GPU (the renderer supersamples 2x today, so 4K internal) | 8 ms on a mid-range GPU |

If GPU time is tight, make supersampling a setting. WARP (software fallback) won't hold 60 fps in full matches; that's acceptable for a fallback.

## Save data 🟡

Single binary save file in `%APPDATA%\Kincore\` (via `SHGetKnownFolderPath`), versioned header, written to a temp file then renamed for safety. Holds meta state only; matches don't save mid-way. A run in progress saves between nodes.

## Build and distribution

- Build: NASM + LLVM (`lld-link`, `llvm-dlltool`), `build.bat` or `build.sh`. No Visual Studio. ✅ (exists)
- ⚠️ T8: **Smart App Control** blocks unsigned executables on Windows 11. Before any external release, sign the exe (OV certificate or Azure Trusted Signing). Until then, test under WSL + Wine or on a PC without Smart App Control.
- Testing: headless sim batches, plus a small tool that diffs replay hashes to catch unintended determinism breaks.

## Risks

| Risk | Mitigation |
|---|---|
| Assembly makes big refactors slow | Keep logic table-driven; keep each file focused; macros for common patterns (`macros.inc`) |
| Floating-point determinism | Scalar SSE only, fixed operation order, no x87, no fast-math tricks |
| Debugging asm | Debug build with symbols (lld-link `/DEBUG`), log file (exists), replays |
