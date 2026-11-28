# Kincore: BLOCKFORGE style (flat-shaded low-poly)

Images: `images/gameplay.png`, `images/ship-roster.png`. Source: `src/` (a tiny flat-shaded software renderer; run `node src/render.js src/gameplay.html out.png 2560 1440`).

## 1. Palette (every lit face uses one of these)
Each ramp is shadow / side / face / top, plus LIGHT (rim and glow only).

| Ramp | 0 | 1 | 2 | 3 | Light |
|---|---|---|---|---|---|
| Deck (floor) | #151A26 | #1B212F | #222938 | #2A3244 | #394258 |
| Terrain | #1F2533 | #293142 | #343E52 | #434E67 | #5A6684 |
| Hull (units) | #343B4B | #4D566A | #6F7A92 | #9CA8BF | #D5DCEA |
| Dark (joints, barrels) | #181C25 | #212632 | #2B3140 | #373E50 | #4A5266 |
| Blue team | #0B2257 | #1546A8 | #2264DB | #3B8BFF | #8CCBFF |
| Red team | #560D19 | #A11B29 | #D9302E | #FF5A45 | #FFA48C |
| Amber (neutral, currency) | #5E3C0E | #A86812 | #E39420 | #FFBE3D | #FFE08A |
| Violet (meta progression, XP) | #2E1D5C | #5338B0 | #7B5CE6 | #A48BFF | #D9CCFF |

Ink #06080F (outlines), Void #090C17, Nebula #1A1533, White #F2F5FA.

## 2. Value bands
Floor stays in the bottom 25% of value, terrain 25-45%, units 45-85%, effects and UI highlights 85-100%. Units must always be the brightest solid thing on screen.

## 3. Shape language
- Only five primitives: block, chamfer block, wedge, octo-prism (max 8 sides), spike.
- No curves anywhere. Round things are octagons; UI range rings are 24-gons.
- Blocks snap to a 0.5 grid; rotations in 45 degree steps.
- Each class has a unique top-down silhouette that must read at 64 px.

## 4. Edges
- 2.6 px ink outline on silhouettes and depth breaks.
- Hairline crease (22% toward ink) where facets meet. No textures.

## 5. Lighting
- One key light from upper-left-front; each face takes one flat ramp step (4 bands, no gradients).
- Rim light: a single bold band on the lower-right silhouette in the team's LIGHT colour. Neutral objects rim amber; terrain has no rim.
- Shadows: hard, one flat tone, cast straight from the key light.
- Glow: flat emissive faces only, no bloom.

## 6. Camera
Orthographic, fixed, never rotates. Pitch 55 degrees, yaw 0. Blue base bottom-left, red top-right, mid lane runs on the diagonal.

## 7. Team colour rules
- Hull is always neutral gunmetal. Team colour appears only on paint (max 25% of surface, measured per ship), glow and rim.
- The player is always Blue. Amber is never a team: it means neutral or currency. Violet is only for meta progression.

## 8. UI rules
- Opaque panels, 2 px border, 45 degree cuts on two opposite corners, hard 4 px ink drop shadow. No rounded corners, no gradients.
- Alpha only in three steps: 25%, 50%, 100%.
- Labels: Inter Display, uppercase, tracked. Numbers: JetBrains Mono.
- Bars: HP = team colour, Energy = neutral light, XP = violet, Credits (in-match currency) = amber. HP ticks every 100. Meta currencies: Scrap = amber, Research = violet (see `docs/gdd/05-meta.md`).
- Commands: right-click ground = white octagon with 4 converging chevrons plus a dotted path; hovering an enemy = red corner brackets and the attack cursor.
