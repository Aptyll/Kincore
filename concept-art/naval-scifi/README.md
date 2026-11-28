# Kincore concept art: Naval Line (clean naval sci-fi)

Armored warships in deep space. Five sheets, all drawn by code in `src/` so the style rules are enforced, not eyeballed.

| Sheet | File |
|---|---|
| 01 Style bible (palette, shapes, light, team colour, UI, rules) | `01_style_guide.png` |
| 02 Fleet register (5 hull classes, one scale, 48 px silhouette test) | `02_fleet_register.png` |
| 03 Gameplay mock (click-to-move, attack target, HUD, minimap) | `03_gameplay.png` |
| 04 Map: Meridian Strait (5v5, 3 lanes, nautical-chart style) | `04_map.png` |
| 05 Meta progression: Admiralty drydock + doctrine tree | `05_progression.png` |

## Core rules
- **Palette:** 27 fixed colours (see `src/kit.js` `PAL`). Ships cool steel, terrain warm stone, teams are the only saturated colour, amber means "act here".
- **Shape:** stretched-hexagon hulls, 45° chamfers, never rounded. Circles rotate (turrets, radar), rectangles don't.
- **Light:** one key light at 315° in world space; 1 px lit / shade edges; no black outlines; shadows 7% of length down-right.
- **Team colour:** only on belt stripe, engines, hull number, UI. Red stripe is dashed so teams read in grayscale.
- **Camera:** top-down orthographic, north-up; capital ships 130 to 190 px at 1080p. Sprite-friendly for a hand-written renderer.
- **UI:** chamfered panels, 1 px edges, Chakra Petch + Barlow Condensed; white = move, amber = attack.

## Re-render
`cd src && node render.mjs 01_style_guide 02_fleet_register 03_gameplay 04_map 05_progression` (needs Playwright). Fonts are OFL (Google Fonts).
