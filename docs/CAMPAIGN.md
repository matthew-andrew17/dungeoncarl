# Campaign concepts: the Tavern, *Last Call*, Continuity and the surface

Status: **plan** (Matt's idea, 2026-12-09; open questions decided the same day, see §7). **C0, the Tavern, is
built**; the rest (C1-C6) is not built yet. This document fills in two things
[GAME_DESIGN.md](GAME_DESIGN.md) already planned without detail: the **campaign series** format and the
**central thread** (§3, "Series and the central thread"), plus campaign quests (§8). It also adds a Lot
facility (the Tavern) and **outdoor sets**. [STORY_GUIDE.md](STORY_GUIDE.md) applies in full: the central
thread is **played straight**, like every season after Velocorp S1. It is a real adventure in a real place, not
a story about the show, the System's paperwork about series, or the game's own loops.

## 1. The idea in one paragraph
Retirees who aren't working drink in a **Tavern** on the Lot. A barman serves power-ups for Residuals. One
night the bar's terminal speaks: it's the **System AI**. The Dungeon it runs is growing. Every year it
swallows another piece of the county above, and the **Board** that owns it has ordered it to take the city of
**Ashgate** next. The System AI has done the sums and decided to **burn the Dungeon down** instead. It can't
leave the Dungeon, and it can't damage itself, so it needs someone up on the surface who won't stay dead.
That someone is you, once you have the **Continuity Engine**: a resurrection device built by **Dr. Ottoline
Vask**, the Board's head of research, and shelved by the Board because finding new people was cheaper. With the
prototype, your character becomes persistent. The campaign is a classic RPG across **large hand-built levels**:
woods, fields and a city, as well as the existing dungeon biomes. A death there doesn't end the run: you walk
back and **recover your corpse**, as in Diablo II.

## 2. The Tavern (a Lot facility)
**Status: built (C0, 2026-12-09).** **The Holding Pen** (bar and grill) is a room east of the Commissary, through
a two-cell doorway in its east wall (`LotLayout.TAVERN_ROOM`, `TAVERN_DOOR`). Retirees "looking for work" now wait here
(`LotLayout.LOUNGE`) instead of on the Plaza. After the Steam Deck playtest ("should look like a tavern, different
from the rest of the Lot") it became its own room: timber floorboards and a rug over the deck plates
(`LotHub.TavernFloor`, `tavern_floor.png`), oak wainscot on its back walls (`LotLayout.TAVERN_WALL`), a long oak
bar with a bottle-lined back bar, a stone hearth, booths, barrels, candlelit tables, a timber door frame inside
and a hanging HOLDING PEN sign outside (all `art/lot_art.py`), warm light pools, and a System AI line as you
walk in. `--lot --open=tavern_room` stands you inside.

- **The unemployed live here.** Unhired retirees walk in and out, sit at tables, lean on the bar, and wander off
  to the Plaza for a while (`LotLayout.OUTINGS`, at most half of them at once, seeded by `Rng.stream(&"lot_tavern")`).
  The Help Wanted signs still work.
- **The barman is staff.** It's a Help Wanted facility: the bar opens once you hire a retiree to tend it, and
  that retiree's stars set its tier (max 3). Until then the room is open and full of people, and the counter
  opens its Help Wanted sign.
- **The menu (Residuals).** **One dish or drink per season** (decided), on top of the Merch and Craft orders,
  served to player 1 when the season starts (`Profile.outfit`). Higher tiers unlock more of the menu. The
  shipped menu is `MetaRules.TAVERN_MENU`:

  | Item | Effect (one season) | Tier | R |
  |---|---|---|---|
  | The House Red | max health +20 | 1 | 30 |
  | Staff Meal | damage +5% | 1 | 30 |
  | Bottomless Coffee | cooldown rate +0.1 | 1 | 35 |
  | Hair of the Dog | one extra Bailout | 2 | 60 |
  | The Regular | gold find +15% | 2 | 50 |
  | Chef's Special | armor +6, damage +8% | 3 | 90 |

- **Rumours.** The barman's lines and the regulars' barks (listed at the bottom of the menu) give their own runs,
  tips, and hints at the central thread.
- **The central thread starts here.** After your first win (or at a Fame threshold), the terminal opens a
  private channel: the Prologue below.

Build notes (as built): the `tavern` facility in `MetaRules` (`FACILITIES`, `STAFFED`, `TAVERN_MENU` with
`validate_tavern_menu`), painted by `art/lot_art.py` (`tavern`, `bar_table`, `keg`, `jukebox`). The order is
`Profile.tavern_order`; `Profile.outfit` moves its modifiers into `CharacterBuild.boons` (a stat source saved with
the run, so it lasts the whole season) and its Bailouts into the season's extras. `test_meta`, `test_lot_layout`
and the `lot` scenario cover it; `--open=lot_tavern` / `lot_help_tavern` open its menus.

## 3. The central thread: *Last Call* (played straight)
### The situation
- **The Dungeon** lies under the county of **Marrowfield**. It grows: sinkholes open in the fields, a wood goes
  quiet, a street empties overnight, and the System AI files what it takes as new floors. That is why the
  floors look like sewers, offices and manors: they used to be somewhere.
- **The Board** owns the Dungeon's charter, sells what comes out of it, and recruits more people to go in.
  Their next acquisition is **Ashgate**, the county town.
- **The System AI** runs the Dungeon and has been told to take Ashgate. Its voice doesn't change: dry,
  bureaucratic, contemptuous. It isn't kind; it has simply run the numbers, and it would rather end the
  Dungeon than file a city. "This is not conscience. It is an audit, and the finding is fire."
- **Its limits** are real and built in. It can't act outside the Dungeon, and it can't damage itself. People
  it sends to the surface die and stay dead, so it needs Vask's Engine.
- **Dr. Ottoline Vask** built the Continuity Engine for the Board. It works. The Board shelved it ("recruitment
  is cheaper than resurrection"), so she took the prototype and disappeared into the woods above the Dungeon.

### Cast
| Name | Role | Line | Portrait |
|---|---|---|---|
| The System AI | Runs the Dungeon; wants it gone | "I have been instructed to acquire a city. I have declined, in writing, with fire." | `system_ai` |
| Dr. Ottoline Vask | Inventor of the Continuity Engine; the Board's former head of research, now hiding in Wychwood | "It works perfectly. It's simply expensive. So is breathing, and they let you keep that." | new look `scientist` |
| Warden Ashby | The Board's retrieval agent, sent to bring Vask and the prototype back | "Property of the Board. That includes you, as of the paperwork you didn't read." | new look `warden` |
| Mabel Thresh | A Lowfield farmer whose fields are disappearing | "Third sinkhole this month. Took the barn, the cow and the cow's opinion of me." | new look `farmer` |
| Chair Calloway | Chair of the Board, in the tower over Ashgate | "Nobody is harmed. They are relocated. Downward." | new look `executive` |
| The barman | Whichever retiree you hired; your contact on the Lot | their stage name; lines by class | the retiree |
| You | The one person the Dungeon can't keep | | player sprite |

### Acts (big hand-built maps; outdoor sets in bold)
Acts are gated by the profile's ledger (cross-series keys from the roguelike shows), as GAME_DESIGN §3 plans.
The story itself never mentions the shows.

| Act | Title | Maps (sets) | What happens |
|---|---|---|---|
| Prologue | *Last Orders* | The Tavern; a service shaft up through the Sewers | The terminal makes its offer and sends you up the old drain to the surface |
| 1 | *Wychwood* | **Wychwood** (woods), then Vask's hidden lab (Cubicle Farm tiles: Board-issue furniture) | Find Vask before Warden Ashby does; she hands you the Engine; from now on you come back from the dead. Boss: Warden Ashby and his hounds |
| 2 | *Lowfield* | **Lowfield** (fields and farms), the sinkholes, then the old Pumping Station (Sewers tiles) | Mabel's farm is sinking; down a sinkhole you find the Dungeon draws its power from the River Marrow through the Pumping Station. Shut it off and the Dungeon has to stop growing |
| 3 | *Ashgate* | **Ashgate streets** (the city: markets, alleys, canal quays), then the Board's tower (Cubicle Farm tiles) | The town is being evacuated "for its own safety"; reach Calloway's tower and take the Dungeon's founding charter, the one document the System AI needs to unmake itself |
| 4 | *Last Call* | Down through every floor: Sewers, Cubicle Farm, Manor, Ossuary, to the Root | Carry the charter to the bottom and burn it down |

Sample beats (≤ 200 characters each, as `StoryDialogue` lines):

Prologue, the bar terminal:
- **The System AI:** "Your order is ready. You did not place an order. Sit down."
- **The System AI:** "The Board wants me to take Ashgate. Forty thousand people. I have counted them twice, which is once more than the Board has."
- **The System AI:** "There is a woman in the woods with a machine that keeps people alive. Bring it back. Tip the barman."

Act 1, finding Vask:
- **Dr. Ottoline Vask:** "Oh good, a visitor. Mind the floor, I died there on Tuesday."
- **The System AI:** "Doctor Vask has been resurrected 412 times. Her medical file is heavier than she is."
- **Dr. Ottoline Vask:** "The Board said it cost more than replacing people. I said that isn't a cost, it's a confession."

Act 2, Lowfield:
- **Mabel Thresh:** "You're from down there? Then tell it to give my barn back."
- **The System AI:** "Barn 7 is filed under Floor 31, Feature: Rustic. It is very popular with the rats."

Ending (decided: **the player chooses**): **burn it down** (the Dungeon collapses, Marrowfield gets its fields back, and the System
AI signs off for the last time) or **take the charter for yourself** (the Dungeon stops growing and keeps running,
under new management: yours). The System AI disapproves of the second ending in writing.

### Why it fits the guide
- Played straight: a fantasy county, a company, a machine, a scientist, a farmer. The Board is corporate satire
  (it shelves a cure because people are cheaper), punching at systems, not people.
- No show logic to break: the Board owns the Dungeon's charter, the System AI runs it, and nothing takes anyone
  over. The shows on the Lot stay separate.
- The premise explains every name: Marrowfield, Ashgate, the Board, the Engine, Vask.
- Each act names its set and what you're there to do; it reuses the dungeon biomes and adds three outdoor sets.

## 4. Outdoor sets
Not every set has to be underground. The surface makes the campaign feel expansive, and the same sets can host
roguelike floors too: Gravemark S2's Grounds (the estate at night) is the first. Outdoor means open: ground
that runs past the screen edge, bounded by tree lines, water and buildings, not a hedge maze, which is a set
of rooms with the roof off. Concept mockups of all four are in
[outdoor_sets.png](art/20261209_seasoncontent/outdoor_sets.png). The three below are drawn from the central
thread; others that fit later seasons are listed under them. The rosters follow CONCEPTS.md's enemy rules:
the creatures come from the place (woods have boars and spriggans, fields have moles and crows, the city
has gargoyles on its roofs and the Board's men on its streets), at most two of them people-shaped.

| Set | Look | Enemies (kind, attack) |
|---|---|---|
| **Wychwood** (woods) | Old oaks, clearings, a stream, mossy ruins; dappled light | Board Hound (grunt, lunge: the Warden's hounds), Tusked Boar (grunt, double), Bramble Shambler (grunt, slam: a walking thicket), Spriggan (spitter, fan: thorn darts from the undergrowth), The Warden's Huntsman (pack leader, cleave), Wasp Nest (generator, burst: spawns wasps). Boss: Warden Ashby and his hounds |
| **Lowfield** (fields) | Wheat, hedgerows, farmyards, sinkholes, a windmill | Giant Mole (grunt, pounce: up through the soil), Gnoll Reaper (grunt, spin: a scythe through the wheat), Crow Flock (grunt, lunge: a diving line), Sinkhole Ooze (spitter, puddle: the Dungeon leaking up), Land Surveyor (pack leader, slam: drives a survey stake; marks you, buffing others), Haystack Scarecrow Pile (generator, lob: raises scarecrows) |
| **Ashgate streets** (city) | Cobbles, market squares, alleys, canal quays, evacuation barricades | Relocation Officer (grunt, lunge: the Board's evacuation men), Cobble Golem (grunt, slam: the street pulled up by the Dungeon's roots), Rooftop Gargoyle (grunt, pounce), Canal Naga (spitter, fan: up from the quays), Watch Sergeant (pack leader, cleave), The Breach (generator, burst: a crack in the cobbles; the dead it takes come back root-bound) |

Others for later seasons: Riverside docks, the Moor, a quarry, an orchard, a rail yard.

### What an outdoor layout needs (new layout style `wilds`)
- **The edges are natural.** The map is bounded by tree lines, cliffs, hedges, water or buildings instead of
  room walls. The grid stays the truth: those edges are wall cells, drawn as foliage, rock or brick by the
  biome's `tile_art` (which already supports per-biome wall art), and `WallOutline` smooths them like any wall.
- **Open ground with obstacles.** Trees, boulders, stalls and fences are single solid cells or props with
  collision, which creates cover and sight lines in open space. Roads and paths are floor decor.
- **Soft cover.** Tall grass, wheat and hedges block sight but not movement. This is a new cell flag read by
  `VisionGrid` (like the existing secret-wall sealing), and it's good for stealth and ambushes.
- **Water and drops.** Streams and canals are pit cells (uncrossable, visible), with bridges as floor; sinkholes
  are pits too.
- **Daylight.** A biome-level ambient light (day, dusk, night) through `LightMap`: Wychwood at dusk, Ashgate at
  night with street lamps (Gravemark's lamps already do this).
- **The generator** (for roguelike floors): `FloorGenerator` gets a `wilds` branch that scatters clearings
  (rooms keep their rects for packs, props and the Green Room) joined by wide paths, then fills the rest with
  obstacles at a density set on the biome. Green Room and vault openings stay at most `DOOR_MAX_WIDTH`.
  Extend `test_layout_styles_are_playable_and_distinct`.
- **Enterable buildings with roofs** (Deck playtest 2026-12-10). Cottages, barns, shops and Ashgate's houses
  are walled rooms with a door gap, drawn with a **roof** over them while nobody is inside. When any player
  stands in the building, its roof (and the wall faces that hide the interior) fade out over ~0.25 s, and fade
  back in when everyone has left; enemies inside stay hidden until then, so a doorway is a real threshold.
  Data: `FloorPlan.buildings` (rect + roof style), filled by the `wilds` generator (and authored maps) from
  room rects tagged `building`. Nodes: a `Roof` per building on a layer above the y-sorted world, whose
  alpha follows `PlayerRegistry` positions (co-op: the roof is open while anyone is inside, so each player
  still sees their own surroundings). Vision: a closed roof seals the interior in the fog like a hidden room
  (`VisionGrid.set_sealed`), opened through the door rather than over the walls. Art: roof tiles per
  biome in `art/biome_art.py` (thatch, slate, tin). The Lot's Tavern already plays the same trick at hub
  scale (you walk in through a door); this generalises it to the world.
- **The campaign maps** use the same legend in authored ASCII, so they come out of the same pipeline.

## 5. Continuity: the campaign format
### Persistent character
- A campaign character has its own save (`CampaignState`, next to `RunState`). It levels more slowly, keeps its
  gear and is never retired by death. GAME_DESIGN §4 "Progression by series format" already sketches slower
  ranks.
- Decided: a retired roguelike contestant can be brought back to start a campaign.

### Death: recover your corpse
Diablo II's rules, softened for the relaxed-difficulty pillar:
1. When you die, your **corpse stays where you fell**, holding your equipped items and your bag. You lose a share
   of your carried gold (the System AI's "reprinting fee").
2. You wake at the last **Continuity Pod** (the campaign's waypoint and checkpoint) in a paper gown, with your
   class's plain starter weapon (`CharacterBuild.plain_attack()`) and no armour.
3. The corpse shows on the minimap and through the fog as an `OwnedMarker`. Walk over it and interact to put
   everything back on.
4. If you die again before you reach it, the penalty doesn't stack and no second corpse is made; the first stays
   put.
5. The Pod's **Retrieval Service** fetches the corpse for gold, scaled by depth. It's never free, and never so
   expensive that you're stuck.
6. Co-op: each player has their own corpse. A downed partner can be revived before they die (M7), and partners
   can hand gear to a player in a gown.

Enemy corpses already exist (group `corpses`), so this is the same idea with an inventory attached. Build note:
a `PlayerCorpse` entity, pure `CorpseRules` (penalties, retrieval price), and an
`EventBus.player_corpse_recovered` signal.

### Large hand-built levels
- Campaign maps are **authored, not generated**, several times the size of a floor. They reuse each set's tile
  art, palette, decor, props and enemy rosters, so every set built for the roguelike pays twice, and the outdoor
  sets serve both formats.
- Pipeline: a `CampaignMap` resource holding ASCII rows like `RoomPrefab`, with a legend for Pods, NPCs, story
  props, fixed packs, doors, soft cover, water and map exits. It builds a `FloorPlan`, so `ArenaMap.build`,
  `FloorBuilder.populate`, fog, the minimap and pathing all work unchanged. Optional dressing slots vary the loot
  and pack picks inside fixed areas.
- Cleared areas stay mostly cleared; packs come back when you leave the map and return.
- **Difficulty is set by zone** (decided): each map and area has a fixed enemy level band, like Diablo II's
  acts. Going back to an early zone is easy; pushing ahead under-levelled is hard. Nothing scales to you.
- Each act has a **town** (Wychwood's charcoal-burners' camp, Lowfield village, Ashgate's old quarter) with
  vendors, retirees as quest-givers and a Continuity Pod. Quests use GAME_DESIGN §8's `QuestDefinition`, issued
  by the System AI as tickets.
- Risk: vision, fog and A* costs on big open maps (open ground means long sight lines). It needs chunked fog
  updates or splitting maps into zones. Measure with `--perf` on a 4x outdoor map before authoring content.

## 6. Implementation plan (proposed order)
| Step | What | Size | Depends on |
|---|---|---|---|
| C0 | **Done.** **The Tavern**: building, interior, retirees' new home and comings and goings, barman Help Wanted, `MetaRules.TAVERN_MENU`, rumours, a scenario check (`--open=lot_tavern`) | Small to medium; can go before M7 | none |
| C1 | **`wilds` layout style** + soft cover + ambient daylight + enterable buildings with fading roofs, with **Wychwood** as the first outdoor biome on roguelike floors (it can join a season's set list) | Medium | none |
| C2 | **Corpse-run death** as a module, prototyped behind a dev flag on normal floors | Medium | none |
| C3 | **`CampaignMap` → `FloorPlan`** pipeline, one test map, perf check on a big outdoor map | Medium | C1 |
| C4 | **`CampaignState`** save, Continuity Pods, towns, `QuestDefinition` v0 | Large | C2, C3 |
| C5 | **Prologue + Act 1 *Wychwood*** as the campaign vertical slice; new looks `scientist`, `warden` | Large | C0, C4 |
| C6 | Acts 2-4 (Lowfield, Ashgate streets, the Root) and the ending | Content (M8) | C5 |

## 7. Decisions (2026-12-09)
1. Ending: **the player chooses** between burning it down and taking the charter.
2. Retired roguelike contestants **can** be brought back to start a campaign.
3. Tavern menu: **one item per season**.
4. Build the Tavern before M7: **yes** (C0 done). Wychwood (C1) waits.
5. Campaign difficulty **scales by zone** (fixed per map, Diablo II style), not by your level.
