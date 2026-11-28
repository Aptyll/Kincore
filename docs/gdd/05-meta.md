# 5. Meta progression

[Back to GDD](../GDD.md) · ✅ decided · 🟡 proposal · ⚠️ tension

## Decided ✅

- Roguelite runs.
- Unlocks come from **salvaged blueprints**.
- Two currencies: **scrap** and **research**.
- Progression is a mix of new options and some power. **Power is capped.**
- **Losing a run loses unbanked run loot.**
- **Per-ship mastery** (see [Ships](02-ships.md#ship-mastery)).
- **Recruited crew** (your AI wingmen) progress.
- Full progression takes **10 to 20 hours**. Endgame is **heat / difficulty tiers**.

## The loop

```
Hub: fit ship, pick 4 crew, spend scrap + research
  -> Run: sector map of matches and events
       -> Match -> salvage + run augment -> next node
       -> Relay node: bank loot (safe)
  -> Win the commander match, or lose the run
-> Back to hub with everything banked. Station grows. Story moves.
```

<a id="runs"></a>

## Runs 🟡
A run is a trip into one **sector**, held by an enemy commander. The sector is a small branching node map (think FTL or Slay the Spire, but short).

| Node | What happens |
|---|---|
| **Skirmish** | A normal match. Win for salvage and a run augment. |
| **Elite** | A match with a named modifier (enemy Overcharge at start, no jungle, etc.). Better salvage. |
| **Relay** | **Bank** all carried loot, safely. Also repair the second chance (once per run). |
| **Depot** | Spend run scrap on a refit (swap modules) or extra augments. |
| **Event** | Short text scene with a choice: a distress call, a defector, a derelict to search. Story and risk. |
| **Commander** | The final match against the sector's commander and their tuned fleet. |

- **Shape:** 3 combat nodes + the commander, with 2 or 3 non-combat nodes between. About **70 to 80 minutes**.
- **Losing a match** (⚠️ T4): the first loss in a run uses your **second chance**: the run continues but you drop half your *unbanked* loot. A second loss ends the run and **all unbanked loot is lost** ✅. Banked loot is always safe.
- **Always kept**, win or lose: mastery XP and crew XP (these are experience, not loot).
- If 75-minute runs feel too long in playtests, the fallback is 2 combat nodes + commander (about 55 min).

### Run augments (temporary power) 🟡

After each won match, pick 1 of 3 **augments** that last until the run ends. This is where roguelite build variety lives. Examples:

| Augment | Effect |
|---|---|
| Salvage protocol | +20% Credits from drones this run |
| Piercing rails | Rail shot pierces structures |
| Veteran wing | Crew start each match at level 2 |
| Hot reactor | -15% cooldowns, -10% max HP |
| Bastion breaker | +25% damage to structures |
| Second wind | Once per match, survive a lethal hit at 1 HP |

Augments are lost at run end. They don't count toward the power cap because they're temporary.

## Salvage and blueprints 🟡

What a match can drop:

| Loot | Becomes |
|---|---|
| **Blueprint** (hull, weapon, module, item variant, facility schematic) | Permanent unlock once banked and fabricated in the Foundry (one-time scrap cost) |
| **Scrap** | Banked scrap |
| **Research data** | Banked research |
| **Recruit contact** | A new crew member, once banked |

Duplicate blueprints convert to research. Drop odds are weighted toward things you don't own, so options keep arriving.

<a id="currencies"></a>

## Currencies 🟡

| Currency | Colour | Earned | Spent on |
|---|---|---|---|
| **Scrap** | Amber | 150 to 300 per match, more for elites and commanders | Rebuilding facilities, fabricating blueprints, hiring crew |
| **Research** | Violet (meta colour per style guide) | 20 to 50 per match, plus duplicates and objectives | Facility tiers, crew training, mastery boosts, unlocking heat tiers |

In-match money is a third, separate thing: **Credits**, which reset every match (see [Match](01-match.md#economy-credits)).

<a id="power-cap"></a>

## Power cap 🟡

Options (new hulls, weapons, modules) are uncapped: they're sidegrades. **Permanent stat power is capped at +15% total**, shown in the hangar as a meter ("Power: 9 / 15%").

| Source | Max contribution |
|---|---|
| Facility run bonuses | 6% |
| Ship mastery (levels 5 and 8) | 4% |
| Crew perks | 3% |
| Story perks | 2% |

Once you hit the cap, more progress unlocks options and cosmetics only. Challenge keeps rising through heat (⚠️ T5).

<a id="crew"></a>

## Crew 🟡
Your four AI allies are **crew** you recruit and develop.

- **Roster** grows to about 12. Pick 4 per run.
- Each crew member has a name, portrait, voice line set, preferred roles and hulls, and **personality traits** that drive their AI (aggressive, cautious, greedy farmer, loyal wingman).
- **Crew level 1 to 10** from crew XP. Skill rises with level: a level-1 recruit plays at Recruit skill, a level-10 veteran at Ace (see [AI](04-ai.md#difficulty)).
- **Perks** at levels 3, 6, 9: pick 1 of 2 (for example "Wingman: +5% damage within 15 u of you" or "Jungle specialist: +20% jungle rewards").
- **Loyalty** rises with matches together and hub conversations. High loyalty makes them follow your lead more often.
- **No permadeath** for crew. Story stakes come from conversations and commanders, not from losing a character to bad luck.

<a id="heat-tiers"></a>

## Heat tiers 🟡
Unlocked after the story finale. Ten tiers. Each adds one stacking named modifier and **+15% salvage**.

| Heat | Adds |
|---|---|
| 1 | Enemy fleets fly at Ace skill |
| 2 | Enemy drones +15% HP |
| 3 | Relays bank only 75% |
| 4 | Enemy commanders gain a second core module |
| 5 | Bastions have no early plating for your team |
| 6 | Fewer non-combat nodes |
| 7 | Enemy respawn -20% |
| 8 | No second chance |
| 9 | Enemy Overcharge at 7:00 |
| 10 | All of the above, and the final commander is upgraded |

## Pacing: 10 to 20 hours 🟡

| Hours | Milestone |
|---|---|
| 0 to 1 | Tutorial match (1v1, then 5v5). First run. Hangar and Foundry come online. |
| 1 to 4 | Sector 1. Mauler, Razor, Warden blueprints. First commander. |
| 4 to 8 | Sector 2. Lab, Barracks. More crew. |
| 8 to 12 | Sector 3. Most modules found. Power cap mostly reached. |
| 12 to 16 | Sector 4 and the finale. |
| 16 to 20 | Mop-up: remaining blueprints, mastery 10s, early heat tiers. |

Average run 75 min means roughly 10 to 15 runs to finish the story.

## Cut list

Depot and Event nodes (runs as a straight 4-match ladder), augment variety (6 total), crew loyalty, heat tiers above 5.
