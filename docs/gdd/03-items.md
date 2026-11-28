# 3. Item shop

[Back to GDD](../GDD.md) · ✅ decided · 🟡 proposal

The item shop is decided ✅. Everything below is a first pass 🟡.

## Rules 🟡

- **6 item slots.** Bought with Credits, only while docked at base.
- Items are built from **components** (300 to 450) into **finished items** (2000 to 2900). You pay the difference to combine.
- Selling refunds 70%.
- Budget check: about 6,000 to 8,000 Credits by 18:00 means three finished items plus components. A match ends before anyone has a full build, so early choices matter.
- The shop screen suggests a build for your hull and role, using the same tables the AI shops from (see [AI](04-ai.md#shopping)).

## Stats

| Stat | Does |
|---|---|
| Weapon damage | Added to each auto-attack |
| Attack speed | Shorter weapon interval |
| Systems power | Scales module (ability) damage, shields and heals |
| HP, Armour, Deflection | Survival. Armour vs kinetic, Deflection vs energy |
| Speed, Turn | Max speed (u/s) and turn rate (rad/s) |
| Energy, Energy regen | Ability fuel |
| Cooldown reduction | Capped at 30% |

## Components

| Component | Cost | Stats |
|---|---|---|
| Coil barrel | 350 | +12 weapon damage |
| Fire-control chip | 300 | +12% attack speed |
| Targeting lens | 400 | +20 systems power |
| Hull plate | 400 | +150 HP |
| Ceramic armour | 350 | +20 Armour |
| Deflector mesh | 350 | +20 Deflection |
| Thruster kit | 300 | +0.6 speed, +0.2 turn |
| Capacitor cell | 300 | +80 Energy, +1 Energy / s |

## Finished items

### Offense

| Item | Cost | Built from | Stats and effect |
|---|---|---|---|
| Rail accelerator | 2800 | Coil barrel x2 + Targeting lens | +35 weapon damage, +2 range. +12% damage to targets above 50% HP |
| Gatling feeder | 2600 | Fire-control chip x2 + Coil barrel | +35% attack speed. Every 3rd hit deals +40 damage |
| Armour piercer | 2700 | Coil barrel x2 | +25 weapon damage, 30% Armour penetration |
| Overload core | 2900 | Targeting lens x2 + Capacitor cell | +60 systems power. Abilities deal +10% damage |
| Ion disruptor | 2500 | Targeting lens + Capacitor cell | +40 systems power. Energy hits slow 15% for 1 s |

### Defense

| Item | Cost | Built from | Stats and effect |
|---|---|---|---|
| Bulkhead array | 2600 | Hull plate x2 + Ceramic armour | +450 HP, +30 Armour |
| Hardlight projector | 2700 | Hull plate + Deflector mesh x2 | +300 HP, +40 Deflection. Shield 200 when dropping below 30% HP (60 s cooldown) |
| Nanite hull | 2400 | Hull plate x2 | +400 HP. Regenerate 1% max HP every 5 s, 3x out of combat |
| Reactive bulwark | 2300 | Ceramic armour x2 | +50 Armour. Reflect 20 damage per auto-attack hit taken |
| Countermeasure pod | 2500 | Ceramic armour + Deflector mesh | +30 Armour and Deflection. Active: cleanse slows, stuns and disables (90 s cooldown) |

### Utility

| Item | Cost | Built from | Stats and effect |
|---|---|---|---|
| Vector thrusters | 2000 | Thruster kit x2 | +1.5 speed, +0.6 turn, sharper drift (faster velocity alignment) |
| Capacitor bank | 2400 | Capacitor cell x2 + Targeting lens | +200 Energy, +4 Energy / s, 15% cooldown reduction |
| Command relay | 2300 | Hull plate + Capacitor cell | Allies within 12 u: +8% damage and +2 Energy / s. Doesn't stack |

### Starters and consumables

| Item | Cost | Effect |
|---|---|---|
| Salvage rig | 450 | +3 weapon damage vs drones, +25% Credits from last hits. Sells for full price after 10:00 |
| Patch kit | 50 | Consumable: heal 150 over 10 s. Max 3 held |
| Sensor beacon | 75 | Consumable: place a beacon that reveals 18 u for 120 s. Max 2 placed per player. Needs fog of war |

## Cut list

Command relay, Countermeasure pod's active, sensor beacons (if fog of war is cut). Minimum viable shop: 6 components + 6 finished items.
