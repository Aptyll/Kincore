# Kincore concept direction: Rugged Industrial ("Scrapweld")

Ships are built from what was found, not what was designed. Every hull is welded, bolted and patched together from salvage. Team paint goes on over grime and chips off at the edges, and rust runs aft. The fantasy is Rust and Robocraft builds that drift through orbit, played from a Warships-style tactical camera.

This document is the rulebook. To re-render, run `node src/render.js ships gameplay lane-map hangar` from this folder's `src/` directory (needs Playwright). Every image in this folder is drawn by `src/lib.js`, which encodes these rules in code, so the images and the rules cannot drift apart.

| Sheet | File |
|---|---|
| 01 Style guide | this document (STYLE_GUIDE.md) |
| 02 Fleet roster (ship designs) | `ships.png` |
| 03 Gameplay screenshot mock | `gameplay.png` |
| 04 5v5 lane map | `lane-map.png` |
| 05 Hangar / meta progression | `hangar.png` |

---

## 1. Palette (hex)

Metals and oxides stay at or below about 15% saturation. **The only saturated colors are team paint, hazard yellow and emissive light.**

**Arena (the ring-dust plane)**

| Token | Hex | Use |
|---|---|---|
| Void | `#0A0C0E` | Deepest background, UI backdrop |
| Dust deep | `#131716` | Base of the play plane |
| Dust mid | `#1E2422` | Plane variation |
| Dust haze | `#363B33` | Ring streaks, distant haze |

**Metals**

| Token | Hex | Use |
|---|---|---|
| Oil black | `#101112` | Vents, cockpit glass, recesses |
| Gunmetal | `#2A2D2F` | Secondary plates, engine housings |
| Plate steel | `#474B4C` | Primary hull plates |
| Worn steel | `#6E716D` | Replacement/salvaged plates, pipes |
| Bare edge | `#A9A79C` | Chipped edges, lit bevels, scratches |
| Copper | `#8A5A34` | Coils and conductors only |

**Oxidation and grime**

| Token | Hex | Use |
|---|---|---|
| Rust deep | `#4A2414` | Streak tails, pitting |
| Rust | `#7E3F20` | Streaks, patches |
| Rust bright | `#B0602E` | Fresh flaking (sparingly) |
| Oxide | `#C98A4B` | Heat/oxide halos |
| Grime | `#1B1A15` | Multiplied into corners and seams |

**Hazard (neutral, both teams)**

| Token | Hex | Use |
|---|---|---|
| Hazard yellow | `#E3A920` | Mechanical danger: rams, booms, muzzle collars, intakes |
| Hazard black | `#141414` | Stripe partner |

**Teams.** Each team has three values: paint, worn paint, and light.

| Team | Paint | Worn | Light (emissive) |
|---|---|---|---|
| Red | `#B5332A` | `#7A2620` | `#FF5233` |
| Blue | `#2C64A8` | `#1F4170` | `#3FB4FF` |

**Emissive (the only things allowed to bloom)**

| Token | Hex | Use |
|---|---|---|
| Sodium | `#FFB04A` | Engines, work lamps, cockpit interior, primary UI accent, move orders |
| Weld white | `#FFF4D6` | Hot cores: muzzle flash, torch tips, sparks, repair beams |

**UI**

| Token | Hex | Use |
|---|---|---|
| Panel | `#1A1C1D` | Plate background |
| Panel edge | `#3A3D3E` | Plate rims, dividers |
| Bone | `#D8D2C2` | Primary text and icons |
| Bone dim | `#8A867A` | Secondary labels |

**Hard bans:** no pure `#FFFFFF` and no pure `#000000`. No green anywhere: healing and repair read as weld-white sparks, not green. No purple or cyan neon.

## 2. Value structure

- About 70% of any frame sits in the darkest third of the value range.
- The top 10% of values are reserved for emissives and critical UI. A lit metal bevel never gets as bright as an engine.
- Teams must stay readable in grayscale through shape and placement, not color alone. Red paint and blue paint are close in value on purpose, so team reads come from hue and the UI.

## 3. Shape language

- **Primitives:** rectangles, trapezoids and chamfered polygons. Chamfers are 45° and about 6 to 12% of the shorter side. **Hull plates never get rounded corners.**
- **Circles** are only allowed for things that are really round: turret rings, tanks, pipes and barrels (seen as cylinders), drums, bolts and nozzle bells.
- **Symmetry:** the core silhouette is mirror-symmetric along the ship's long axis so it reads at a glance. **Every ship then gets at least one asymmetric salvaged part** (Bulwark: starboard tank; Riveter: port ammo drum; Longbore: hung counterweight; Tender: offset crane; Cutter: patched plate).
- **Proportion:** big, medium and small masses in roughly a 60/30/10 split. The weapon is always the medium or large mass, so a ship's role can be read from its shape.
- **Silhouette test:** each class must be recognisable as a flat black shape at 48 px long (see the roster sheet).
- **Orientation:** sheets show ships with the nose up. Engines are always at the stern, and plumes always trail behind.

## 4. Edges, lines and surface detail

- **No outline strokes.** Form comes from value only.
- **Bevels:** every raised plate gets a 1 px (at 1080p) lit lip on the edges that face the key light, a dark lip on the edges that face away, and a soft contact shadow cast down and to the right.
- **Panel seams** are recessed grooves: a dark line plus a faint light lip on the side away from the light.
- **Rivets:** 2 to 3 px heads, about 8 to 12 px apart, inset from plate edges, each with a highlight toward the light. About 6% of rivets are missing (salvage); on patched plates it is 20%.
- **Welds:** beaded seams of overlapping ellipses with a straw-to-blue heat-tint halo. Use welds wherever salvaged parts join.
- **Paint wear:** team paint and hazard stripes chip mostly at **exposed edges**, with only sparse flakes in the middle of a panel. Chips show bare or rusted steel underneath and have a thin dark paint lip.
- **Rust:** collects at seams, rivets and plate rims, and **streaks always run aft** (toward the stern), as if thrust were gravity. Streaks never run sideways or forward.
- **Scratches** mostly run along the long axis, with a few running across it.
- **Grime** collects in plate corners and recesses (ambient occlusion), never on lit plate centers.

## 5. Lighting

- **One key light**, fixed in screen space at 10:30 (top-left), warm `#FFE6BF`, at roughly 50° elevation. **When a ship turns, its lighting does not turn with it.** In-engine this means pre-baking sprites per rotation (for example, 64 rotations per ship) or doing simple normal-mapped lighting. The concept renderer re-lights every plate in screen space.
- **Fill:** a weak cool bounce from the bottom-right (`#6F8A99`) that only shows on the dark side of cylinders.
- **Cast shadows:** ships hover above the ring-dust plane and cast one soft shadow down and to the right. The offset scales with hover height: about 16 px for heroes, 6 px for drones, and more for stations. Tall parts (turrets, booms) cast extra shadows onto the hull below them.
- **Bloom budget:** at most 3 bloom sources per ship (engines, team running lights, weapon or tool). Bloom is additive and warm, except for team lights.

## 6. Camera

- **Gameplay:** orthographic, straight top-down (0° tilt). This keeps right-click targets exact and keeps the renderer a 2D sprite pipeline, which is practical for an engine written in assembly.
- **Depth** comes from shadow offset, plume length and a parallax background layer (the planet ring haze at 0.15x), never from perspective.
- **Scale:** hero ships are about 90 to 130 px long at 1080p gameplay zoom. Lane drones are about 30 px. Bastions (towers) are about 150 px across.
- The menus and hangar use the same top-down camera. The ship sits in a cradle seen from above, so ship art is never redrawn from another angle.

## 7. Team color rules

1. Team paint goes only on **livery panels**, at most about 25% of hull area. It never goes on functional parts (guns, engines, pipes, cranes).
2. Each ship carries a livery panel, a stencilled hull number, and 2 to 4 pinpoint **running lights** in its team's light color.
3. Paint is **always worn**. A fresh-paint look belongs only to the hangar's "new livery" preview, and even there the edges are chipped.
4. Both teams use the **same salvage materials**. Only paint and lights differ, so the factions are mirror images of each other.
5. Hazard yellow is **neutral**. It marks mechanical danger and never marks allegiance.
6. In the UI, team color appears only where it means allegiance: health bars, the scoreboard, minimap pips and kill feed names. Neutral UI labels (roles, buttons) never use team color.

## 8. UI rules

- **Panels:** riveted plates in `Panel #1A1C1D` with grain and scratch texture, 45° chamfered corners (8 to 10 px), a 1 px lit top-left lip and a dark bottom-right lip. Large panels get corner bolts.
- **Type:**
  - *Big Shoulders Stencil* (900, uppercase, +6% tracking) for headings and names.
  - *Barlow Condensed* (500 to 700, uppercase labels, +12% tracking) for labels and body text.
  - *Share Tech Mono* for every number: timers, stats, currency, cooldowns.
- **Dymo tape:** ship and pilot names go on embossed label tape.
- **Hazard stripes** (45°, 10 px bands) appear only for warnings, locked or unaffordable states, critical HP, and the launch/commit button.
- **Icons:** flat bone-colored glyphs with no gradients and a chunky 2 px stroke weight.
- **Bars** are segmented every 10% like stacked plates. Self HP is bone, ally and enemy HP use their team light color, and power or heat is sodium.
- **World markers:**
  - Move order: a sodium chevron ring stamped on the plane, which shrinks and fades over 0.6 s, with a dashed sodium path from the ship.
  - Attack order: hazard-yellow corner brackets locked onto the target, with a thin line from the weapon.
  - Selection: a thin broken ring in the team light color under your own ship.

## 9. Naming and tone

Ships are named after tools and trades (Bulwark, Riveter, Longbore, Tender, Cutter). The lane drones are Scrap Barges and the towers are Bastions. Each base is a Forge. Currency is Scrap; meta progression is Forge Rank and Blueprints.
