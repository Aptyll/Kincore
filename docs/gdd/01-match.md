# 1. Match

[Back to GDD](../GDD.md) · ✅ decided · 🟡 proposal · ⚠️ tension

## At a glance

| | |
|---|---|
| Teams ✅ | 5v5, Blue (player's team, always) vs Red |
| Length ✅ | 15 to 20 min target |
| Win ✅ | Destroy the enemy **Kincore Heart** (the core) |
| Map ✅ | 3 lanes + jungle |
| Units ✅ | Ships (players and bots), drone minion waves, bastions, Heart, neutral jungle salvage crawlers |
| Health ✅ | One HP bar per ship. No armour zones, no subsystem damage. |
| Growth ✅ | Levels (XP) + item shop (Credits) |
| Death ✅ | Respawn timer |

## Map: "The Kincore" deck

Already defined by the concept art and engine (`concept-art/lowpoly-blockforge/src/world.js`):

- **160 x 160 units**, orthographic camera at 55 degrees pitch. Blue base bottom-left at (-64, 64), Red top-right at (64, -64).
- **Lanes** are causeways on a derelict ring-station hull, 10 units wide: top, mid (the diagonal) and bottom.
- **River** is a breach in the deck: open void along the other diagonal. Ships can't cross void except on the bridges that carry lanes and two jungle crossings. 🟡
- **Jungle** is dead station machinery: blocks movement and vision.

Lengths for scale: mid lane is about 147 units, a side lane about 220. A Lancer at 9 u/s crosses mid in about 16 s.

### Roles 🟡

Standard layout the AI fills: **top solo, mid solo, bot duo, one jungler.** The player picks a role before the match (or "fill") and bots take the rest. Bots also respect the player's pick: if you leave your lane, the team adapts (see [AI](04-ai.md#team-brain)).

### Fog of war 🟡

Yes. Vision is shared by team. Machinery and the breach edges block line of sight. The AI uses exactly the same vision as a human on its team would (see [AI](04-ai.md#fairness-rules)).

| Source | Vision radius |
|---|---|
| Ship | 22 u |
| Drone | 14 u |
| Bastion | 26 u |
| Heart / base | 32 u |

## Structures 🟡

Per side: **two bastions per lane (outer, inner) and the Heart.** 6 bastions + 1 Heart per team.

| Structure | HP | Armour | Attack | Range | Notes |
|---|---|---|---|---|---|
| Outer bastion | 3000 | 60 | 140 every 1.25 s | 16 u | Takes 50% less damage before 4:00 ("fresh plating") |
| Inner bastion | 3500 | 70 | 170 every 1.25 s | 16 u | |
| Kincore Heart | 5000 | 80 | 220 every 1.0 s | 18 u | **Invulnerable until any one inner bastion falls.** Regenerates 15 HP/s after 8 s without damage |

Bastion targeting: drones first, oldest target in range; switches to an enemy ship that damages an allied ship in range. Consecutive shots on the same ship deal +25% each (max +100%), so tower diving is a real decision.

Rewards: 150 Credits to the killer + 100 to every teammate (global).

## Drone waves ✅ (values 🟡)

Each base launches a wave down every lane. First wave at **0:30**, then every **30 s**.

| Drone | Count / wave | HP | Damage | Range | Credits | XP |
|---|---|---|---|---|---|---|
| Ram drone (melee) | 3 | 350 | 18 every 0.8 s | 2 u | 20 | 60 |
| Gun drone (ranged) | 2 | 260 | 24 every 1.0 s | 10 u | 15 | 30 |
| Siege drone | 1, every 3rd wave | 800 | 45 every 1.5 s, x2 vs structures | 13 u | 55 | 90 |

- Speed 5.5 u/s. Meshes exist in the concept art (`S.drone`).
- Scaling: +20 HP and +1 damage per drone every 90 s.
- Credits go only to the ship that lands the killing blow (last hit). XP is shared among enemy ships within 14 u.

## Jungle 🟡

Neutral salvage crawlers (amber, per the style guide). Mirrored on each half.

| Camp | Per side | Reward | Respawn | Notes |
|---|---|---|---|---|
| Crawler nest | 2 | 3 crawlers, 50 Credits + 80 XP total | 90 s | Bread-and-butter farm |
| Hauler | 2 | 1 big crawler, 80 Credits + 120 XP | 120 s | Slow, hits hard |
| Overclock node | 1 | Buff 90 s: +10% damage, autos slow 15% | 4 min | First spawn 1:30 |
| Repair node | 1 | Buff 90 s: +1.5% max HP/s and +50% Energy regen out of combat | 4 min | First spawn 1:30 |

### River objectives 🟡

| Objective | Spawns | Reward |
|---|---|---|
| Salvage cache | 3:00, then every 3:00, centre of the breach | 80 Credits to each member of the team that breaks it |
| **Reactor wreck** | 10:00, respawns 5 min after death | **Overcharge** for 120 s: your drones get +50% damage and +25% speed, your ships deal +15% to structures. The main late-game push and comeback lever. |

## Levels ✅ (values 🟡)

- **Level cap 15.** Start at level 1 with Q, W or E at rank 1 (your choice).
- One **rank point per level**. Q, W, E max rank 4; R (the core module) ranks at levels 6, 10, 14. 4 + 4 + 4 + 3 = 15 points.
- XP to next level: **180 + 100 x (L - 1)**. Total to 15 is 11,620 XP. A solo laner who farms well hits about level 12 at 15:00.
- Kill XP: 150 + 40 x victim level, shared among assisters.
- Per level, hulls gain the growth stats in [Ships](02-ships.md#hulls).

<a id="economy-credits"></a>

## Economy: Credits 🟡

In-match currency is **Credits** (amber icon). Renamed from the style guide's "Scrap" bar so scrap can be a meta currency. ⚠️ T10

| Source | Credits |
|---|---|
| Starting | 500 |
| Passive | 2 / s from 1:00 (120 / min) |
| Drone last hits | 15 to 55 each (about 180 / min if you hit every one) |
| Ship kill | 300, +50 per victim killing streak (max +300). First blood +100. |
| Assist | 150 split among assisters |
| Bastion | 150 to killer + 100 global |
| Jungle and river | See above |

Target: a farming player has about 6,000 to 8,000 Credits by 18:00, enough for **three finished items plus components**. See [Item shop](03-items.md).

The shop is usable only while docked at your base (pre-match, after respawn, or after recalling).

## Death and respawn ✅ (values 🟡)

- Respawn time: **5 s + 2 s per level**, +1 s per minute after 15:00, capped at 45 s.
- **Warp home** (B): 6 s channel, cancelled by taking damage. Docking heals 15% max HP and Energy per second.

## Controls

| Input | Action |
|---|---|
| Right-click ground ✅ | Move (inertial: the hull turns toward the point and accelerates) |
| Right-click enemy ✅ | Attack: move into weapon range and fire until told otherwise |
| Q W E R ✅ | Module abilities |
| Ctrl + Q/W/E/R 🟡 | Rank up an ability |
| A then left-click 🟡 | Attack-move: move, engaging anything that enters range |
| S 🟡 | Stop: brake hard (reverse thrust), cancel attack |
| 1 to 6 🟡 | Active items |
| B 🟡 | Warp home |
| P 🟡 | Shop (when docked) |
| Tab 🟡 | Scoreboard |
| Arrows / screen edge, Space, Y ✅ | Camera pan, centre on ship, toggle lock (already in the engine) |

## Combat rules 🟡

- **Turret weapons.** Auto-attacks come from turrets, so ships fire while moving and don't need to face the target. This keeps MOBA-style kiting possible despite inertia (⚠️ T6).
- **Firing arcs.** Light weapons cover 360 degrees. Heavy weapons have arcs (forward 180 degrees, or broadside 2 x 120 degrees). Positioning the hull to bring guns to bear is the Warships flavour.
- **Auto-attacks always hit** once fired (visible projectile with travel time, homing). Skill-shots are abilities only. Simple for players, and fair for the AI.
- **Two damage types.** Kinetic, reduced by **Armour**. Energy, reduced by **Deflection**. Damage taken = damage x 100 / (100 + resist). A few effects deal true damage.
- **Energy** (neutral light bar) pays for abilities. Pool 200 to 400, regen 4 to 8 / s by hull.
- **Crowd control** is limited to slow, stun (max 1.5 s), knockback (pushes momentum, fits inertia), and disable thrusters (can't accelerate, keeps drifting). No silences or blinds in the first pass.

## Match flow (target) 🟡

| Time | Phase |
|---|---|
| 0:00 to 4:00 | Laning. Bastions plated. Jungle opens at 1:30. |
| 4:00 to 10:00 | Skirmishes, first bastions fall, salvage caches. |
| 10:00 to 15:00 | Reactor wreck fights, grouped pushes, inner bastions. |
| 15:00 to 20:00 | Heart sieges. Long respawns make each teamfight decisive. |

If playtests run long, the levers in order: drone scaling, Overcharge strength, bastion HP, respawn growth.

## Cut list (if scope bites)

Reactor wreck, salvage caches, attack-move, fog of war (keep vision radius for AI but render full vision).
