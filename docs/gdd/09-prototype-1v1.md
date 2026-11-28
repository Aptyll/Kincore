# 9. Milestone M1: 1v1 combat prototype

[Back to GDD](../GDD.md) · ✅ decided · 🟡 proposal

The next milestone is a 1v1 combat prototype ✅. Scope below is 🟡.

**Question it answers:** is fighting one other ship in Kincore fun, with inertia, turrets, and three abilities?

## Scope

| In | Out (later milestones) |
|---|---|
| Mid-lane scene that already renders | Other lanes, jungle |
| Player ship vs one AI duelist | Teams, allies |
| Two hulls: **Lancer** and **Bulwark** (pick one, the bot flies the other) | Other hulls |
| Primary weapons: Railgun, Twin cannons (with firing arcs) | Other weapons |
| 3 modules each (below) | R / core modules, ranking |
| HP, Energy, Armour, damage formula | Levels, items, Credits |
| Death (hull breaks into primitives), 5 s respawn at own end of the lane | Respawn scaling |
| Win at **5 kills** | Drones, bastions, Heart |
| World-space HP / Energy bars, cooldown readout, kill counter | Full HUD |
| Restart key (R) | Menus |

### Loadouts

| Ship | Weapon | Q | W | E |
|---|---|---|---|---|
| Lancer | Railgun | Ion lance | Lateral thrusters | Hardlight shield |
| Bulwark | Twin cannons | Grav hook | EMP burst | Reactive plating |

Stats and numbers from [Ships](02-ships.md), at level-1 values with rank-2 abilities. Expected time-to-kill with autos only: Bulwark kills Lancer in ~12 s, Lancer kills Bulwark in ~26 s; abilities and dodging should bring real duels to roughly **10 to 25 s**.

### Controls

Right-click ground to move, right-click the enemy to attack, Q W E abilities, S stop, R restart, plus the existing camera keys. Hovering the enemy shows red corner brackets (style guide).

## AI duelist

Fairness rules 1, 3 and 4 from [AI](04-ai.md#fairness-rules) from day one: same stats, reaction delay, action cap.

Behaviour (a small state machine is fine here; the utility system comes in M2/M3):

1. **Approach** to its weapon's preferred range, angling to bring its firing arc to bear.
2. **Trade**: auto-attack, use abilities when their "useful" rule passes (Grav hook when the target is fleeing, shield when about to take a big hit).
3. **Dodge** obvious skill-shots sometimes (chance by skill).
4. **Retreat** below 30% HP, re-engage when Energy and cooldowns are back.

Three difficulty presets (Recruit, Veteran, Ace) switchable with F1/F2/F3.

## Tech groundwork it should lay

- Fixed 30 Hz sim tick with render interpolation ([Tech](08-tech.md#fixed-timestep-simulation)).
- Entity tables for ships and projectiles.
- First baked **data table** (hull, weapon, module stats) so tuning is not in asm.
- Command layer shared by player input and AI.
- Log line per kill (time, killer, HP left) to `kincore_log.txt` for tuning.

## Acceptance criteria

- [ ] A full first-to-5 match is playable from start to restart with no crash, at 1080p / 60 fps.
- [ ] Both hulls feel distinct: Lancer kites at range, Bulwark must close in and angle its broadsides.
- [ ] Inertia stays (current tuning) and dodging a skill-shot by drifting or sidestepping is possible and satisfying.
- [ ] Veteran bot wins some duels and loses some against Noah, and never visibly cheats.
- [ ] All weapon, module and hull numbers live in a data file, not in assembly.
- [ ] Visuals follow the style guide: projectiles and VFX are flat emissive primitives, team colours correct.

## Done means

Noah plays it and answers: *Is the core fight fun? What feels off?* That answer shapes M2.
