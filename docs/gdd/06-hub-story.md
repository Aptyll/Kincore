# 6. Hub and story

[Back to GDD](../GDD.md) · ✅ decided · 🟡 proposal

## Decided ✅

- The hub is **a station you rebuild**.
- **Facility upgrades unlock new systems and capped run bonuses.**
- Presented as an **interactive low-poly diorama**.
- Story is delivered through **hub conversations**.
- **Crew and named enemy commanders** are characters.
- **Story beats grant unlocks and perks.**
- Military sci-fi tone. Red and Blue are only team colours.

## Setting 🟡

**The Kincore** is a ring-shaped fleet anchorage, scuttled and left for dead after the navy that built it splintered into rival commands. Its decks are still armoured, its reactor cores (the "Hearts") still hot, and whoever holds a deck's Heart holds that deck.

You are the **Commander** (unnamed, unvoiced) who brings the Kincore back online with a skeleton crew. Rival commanders hold the surrounding sectors and want the station's Hearts for themselves.

**Why Blue and Red:** they are **IFF colours**. Every fleet's targeting overlay paints friendlies blue and hostiles red, so from your seat you are always Blue ✅ (matching the style guide's "player is always Blue"). There are no Red or Blue factions.

Tone: grounded, clipped, professional. People talk like officers under strain, with dry humour. No chosen ones, no aliens in the first pass.

## The hub diorama 🟡

- The same flat-shaded low-poly renderer and style guide as matches, viewed as a **tabletop cutaway** of the station's command ring. The camera can orbit slowly here (the match camera never rotates; the hub is the exception).
- **Rebuilding is visible.** Each facility starts as a dark wreck (terrain ramp only, no glow). Building it swaps in lit, coloured blocks, amber work lights, and little crew figures walking between facilities.
- Click a facility to open its panel. Click a crew member to talk.
- Story progress shows up physically: captured commander flagships dock at the ring, mastery 10 trophies appear in the hangar.

## Facilities 🟡

Six facilities, three tiers each. Every tier **unlocks a system** and grants **a run bonus**. Bonuses are totals at that tier, not additive per tier. The HP and weapon damage bonuses (3% + 3%) make up the 6% facility share of the power cap (see [Meta](05-meta.md#power-cap)); the other bonuses are capped by their Tier 3 value.

| Facility | Tier 1 unlocks | Tier 2 unlocks | Tier 3 unlocks | Run bonuses (T1 / T2 / T3) |
|---|---|---|---|---|
| **Command deck** (starts online) | Sector map, runs | Elite nodes visible ahead | Heat tiers (after the finale) | Start each match with +100 / +200 / +300 Credits |
| **Hangar** | Loadouts | Second hull in a run (swap at Depots) | Paint shop | +1% / +2% / +3% max HP (total, not per tier) |
| **Foundry** | Fabricate blueprints | Module variants | Item variants in the shop | +1% / +2% / +3% weapon damage (total) |
| **Lab** | Research spending | Augment reroll (once per run) | 4 augment choices instead of 3 | +5% / +10% / +15% Energy regen |
| **Barracks** | Hire crew, crew roster | Crew training (spend research on crew XP) | Perk respec | Crew start each match at +0 / +1 / +1 level |
| **Relay array** | Relay nodes bank loot | Bank 10% of unbanked loot automatically after each won match | One extra relay node per run | +5% / +10% / +15% scrap from runs |

Costs (scrap / research): Tier 1 = 300 / 0, Tier 2 = 900 / 60, Tier 3 = 2000 / 200. All six to Tier 3 is about 19,000 scrap and 1,560 research, which lands near the 12 to 16 hour mark at the earn rates in [Meta](05-meta.md#currencies).

## Characters 🟡

### Crew (allies and hub staff)

Hub staff run facilities and drive conversations. Pilots fly as your AI wingmen and are recruited over the game (about 12 total).

| Character | Role | Personality / AI traits |
|---|---|---|
| **Chief Mags Okafor** | Hub staff, Foundry. Rebuilt the first deck with her hands. | Blunt, practical, the station's conscience |
| **Lt. Dara Quill** | Pilot, first recruit. Prefers Lancer or Warden. | Loyal wingman: follows your engages, high teamwork |
| **PO Bram Tull** | Pilot. Prefers Bulwark. | Cautious, protects bastions, rarely overextends |
| **Ensign Ren Asari** | Pilot. Prefers Razor. | Aggressive roamer, takes risks, great when ahead |
| **Sgt. Ilka Moreau** | Pilot. Prefers Mauler. | Greedy farmer, jungle specialist |

### Enemy commanders

Each sector has a commander. Their personality **is** their fleet's AI profile, so you learn them by fighting them, and the hub conversations tell you who they are.

| Commander | Sector | Flagship | Doctrine (AI profile) |
|---|---|---|---|
| **Quartermaster Ilse Varga** | 1. The Scrapfield | Bulwark variant | Slow and greedy: farms hard, fights only when ahead in items |
| **Raid Captain Oren Hask** | 2. The Gutter Lanes | Razor variant | Early aggression: jungle ganks, dives, snowballs or collapses |
| **Director Sefa Lune** | 3. The Listening Post | Lancer variant | Vision and poke: sensor probes everywhere, long-range siege |
| **Marshal Teodor Raine** | 4. The Bulkhead Line | Herald (new hull) | Siege doctrine: perfect objective timing, Reactor wreck control |
| **Admiral Kestrel Vane** | Finale: The Kincore's own Heart | Anvil (new hull) | Adaptive: shifts doctrine based on how you've been winning |

Commanders speak before and after their matches (transmissions in the hub and pre-match screen) and in short text barks during matches when bastions fall.

## How story is delivered 🟡

- **Hub conversations**: portrait + text panels in the style guide's UI (opaque, cut corners, uppercase labels). Mostly linear, with occasional choices that change tone and loyalty, not endings.
- **Triggers**: a new facility tier, a commander defeated, a crew loyalty threshold, a mastery milestone, a lost run (people react to failure too).
- **Voice**: text first. Short voiced barks for crew and commanders are a nice-to-have.

### Story beats grant unlocks and perks ✅ (examples 🟡)

| Beat | Grants |
|---|---|
| Mags shows you the first lit deck (after tutorial) | Hangar online, Bulwark |
| Quill's first-match debrief | Quill joins the roster |
| Varga defeated | Varga's lieutenant defects (new crew), Foundry Tier 2 schematic |
| Tull's loyalty conversation | Perk: "Hold the line": +2% Armour for your team (story share of power cap) |
| Hask defeated | Razor signature variant, Relay array schematic |
| Lune defeated | Sensor probe module variant, Lab Tier 3 schematic |
| Raine defeated | Herald hull blueprint |
| Vane defeated (finale) | Anvil hull blueprint, heat tiers, epilogue conversations |

## Act structure 🟡

1. **Act 1, Salvage (sectors 1 and 2).** Survive. Rebuild the basics. Learn why the Kincore was scuttled.
2. **Act 2, Leverage (sector 3).** Lune's intercepts reveal Vane ordered the scuttling, and wants the Hearts back for a reason.
3. **Act 3, The Heart (sector 4 and finale).** Take the fight to the Kincore's own core.

Noah owns the story. Everything above is a scaffold to write over.

## Cut list

Hub camera orbit (fixed diorama view), conversation choices, voiced barks, the fifth commander (finale uses Raine's sector).
