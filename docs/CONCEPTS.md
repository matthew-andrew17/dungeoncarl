# Concepts: Season 2 for both shows, and a third show-runner

Status: **concepts** (2026-12-08, revised 2026-12-09). Story, levels and enemy concepts with
visuals; nothing here is in the game yet except where marked. Tone rules: [STORY_GUIDE.md](STORY_GUIDE.md)
— stories play their format straight; the show is seasoning, not the joke; satire punches at systems,
not real groups.

**The level-design rule (2026-12-09):** a season's biomes must serve *two* masters. The show-runner's
**genre** — Velocorp is action (fast, open, readable, loot-forward), Gravemark is **horror** (dark,
closed, dread, the lights are part of the mechanic) — *and* the **specific story** being told that
season: every set is a place the story needs (the Hollowmere estate, the dungeon's payroll, the
network's paperwork). A biome that only serves the genre and not the story is a set the story never
visits; a biome that only serves the story and not the genre is a wrong-channel episode.

The through-line is one continuing story: **the dungeon is being acquired.** Velocorp bought it,
Gravemark got the production contract, and the new show wants the *network*. Each Season 2 moves the
same story one step: from a hostile takeover, to a production, to an acquisition.

---

## 1. Velocorp Season 2 — "Synergy Check" (concept)

**Premise.** After the takeover, Velocorp owns the dungeon — and the dungeon owns Velocorp's payroll.
Chad's first act as owner is a company-wide "synergy audit": everyone's hours, badge swipes and
emotional labour get consolidated into one metrics dashboard. The staff respond the only way an office
can: by unionising in the freight elevator between the sublevels.

**Chad, Executive Producer** — host. **The Night-Shift Janitor ("Mops")** — the only person who was
there before the takeover; knows every drain. **Dana Union-BustVP** — promotion-shaped hole with a
title. **The Performance Review Board** — four middle managers wearing each other as a four-headed
organism. **You** — the contestant.

**New biome: The Loading Docks** (`layout_style`: `open_plan`; the dungeon's freight level — pallets,
crates, conveyor, the freight elevator). Palette: concrete grey, safety yellow, crate brown, sodium
orange lamp light. Exits: `door`, `ladder` (freight lifts). Elevation 0.

*Why it fits:* Velocorp S2's story is a payroll audit and a unionising freight elevator — the docks
are where the audit happens (every role in the dungeon arrives as a crate) and where the strike
gathers. Genre-wise it is pure Velocorp action: the widest, brightest, most readable set yet — long
sightlines down the aisles, charge-space for the Pallet Pusher, no darkness mechanic. The season's
second set, **The Server Cathedral** (below), is the story's payoff floor: the dungeon's own brain,
where the audit's numbers live.

**New enemies** (all on the one enemy rig, new costumes):

| Enemy | Role | Behaviour | The gag |
|---|---|---|---|
| **Pallet Pusher** | grunt | grunt | A living pallet jack with a forklift-frame face; charges in straight lines, stops to re-stack |
| **Shrink-Wrap Spectre** | spitter | spitter | Wrapped in cling film; spits film globules that slow you (the slow status already exists) |
| **Logistics Coordinator** | supervisor | grunt | Walkie-talkie head; calls in "deliveries" (off-screen lob attacks with a telegraphed drop shadow) |
| **Compliance Officer** | hr_rep | generator | Clips a clipboard to your forehead — summons *paperwork* (compliance notices that root you) |
| **THE PERFORMANCE REVIEW BOARD** | boss | boss | Four middle managers stacked into one organism; every attack is a different management buzz-slash |

**Chapters** (one beat per floor; Velocorp's season is 5 floors):

1. *The Audit Notice* — set: Loading Docks. Prop: **The Audit Notice** (taped to a crate). The staff
   notice a "consolidation of roles"; Mops warns you the freight elevator is the only way down.
2. *Badge In* — set: Loading Docks. Prop: **Time-Clock Tape** — 400 temp contracts again, but the
   signatures are the *player's*. Dana insists the numbers are fine.
3. *The Freight Elevator* — set: Loading Docks → **The Server Cathedral** (see Gravemark S2 below;
   shared set). Prop: **Warranty Void If Removed** — a sticker over the dungeon's main breaker.
4. *Performance Improvement* — set: Server Cathedral. Prop: **The Review Board's Minutes** — the
   board's own minutes describe the board as "redundant".
5. *Synergy Check* — set: Server Cathedral. Prop: **The Acquisition Deck** — slide 1 of 212. The
   finale: the Board collapses; Chad promotes the player to "Chief Vibes Officer"; Mops quietly keeps
   the only key.

**Finale dialogue beat:** Chad announces the acquisition is "complete"; the System AI notes the dungeon
just changed hands twice and neither buyer has read the maintenance contract. The contract, it turns
out, names a *network*.

---

## 2. Gravemark Season 2 — "The Production" (concept)

**Premise.** Having survived the Hollowmere inheritance, the contestant is *under contract*: Gravemark
wants a production, not a haunting. Viktor's "vision" is a live shoot inside the dungeon's old
server level, which the Manor's estate has been quietly renting out. The ossuary is a set now — and
the *studio* underneath it is real.

**Viktor Gravemark, Auteur** — host. **Edmund Hollowmere** — back, as the estate's location scout;
he owes the dungeon money and knows every tunnel. **The Focus Group** — a choir of test audiences
fused into one body. **The Stunt Double** — an enemy that mirrors the player's last move. **Lady
Hollowmere (recalled)** — "award bait", now a *residual claimant*: she has opinions about the sequel.

**New biome: The Server Cathedral** (`layout_style`: `caverns`, but server-rack walls instead of rock —
cable pits instead of the charnel pit; cold blue LED light, one warm work lamp). The dungeon's old
mainframe level: where the dungeon itself used to live. Exits: `ladder`, `stairs`. Elevation -1.

*Why it fits:* Gravemark S2's story is a **horror production inside the estate's rental property** —
the manor rents out its cellars, and the cellars turn out to be the dungeon's old mainframe. The
horror grammar carries over exactly: the Ossuary Set's candle-only lighting becomes LED-only lighting
(cold, clinical dread instead of warm dread), the light/dark mechanic stays the season's core tension,
and the racks are the estate's *ledger* — the machine that counts the Hollowmere debts. Genre-wise it
is the darkest set in the game: the player's vision radius *is* the mechanic, and the LED aisles give
the light/dark rhythm a new read (blue = the estate's memory, the one warm lamp = the way out).

The season's later set, **The Screening Room** (concept: a film-set-of-the-ossuary taken one step
further — a set that is itself haunted), is where Lady Hollowmere's residual claim is settled: the
horror of being *watched*, played straight.

**New enemies:**

| Enemy | Role | Behaviour | The gag |
|---|---|---|---|
| **Cable Crawler** | grunt | grunt | Rides the cable trays; grapples from above (telegraphed drop) |
| **Rack-Mount Revenant** | spitter | spitter | A server rack with a face; vents hot air cones (burn) |
| **Load Balancer** | supervisor | grunt | Splits into two halves when hurt once (the split is the mechanic, not a surprise) |
| **The Focus Group** | hr_rep | generator | Sings feedback that summons test-audience extras |
| **THE CUTTING ROOM FLOOR** | boss | boss | Viktor's edit bay made flesh: every attack is a jump-cut; the arena's walls re-cut between phases |

**Chapters** (Gravemark's season is 6 floors):

1. *The Call Sheet* — set: Server Cathedral. Prop: **The Call Sheet** — the contestant's name is
   already on it, for a role they haven't auditioned for.
2. *Table Read* — set: Server Cathedral. Prop: **The Sides** — Edmund's lines, annotated in his
   handwriting: "she still counts us".
3. *The Green Room Tapes* — set: Server Cathedral → **The Screening Room** (new Gravemark set, later
   milestone; concept below). Prop: **The Test Audience Ledger** — the Focus Group has been "consulted"
   about the contestant since birth.
4. *Residuals* — set: Screening Room (concept). Prop: **Lady Hollowmere's Residual Claim** — she is
   owed a percentage of every showing, including this one.
5. *The Stunt Double* — set: Screening Room. Prop: **The Insurance Waiver** — signed by no one; the
   Double keeps a list of the player's moves.
6. *Production Monday* — set: Screening Room. Prop: **The Final Cut** — the Cutting Room Floor is
   struck; Viktor declares the contestant "the picture"; Edmund walks out with the estate's key.

**Finale dialogue beat:** Viktor announces the production is "in the can"; the System AI logs the
dungeon's ownership chain — Management → Velocorp → Gravemark — and files it under "assets".

---

## 3. Third show-runner: **FAMEWORK NETWORK PICTURES** (concept)

**The pitch.** The network that buys everything. FAMEWORK doesn't make shows; it makes *slates*. Its
show-runner is **The Network President** — a voice on a hold music loop, always "just off a call",
who treats the dungeon as Q3 content. Where Velocorp is hustle and Gravemark is mood, FAMEWORK is
**paperwork as horror**: compliance, approvals, brand safety, and a cancellation policy that is
enforced in-world.

**Feel (org fields).** Mid-speed floors, mid loot, *high* shop prices; the quest is **approval
quotas**: every floor has a compliance form to file (a prop) and the season ends when the slate is
"greenlit". Elite chance low; no stealth fields — FAMEWORK's gimmick is **red tape**: temporary
wall segments (compliance barriers) that open when you file the floor's form, and a "cancellation
notice" overtime that deletes furniture rather than dropping rigs.

**New biome: The Archive** (`layout_style`: `dungeon`; the network's records vault — filing-cabinet
walls, paper-mountain pits, green-shaded lamp light). Palette: oak brown, ledger green, brass.
Exits: `door`, `stairs`. Elevation 0. Later sets (concept only): **The Screening Room**, **The Writers'
Room** (a maze of typewriters), **The Cancellation Vault**.

*Why it fits:* FAMEWORK's genre is **paperwork as horror** — the comedy is bureaucratic, but the
*feeling* is still dread: the filing cabinets are the set's walls, the paper mountains are the pit,
and the red-tape barriers are the season's light/dark equivalent (compliance barriers open when you
file the floor's form). The Archive is where the network's *slate* lives: every season it has ever
cancelled is filed here, including the dungeon's own acquisition paperwork — the story's through-line
(the dungeon being bought) is literally shelved. The Cancellation Vault is the season's horror finale:
the room where un-cancelled things are kept, staffed by the Cancellation Committee.

**New enemies:**

| Enemy | Role | Behaviour | The gag |
|---|---|---|---|
| **Filing Clerk** | grunt | grunt | Files *you* — a slow grab that roots you until you shake it (mash/roll) |
| **Notary** | spitter | spitter | Stamps you from range; each stamp is a burn-over-time "liability" |
| **Brand Safety Officer** | supervisor | grunt | Redacts the arena: zones of the floor get "blacked out" (fog) while it lives |
| **Compliance Officer** | hr_rep | generator | Shared with Velocorp S2 (same enemy, different costume tint per org) |
| **THE CANCELLATION COMMITTEE** | boss | boss | Un-cancels things: resurrects dead extras as "recurring cast"; the fight is about the *contracts*, literally — break clauses are the weak points |

**Cast:** **The Network President** (host; voice only — a nameplate and a hold-music loop), **Mops the
Night-Shift Janitor** (recurring from Velocorp S2; the only union rep in the dungeon), **Edmund
Hollowmere** (location scout, now "freelance"), **The System AI** (does not want a third season),
**You** — the contestant.

**Season 1 chapters (concept, 5 floors):** *The Hold Music* (Archive) → *Brand Safety* (Archive) →
*The Development Slate* (Archive → Screening Room) → *Actors and Reasons* (Screening Room) →
*The Cancellation Policy* (Cancellation Vault; the Committee).

---

## Visual concepts

Rendered by `art/concept_season2_enemies.py` (`py art\concept_season2_enemies.py`), in the
ART_DIRECTION house style: palette ramps, tiles at 4×, props, cast with wind-up poses, impact FX and
the dial sheet, same geometry as `art/concept_biomes.py`. The Loading Docks board is done; the
Server Cathedral and Archive boards follow the same painters when those biomes are made for real.

![Loading Docks board](art/season2/loading_docks_board.png)

| Piece | File |
|---|---|
| Loading Docks mockup | [art/season2/loading_docks_mockup.png](art/season2/loading_docks_mockup.png) |
| Loading Docks board | [art/season2/loading_docks_board.png](art/season2/loading_docks_board.png) |
| New enemy costumes (concept) | [art/season2/enemy_concepts.png](art/season2/enemy_concepts.png) |

## Show-runner visuals (2026-12-09)

One poster per show-runner (title, show-runner, genre, every season with its premise, sets and the
genre+story justification) and one season-arc strip per show (one tile per floor, coloured by the set
it is shot on), rendered by [art/season_content_boards.py](../art/season_content_boards.py) into
`docs/art/20261209_seasoncontent/`:

| Show | Poster | Season arcs |
|---|---|---|
| Velocorp Productions (action) | [velocorp_poster.png](../art/20261209_seasoncontent/velocorp_poster.png) | [velocorp_arcs.png](../art/20261209_seasoncontent/velocorp_arcs.png) |
| Gravemark Pictures (horror) | [gravemark_poster.png](../art/20261209_seasoncontent/gravemark_poster.png) | [gravemark_arcs.png](../art/20261209_seasoncontent/gravemark_arcs.png) |
| FAMEWORK Network Pictures (paperwork as horror) | [famework_poster.png](../art/20261209_seasoncontent/famework_poster.png) | [famework_arcs.png](../art/20261209_seasoncontent/famework_arcs.png) |

## Open questions for Matt

1. FAMEWORK's "red tape" barriers: are they doors-that-open-with-a-quest (light) or real fog/zones
   (heavy)? Concept assumes light.
2. Does the Cutting Room Floor re-cut the *arena walls* between phases (ambitious: `ArenaMap.open_cell`
   exists) or just the palette? Concept assumes palette + one re-cut per phase.
3. Season gating: players reach Season 2 after one win on that show (existing rule). Confirm.

---

## Implementation plan (what the next session builds)

Concepts only so far; this is the build order once Matt signs off (open questions above).

### Data (each new piece gets its validator check in the matching unit test)
1. **FAMEWORK org** — `game/data/orgs/famework.tres` (`OrgDefinition`: mid multipliers, high shop
   price, low elite chance, no stealth fields; the red-tape quest fields ride on new org fields
   `approval_quota` / `redtape_barriers`, validated in `test_data_validation` + `test_show`), plus
   `game/data/barks/famework.json` (the bark validator requires an org file; its "voice" is the
   hold-music compliance loop), and its title-screen Show row (automatic).
2. **Biomes** — `loading_docks.tres` (Velocorp S2), `server_cathedral.tres` (shared; Gravemark S2
   and, as the FAMEWORK mid-season set, later), `archive.tres` (FAMEWORK S1). Each needs the full
   field set (prefabs, enemies incl. a `grunt`, packs, boss, palette, layout style, elevation, blurb)
   and to be added to its org's `biomes` list. `test_show` checks each org's sets.
3. **Enemies** — one `.tres` per new enemy (ids as in the tables above), added to their biome's
   `enemies` and `packs`. New *behaviours* only if a concept needs one (the Split of the Load
   Balancer would; the rest reuse grunt/spitter/generator/boss). `EnemyDefinition.KNOWN_BEHAVIORS` +
   `EnemyFactory` only for genuinely new behaviour.
4. **Seasons** — append season 2 to `game/data/stories/velocorp.json` and
   `game/data/stories/gravemark.json`, and a new `game/data/stories/famework.json` with season 1.
   `test_story.gd` validates schema, chapters, sets, dialogue and progression.
5. **Show quests** — FAMEWORK's approval quota: an `OrgDefinition` field, applied in
   `ShowObjectives.configure`, checked/rewarded in `RunDirector._on_stairs_used`, a row in
   `ShowObjectives.rows`, a Field Notes entry. Gravemark S2's ambush-adjacent quest reuses the
   existing critics fields; Velocorp S2's express fraction gets a second flavour.

### Art (the pipeline already exists)
- Enemy costumes: new functions in `art/enemy_art.py` (`ENEMIES` registry), painted on the one rig at
  k = body radius / 6; bosses through the volume pass. `make_slice.py` outputs
  `game/assets/sprites/enemies/*` + meta; `test_art.gd` checks sheets.
- Tilesets: painters in `art/biome_art.py` (same geometry as `concept_season2.py`), run by
  `make_slice.py`; `BiomeDefinition.tile_art` points at the sheet.
- Props: `art/biome_art.py` props sheet (`SpriteMeta.PROPS`) + per-biome `prop_skins`.
- Chyron: the Broadcast chyron skins per org (FAMEWORK gets a ledger/paperwork skin).

### Playable gates
- A season is playable after N-1 wins on that show (existing rule); reruns after that.
- Smoke: add a `famework` suite to `tools/dev.gd` once the org exists; extend `classes`/`season`
  coverage for the new biomes' enemy pools.
