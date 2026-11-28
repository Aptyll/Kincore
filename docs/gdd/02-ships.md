# 2. Ships

[Back to GDD](../GDD.md) · ✅ decided · 🟡 proposal · ⚠️ tension

## Slot system ✅ (structure 🟡)

A ship is **one hull + one primary weapon + four modules.** ✅ Hull, weapons and modules are the slot types; QWER come from the modules.

| Slot | Count | What it decides |
|---|---|---|
| Hull | 1 | Base stats, per-level growth, passive trait, hardpoint size, **Power** capacity, silhouette |
| Primary weapon | 1 | Your right-click auto-attack: damage type, range, rate, firing arc |
| Modules Q / W / E | 3 | Basic abilities. Any non-core module in any of the three slots. |
| Module R | 1 | Core module (ultimate). Ranks at levels 6, 10, 14. |

**Power budget (the Robocraft rule) 🟡.** Each hull has 11 to 14 Power. Modules cost 1 to 4. You can't fit four top modules on a light hull, so every build is a trade. Weapons don't cost Power but must match the hull's hardpoint size (Light, Medium or Heavy; a hardpoint accepts its size or smaller).

Loadouts are set in the hub hangar before a run, and can be changed between matches during a run. In a match the loadout is locked; items (see [Item shop](03-items.md)) are the in-match build.

<a id="hulls"></a>

## Hulls 🟡

The five starter hulls come from the concept roster (`concept-art/lowpoly-blockforge/images/ship-roster.png`, builders in `src/ships.js`). Silhouettes must stay unique at 64 px.

| Hull | Class / role | HP (+/lvl) | Armour | Deflect | Speed | Turn | Energy | Hardpoint | Power | Passive |
|---|---|---|---|---|---|---|---|---|---|---|
| **Bulwark** | Line battleship / tank | 1100 (+95) | 40 | 30 | 7.0 | 1.2 | 300 | Heavy | 14 | **Ballast**: knockbacks and slows are 40% weaker |
| **Lancer** | Rail frigate / sniper | 600 (+70) | 20 | 20 | 9.0 | 1.9 | 320 | Heavy | 12 | **Spotter**: +4 vision; autos at over 80% of max range deal +10% |
| **Razor** | Blade interceptor / assassin | 650 (+75) | 25 | 20 | 11.0 | 3.0 | 260 | Light | 11 | **Afterburn**: +30% speed for 2 s after a kill or assist |
| **Warden** | Shield carrier / support | 750 (+80) | 25 | 35 | 8.5 | 1.8 | 400 | Light | 13 | **Pod drones**: the lowest-HP ally within 12 u regenerates 1% max HP / s |
| **Mauler** | Salvage brawler / bruiser | 950 (+90) | 35 | 25 | 8.0 | 1.6 | 260 | Medium | 13 | **Scrap tear**: each auto-attack hit grants 30 plating (temporary shield, max 150, decays after 4 s) |

Speed in units/s, turn in rad/s. The Lancer's 9.0 and 1.9 match the current engine tuning (`game/src/game.asm`). Every hull gains +3% Armour and Deflection per level; damage scales through weapons and items.

Per-hull acceleration and drift (`f_accel_k`, `f_decel`) differ too: heavier hulls accelerate and brake slower. That is the Warships feel. ✅

### Unlock order 🟡

- Start: **Lancer** (already flying in the engine) and **Bulwark**.
- First three blueprints you can find: **Mauler, Razor, Warden** (guaranteed within the first 3 runs).
- Later hulls (new art needed): **Herald** (artillery carrier, area siege), **Wraith** (cloaking scout; depends on fog of war), **Anvil** (dreadnought, very slow, huge guns, late unlock).
- Commander hulls: each defeated enemy commander's flagship becomes unlockable (open question 5 in the GDD).

## Primary weapons 🟡

Level-1 damage per second is kept near 55 to 65 so weapon choice is about *shape*, not raw power.

| Weapon | Size | Type | Damage / interval | Range | Arc | Character |
|---|---|---|---|---|---|---|
| Railgun | Heavy | Kinetic | 95 / 1.6 s | 22 u | Forward 90° | Long, slow, punishing. Lancer default. |
| Twin cannons | Heavy | Kinetic | 70 / 1.2 s | 15 u | Broadside 2 x 120° | Naval turrets. Bulwark default. |
| Torpedo rack | Heavy | Energy | 150 / 2.5 s (slow projectile) | 18 u | Forward 60° | Big hits, dodgeable by drifting out |
| Autocannon | Medium | Kinetic | 22 / 0.35 s | 11 u | 360° | Steady, good on drones |
| Hydraulic claws | Medium | Kinetic | 60 / 1.0 s | 4 u | 360° | Melee. Mauler default. |
| Flak battery | Medium | Kinetic | 40 / 0.9 s, 3 u splash | 9 u | 360° | Wave clear, anti-swarm |
| Beam lance | Medium | Energy | 40 / s, ramps to 70 / s over 3 s | 9 u | Forward 180° | Rewards sticking to a target |
| Pulse laser | Light | Energy | 30 / 0.5 s | 12 u | 360° | Light hulls. Razor and Warden default. |

## Modules 🟡

### Basic modules (Q / W / E)

Rank values in brackets are rank 1 / 4.

| Module | Tag | Power | Energy | Cooldown | Effect |
|---|---|---|---|---|---|
| Missile salvo | Offense | 2 | 60 | 8 s | Cone skill-shot of 6 missiles, [40 / 85] kinetic each |
| Ion lance | Offense | 2 | 70 | 9 s | 18 u line skill-shot, [110 / 260] energy + 25% slow 1.5 s |
| Gun overdrive | Offense | 2 | 50 | 14 s | +[30 / 60]% attack speed for 4 s |
| Mine layer | Zone | 2 | 80 | 14 s | Drops 3 mines (last 20 s). [90 / 210] damage + 1 s thruster disable |
| EMP burst | Control | 3 | 90 | 16 s | 8 u around you: [80 / 200] energy, stun 0.75 s |
| Grav hook | Control | 3 | 80 | 14 s | 16 u skill-shot, pulls the target 6 u toward you |
| Tractor field | Control | 2 | 70 | 15 s | 6 u zone for 3 s, slows [25 / 45]% |
| Afterburner | Mobility | 1 | 40 | 12 s | +60% max speed and turn rate for [2.5 / 4] s |
| Lateral thrusters | Mobility | 2 | 50 | [12 / 8] s | Instant 6 u sidestep, keeps momentum. Dodge tool. |
| Emergency jump | Mobility | 3 | 100 | [24 / 18] s | After a 0.4 s spool, blink 8 u |
| Hardlight shield | Defense | 2 | 60 | 12 s | Shield [120 / 300] for 3 s |
| Reactive plating | Defense | 3 | 70 | 16 s | +[30 / 60] Armour and Deflection for 4 s, reflect 15% |
| Repair drones | Support | 2 | 80 | 14 s | Heal self or an ally [150 / 330] over 4 s |
| Sensor probe | Utility | 1 | 40 | 30 s | Reveal 18 u for 8 s anywhere within 40 u |

### Core modules (R)

Each starter hull has a **signature** core from the concept roster. On its own hull a signature gets -20% cooldown; any core fits any hull if Power allows.

| Core | Power | Cooldown | Effect (rank 1 / 2 / 3) |
|---|---|---|---|
| Broadside (Bulwark) | 4 | 70 s | All weapons lock one target and fire 3 volleys at 150% damage |
| Rail shot (Lancer) | 4 | 60 s | 0.6 s charge, then a lane-piercing 40 u shot: 300 / 450 / 600 kinetic. +50% on targets above 50% HP |
| Phase cut (Razor) | 4 | 50 s | Dash 10 u through a target: 250 / 375 / 500, leaving a blade wake. Resets on kill |
| Hex aegis (Warden) | 4 | 60 s | Hex shield on an ally: 400 / 600 / 800 for 4 s. Pod drones repair what it can't block |
| Wrecking claw (Mauler) | 4 | 55 s | Grab an enemy within 8 u, pull and stun 1 s, gain 150 plating |
| Orbital strike | 4 | 90 s | 6 u area anywhere within 60 u, 1.5 s delay: 350 / 500 / 650 |
| Drone swarm | 3 | 75 s | 6 attack drones for 8 s |
| Fortress mode | 3 | 70 s | Anchor (speed 0) for 6 s: +50% range, +80 Armour and Deflection |

Example fits (Power): Lancer 12 = Rail shot 4 + Ion lance 2 + Lateral thrusters 2 + Hardlight shield 2 (10, 2 spare). Bulwark 14 = Broadside 4 + EMP 3 + Reactive plating 3 + Grav hook 3 (13).

<a id="ship-mastery"></a>

## Ship mastery ✅ (rewards 🟡)

Each hull has its own mastery track, levels 1 to 10, earned from XP gained in matches flown on that hull (about 3 to 4 matches per level early, more later).

| Level | Reward |
|---|---|
| 2 | Paint pattern (team colour still capped at 25% of surface) |
| 3 | Second loadout preset |
| 4 | Hull-tuned module: one module gets a small hull-specific twist |
| 5 | +3% max HP on this hull (counts toward the power cap) |
| 6 | Decal set |
| 7 | Alternate passive (choose one of two) |
| 8 | +1 Power on this hull (counts toward the power cap) |
| 9 | Engine trail shape |
| 10 | Mastery title, a hub trophy in the diorama, and commanders comment on it |

## Cut list

Later hulls, torpedo rack and beam lance, firing arcs (all 360° as fallback), alternate passives.
