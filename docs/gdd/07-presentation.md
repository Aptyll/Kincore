# 7. Presentation

[Back to GDD](../GDD.md) · ✅ decided · 🟡 proposal · ⚠️ tension

## Art ✅

**The style guide is the spec:** [`concept-art/lowpoly-blockforge/STYLE_GUIDE.md`](../../concept-art/lowpoly-blockforge/STYLE_GUIDE.md). Target frame: [`images/gameplay.png`](../../concept-art/lowpoly-blockforge/images/gameplay.png). The engine renders it live (see [`game/README.md`](../../game/README.md)); the concept renderer stays the visual reference and `tools/bake.js` keeps meshes in sync.

The rules that matter most for new content:

- Five primitives only (block, chamfer block, wedge, octo-prism, spike). No curves. 0.5 grid, 45 degree rotations.
- Flat 4-band lighting, ink outlines, team rim light, hard shadows. No textures, no gradients, no bloom.
- Hull is neutral gunmetal. Team colour max 25% of a ship's surface, plus glow and rim.
- Player is always Blue. Amber = neutral and currency. Violet = meta progression only.
- Units are always the brightest solid thing on screen.

### Asset list still needed 🟡

| Asset | First needed |
|---|---|
| Projectiles and hit flashes per weapon (flat emissive shapes) | M1 |
| Ability VFX (shield hexes, EMP ring, rail line, mines) as 24-gon / octagon geometry | M1 |
| Death: hull breaks into its primitives, which drift with inertia | M1 |
| Engine trails, dotted move path, range rings (listed as not done in the engine README) | M1 |
| Full map placement (only mid-lane scene is placed now) | M2 |
| Crawler camps, Reactor wreck, Salvage cache | M3 |
| Herald, Wraith, Anvil hulls; commander flagship variants | M6 to M7 |
| Hub diorama: 6 facilities in wreck and lit states, crew figures | M6 |
| Character portraits (low-poly busts in the same style) | M6 |

### VFX rules 🟡

Effects use the top value band (85 to 100%). Everything is flat emissive geometry: rings are 24-gons, bursts are spikes, beams are thin blocks. Effects fade only in the three allowed alpha steps (100%, 50%, 25%), which gives a crisp stepped look instead of smooth fades.

## Camera ✅

Orthographic, fixed, never rotates, 55 degree pitch (implemented). Blue bottom-left, Red top-right. Camera lock (Y), centre on ship (Space), edge and arrow pan. The hub diorama is the only place the camera may orbit 🟡.

## UI 🟡

Per the style guide: opaque panels, 2 px border, 45 degree cut corners, 4 px ink drop shadow. Labels Inter Display (uppercase, tracked), numbers JetBrains Mono. Bars: HP = team colour (ticks every 100), Energy = neutral light, XP = violet, **Credits = amber** (renamed from "Scrap"; ⚠️ T10).

### Match HUD

| Region | Contents |
|---|---|
| Bottom centre | Ship panel: portrait, HP / Energy bars, Q W E R with cooldowns and ranks, level and XP |
| Bottom right | Minimap (the 160 x 160 deck, flat colour) |
| Bottom left | Items 1 to 6, Credits |
| Top centre | Score, match clock, bastions remaining |
| Top right | Kill feed and commander barks |
| World | HP bars over ships and structures, move marker (white octagon + chevrons), attack brackets |

### Screens

Title, Hub (diorama), Hangar (loadout with Power meter), Crew roster, Sector map, Pre-match (role pick, enemy commander transmission), Match, Shop overlay, Post-match (salvage reveal, augment pick), Run summary, Settings.

## Audio ✅ orchestral (plan 🟡)

### Music

- **Orchestral**, military sci-fi: low brass, snare ostinatos, strings. ✅
- **Kincore theme** for the hub, growing richer as facilities are rebuilt (more instruments per facility tier).
- **A leitmotif per enemy commander**, woven into that sector's match music.
- **Adaptive layers in matches**: calm laning, tension (enemies visible), combat, and a Heart siege stinger. Crossfaded by game state.
- Budget estimate: about 25 to 35 minutes of music total.

⚠️ T1: the file-size and decoding question is handled in [Tech](08-tech.md#audio). Composing it is a content-budget question (commission, license, or sample libraries): open question 4.

### Sound effects

Heavy and mechanical, like naval guns in a hangar: railgun crack and hum, cannon thump with a metallic tail, hydraulic claw clank, shield hum. Turning big hulls creaks. UI sounds are short clicks and relay chirps.

### Voice

Text first. Optional short voiced barks for crew and commanders later.
