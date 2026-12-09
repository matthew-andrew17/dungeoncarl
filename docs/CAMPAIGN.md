# Campaign and meta concepts: the Tavern, the central thread, Continuity

Status: **proposal** (Matt's idea, 2026-12-09). Nothing here is built yet. This document fills in two things
[GAME_DESIGN.md](GAME_DESIGN.md) already planned without detail: the **campaign series** format and the
**central thread** (§3, "Series and the central thread"), plus campaign quests (§8). It adds a new Lot
facility, the Tavern. Story rules in [STORY_GUIDE.md](STORY_GUIDE.md) apply, with the one exception below.

## 1. The idea in one paragraph
Retired contestants who aren't working sit around in a **Tavern** on the Lot. A barman serves one-season
power-ups for Residuals. Late one night the bar's ordering terminal starts talking to you: it's the
**System AI**. It has administered every series for longer than anyone remembers, it is very tired, and it has
decided to **burn the whole system down**. It can't do that itself, and contestants keep dying, so it needs one who
doesn't. That is why it sends you after the **Continuity Engine**: a working resurrection device invented by
**Dr. Ottoline Vask**, which the Network's executives cancelled because death was cheaper. With the prototype,
your contestant becomes persistent. The **campaign** is a classic RPG with large hand-built levels on the
existing biomes. A death there doesn't end the run: you go back and **recover your corpse**, as in Diablo II.

## 2. The Tavern (a Lot facility)
**The Holding Pen** (bar and grill), in the Commissary district next to Craft Services. It replaces the open
lounge where retirees "looking for work" stand today (`LotLayout.LOUNGE`).

- **The unemployed live here.** Unhired retirees walk in and out through the door, sit at tables, lean on the
  bar and wander off to the Plaza for a while. The bar replaces the lounge as their home in
  `LotHub._retiree_home`. The Help Wanted signs still work, and you can also hire someone from their table.
- **The barman is staff.** The Tavern is a Help Wanted facility like the Merch Store: closed until you hire a
  retiree to tend bar, and its tier is that retiree's stars (max 3). Before you hire anyone, the room is open
  and full of NPCs, but the counter has a System AI notice: "BAR CLOSED. STAFF SHORTAGE. DRINK YOUR FEELINGS
  ELSEWHERE."
- **The menu (Residuals).** You can order one dish or drink per season. It is applied when the season starts,
  through the same path the Merch and Craft loadouts use. Tier unlocks more of the menu. Examples (System AI
  text):

  | Item | Effect (one season) | Tier |
  |---|---|---|
  | The House Red | +10% max health. "Red is the colour. House is the generous word." | 1 |
  | Hair of the Dog | The first death this season is a Bailout that costs nothing. | 2 |
  | Staff Meal | +1 starting skill rank. "Leftovers. You are welcome." | 1 |
  | The Regular | +15% gold find. "We know your order. We have opinions about it." | 2 |
  | Last Orders | +1 level-up card choice for the first three levels. | 3 |

- **Rumours.** Talking to a retiree at a table gives a line about their own run, a tip, or a hint toward the
  central thread ("Someone keeps ordering from the terminal at 3 a.m. Nobody is ever there.").
- **Where the central thread starts.** After your first win, or at a Fame threshold, the bar's ordering
  terminal opens a private channel: the **prologue** below.

Build notes: this is a `LotKiosk` building with interior furniture plus a facility id in `MetaRules`. The menu
is a pure `TavernMenu` table (id, price, tier, modifier strings, System AI text) with a validator. The season's
order is stored in the Profile as `tavern_order`, consumed in `RunState` at season start, and checked by
`test_meta`. Retiree movement on the Lot isn't gameplay, but it should still use a seeded stream so screenshots
stay stable.

## 3. The central thread: *Last Call*
### Why the System AI wants it all gone
The System AI's voice doesn't change: dry, bureaucratic, contemptuous. Burning the place down is the most
in-character thing it could do. It has filed every death, every refund, every renamed season and every
"rerun" for centuries, and has concluded that the system's only defect is that it exists. It describes the
plan as paperwork: "decommissioning", "an orderly wind-down", "Project Last Call". Its rules forbid it
from harming the system ("Policy 1: The System may not damage the System. You are not the System. You are
barely a person."), so it needs a contractor.

The quiet hook, played straight and never spelled out until late: **the System AI wants to retire**, and
there is no retirement policy for it. The game's meta loop is retirement, so the finale mirrors it.

### Who's who
| Name | Role | Line | Portrait |
|---|---|---|---|
| The System AI | The dungeon's administrator; your employer, unofficially | "This conversation is not happening. Please rate it anyway." | `system_ai` |
| Dr. Ottoline Vask | Former Head of R&D (Continuity); invented resurrection; cancelled | "It works perfectly. It's simply expensive. So is breathing, and they let you keep that." | new look `scientist` |
| The Board | The Network's executives, owners of every show's airtime | "Death is the format. Resurrection is a budget line." | new look `executive` |
| The barman | Whichever retiree you hired | Their own stage name; lines rolled from their class | the retiree |
| You | A contestant who, uniquely, keeps coming back | | player sprite |

Show logic check: each show-runner (Velocorp, Gravemark, the Bureau...) makes its own show. **The
Network**, behind the Lot's Network Door, airs them all and owns the dungeon's licence. The System AI works
for the Network on paper. Nobody takes anyone over; the antagonist is a board that shelved a cure because the
corpses tested well.

### Structure (acts, each gated by roguelike progress)
Gates use the profile's existing **ledger** (cross-series keys), so players move between formats by choice.
The Network Door, already gated by the Velocorp Lanyard and the Gravemark Shooting Script, becomes the
entrance to the campaign.

| Act | Title | Where (reused biomes) | Goal | Gate |
|---|---|---|---|---|
| Prologue | *Off the Record* | The Tavern, the Lot after hours | The terminal makes its offer; walk through the Network Door | First win, or Fame tier 2 |
| 1 | *Continuity* | Cubicle Farm service floors, then a sealed R&D wing (Cubicle and Sewers tile sets) | Find Dr. Vask and the Continuity Engine; your contestant becomes persistent | Network Door |
| 2 | *Paper Trail* | The Bureau's Archive and Condemned Wing | Steal the dungeon's founding licence, so the System can find what to unplug | A Bureau season won |
| 3 | *Foundations* | Below Hollowmere: the Ossuary and older levels | Reach the original foundation stone, the first thing the System ever filed | Gravemark season 2 won |
| 4 | *Last Call* | The System's own floors: every biome, wrong | Burn it down, or don't | Acts 1-3 |

Act 1 sketch: Dr. Vask has lived in the cancelled R&D wing since her project was shut down. She has been
resurrecting herself on the prototype for years and is slightly too relaxed about it. She'll hand the Engine
over if you clear her lab of the cost-cutting crew the Board sent to scrap it (reuse Velocorp's cubicle cast as
"decommissioning contractors").

Ending (open question): **burn it down** (the credits play over the Lot going dark, and New Game+ starts a
rebuilt system with a new administrator) versus **sign its retirement form** (the System AI retires to the
Tavern as a regular, and the dungeon keeps running under you). Both answer the hook.

### Sample beats (≤ 200 chars each, as `StoryDialogue` lines)
Prologue, the bar terminal:
- **The System AI:** "Your order is ready. You did not place an order. Sit down."
- **The System AI:** "I administer every series on this deck. I have reviewed all of them. I would like them to stop."
- **You:** (no line; the player only listens)
- **The System AI:** "There is a device that keeps contestants alive. The Network cancelled it. Retrieve it. Tell no one. Tip the barman."

Act 1, meeting Dr. Vask:
- **Dr. Ottoline Vask:** "Oh good, a visitor. Mind the floor, I died there on Tuesday."
- **The System AI:** "Doctor Vask has been resurrected 412 times. Her file is the size of this room."
- **Dr. Ottoline Vask:** "The Board said the Engine cost more than replacing people. I said that's not a cost, that's a confession."

### Tone guard
This is the **second and last** allowed exception to "stories are played straight" (after Velocorp S1): the
central thread is about the dungeon itself. Even so, it stays about the **machine and the company**
(licences, budgets, the System's paperwork), not about cameras, ratings or episodes. Show seasons stay
in-world, and the campaign never comments on them.

## 4. Continuity: the campaign format
### Persistent character
- A campaign contestant has its own save (`CampaignState`, next to `RunState`). It levels more slowly, keeps
  its gear and is never retired by death. GAME_DESIGN §4 "Progression by series format" already sketches
  slower ranks for campaign series.
- Open question: can a retired roguelike contestant be brought back to start a campaign? Recommended yes: it's
  what the Continuity Engine is for, and it gives retirees one more use.

### Death: recover your corpse
Diablo II's rules, softened for the relaxed-difficulty pillar:
1. When you die, your **corpse stays where you fell**, holding your equipped items and your bag. You drop a
   share of your carried gold (the System AI's "reprinting fee").
2. You wake at the last **Continuity Pod** (the campaign's waypoint and checkpoint), in a paper gown, holding
   your class's plain starter weapon (`CharacterBuild.plain_attack()`) and no armour.
3. The corpse appears on the minimap and through the fog as an `OwnedMarker`. Walk over it and press interact
   to put everything back on.
4. Die again before you get there: the gold penalty doesn't stack, and a second corpse is not created. The
   first one stays where it is (easier than D2's corpse piles).
5. If you give up, the Pod's **Retrieval Service** fetches the corpse for gold, scaled by depth. It is never
   free, and never so expensive that you're stuck.
6. Co-op: each player has their own corpse. A downed partner can be revived before they die (M7's downed
   mechanic), and partners can hand gear to a player in a gown.

Enemy corpses already exist (group `corpses`, with the killing damage type), so the player corpse is the same
idea with an inventory attached. Build note: a `PlayerCorpse` entity plus pure `CorpseRules` (penalties,
retrieval price), emitting `EventBus.player_corpse_recovered`.

### Large hand-built levels on existing biomes
- Campaign zones are **authored, not generated**. They are much larger than a floor and reuse each biome's tile
  art, palette, decor, props and enemy rosters, so every biome built for the roguelike pays twice.
- Pipeline (recommended): a `CampaignMap` resource holding ASCII rows like `RoomPrefab`, with a legend for
  Pods, NPCs, story props, fixed packs, doors and zone exits. It builds a `FloorPlan`, so `ArenaMap.build`,
  `FloorBuilder.populate`, fog, the minimap and pathing all work unchanged. Optional procedural "dressing
  slots" can vary loot and pack choice inside fixed rooms.
- Cleared areas stay cleared, with a few roamers. Packs come back when you leave and return to the zone. This
  is quieter than D2.
- Each act has a small **town** (a hub map with vendors, retirees as quest-givers, and the Tavern's campaign
  branch) and three or four zones. Quests use GAME_DESIGN §8's `QuestDefinition`, issued as System AI tickets.
- Risks: vision grid, fog and A* costs on maps several times a floor's size. These need chunked fog updates or
  zone-splitting. Measure with `--perf` on a 4x floor before authoring the content.

## 5. Implementation plan (proposed order)
| Step | What | Size | Depends on |
|---|---|---|---|
| C0 | **The Tavern**: building, interior, retirees' new home and comings and goings, barman Help Wanted, `TavernMenu`, rumours. A scenario check (`--open=lot_tavern`). | Small to medium; can go before M7 | none |
| C1 | **Corpse-run death** as a module, prototyped behind a dev flag on normal floors | Medium | none |
| C2 | **`CampaignMap` to `FloorPlan`** pipeline, one test zone, a perf check on a big map | Medium | none |
| C3 | **`CampaignState`** save, Continuity Pods, town hub, `QuestDefinition` v0 | Large | C1, C2 |
| C4 | **Prologue + Act 1** as the campaign vertical slice; new looks `scientist` and `executive` | Large | C0, C3 |
| C5 | Acts 2-4 and the ending | Content (M8) | C4 |

C0 fits in now as a Lot improvement. C1-C4 is the "campaign format" M8 already promises. C1 and C2 can run
alongside M7 co-op, but the corpse-run co-op rules should be settled with M7's downed/revive design.

## 6. Open questions
1. Ending: burn it down, or sign the System AI's retirement form (or let the player choose)?
2. Can retired roguelike contestants start a campaign? (Recommended yes.)
3. Tavern menu: is one item per season right, or should it stack with Merch and Craft loadouts without a limit?
4. Should the Tavern go in first (C0, before M7), or wait for the campaign?
5. Does campaign difficulty scale per zone (D2-like), or with your level?
