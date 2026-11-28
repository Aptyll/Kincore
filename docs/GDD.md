# Kincore: Game Design Document

> Living document. Edit it in place, in the same PR as the change it describes.
> Last full pass: 2026-11-28.

**Kincore is a singleplayer 5v5 spaceship MOBA for Windows, written in x64 assembly.** You fly one modular warship with right-click move and attack, alongside four AI wingmen, against five AI enemies, on a derelict station deck. Between matches you run roguelite campaigns, salvage blueprints, and rebuild a ruined station into a fleet base.

References: **Rust** (salvage, scrap, building up from nothing), **Robocraft** (ships assembled from slots), **World of Warships** (heavy, inertial ship handling and naval gunnery feel).

## Jam scope (read this first)

✅ Decided (Noah, 2026-11-28): Kincore starts as a **game jam / showcase build**, made in **days**, for Noah and friends. **The core feeling is outplaying the enemy in team fights.** **Pure assembly is the point**, not a constraint to work around.

So this doc has two layers:

| Layer | What | Status |
|---|---|---|
| **Jam build** | The playable thing we make in the next few days | Building now |
| **Long-term vision** | Everything else: roguelite meta, hub, story, crew, heat tiers, full 5v5 map, item shop | Kept for later. Nothing here blocks the jam |

### Jam build

✅ Decided (Noah, 2026-11-28): **a one-lane 3v3 brawl.** The specifics in the table (hulls, bastion count, match length) are 🟡 proposals within that scope.

| In | Out (vision only) |
|---|---|
| Mid lane of the existing map, 1 bastion per side + the Heart | Side lanes, jungle, river objectives |
| 3v3: player + 2 AI allies vs 3 AI enemies | 5v5, roles, team brain |
| 3 hulls with fixed loadouts: Lancer, Bulwark, Razor (or Warden) | Slot customisation, Power budget |
| Right-click move/attack, Q W E abilities, inertia | R core modules, ranking |
| Drone waves | Item shop, Credits economy (maybe a simple level-up) |
| Simple fight-focused bots (engage, focus, retreat) | Fair-AI fundamentals beyond reaction delay |
| Win by destroying the Heart. Target match length 8 to 10 min | Meta, hub, story, crew, heat, music |

Why this cut: team fights need at least 3 per side to have focus fire, peel and flanks, and one lane keeps every fight in view.

## How to read this

| Mark | Meaning |
|---|---|
| ✅ | **Decided** by Noah. Change only with Noah. |
| 🟡 | **Proposal**: a first-pass value or design filling a gap. Change freely; playtests decide. |
| ⚠️ | **Tension**: two decisions pull against each other. See [Tensions](#tensions-and-risks). |

## Sections

| # | File | What's in it |
|---|---|---|
| 1 | [Match](gdd/01-match.md) | Map, lanes, structures, drones, jungle, economy, levels, respawn, controls, combat math |
| 2 | [Ships](gdd/02-ships.md) | Slot system, hull roster, weapons, modules (QWER), ship mastery |
| 3 | [Item shop](gdd/03-items.md) | In-match items and prices |
| 4 | [AI](gdd/04-ai.md) | Fair, human-like autonomous bots: rules, architecture, difficulty |
| 5 | [Meta progression](gdd/05-meta.md) | Runs, salvage, currencies, power cap, crew, heat tiers, pacing |
| 6 | [Hub and story](gdd/06-hub-story.md) | The station you rebuild, characters, commanders, story beats |
| 7 | [Presentation](gdd/07-presentation.md) | Art (links the style guide), UI, camera, audio |
| 8 | [Tech](gdd/08-tech.md) | Engine architecture, asm conventions, data pipeline, audio tech, build |
| 9 | [Milestone: 1v1 prototype](gdd/09-prototype-1v1.md) | Scope and acceptance criteria for the next build |

Visual spec: [`concept-art/lowpoly-blockforge/STYLE_GUIDE.md`](../concept-art/lowpoly-blockforge/STYLE_GUIDE.md). Engine: [`game/README.md`](../game/README.md).

## Pillars

1. **Heavy ships, sharp decisions.** Ships have mass. You commit to a heading, so positioning and prediction beat twitch reflexes. Every right-click matters.
2. **Fair fights against honest bots.** The AI plays by the player's rules: same stats, same vision, human reaction times. If you lose, you were outplayed, not cheated.
3. **Your ship, your build.** Hull, weapons and modules combine into a ship that is yours. The modules you fit *are* your QWER kit.
4. **Every run leaves the station better.** Even a lost run banks something. The station visibly grows from wreck to fortress.
5. **Readable at a glance.** Flat-shaded low poly, five primitives, strict team colour. You can parse a teamfight from a single frame.

## Decided (from Noah's answers, 2026-11-27)

| Area | Decision ✅ |
|---|---|
| Genre | Singleplayer 5v5 spaceship MOBA, Red vs Blue. Player is always Blue. |
| Control | Player controls one ship. Right-click to move and attack. QWER abilities. |
| Teammates | 4 AI allies + 5 AI enemies. Fully autonomous, fair, human-like. Take no commands. |
| Ships | Modular slots: hull, weapons, modules. QWER come from modules. |
| Match | 15 to 20 min. 3 lanes + jungle. Destroy the enemy core. Drone minion waves. Single HP bar. Levels + item shop. Respawn timer. |
| Meta | Roguelite runs. Unlocks from salvaged blueprints. Two currencies: scrap and research. Options plus some power, power capped. Losing a run loses unbanked run loot. Per-ship mastery. Recruited crew (the AI wingmen) progress. 10 to 20 h to full progression. Endgame: heat / difficulty tiers. |
| Hub | A station you rebuild. Facility upgrades unlock new systems and capped run bonuses. Interactive low-poly diorama. |
| Story | Hub conversations. Crew and named enemy commanders are characters. Story beats grant unlocks and perks. |
| World | Red and Blue are only team colours, not factions. Military sci-fi tone. Inertia movement (Warships feel). Orchestral audio. |
| Visuals | Flat-shaded low poly per the style guide. 1080p / 60 fps baseline. |
| Tech | Direct3D 11. Game code in x64 NASM assembly, no CRT. HLSL shaders. Tools in any language. |
| Next milestone | 1v1 combat prototype. |
| Doc format | Living markdown in the repo (this). |

## The game in one minute

1. **Hub.** You stand in the command deck of the Kincore, a wrecked fleet anchorage. Talk to crew, fit your ship in the hangar, spend scrap and research on facilities.
2. **Run.** Launch into a sector held by an enemy commander. A run is a short chain of matches and events on a sector map. 🟡
3. **Match.** 5v5 on a station deck. Farm drones, fight in lanes, take bastions, kill the enemy Heart. 15 to 20 minutes.
4. **Salvage.** Wins (and good losses) drop blueprints, scrap, research and crew recruits. Bank them at relay nodes or at the end of the run.
5. **Back home.** Banked blueprints become permanent unlocks. The station grows. The story moves on. Go again, one heat tier higher.

## Tensions and risks

These are where decisions pull against each other. Each has a proposed way through; none is blocking the 1v1 prototype.

| # | Tension | Why it matters | Proposed way through 🟡 |
|---|---|---|---|
| T1 | **Orchestral audio vs. asm / no CRT** | Orchestral music is big (about 10 MB per 3 min as raw PCM, stereo 44.1 kHz) and wants compression. Writing an Ogg/MP3 decoder in assembly is weeks of work. | Use what Windows ships: **XAudio2** decodes **xWMA** and **ADPCM** natively, and Media Foundation decodes AAC/MP3. No decoder in our code, no CRT. Music as xWMA, SFX as ADPCM/PCM. Needs a spike to confirm encoder tooling. Separately, *composing* orchestral music is a content cost (commission, license, or sample libraries). See [Tech](gdd/08-tech.md#audio). |
| T2 | **Fair, human-like, fully autonomous AI (9 bots) in assembly** | This is the single largest system in the game and the one most likely to slip. MOBA bots that feel human and play fair without cheats are hard in any language. | Make it data-driven (utility AI, weights in baked tables), add a **headless simulation mode** to run thousands of bot-vs-bot matches fast, and analyse logs with tools in Python/JS. Start with one duelist bot in the 1v1 prototype. See [AI](gdd/04-ai.md). |
| T3 | **No commands to allies vs. MOBA teamwork** | In a MOBA, losing because a teammate did something dumb feels terrible, and you can't call plays. | Allies read the player's intent instead (they follow your engages, cover your lane when you roam, group when you group). Ally quality is a progression axis via crew. If playtests still show frustration, a minimal ping wheel would help, but that changes a decision, so it's Noah's call. |
| T4 | **Roguelite runs vs. 15 to 20 min matches** | A run of 3 matches + the commander (decided) is about 75 min. Losing 60 minutes of loot to one bad match feels punishing. | Mid-run **relay banking**, one **second chance** per run, and even lost runs bank a share. See [Meta](gdd/05-meta.md#runs). |
| T5 | **Meta power vs. fair AI** | If the player gets permanently stronger, fair AI becomes a pushover. | Power is capped (about +15% total) and **heat tiers** add enemy skill and modifiers, so challenge rises with power. Enemy AI never gets stat cheats except as explicit, visible heat modifiers. |
| T6 | **Inertia handling vs. MOBA responsiveness** | Warships-style turning feels great but can make dodging skillshots and chasing feel sluggish. | Weapons are turret-mounted (fire in any direction, no need to face). Skillshots are tuned to ship speeds. Lighter hulls turn much faster. Turn rate is a stat items and modules can raise. |
| T7 | **Single HP bar vs. Warships-style damage** | Warships has armour zones and module damage. Kincore deliberately doesn't. | Keep one HP bar (decided). Depth comes from an Armour stat, angle-free. Optional later: a cosmetic damage state on the mesh (smoke, missing plates) with no gameplay effect. |
| T8 | **Unsigned exe vs. Windows Smart App Control** | Smart App Control blocked the engine exe on Noah's PC. Every player on Windows 11 with it enabled will hit this. | Code signing before any external release (an OV or Azure Trusted Signing certificate). For now, builds are tested under WSL + Wine or on a machine without SAC. |
| T9 | **System count vs. a small team** | Levels, shop, modules, jungle, meta, crew, hub, story, heat: each is a game's worth of tuning. | Strict milestone order (below). Every system ships first in its smallest form. Cut lists are kept per section. |
| T10 | **Style guide used "Scrap" for an in-match bar; meta also uses scrap** | Two meanings for one word. | In-match currency is renamed **Credits** (amber). **Scrap** (amber) and **Research** (violet) are meta only. The style guide is updated in this PR. |

## Roadmap 🟡

The jam build is M1 plus a slice of M2 and M3 (one lane, 3v3). M4 onward is long-term vision.

| Milestone | Goal | Done when |
|---|---|---|
| M0 Engine ✅ (done) | Renderer matches the concept art | Lancer flies with inertia in the mid-lane scene at 1080p/60 |
| **M1 1v1 combat prototype** (next, first step of the jam build) | Is fighting in Kincore fun? | [Acceptance criteria](gdd/09-prototype-1v1.md) |
| M2 Lane | One full lane: drone waves, 2 bastions per side, Heart, 1v1 | A complete 1v1 one-lane match can be won or lost |
| M3 Full map 3v3 | 3 lanes, jungle, levels, shop | Bot team plays a full match without getting stuck |
| M4 5v5 match | Full 5v5, 5 hulls, ~16 modules, ~18 items, HUD | A 15 to 20 min match is playable start to end |
| M5 Meta slice | One sector run, salvage, banking, hangar | Win or lose a run and keep progress |
| M6 Hub and story slice | Diorama hub, 2 facilities, 1 commander arc | First 2 hours of progression playable |
| M7 Content and heat | All hulls, crew, commanders, heat tiers, music | 10 to 20 h progression complete |

## Open questions for Noah

Not blocking. Answer when convenient; each has a default in the doc.

1. ~~Run length~~ Decided: 3 matches + the commander match (about 75 min).
2. Should a lost match mid-run end the run immediately, or use the one second chance (default)?
3. Fog of war: yes (default, and the AI respects it), or full vision for simplicity?
4. Music: commission, license, or sample-library orchestral? Affects budget, not code.
5. Does the player ever fly enemy commanders' hulls (unlocked by defeating them)? Default: yes, as late unlocks.
