# Roadmap

Companion to [GAME_DESIGN.md](./GAME_DESIGN.md). Single-player first, co-op-ready architecture,
Godot 4.

## Review of the initial plan

What changed after reviewing the first draft, and why:

| # | Finding | Change |
|---|---|---|
| 1 | **Scope is very large** for a small team: 8 races × 10 classes × patrons × 6 orgs × 4 acts. | Added an **M6 Vertical Slice** gate. Breadth (content) only starts after one polished act proves the game is fun. |
| 2 | Co-op wasn't accounted for, and retrofitting it is the most expensive change possible. | Added **co-op readiness rules** (design doc §10) that apply from M0, plus separate local (M7) and online (M9) co-op milestones. |
| 3 | 2-hour runs need suspend/resume, which the draft treated as polish. | Run save/resume moved into **M2**. |
| 4 | "Doing nothing loses viewers" punished casual play, which contradicts the relaxed-difficulty goal. | Hype now decays to a floor instead of to zero. |
| 5 | Choosing a class on floor 3 risks two dull opening floors. | Floors 1–2 are short, and the unclassed contestant gets a fun gimmick weapon (a folding chair). Velocorp holds its Casting Call on floor 2. Revisit after M3 playtests. **Revisited (Steam Deck playtest, 2026-12-09): every org now holds the Casting Call at the start of floor 1** (`casting_call_floor` defaults to 1). |
| 6 | Balancing many races × classes × loot combinations by hand won't scale. | Data validators and a balance simulator start in **M3**, not at the end. |
| 7 | Isometric pixel-art movement, collision, and depth sorting in Godot have known pitfalls. | These are de-risked as the **first spike in M0**. |
| 8 | No testing or CI strategy. | Unit tests for pure logic, a bot-driven smoke test, and headless CI from M0. |

## Principles
- **Prove fun before breadth.** Each milestone ends with something playable and a short playtest.
- **Data over code.** If adding content needs a new script, the system is missing a feature.
- **Co-op-ready from day one**, even while single-player.
- **Placeholder art until M6.** Never block on art.
- **Small, testable pure-logic cores** (stats, damage, loot rolls, generation) that sit outside scenes, so they can be unit tested.

## Milestones overview

| # | Milestone | Goal | Exit criteria (playable result) |
|---|---|---|---|
| M0 | Combat Prototype ✅ | Combat feels good; core architecture skeletons exist | 3–5 min arena fight vs. 2 enemy types feels responsive and readable (see M0 plan) |
| M1 | One Floor ✅ | Procedural floor generation | Seeded Sewers floor: rooms, corridors, prefabs, enemies, drops, stairs; same seed gives the same floor (see M1 plan) |
| M2 | Run Loop ✅ | Floors chain into a run | 5-floor mini-season with strike timer, **XP and levels (v0)**, Green Room shop, death/victory screens, suspend/resume (see M2 plan) |
| M3 | Builds ✅ | Build variety | Casting Call, 3 races, 3 classes, level-up offers (banked picks), items with affixes, inventory/equipment, data validators |
| M4 | The Show ✅ | Game identity | Hype meter, ~30 achievements, announcer, loot boxes, 2 orgs, 2 patrons |
| M5 | Meta ✅ | Long-term goal | Profile save, Residuals, The Lot hub, retirement creates an NPC + 2 facilities, unlock pool |
| M6 | Vertical Slice ✅ | Quality bar | Act 1 (3 floors + boss) with final art for one biome, audio, juice; external playtest |
| M7 | Local Co-op | Couch play | 2–4 players, shared camera, per-player HUD, revives, enemy scaling by player count |
| M8 | Content | Breadth | Acts 1–4, 8 races, 10 classes, all 6 orgs, special floors, ~8 patrons, balance sim tuned |
| M9 | Online Co-op | Remote play | Host-authoritative online co-op for 2–4 players, lobby/invites, reconnect on stairs transitions |
| M10 | Polish & Release | Ship | Accessibility, Broadcast Standards filter, performance, save migration, store page/build pipeline |

---

## M0 — Combat Prototype (detailed plan)

### Status (2026-12-01): implemented; first playtest done
Everything except the human playtest is built and verified:
- 19 unit tests pass (stats, damage, health, RNG streams, arena layout and pathfinding).
- A bot (which produces the same intents as a human) clears all 5 waves headless in ~50–90 s of game
  time across several seeds, in single player and with 2 and 4 co-op bots, with no errors.
- **Difficulty probe:** a bot that dodges telegraphs took ~80 damage over the whole arena; a "lazy" bot
  that ignores them took ~170–250 and sometimes died. That fits the relaxed-difficulty target.
  Humans will be slower than the bot, so the 3–5 min arena target needs checking in the playtest.

**First playtest feedback (M0-16):**
- The core loop is what we want. ✅
- **Art needs work.** This is expected: placeholder art until the M6 art lock (see M6). No change to the plan.
- **Obstacles didn't block projectiles.** Fixed: walls and pillars are now cover for everyone.
  - Lobs are cut short at the first wall, and their marker shows the real impact point.
  - Blasts and melee need a clear line from the attacker or blast centre to the target.
  - Pits still don't block.
  - The bot only throws grenades when it has a clear shot.
- **Fog of war wanted.** Added a `VisionGrid` (pure logic, unit tested) plus a `FogOfWar` overlay.
  - Unseen areas are black, explored areas are dimmed, and the edge is dithered for pixel art.
  - Enemies outside vision are hidden.
  - Default is a 280 px vision radius, adjustable as an admin setting (PageUp/PageDown, `--vision=PX`; clamped to 160–640 px so it always exceeds enemy attack reach). A line-of-sight mode exists behind F4 / `--fog=los`, for stealth later (see M1/M4/M8 notes).
  - Wall blocks are fogged by their own cell, so tall back walls aren't blacked out by the void behind them.
- **Actors hidden behind tall walls** (follow-up feedback): a player or enemy covered by a wall block now shows a silhouette outline above the wall. A telegraphing enemy's silhouette flashes and shows its danger zone. This is a placeholder for a sprite-outline shader at M6.
- **Controls on the pause screen** (follow-up feedback): Esc now shows a controls table (keyboard + mouse and gamepad).
- **When does XP arrive?** (follow-up question): XP/levels v0 moved from M3 to M2, and level-up offers stay in M3 (see M2/M3 notes).
- 23 unit tests pass. Smoke tests clear in all fog modes, solo and in co-op.

**Deviations from the plan:**
- **Tests:** a small built-in headless runner (`tests/run_tests.gd`) instead of gdUnit4. There's no
  addon dependency to keep in sync with engine upgrades; switch later if richer tooling is needed.
- **Scenes built in code:** entities, the HUD, and the arena are assembled in scripts (one `.tscn` main
  scene). That keeps prototyping fast; convert to `.tscn` scenes when real art and animations arrive (M6).
- **Wall collision** uses per-cell collision polygons instead of TileSet physics, so collision
  doesn't depend on how tall wall art is offset.
- **Hurt is not a state:** it's a flash plus i-frames overlaid on any state (no stun-lock), as the spec intended.
- **Godot 4.7.2**, GL Compatibility renderer (light on GPUs, ideal for 2D pixel art).

### Goal
Answer one question: **is moving and fighting in this isometric pixel-art space fun?** Along the way,
lay down the architecture skeletons everything else builds on (input separation, stats, damage,
event bus, data Resources) in their simplest co-op-ready form.

### In scope
- Godot project setup, folder layout, CI, tests.
- One isometric test arena (handmade, not generated) with walls, pillars, and a pit.
- One player character: move, aim, 3-hit melee combo, one ranged/AoE skill, dodge.
- Two enemy types with telegraphed attacks, plus a wave spawner.
- Health, damage, death, respawn; gold and health-orb pickups.
- Game feel: hit-stop, knockback, screen shake, flashes, damage numbers.
- A minimal HUD and debug overlay.
- An event bus with one announcer/achievement toast to validate the pattern.
- A 2-player local input spike, kept behind a debug flag, to validate co-op readiness.

### Out of scope (explicitly)
Procgen, inventory, items with affixes, races/classes, level-ups, saving, menus beyond pause/restart,
final art, audio beyond placeholder SFX, and networking.

### Technical decisions for M0
| Topic | Decision |
|---|---|
| Godot | Latest stable 4.x, version pinned in README + CI |
| Base resolution | 640×360, `viewport` stretch mode, integer scaling, nearest filtering, pixel snap on |
| Iso grid | `TileMapLayer`, isometric tile shape, 32×16 tiles; walls on a separate layer with physics |
| Depth sorting | Y-sort on the world root; entities and tall props are children of the Y-sorted node with origins at their feet |
| Movement space | Screen space with a tunable vertical speed factor (start at 1.0, test 0.75), decided by feel in playtest |
| Collision | Small ellipse/circle "foot" colliders on bodies; separate `Hitbox`/`Hurtbox` areas for combat |
| Physics layers | 1 World, 2 Players, 3 Enemies, 4 PlayerHitbox, 5 EnemyHitbox, 6 Pickups, 7 Projectiles |
| Facing | 8-direction aim; 4-direction placeholder sprites (mirror for the other 4) |
| Input | Mouse+keyboard and gamepad (twin-stick) both first-class; mouse aim converts to an aim vector |
| Tick | 60 Hz physics; gameplay timings defined in seconds, never in frames |
| Tests | Built-in headless test runner for pure logic plus a bot smoke test, run in GitHub Actions |
| Art | Programmer art or CC0 isometric packs (e.g. Kenney); licenses recorded in `CREDITS.md` |

### Architecture skeletons (minimal, but shaped for the future)
```
game/
  core/
    event_bus.gd          # Autoload: typed signals (damage_dealt, entity_died, pickup_collected, ...)
    rng.gd                # Seeded RNG streams (combat, loot); owned by the run, not by entities
    player_registry.gd    # Autoload: list of active players; no "the player" singleton
  systems/
    stats/stat_block.gd   # Base values + modifiers (flat / increased / more), pure logic, unit tested
    stats/modifier.gd
    combat/damage.gd      # DamageSpec → DamageResult (crit, armor), pure logic, unit tested
    combat/hitbox.gd      # Area2D carrying a DamageSpec + faction
    combat/hurtbox.gd     # Area2D forwarding hits to the HealthComponent
    combat/health_component.gd
  entities/
    player/player_input.gd       # device_id → intents (move, aim, attack, skill, dodge)
    player/bot_brain.gd          # bot that produces the same intents (smoke tests, co-op spike)
    player/player_character.gd   # consumes intents; state machine
    enemies/enemy_base.gd        # shared AI state machine + telegraph helpers
    enemies/grunt.gd  enemies/spitter.gd
    projectiles/  effects/  pickups/
  data/
    definitions/                 # CharacterDefinition, EnemyDefinition (Resource scripts)
    characters/contestant.tres   # base stats as a Resource
    enemies/unpaid_intern.tres  enemies/sewer_spitter.tres
  world/test_arena.tscn          # the only scene file; everything else is built in code for M0 (renamed world/main.tscn in M1)
  world/arena_layout.gd  arena_tiles.gd  arena_map.gd  wave_spawner.gd  game_camera.gd
  ui/hud.gd  ui/player_panel.gd  ui/debug_overlay.gd
  tests/run_tests.gd  tests/unit/
```

### Player spec (starting numbers, tuned in playtest)
| Action | Spec |
|---|---|
| Move | ~110 px/s, near-instant acceleration (feels like Hammerwatch, not like ice) |
| Melee combo | 3 hits, each: windup 0.08 s → active 0.10 s → recovery 0.15 s; buffered input; the 3rd hit has bigger knockback |
| Skill: Sponsor Grenade | Thrown AoE, 0.4 s fuse, 4 s cooldown, aimed at the aim vector |
| Dodge | 0.25 s roll, i-frames for the first 0.2 s, 0.6 s cooldown, can cancel attack recovery |
| Hurt | 0.1 s white flash + 0.5 s i-frames; no stun-lock |
| Death | Ragdoll-ish tumble, "CANCELLED" stamp, press to respawn |
| States | `Idle`, `Move`, `Attack`, `Skill`, `Dodge`, `Hurt`, `Dead` |

### Enemy specs
| Enemy | Behavior | Telegraph | Purpose |
|---|---|---|---|
| **Unpaid Intern** (melee grunt) | Aggro radius 120 px → chase → 0.5 s windup → lunge bite → 0.6 s recovery | Red flash + ground arc marker during windup | Teaches dodge timing; comes in groups |
| **Sewer Spitter** (ranged) | Keeps 80–140 px distance, strafes, fires a slow arcing glob, retreats if approached | 0.4 s inflate animation + landing marker | Forces movement; target priority |

Shared AI states: `Idle → Aggro → Position → Telegraph → Attack → Recover` (with `Hurt` and `Dead`
reachable from any state). Enemies pick their target via `PlayerRegistry` (nearest player), never
from a global reference.

### Game-feel checklist
- Hit-stop 50–70 ms on landing a hit (longer on the combo finisher).
- Knockback with short friction slide; enemies flash white on hit.
- Camera shake on heavy hits only (with a reduce-shake setting stub).
- Floating damage numbers; crits are bigger and yellow.
- Dust puffs on dodge; coins pop out of enemies and magnetize within 40 px.
- Telegraphs are readable against the floor (color plus shape, not color alone).

### Task breakdown
Estimates are in focused working days. Tasks with no dependency between them can run in parallel.

| ID | Task | Depends on | Est. | Acceptance |
|---|---|---|---|---|
| M0-01 | Repo setup: Godot project, folder layout, `.gitignore`/`.gitattributes`, README with pinned version, `CREDITS.md` | — | 0.5 | Project opens cleanly; `.godot/` ignored |
| M0-02 | CI: GitHub Actions runs headless Godot import + unit tests + bot smoke tests | 01 | 0.5 | Green check on push |
| M0-03 | **Iso spike:** arena TileMapLayer, wall collision, Y-sort with tall pillars, pixel-perfect camera | 01 | 1.5 | Walking behind/in front of pillars sorts correctly; no jitter at integer scale |
| M0-04 | Core autoloads: `EventBus`, `PlayerRegistry`, `Rng` | 01 | 0.5 | Unit test for seeded RNG reproducibility |
| M0-05 | `StatBlock` + `Modifier` (flat/increased/more) | 01 | 1 | Unit tests cover the stacking math |
| M0-06 | Damage pipeline: `DamageSpec`/`DamageResult`, crit, armor; `Hitbox`/`Hurtbox`/`HealthComponent` | 04, 05 | 1 | Unit tests for damage math; the hit event fires on the bus |
| M0-07 | `PlayerInput` (KB+M and gamepad → intents) + `PlayerCharacter` movement and aim | 03, 04 | 1 | Same feel on both devices; aim works with mouse and right stick |
| M0-08 | Player combat states: combo, skill, dodge, hurt, death/respawn | 06, 07 | 2 | Spec table timings hold; input buffering works |
| M0-09 | Enemy base AI + **Unpaid Intern** | 06, 03 | 1.5 | Telegraph → lunge → recover loop; dodgeable |
| M0-10 | **Sewer Spitter** + projectile system | 09 | 1 | Kiting behavior; glob can be dodged on reaction |
| M0-11 | Wave spawner + pickups (gold, health orb, magnet) | 09 | 0.5 | Waves escalate; drops collectible |
| M0-12 | Game feel pass (hit-stop, shake, flashes, numbers, particles) | 08, 09 | 1.5 | Checklist above complete |
| M0-13 | HUD (HP, dodge/skill cooldowns, gold) + debug overlay (F3: FPS, states, hitboxes) | 08 | 1 | Overlay toggles; hitboxes visible |
| M0-14 | Announcer toast via event bus ("Achievement: First Blood! Reward: exposure.") | 04, 13 | 0.5 | Triggered purely by bus events |
| M0-15 | **Co-op spike:** debug flag spawns player 2 on gamepad 2; camera frames both | 07, 08 | 1 | Two players fight independently; enemies retarget; nothing assumes a single player |
| M0-16 | Playtest + tuning: 3+ sessions, adjust the numbers, record findings | all | 1 | Exit review completed |

**Total ≈ 16 focused days.** The critical path is 01 → 03 → 07 → 08 → 12 → 16.

### Definition of done
- The full arena fight (5 escalating waves) is completable in 3–5 minutes with no crashes.
- Every enemy attack is avoidable by reacting to its telegraph.
- Combat feels responsive on both mouse+keyboard and gamepad (playtesters agree).
- All unit tests pass in CI.
- The co-op spike works without special-casing in combat or AI code.
- No gameplay code references a global player.

### M0 exit review (questions to answer before starting M1)
1. Screen-space movement: which vertical speed factor felt right?
2. Is the 3-hit combo plus 1 skill plus dodge enough moment-to-moment depth for a ~6-minute floor?
3. Are 32×16 tiles and ~32 px characters readable at 640×360 with many enemies on screen?
4. Did anything in the co-op spike require hacks? If so, fix the architecture now.
5. What's the performance headroom with ~60 enemies on screen? Procgen floors will push density.

---

## M1 — One Floor (detailed plan)

### Status (2026-12-01): implemented; first human playtest done and acted on
A seeded **Sewers** floor is the new default scene. The M0 wave arena stays behind `--arena`.
- **Generation:** pure logic and fast, about 35 ms per floor.
  - Unit tests run 1,000 seeds: every floor is valid on the first attempt, with no regenerations needed.
  - Same seed plus depth gives a byte-identical floor.
- **Bot smoke tests:**
  - The bot clears every enemy on a floor, then takes the stairs. Single player, 2- and 4-player co-op and the lazy bot all pass, at depths 1–6.
  - A run through 3 chained floors (stairs → next depth) passes with no errors.
  - A bot clears a depth-1 floor (~24 enemies) in ~60–85 s of game time. Humans exploring will take several minutes, which fits the 4–6 min floor target, but this needs checking in the playtest.
- **Performance (headless, CPU):**
  - About 5.8 ms per frame on a depth-1 floor with one bot.
  - About 9.8 ms per frame in the worst case tested: depth 6, 76×76 cells, 44 enemies, 4 bots.
  - Two fixes got it there:
    - Line-of-sight fog now uses shadowcasting (0.8 ms per update instead of 5 ms).
    - Fog and minimap only update cells that changed.
- 40 unit tests pass, including data validators for every file in `data/` and the generator's error paths (retry from a new sub-seed, giving up with a report, floor-plan checks).
- All test and smoke runs go through `tools/dev.gd` (also used by CI). A run fails on any `SCRIPT ERROR` / `ERROR` line, a timeout (a parse error used to make headless Godot hang), a bad exit code, or missing expected output.
- Onboarding for AI developers is in `AGENTS.md`.

### What was built
| Area | Result |
|---|---|
| Generator pipeline | `FloorGenerator` (pure logic) runs these steps: plan size and budget by depth → BSP partition → room graph (minimum spanning tree plus ~25% extra loop edges) → roles (start and stairs at the two ends of the graph's longest path; a dead end becomes the vault) → rooms (prefab or procedural) → 2-wide L-shaped corridors → wall wrap → props → encounters → validate. If validation fails, it retries from a derived sub-seed. Output is a `FloorPlan`. |
| Prefabs | 14 handcrafted Sewers rooms authored as ASCII in `data/biomes/sewers.tres`: 2 start, 2 stairs, 2 vaults, 8 combat. They are randomly transposed and mirrored. Each use on a floor quarters that prefab's weight, so floors don't repeat rooms. Procedural rooms (pillars, sludge pools, crates) fill the gaps. |
| Validation | Every walkable cell must be reachable from the start, and the stairs must be reachable even with crates treated as walls. No enemy may be unreachable, no prop may sit on a non-floor cell or overlap another, and a floor needs at least 4 rooms. The data validators in `RoomPrefab.validate()` and `BiomeDefinition.validate()` are unit tested. |
| Encounters | The budget is `26 + 6 × (depth − 1)` points (intern 1, spitter 2). Weighted pack templates are gated by depth. Packs go to the stairs room first, then the vault, then shuffled combat rooms; big rooms can hold two. No pack spawns within 9 cells of the start. |
| Props | **Crates** have a 50% chance of dropping coins. **Loot chests** sit in vaults and burst into coins plus a health orb. Both block movement and A* but are not cover, and only players can break them. The **Liability Waiver Plate** spike trap has a readable telegraph and hits players *and* enemies; bots avoid it. **Stairs** (a stairwell hatch): stand on it and press Interact, with the whole party nearby. |
| Perception v1 | Idle packs notice a player only within aggro radius *and* with a clear line of sight (walls block, pits don't). Noise events on the EventBus wake packs: chair swing 110 px, grenade 220 px, breaking props 120 px. Noise needs line of sight, unless it is within 48 px. The whole pack wakes together, and damage always wakes. A "!" pops above an enemy when it notices you. |
| Cover-aware AI | A Spitter without line of sight samples rings around its target and walks to the nearest spot with a clear shot. It used to walk straight at you. |
| Fog of war | Line of sight is now the default on floors (decision below); radius stays the default in the arena. Explored memory lasts for the floor. |
| Minimap | Built from the same `VisionGrid`, as an exact isometric projection at 1/8 world scale. The corner radar follows the party; Tab shows the full map. It marks players, active (aware) enemies as red dots even through fog, idle enemies only while visible, and the stairs once seen. |
| Debug tools | **F5** new seed (Shift+F5 rebuilds the same seed), **F6** generation visualizer (rooms by role, graph, critical path, packs), **F7** type a seed, **F8** skip to the next floor. `--seed`, `--depth`, `--genview` and `--floors=N` work from the command line. `tools/dump_floor.gd` prints floors as ASCII (`--stats=N` for bulk statistics). |
| Walls | "Front" walls (open floor behind, none in front) are drawn low on any layout, so procgen rooms keep their camera-facing walls short. Free-standing walls and pillars stay tall. |

### Task breakdown (as executed)
| ID | Task | Status |
|---|---|---|
| M1-01 | `RoomPrefab` / `BiomeDefinition` data and validators | ✅ |
| M1-02 | `FloorGenerator` + `FloorPlan` (pure logic, single seeded RNG, retry on failed validation) | ✅ |
| M1-03 | Sewers biome: 14 prefabs, enemy table, pack templates, budget | ✅ |
| M1-04 | Generator tests: determinism, 1,000 seeds, budget scaling, calm start, prefab transforms/validator | ✅ |
| M1-05 | Scene builder (`FloorBuilder`), `EnemyFactory` (behaviour from data), main scene with floor/arena modes | ✅ |
| M1-06 | Stairs, crates, sponsor chests, spike trap | ✅ |
| M1-07 | Perception v1 + noise events + pack alerts + "!" marker | ✅ |
| M1-08 | Cover-aware Spitter repositioning | ✅ |
| M1-09 | Minimap; line-of-sight fog decision; fog performance (shadowcasting, incremental fades) | ✅ |
| M1-10 | Debug tools (regenerate, seed entry, visualizer, dump tool), HUD floor label, announcer lines, bot floor-clearing | ✅ |
| M1-11 | Human playtest of a few floors and tuning | ✅ first pass (see below) |

### Decisions
- **Line-of-sight fog on floors.** Radius fog revealed neighbouring rooms through walls. That spoiled exploration and was inconsistent with perception v1, where enemies can't see you through walls but you could see them. With shadowcasting it is cheap. Radius mode remains as an admin option (F4, `--fog=radius`) and is still used in the arena. *Revised after the playtest:* the default is now **hybrid** (line of sight plus a short see-around-corners radius), because pure line of sight felt claustrophobic in corridors.
- **Prefabs as ASCII data in `.tres`, not scenes.** They are fast to author and diff, the validator checks them, and the generator stays pure. Scene-based set pieces (scripted events, bosses) can come later, when they need nodes.
- **Corridors only replace void, and prefab outer rings must be floor.** Together these guarantee that a corridor touching a room connects to it, without carving into handcrafted interiors.
- **Deliberate stairs.** Descending needs Interact on the hatch. In early tests, standing on the hatch for a second was enough, which ended floors in the middle of a fight.

### Deviations and deferrals
- **Explored memory is not saved yet.** There is no save system until M2 (run save/resume); memory lasts for the floor. *(Done in M2: saved at Green Room checkpoints.)*
- **Floor transitions reload the scene** and carry only the seed, depth, gold and stats. The real run state (players joined mid-run, achievements, inventory) arrives with M2's run loop. *(Done in M2: `RunState`.)*
- **Decorate step** is minimal: floor variation, procedural pillars and pools. Props, lighting and autotiling belong to the M6 art pass.

### M1 exit review (questions for the playtest)
1. Does a depth-1 floor take 4–6 minutes for a human? Tune `base_size`, `budget_base` and `safe_radius`.
2. Line-of-sight vs. radius fog in real play: does line of sight feel good, or too claustrophobic in corridors?
3. Is perception readable? Do packs wake when expected, and is the "!" noticeable?
4. Are traps fair and visible enough at 640×360?
5. Do the low front walls and the silhouettes keep the action readable in tight rooms?

### First M1 playtest (2026-12-01)
Answers: (1) yes, about right; (2) line of sight is a bit claustrophobic, so try something in between; (3) yes;
(4) yes; (5) yes. It also felt "maybe a little easy" (fine for now; a difficulty pass comes later).

| Feedback | Response | Status |
|---|---|---|
| Fog a bit claustrophobic | New **hybrid** fog, now the floor default: line of sight to the vision radius, plus see-through-walls within 35% of it (peripheral awareness around corners). F4 cycles radius → hybrid → los → off. | ✅ |
| Map scrolling choppy | The project rendered at 640×360 and upscaled (`viewport` stretch), so the smoothed camera moved in 2-screen-pixel steps. Switched to `canvas_items` stretch: same 640×360 layout, motion and text at screen resolution. | ✅ |
| Hold right button to see the range, fire on release | Grenade is now hold-to-aim: landing preview and range ring, range grows from 130 to 210 px over 0.8 s, movement slowed while aiming, dodge cancels. The same charge/preview pattern is the template for bows and other charged weapons in M3. | ✅ |
| Walk/creep so you can get a surprise attack | **Sneak** (hold Ctrl / C / LT): 45% speed, a crouched pose, and enemies notice you at 40% of their range. Melee against an enemy that hasn't noticed anyone deals **2.5× ambush** damage. Swing noise now goes out after the hit lands. | ✅ |
| "Down, obviously" should draw on top, as should all action prompts | `WorldPrompt`: outlined text above actors, walls and fog, hidden while its anchor is outside vision. Stairs use it; future prompts should too. | ✅ |
| Mobs should wander, not sleep | Idle enemies amble around their spawn point (44 px, slow, with pauses), only along clear straight lines. | ✅ |
| Too many boxes | Crate marker chance 75% → 40%, and procedural rooms get 0–1 crates. A gold sink arrives with M2's Green Room shop. | ✅ (gold sink in M2) |
| Health bars and enemy names | Floating health bar once an enemy is hurt; name over the focused enemy; a **target frame** (hovered or last-hit enemy) with name, HP and HUNTING/UNAWARE (ambush) state. | ✅ |
| Bestiary and notebook | Pause screen pages: **Bestiary** (seen/killed counts, a System AI description, HP/damage/notice range) and **Notebook** (hazards and props discovered, run and career achievements). Saved in `user://field_notes.json` across runs; automated runs never write it. Becomes part of the M5 profile save. | ✅ v0 |
| More cumulative achievements | Data-driven tiers (`Achievements.RUN` / `CAREER`): 19 run tiers (kills, crates, chests, gold, deaths, floors, ambushes, grenade kills, traps, dodges) plus 8 persistent career tiers. Run achievements now carry across floors instead of resetting each floor. | ✅ |
| A little easy | Placeholder. Difficulty-ramp testing is part of M2 (strike timer, boss, XP v0 tuning) and the M3 balance simulator. | ✅ first pass in M2 (see below) |

---

## M2 — Run Loop (detailed plan)

### Status (2026-12-02): implemented; first human playtest done and acted on
A run is now a **season**: the title screen starts a 5-floor **Velocorp Productions** mini-season (or continues
the saved one). Floors 1–4 end at the stairs; floor 5's stairs are the finale exit, sealed until its boss dies.
- **Bot season:** the `season` smoke suite plays the whole season with one bot and must win (seed 5: about
  7.8 game-minutes, no deaths). Levels at each floor exit are 4, 5, 6, 7, 8, so the bot reaches floor 5 at
  level 7 (target band 6–8, asserted by the suite). Bots buy potions at the Green Room once a floor is clear,
  like a sensible human.
- **Difficulty bench** (`dev.gd -- bench 4`, seeds 100–103): average damage taken per floor of **34 → 37 → 62 → 125 → 402**
  (floor 5 is the boss), and floor times of 57 → 56 → 76 → 114 → 178 s. Every season the bot finished, it won,
  usually drinking 3 potions on the boss and sometimes spending its bailout. One season hit a stalemate at a
  Green Room door (fixed: idle enemies no longer wander into the room, and the bot steps out to fight).
- **Save/resume** was checked end to end with a real save: kills, the Green Room spawn point, explored fog,
  timer, gold and XP all come back on Continue.
- 69 unit tests (new: XP curve and Experience, run state round trip and corrupt saves, strike clock, shop
  prices, org data, Green Room and boss floors over hundreds of seeds, fog memory masks). All smoke suites pass.

### What was built
| Area | Result |
|---|---|
| Run state | `RunState` (pure, `systems/run/`): seed, org, depth, stats, per-player records (gold, XP, potions, bailouts, health, input device), the run's achievement book, the per-floor benchmark log and a **checkpoint** for the current floor. `RunState.current` survives scene reloads and replaces M1's `_carry`. JSON save in `user://run_save.json`, versioned; corrupt or foreign saves are ignored with a warning. |
| Suspend/resume | Autosaves at every **stairs** transition (resume at the floor start) and the **first Green Room visit** on a floor (resume in the Green Room, with explored fog, killed enemies, broken props, the strike timer and `cleared` remembered). Title screen: **New season** or **Continue** (shows floor, level, gold, play time). Esc → **Quit to Title** keeps the save (Exit Game too). Death and victory delete it. |
| XP and levels v0 | `LevelCurve` data (`data/progression/contestant_curve.tres`: 22 XP to level 2, ×1.45 per level) plus the pure `Experience` component. Enemies drop **XP gems** (split into chunks, a bigger magnet radius and a 90 s lifetime). There's bonus XP for clearing a floor (`(10 + 4 × depth) × xp_mult`) and +4 per achievement (retuned after the M3 playtest: see "First M3 playtest"). Each level gives +8 max HP and +4% damage (flat `StatBlock` modifiers), plus a 25% heal. HUD: level and XP bar in each player panel, a level-up flash, floating "LEVEL N" and a System AI bark. Co-op: an XP pickup goes in full to every living player within 400 px. |
| Org | `OrgDefinition` data: season length, bailouts, floor size, budget, loot, XP, prices, strike timer and the **difficulty ramp**. **Velocorp** (`data/orgs/velocorp.tres`): 5 floors, floors ×0.9, mobs ×0.9 but enemy HP ×1.1, loot ×1.5, XP ×1.25, timer ×0.85 (retuned after the M3 playtest). Its show-runner lines sign the death/victory screens. |
| Strike timer | `StrikeClock` (pure): `(480 + 30 × (depth − 1)) × timer_mult` s, so ~6:48 on floor 1 for Velocorp. Warnings at 2:00, 1:00, 0:30 and 0:10. At zero: **overtime**, with telegraphed falling lighting rigs dropping near each contestant, faster over time (players only, scaled by the damage ramp). A Contractual Extension (shop) ends it. |
| Green Room | Every floor gets one: a procedural room roughly halfway along the floor, preferably off the critical path, with no packs, traps or crates. Inside, "union rules" apply: contestants can't attack and can't be hurt. **Doors** on every entrance keep enemies out and block sight; a pack that saw you go in waits at the door for a while (playtest follow-up). A green-tinted floor, a sign and the **concierge terminal**. |
| Shop | `ShopCatalog` (consumables only, System AI text) in a pausing `ShopMenu`: Sponsored Health Potion (carry 3, drink with F / Back, heals 50%), Full-Service Patch-Up (full heal), Contractual Extension (+60 s) and Bailout Insurance (+1 revive, max 2). Prices are `base + per_depth × (depth − 1)`, times the org's price multiplier. |
| Death and Sponsor Bailouts | One **Sponsor Bailout** per contestant per run (design §9 safety net). Dying with one left: press Attack to respawn at the floor start or the last Green Room. With none left, a co-op contestant stays down until the next floor (back at 50% HP); when nobody can respawn, the run ends. |
| Death / victory screens | `RunSummary`: a System AI notice ("NOTICE OF CONTESTANT TERMINATION": who killed you, on which floor, after how long; or "NOTICE OF UNEXPECTED SURVIVAL") with run stats, plus the show-runners' **CANCELLED** / **RENEWED** stamp and the org's line, the first show-runner component. Enter: new season; Esc: title. |
| Boss | **The Regional Manager** (`regional_manager.tres`, behavior `boss`) waits in the stairs room of the final floor; that room is a full-size procedural arena with no packs, and the floor's budget is ×0.6. Phase 1: **desk slam** (ring) and **deadline charge** (a lane, clipped at walls). Phase 2 at 50%: 25% faster, shorter telegraphs, an **all-hands meeting** every 13 s (summons up to 5 interns through portals), and a ring of lobbed memos after each slam. Mostly immune to knockback. Boss bar with a phase marker; the stairs stay sealed until it dies. |
| Difficulty ramp | Per depth, enemies get +15% HP (`MORE` modifier) and +8% damage (on top of the org multipliers). A new elite, the **Shift Supervisor** (a 75 HP grunt, depth 3+), and new depth 3–4 packs: supervisor squads and spitter nests. The budget curve is unchanged (26 + 6/depth, ×0.9 for Velocorp). |
| Benchmark | Each floor exit prints `[bench] depth time damage_taken kills level`. `dev.gd -- bench N` plays N bot seasons and prints averages per depth. |

### Task breakdown (as executed)
| ID | Task | Status |
|---|---|---|
| M2-01 | Pure logic: `LevelCurve`, `Experience`, `OrgDefinition`, `RunState`, `StrikeClock`, `ShopCatalog` + unit tests and data validators | ✅ |
| M2-02 | Generator: org multipliers, Green Room role + terminal, boss floor (arena, boss cell, reduced budget); plan validation | ✅ |
| M2-03 | XP gems, shared XP, level-ups, stat growth, HUD level/XP | ✅ |
| M2-04 | Run director: strike timer + overtime, floor-clear and achievement XP, run stats, bench log, end of run | ✅ |
| M2-05 | Green Room safe zone, shop terminal and menu, potions | ✅ |
| M2-06 | Sponsor Bailouts, death/victory screens with the CANCELLED/RENEWED stamp | ✅ |
| M2-07 | Save/resume: checkpoints at stairs and Green Room, fog memory, title screen with Continue | ✅ |
| M2-08 | Boss: two phases, summons, volley, boss bar, sealed exit | ✅ |
| M2-09 | Difficulty ramp: per-depth scaling, Shift Supervisor, depth-gated packs, `season` smoke suite (level band), `bench` command | ✅ |
| M2-10 | Human playtest of a full season | ✅ (2026-12-02, see below) |

### Decisions
- **Resume at the checkpoint, not always the floor start.** The design said "resume at the start of the current floor". A Green Room save instead resumes *in* the Green Room with the floor's kills and explored map remembered, so quitting never farms respawned enemies and never loses map knowledge. Bailout respawns also move to the last Green Room.
- **Sponsor Bailouts instead of unlimited respawns.** One per run (more from the shop), matching design §9's safety net. The arena keeps unlimited respawns for testing.
- **Overtime is a push, not a death sentence.** The timer starting a lethal hazard everywhere would contradict the relaxed-difficulty pillar. Falling rigs only target living contestants outside the Green Room, are telegraphed, and the shop sells more time.
- **The v0 XP curve is tuned for the 5-floor mini-season.** Design §4's target of level 25–30 at a 15–18 floor finale needs either a gentler curve or per-org XP scaling. Revisit in M3 together with level-up offers.
- **The Green Room pauses nothing.** The strike timer keeps running there; only the shop menu pauses the game. This keeps the room a pit stop, not a hiding place. Co-op shopping without a pause is M7 work.
- **The boss lives in the stairs room and seals the exit.** On the final floor it is mandatory; optional early-floor bosses come with acts (M6).

### Deviations and deferrals
- **One org, picked automatically.** The title screen shows the season's org; choosing or rolling between orgs needs a second org (M4).
- **The shop is consumables-only and pauses the game**, including in co-op.
- **Boss minions don't despawn** when the boss dies, and they drop normal XP. This is harmless in a mini-season, but should be revisited before endless floors.
- **No floor-start ad breaks or show-runner commentary yet**; the CANCELLED/RENEWED stamp is the only show-runner text (M4).
- **The bench is bot-based**, so it measures the bot more than a human. The M3 balance simulator (DPS/EHP curves) complements it.

### M2 exit review (questions for the playtest)
1. Does a 5-floor season land in the 30–45 min range for a human? Is the strike timer ever felt, and is overtime fair?
2. Is levelling satisfying (frequency, the size of each bump), and does floor 5 feel harder than floor 1 without feeling unfair?
3. Is the Green Room worth the detour? Is anything in the shop worth buying, and are prices right for the gold you find?
4. Is the boss readable (slam, charge, all-hands meeting, memos), and is it beatable on a first try with a potion or two?
5. Does one Sponsor Bailout feel right for the default org?
6. Do save and Continue behave as expected (Esc → T, then Continue)?

### First M2 playtest (2026-12-02)
Answers: a run "looking good", and the save point is fine. The rest (season length, levelling, prices, boss,
bailouts) are tweaks for later. Notes and responses:

| Feedback | Response | Status |
|---|---|---|
| Mobs become unaware when you enter the safe room; they shouldn't get in, but should still see you | Enemies that lose their target to a Green Room no longer forget it. They go to where they last saw you (usually the door), wait there with a bobbing **"?"**, keep watching while they can still see you, and give up 6 s after losing sight. While searching they notice people from 1.5× further away. They can never enter. | ✅ |
| Doors for safe rooms that block view for player and mobs; mobs know where you went in, not where you come out | Every corridor mouth of the Green Room gets a **door** (`+` cells, `Door` node). Contestants walk through it (it sinks open while one is near, then closes). Enemies can't pass (physics layer `DOORS`, and their A* treats door cells as solid). A closed door blocks sight both ways: the fog's `VisionGrid` and enemy sight (layer `SIGHT`). Corridors that only graze the room are walled off. | ✅ |
| Grenade should only make noise when it explodes | The explosion was already the only noise. What really happened is that aiming or throwing silently cancelled **sneak**, so enemies noticed you at full range. Aiming and throwing now keep sneak (with sneak-speed movement). | ✅ |
| Grenade doesn't fly as far as the charge preview shows | Bug: the throw switched state (which resets the charge timer) *before* reading the target, so every throw used the uncharged range. Fixed. The preview also now clips at walls exactly like the real throw (`LobbedProjectile.impact_point`). | ✅ |
| Larger hitbox on the stairs | Hatch radius 16 → 26 px. | ✅ |
| Hidden rooms and destructible walls | 75% of floors whose vault is a dead end hide it behind a **cracked wall** (`%` cells, `SecretWall`): hairline cracks, 30 HP, smashed by melee or grenade. A hidden vault has no guards and 2 extra crates. Finding one gives +10 XP, a System AI bark, a notebook entry and new achievements (`secrets` counter: Wall Whisperer, Urban Explorer, career Load-Bearing Suspicion). Smashed walls persist in the run checkpoint. | ✅ |
| Mobs visible on the minimap before they are discovered | The minimap only shows enemies you've actually seen: hunting ones you've seen before stay as red dots in the fog; everything else only while visible. | ✅ |
| Minimap movement clunky; maybe upsample | Rewritten: real pixel diamonds at 1/4 world scale (8×4 per cell, previously 4×1 runs at 1/8), drawn at half size, so it's sharper. It follows the party continuously instead of jumping a cell at a time, and repaints only cells whose fog state changed. | ✅ |
| Needs a key-mapping interface | `Keybinds` (`core/keybinds.gd`): two keyboard/mouse slots per action, saved to `user://keybinds.cfg`. Rebinding an input removes it from any other action. Esc and the F-key admin tools are reserved. Rebind from the pause menu's **Controls** page (click a slot, press a key or mouse button; Esc cancels, Backspace clears; there's also Reset to defaults). World prompts show the current binding. Gamepad buttons became rebindable after the third M3 playtest. | ✅ |
| Pause menu needs work and organisation; need to be able to exit | New `PauseMenu`: a header with floor, level and play time, plus a sidebar (Resume, Controls, Bestiary, Notebook, Settings, New Season, Quit to Title, **Exit Game**). Works with mouse, keyboard and gamepad. Destructive entries need a second press. **Settings** holds the admin fog mode and vision radius. The old R/T shortcuts are gone. | ✅ |
| Will need a mana system for spells and a stat system for progression and levelling | Planned into M3 (see below): a **resource** framework (mana first) and **attributes** (STR/DEX/INT-style) that classes, races, items and level-ups feed. | ✅ M3 (Might/Agility/Intellect/Vitality/Charisma; mana pool) |

---

## M3 — Builds (detailed plan)

**Status: done (2026-12-03).** `dev.gd -- ci` passes: 109 unit tests (after the Skill Tree tab) and all six bot smoke suites (floor, floors3,
coop, arena, season, classes). The new `classes` suite runs three bots as Fighter, Pyromancer and Hunter for two
floors and requires skill casts. In `floors3` the bot is classed by the Casting Call on floor 2 and picks up items.
`dev.gd -- balance 5` prints the BalanceSim table: seconds-to-kill stays roughly flat across depth (levels and
items keep pace with enemy scaling), and kit DPS ranks Fighter > Hunter ≈ Pyromancer > unclassed contestant.

| Piece | As built |
|---|---|
| Attributes | `Attributes`: Might, Agility, Intellect, Vitality, Charisma (baseline 10). The skill's scaling attribute adds +4% damage per point; AGI +0.5% crit and +2% attack speed; INT +5 mana and +0.1 mana/s; VIT +6 HP; CHA −2% prices (cap 30%) and +3% gold find. Race spread + class bonus + class growth per level + points from cards. |
| Mana | `ResourcePool` (max, regen, spend, refund); mana bar in the player panel; refills on a new floor, on level-up and on respawn; mana potion in the shop (T / R3). |
| Skills | `SkillDefinition` data (16 skills) with a `delivery` (projectile, lob, nova, zone, trap, strike, dash, buff, melee_combo, remote_view, remote_charge), scaling attribute, cost/cooldown, status effects (burn, slow, root, stun) and rank **breakpoints** that merge new params (e.g. fireball splits, volley adds arrows). `SkillCaster` builds nodes from `entities/skills/`. 4 skill slots plus a class basic attack. |
| Races | Human (+1 offer card), Hill Dwarf (+armor, +HP, −AGI), Goblin (+gold find, shop discount, −VIT). Picked on the title screen. |
| Classes | Fighter (longsword; Cleave, Dramatic Entrance, War Cry), Pyromancer (fire bolt; Fireball, Flame Nova, Fire Wall), Hunter (shortbow with draw; Volley, Bear Trap). Unclassed contestant: folding chair only (the grenade was its kit until the M3 playtest). Each class equips its own starting weapon. Generic: Grenade, Remote Charge, Remote Viewing, Hydration Break. |
| Casting Call | `OrgDefinition.casting_call_floor` (Velocorp: 2). On arrival each human gets a non-closable class picker (one at a time); bots take their preferred class. Saved with the run. |
| Level-up offers | Banked picks; L / L3 opens a `CardPicker` with 3 cards (Human: 4): new skill, skill rank, or a perk (`Perks`); since the fourth playtest each level also banks 2 attribute points, spent on attribute cards after the pick (attribute cards used to be in the offer). Slows time to 15% in single player (paused before the M3 playtest); locks only that player's input in co-op. |
| Items and loot | 29 bases (each weapon base has an **attack speed**, ×0.7–×1.25), 16 affixes, rarities Common–Legendary (0–5 affixes), 7 equipment slots, a 12-slot bag, smart loot (40% weighting toward your class), class weapon affinity (+10% damage). Drops from enemies, elites, bosses, chests and crates. System AI names, a description per base and a per-item System AI **appraisal** quote, signed by a System AI department. **Special ammo** for bows (4 types, limited rounds; X cycles). |
| Inventory and Character pages | Pause menu → Inventory (I / K): equipment, bag grid, item details with a vs-worn comparison, wear / take off / sell (50% away from the Concierge). Character: attributes, derived stats, skills with ranks and **Up / Down / Remove** editing, a **skill book** of known but unslotted skills, perks, a gear summary. "Next contestant" cycles players. **Field Guide** (B): Skills, Skill Tree (discovered on the first level-up), Armory and Bestiary tabs. |
| Validators | Races, classes, skills (per-delivery params, breakpoint ranks), items (incl. attack speed range) and affixes (known stats), ammo, org `casting_call_floor`. |
| BalanceSim | Pure-logic DPS/EHP estimate per class kit vs. each enemy and depth; `dev.gd -- balance N`. |
| Tooling | `--race`, `--class=a,b,c`, `--items=N`, `--ranks=N`, `--ammo=N`, `--perf=N`, `--title`, `--open=inventory|character|controls|guide|guide_tree|guide_armory|guide_bestiary|shop|shop_gear|shop_sell|level_up` (menu screenshots; screenshots now work while paused). |

Decisions and deviations:
- **Species on the title screen, class at the Casting Call**: all three classes are offered (no rolled offer yet).
- **The level-up picker slows time** (15%) in single player since the M3 playtest; it paused before. Picks still bank, so it's never forced.
- **Weapons are stat sticks** (implicit mods + affixes + affinity); the class decides the basic attack. Weapon upgrade tiers wait for M8.
- **Selling works anywhere** from the Inventory page at 50% (the System AI takes a cut); the Concierge pays full value. A vendor-only rule can come with M5 stores.
- **Bug fixed**: `gold_find` was never applied to gold pickups; it is now, so Goblins and Charisma actually pay.

M3 exit-review playtest questions (refreshed after the first playtest):
1. Difficulty and economy after the rebalance: still too easy, or now too grindy? Is there enough worth buying?
2. Does mana now run out in long fights, and is that fun or annoying?
3. Does the 15% slow time on level-up feel good, or should it pause after all?
4. Are the Inventory page and the three-tab Concierge clear to use (mouse and gamepad)?
5. Is the new title screen clear? (Its art comes in M6.)
6. Fighter and Hunter: does either feel weak or boring next to the Pyromancer? Is floor 2 right for the Casting Call?
7. Gamepad layout (X attack, RB/Y/LB/RT skills, A dodge, LT sneak, L3 level-up): comfortable?

### First M3 playtest (2026-12-03, Pyromancer only)

| Feedback | Response | Status |
|---|---|---|
| Don't start with both melee and the grenade: melee only, grenade findable | The unclassed contestant starts with an empty skill bar and a **folding chair**. The grenade is a generic skill: it comes from level-up cards or a shop **license**. `ClassDefinition.starting_skill` can now be empty. | ✅ |
| Different classes should have different starting weapons | New `ClassDefinition.starting_weapon`. The Casting Call equips a basic copy (Fighter: Rusty Longsword, Hunter: Hobby Bow, Pyromancer: Mop Staff) and the old weapon goes to the bag. The validator checks the weapon is in the class's families. The folding chair is a kit-only base (`ItemBaseDefinition.drops = false`). | ✅ |
| Weapons should look different and have different attack patterns and animations | Interim: the drawn weapon follows the equipped item with a per-weapon swing arc. 2026-12-06 weapon review: every weapon base has its own drawing (katana, sledgehammer, tire iron, selfie stick, compound bow and crossbow added), eased swings with anticipation and overshoot, a blade-trailing smear (replaces the fixed crescent), a real 360° Longsword spin, rest poses, staff thrust on casts, skill poses (War Cry shout ring), finisher hero pose and ring blasts, thicker arrows with a streak. Real sprites and per-family attack patterns are still **M6** (see scope notes). | ⏳ M6 |
| Start screen is confusing; plan to make it beautiful | Rebuilt: a mouse-friendly menu (Continue, New Season with a confirm before it replaces a save, Species picker, Quit), an info panel explaining the highlighted entry, and an animated "ON AIR" studio backdrop. Key art, logo and music are planned for **M6**. | ✅ (art M6) |
| Auto-doors are good; think about manual doors later | Added to the backlog: manual (interact) doors with lock/bar/peek states, for stealth and campaign series (M8). | 📋 M8 |
| How to change loadout isn't obvious; equipment and inventory UI must be functional | New **Inventory** page (I / K; first in the pause menu): an equipment column, a 4×3 bag grid (a **+** marks likely upgrades), and a detail box with stats, a green/red **vs worn** comparison and Wear / Take off / Sell buttons. Double-click wears or takes off. Works with keyboard and gamepad. The Character page now only summarises gear. | ✅ |
| Pause screen and HUD overlap | A dark backdrop covers the game while paused; HUD panels, toasts and the minimap hide behind the pause menu and the shop. | ✅ |
| Pyromancer took a big FPS hit | Profiled: wall-silhouette occlusion checks ran every physics frame for every actor (~200 ms/s) and the fog texture re-uploaded every frame. Occlusion now rechecks every 3rd frame, only for moved and visible actors; fog fades at 30 Hz; gold drops as up to 4 stacks instead of one node per coin. Depth 3, Pyromancer rank 5: ~55 → ~85 FPS uncapped. `--perf=N` prints frame stats. | ✅ |
| Concierge should buy as well as sell; more to buy (weapons, armour) | The shop is now three tabs: **Services** (potions, patch-up, extension, insurance plus skill **licenses** for generic skills), **Gear** (6 rolled items per floor, 2 of them weapons, every other one Uncommon+, with a vs-worn comparison) and **Sell** (the inventory panel; the Concierge pays full value, remote selling from the pause menu pays 50%). Mouse, keyboard and gamepad. | ✅ |
| Too easy; too much gold, not enough to buy; XP too fast; class progression too strong | Velocorp loot ×1.5 → ×1.15 and XP ×1.25 → ×1.0; enemy HP ×1.1 → ×1.25, damage ×1.0 → ×1.2, per-depth scaling +15%/+8% → +20%/+10%. Level curve 22 × 1.45ⁿ → 30 × 1.5ⁿ; +8 → +6 HP and +4% → +3% damage per level. Class growth trimmed (e.g. Pyromancer INT 0.9 → 0.7/level). Chests 14–22 → 10–16 coins. Gear costs 4× its sell value. Bench bot: levels 4–8 → 3–6 over the season; gold earned −35%; it now needs potions on floors 3–5. | ✅ (more tuning after playtest) |
| Mana never drains; the cooldown is the limit | Base regen 2.0 → 1.5/s, Pyromancer +0.5 → +0.25, INT +0.1 → +0.08/s per point. Costs up: fireball 12 → 15 (cooldown 1.2 → 1.0 s), flame nova 25 → 30, fire wall 28 → 32, cleave 10 → 12, volley 12 → 14. Fire bolt stays free. | ✅ |
| Remote Viewing casts on release of R; also allow left click | Every aimed skill (Remote Viewing, grenade, fire wall, bear trap, Remote Charge) now fires on release **or** on the attack button while aiming. The click doesn't also swing the weapon. | ✅ |
| Clicking Sell jumps to the top of the Character page | Pages that rebuild in place keep their scroll position. | ✅ |
| Slow time for level-up | The level-up picker now runs the game at 15% speed in single player (your character holds still) instead of pausing. The Casting Call still pauses. | ✅ |
| 12 bag slots are fine | Kept. | ✅ |

Bench after the pass (`dev.gd -- bench 3`, Fighter bot, 3/3 seasons won):

| Floor | Avg time | Avg damage taken | Level at exit (before → after) | Gold earned so far (before → after) |
|---|---|---|---|---|
| 1 | 75 s | 47 | 4 → 3.0 | — → 30 |
| 2 | 67 s | 36 | 5 → 4.0 | — → 66 |
| 3 | 80 s | 66 | 6 → 5.0 | — → 113 |
| 4 | 109 s | 56 | 7 → 5.3 | — → 162 |
| 5 | 143 s | 183 | 8 → 6.0 | ~363 → 243 |

The bot rushes floors, so a human earns more gold and XP than this. `ci` (109 unit tests after the Skill Tree tab, six smoke suites) passes.

Known leftovers (small, tracked here rather than in a milestone):
- Shop gear stock re-rolls when a Green Room save is reloaded (a minor reroll exploit; fix with the M5 profile save).
- Only the Pyromancer has been playtested since the rebalance; Fighter and Hunter tuning waits on the next playtest.
- Manual doors (M8) and weapon art and attack patterns (M6) are scheduled, not built.

### Second M3 playtest (2026-12-04)

| Feedback | Response | Status |
|---|---|---|
| Pause screen better; ultimately beautiful | Reorganised: the old Bestiary entry became a three-tab **Field Guide** (B), and the Character page gained skill editing. Visual art for the pause screen is scheduled with the M6 art pass. | ✅ (art M6) |
| Attack speed should be a weapon parameter | `ItemBaseDefinition.attack_speed` (0.5–1.6, validated; 1.0 for non-weapons), copied onto each `Item` and saved. Basic attack speed = weapon speed × the ATTACK_SPEED stat (AGI); the Hunter's bow draw scales with it too. Item details show "Speed x0.70 (Sluggish)" … "(Frantic)". BalanceSim uses it. | ✅ |
| Special ammo for ranged weapons, limited in number | `AmmoDefinition` data (`data/ammo`): Flaming Arrows (burn), Bodkin Points (×1.25, pierce 2), Glue-Tipped Arrows (slow), Party-Popper Arrows (small loud explosion). Applies to bow basic attacks (tap and drawn shots); plain arrows stay unlimited. **X** cycles the loaded type; the HUD shows it and the count; the Inventory page has a quiver row. Sources: Concierge Services (bundles), chests (35%) and enemies (6%, half bundles), only while someone uses a bow. Saved with the build. | ✅ |
| Inventory mapped to a body shape | Deferred to the art pass: a paper-doll equipment layout replaces the equipment column in **M6**. | 📋 M6 |
| Armory / skill book / bestiary, one menu with 3 pages; see skill info after equipping | **Field Guide** with **Skills** (every known skill with description, your actual damage and cooldown, scaling, noise, rank summary, where it's slotted; unlearned class and generic skills dimmed), **Armory** (every item base and ammo type you've found, persistent in FieldNotes, with family, speed, implicits and description) and **Bestiary**. | ✅ |
| Must see where a bear trap is and when a mob is stuck in a debuff | Traps and Remote Charges now draw above the floor (they were hidden under the tiles) with a faint rotating **owner ring** above the fog; a sprung trap stays shut for its root time. Enemies show **status visuals** (shackles for root, falling chevrons for slow, flames for burn) and **status pips** above the health bar that drain, even when the bar is hidden. Ground zones (fire wall, burning ground) render on the floor-decal layer. | ✅ |
| All attacks visible to the player even if mobs can't see them | As above: player-owned objects are never drawn under the floor and carry the owner ring. | ✅ |
| Swap skill ordering; remove/de-equip skills | Character page: Up / Down / Remove per slot and Equip from the skill book. Learning a skill with full slots no longer blocks: it goes to the skill book (level-up cards and licenses keep offering skills). | ✅ |
| A nearby mob dying should make others investigate, even after a silent kill | On death, unaware enemies within 160 px that can see the spot (or are within 48 px through a wall) go and **search the death point**. Bow kills are quiet but not invisible. | ✅ |
| Corpses (for future necromancy) | Enemies leave a **corpse** (group `corpses`) on the floor-decal layer with their id, damage type of the killing blow and size; the splat is tinted by damage type. Capped at 60 per floor. No gameplay yet; necromancy and ghoul generators use them later. | ✅ (gameplay M4/M8) |
| Sarcastic, funny item text | 12 new item bases (Bootleg Katana, Tire Iron, Sledgehammer, Selfie-Stick Staff, Compound Bow, Repo-Man Crossbow, Cardboard Armor, Bike Helmet, Socks With Sandals, Rubber Dish Gloves, Participation Medal, Class Ring) with System AI descriptions, plus a per-item **appraisal** quip by rarity. | ✅ |

### Third M3 playtest (2026-12-05, controller focus)

| Feedback | Response | Status |
|---|---|---|
| Can see inside hidden rooms before they are opened | Hidden-room cells are **sealed** in the fog (`VisionGrid.set_sealed`) and stay unseen until a secret wall next to them opens (`FogOfWar.unseal_near`). Fog OFF (admin) still shows everything. | ✅ |
| Walls to secret areas no longer break | Cover rays were hitting the wall's own collider, so every hit counted as blocked. Targets that are also cover expose `cover_exclusions()` and `Hitbox` skips them. | ✅ |
| Controller has no default pause; needs better default mappings | **START** pauses (and resumes) on your own pad; a full default layout: X attack, RB / Y / LB / RT skills, A dodge, LT sneak, B interact, D-pad potions / level-up / ammo, View character, R3 Field Guide, L3 map. D-pad is no longer movement. | ✅ |
| Change controller button mappings | The Controls page has two pad columns per action; select a slot and press a button or trigger. Saved to `user://keybinds.cfg`. START and Guide are reserved. | ✅ |
| Fully control the interface from a controller | Pad A / B are added to `ui_accept` / `ui_cancel`; every menu is focus-navigable. B steps back (page → sidebar → resume; Buy → row → close shop). | ✅ |
| Support for all Steam Deck buttons | Every SDL button can be bound, including the four back paddles (R4 / L4 / R5 / L5, defaulting to dodge / sneak / potions), the touchpad (map) and both triggers. | ✅ |
| Pause menu scroll should follow the selection | `follow_focus` on the page scroll; the right stick scrolls long text pages. | ✅ |
| Options from the start menu, especially controller config | Title **Options** opens the same Controls panel (without admin rows). | ✅ |
| A doesn't select / buy in the shop | A on a stock row buys; on a Gear row it jumps to **Buy** (A again buys, B goes back). | ✅ |
| START shouldn't start co-op on the pad already in use | START on the pad P1 is using pauses; only a second, unowned pad joins. | ✅ |
| Co-op camera framed the midpoint so neither player was visible; P2 should spawn near P1 | The camera **zooms out** (down to 0.5×) to keep all players in frame, and zooms back in as they regroup. A joiner spawns on the nearest open cell next to P1. | ✅ |
| Inventory menu hierarchy on gamepad | A on an item selects it and focuses its first action (Wear / Take off / Sell); A performs it; B lets go and returns to the item. Focus previews an item without selecting it. | ✅ |
| No good way to control range from a controller | **Right-stick tilt sets range** for aimed skills (a nudge is short, full tilt is maximum); the range holds briefly while the stick springs back, so releasing a charged throw keeps it. | ✅ |
| Inventory / shop windows resize as text length changes | Item details and shop lists live in **fixed-size scroll viewports**; actions sit in their own row. | ✅ |

### Fourth M3 playtest (2026-12-06, builds and classes)

| Feedback | Response | Status |
|---|---|---|
| The class shouldn't lock the attack type: a Fighter with a bow shoots arrows; classes give bonuses; maybe only the Ranger charges shots | **The weapon picks the attack** (`ItemBaseDefinition.basic_attack`: chairs slam, swords slash, hammers bludgeon, staves zap, bows and crossbows shoot, no weapon = fists). A class adds **signature attacks** for its families (`ClassDefinition.signature_attacks`): Fighter sword → Longsword (rank-3 spin), Pyromancer staff → Fire Bolt, Hunter bow → Shortbow, the **only draw-and-charge shot**. Plus the existing +10% weapon-affinity damage. One shared **weapon training** rank applies to every weapon attack, so swapping weapons never loses progress. | ✅ |
| New level gives both a skill and stat points, Diablo 2 style | Each level banks **one card pick** (new skill / rank / perk) **and 2 attribute points**. The level-up picker shows the cards first, then five attribute cards (each pick spends a point; the class main attribute is highlighted); the Character page has +MIG/+AGI/... buttons too. Attribute cards left the offer pool, and class growth per level was roughly halved to pay for the points. | ✅ |
| Class progression tree as well as general skills; classify skills by type | Skills have a **category** (Weapon attack, Combat, Magic, Ranged, Utility, Movement) and optional **requirements** (`requires` + `requires_rank`): Cleave → Dramatic Entrance → War Cry; Fireball → Flame Nova → Fire Wall; Volley → Bear Trap (rank 2 until the seventh playtest). Cards only offer skills whose requirement is met. The Field Guide groups skills into known, the class tree and general skills, with category and requirement. | ✅ (text Skill Tree tab added 2026-12-10; a graphical tree is M6 UI) |
| A roll pressed mid-attack should queue | The dodge press is **buffered for 0.4 s** and goes off the moment it can (after the swing's active frames, after a cast, or when the cooldown ends). | ✅ |
| Roll / dodge / dash should be a skill, upgradable by class | The dodge is a **movement skill** chosen by the class (`dodge_skill`) and ranked by level-up cards: **Dodge Roll** (unclassed; r3 shorter cooldown, r5 longer i-frames), **Shoulder Check** (Fighter: hits and knocks back what you roll through; r3 roots, r5 harder and more often), **Blink** (Pyromancer: silent short teleport; r3 further, r5 fiery arrival blast), **Tumble** (Hunter: r3 the next shot is fully drawn, r5 more often). | ✅ |
| Skill tree vs Vampire Survivors-style progression by season type; pets and minions; Naruto-like and Super Saiyan classes; show-runners satirising media; quests; hype meter + finisher; cruder subclasses (low blow, Street Farter) | Planned: see design §4 "Progression by series format", "Minions and pets", "Class concepts backlog", §3 "What each show-runner satirises", §6 "Hype and finishers" and §8 "Quests". Indexed in the idea backlog below. | 📝 planned |

### Fifth M3 playtest (2026-12-07, feel and balance)

| Feedback | Response | Status |
|---|---|---|
| Default Roll cooldown should be 2x | Dodge Roll cooldown 0.6 s → **1.2 s** (rank 3 still takes 20% off). | ✅ |
| The shop view still changes size slightly when the scrollbar appears | Scroll viewports (shop list and details, inventory details, pause pages, title lists) **reserve the scrollbar's space** (SCROLL_MODE_RESERVE), so content width never changes. | ✅ |
| Still a little easy, and levelling a little fast | XP curve 30 → **36** XP to level 2, growth ×1.5 → **×1.55**. Velocorp enemies: health ×1.25 → **×1.3** (+25% per depth, was +20%), damage ×1.2 → **×1.25** (+12% per depth, was +10%). | ✅ (re-check in play) |
| Weapon text should say what the weapon does | Item details start with the attack: "Attack: Bow Shot (ranged shot).", or with your class's version: "Attack: Shortbow (ranged shot, hold to draw) (Hunter signature).". The Armory lists each weapon's attack too. | ✅ |
| Other attacks should queue like the roll, not ignore input | **Skill presses are buffered for 0.4 s** like the dodge: pressed mid-swing, mid-roll, mid-cast or in the last moments of a cooldown, the skill goes off as soon as it can (and can cut a swing's recovery short). Only a press that can't happen in time (a long cooldown, no mana) complains. The attack buffer grew from 0.2 to 0.35 s, so a tap between shots or during a cast still fires. | ✅ |
| Grenade rank-3 split should have its own animation and timing | The three **bomblets hop out** of the first blast on their own short arcs (blinking fuses, landing markers) and go off **0.4 / 0.5 / 0.6 s later**, each with half the damage and a smaller blast. | ✅ |
| Non-hunters shouldn't charge: anything above a basic weapon attack is earned or class-specific | Already true for weapons (only the Hunter's Shortbow signature draws); now **enforced by the data validator**: a weapon base's own `basic_attack` must be plain (no charge_time, no breakpoints). Charging and rank breakpoints live only in class signatures and earned skills (e.g. the grenade's longer throw when held). | ✅ |

### Sixth M3 playtest (2026-12-08, options, mana, enemy levels)

| Feedback | Response | Status |
|---|---|---|
| Start screen options: Sound, Video, Controls tabs | Title **Options** now has three tabs (Q / E or LB / RB to switch). **Sound**: master, music and effects volume, mute (stored and applied to audio buses; the game has no sounds yet). **Video**: window mode (fullscreen / borderless / windowed), VSync, pixel-perfect scaling, screen shake (0–150%), hit-stop. **Controls**: the rebinding grid. Saved to `user://settings.cfg`; Sound and Video also sit on the pause menu's Settings page. | ✅ |
| Strike timer too long | Velocorp's strike timer is 360 s + 20 s per depth (was 480 + 30), so about **5 minutes on floor 1** after the ×0.85 rush multiplier (was about 6 m 50 s). | ✅ (re-check in play) |
| Mana regen a little overpowered; the Pyromancer's main attack should use some mana | Base regen 1.5 → **1.0** mana/s, Intellect +0.08 → **+0.05** per point. **Fire Bolt costs 1 mana** a shot; with an empty pool the staff falls back to its plain Staff Zap, so you're never disarmed. The validator allows a mana cost only on non-bow projectile signatures, and the balance sim weights Fire Bolt by the share of shots regen can pay for. | ✅ |
| Enemy levelling: each mob type has a single set of stats | Every pack rolls a **level** around the floor's depth (depth −1 / ±0 / ±0 / +1, minimum 1, deterministic per seed). The org's difficulty ramp scales health and damage by that level, the name tag reads "Lv 4 Unpaid Intern" (orange above the floor, grey below), and XP is ±25% per level of difference. Bosses (and their summons) use the floor's level. | ✅ |
| Start with 0 bailouts; bailouts should cost more | Velocorp gives **0** Sponsor Bailouts. Bailout insurance in the Green Room costs **120 + 25 per depth** (was 60 + 10); you can hold at most 2. (The floor smoke suite now runs seed 43 with `--bailouts=2`, a new dev option: the unclassed bot sometimes loses a floor-1 fight and used to spend the old free bailout.) | ✅ |

### Seventh M3 playtest (2026-12-09, ammo, item text, shop)

| Feedback | Response | Status |
|---|---|---|
| Need to be able to inspect special ammo | Hover or focus a quiver button (inventory page) to see the ammo's name in its colour, how many rounds you hold, whether it's loaded, its effect line and the System AI's description. Click / A still loads it. The quiver now wraps instead of widening the panel. | ✅ |
| Enemy level should show in the large health bar | The target frame reads "LV 4 Unpaid Intern" (level coloured by the gap, like the name tag), and the boss bar title is prefixed "LV N". | ✅ |
| Smaller inventory text, tighter line spacing | Item detail text is one size smaller (name 8, header 6, stats 7, flavour 6) with line spacing 0, in the inventory and the Concierge. | ✅ |
| Quote on its own line, with an author | Item text is now: attack, speed and description; the appraisal quote on its own line; then "- The System AI, <department>" (Loss Prevention, Office of Mild Regret, ...), stable per item. | ✅ |
| Concierge view box still resizes when hovering items | Cause: the Buy row's unclipped item name (and unwrapped detail labels) set the panel's minimum width. Names are now clipped, and all detail text wraps at a fixed width. Checked by stepping through every Gear and Sell row: the panel stays 456 px wide. | ✅ |
| Spike trap skill doesn't seem to spawn | Floor spike traps still spawn (about 2.6 per floor at depth 1, rising to about 20 at depth 4). The Hunter's **Bear Trap** skill needed Volley **rank 2** before it was offered; it now needs only Volley (rank 1), which the Hunter starts with. | ✅ |
| Need a skill tree to see where everything becomes available (fine as a notebook page, hidden until discovered) | New **Skill Tree** tab in the Field Guide (`SkillTree` lays it out, pure and tested). It unlocks on your first level-up, with a Notebook entry "The Skill Org Chart". It lists your class first, then the general skills, then every other class. Each class shows its source (Casting Call floor), weapon signatures, dodge, starting skill and unlock chain, with indented children and "needs X rank N". Rows show your status (yours at rank N / available now on cards or as a license / locked) and every rank breakpoint. A skill stays ??? until you've held it, been offered it on a level-up card, seen it at the Casting Call or seen its license (`FieldNotes.skills`, persistent). `--open=guide_tree` unlocks it for screenshots. | ✅ (graphical tree M6) |
| Fire arrow animation doesn't seem to be there | Ammo has a new `trail` look: Flaming Arrows get a flickering flame head and an ember trail, Glue-Tipped drip green, Bodkin Points leave a silver streak, Party-Poppers trail confetti. | ✅ (check in play) |

## M4 — The Show (detailed plan)

**Status: done (2026-12-10).** `dev.gd -- ci` passes: 125 unit tests (including the new `test_show.gd`) and all seven
bot smoke suites. The new `gravemark` suite runs a Hunter bot for 3 dark floors. The smoke result line now also prints
`show=ghouls/allies/boxes/finishers` counters, so the M4 systems can be seen working at runtime.

| Piece | As built |
|---|---|
| Orgs | Second org **Gravemark Pictures** (prestige drama, show-runner "Auteur Viktor Gravemark"): 6 floors, darkness 0.6, elite chance 50%, fewer and tougher enemies (budget ×0.8, HP ×1.4, damage ×1.2), XP ×1.2, longer strike timer. Velocorp stays the fast, loot-heavy default. Picked on the title screen (Show row) or with `--org=velocorp\|gravemark`. |
| Darkness | `LightMap` (`systems/vision`): per-tile light from the org's darkness, room lamps and the Green Room. Dark tiles shrink the vision radius of players **and** enemies, so dark rooms allow stealth. Lamps are drawn props with a warm glow; the screen gets a darkness overlay. |
| Pack behaviours | Some packs get an elite **leader** ("..., Team Lead", crown marker, +30% damage; pack mates get a gold ring) with an **aura** (+20% damage, +15% speed for members within 110 px). **Morale v0**: when a pack of 3+ loses 60% of its members, or its leader, survivors may **flee** for 3 s (never bosses or elites). Killing a fleeing enemy is worth extra hype. |
| Ghouls | **Inhuman Resources Rep** (`Generator`, a slow ranged enemy in Sewers packs from depth 2): every 4.5 s it raises the nearest corpse it can see within 160 px (max 4 ghouls), with a beam telegraph. Fire and blast deaths rise as fast, fragile **Crispy Rehires**; everything else as slow **Rehired Interns**. Ghouls are always aggressive, give 1 XP and drop no gold or items. |
| Hype meter | `HypeMeter` per player, 0–100: kills, low-HP kills, crits, ambushes, trap kills, leader and fleeing kills, close dodges, secrets and bosses add hype; quick kill streaks add a bonus. After a 3 s grace it decays to a floor of 10. Five tiers: Background Noise, Mildly Trending, Water-Cooler Talk, Must-See TV, VIRAL. HUD bar under the player panel. |
| Finisher | At VIRAL the HUD reads FINISHER [H] (pad L3). The finisher spends all hype on a 120 px blast that scales with level, with a title card ("SEASON FINALE!"). A finisher that kills 5+ awards a Silver box. Bots use it too. |
| Voices and barks | `BarkBook` loads `data/barks/*.json` (System AI, Velocorp, Gravemark): each bark has an event, cooldown, spice level and lines. The `Announcer` routes System AI text to its usual toast, and show-runner lines to a red **ON AIR** banner with the speaker's name and org. Bark files are checked by a validator. **Commentary** setting (Options → Sound): Mild (family hour) / Snarky / Uncensored (crude). |
| Loot boxes | `LootBox`: 5 tiers (Bronze Participation Box → Legendary). Sources: Bronze for one-off and career achievements, Gold for a boss kill, Silver for a big finisher, patron favour tiers (tier N → up to Platinum). At Must-See hype (75+) the award is upgraded one tier; Legendary only comes from that upgrade. Boxes bank on the player and open in the Green Room (**Loot Boxes** tab) with a reveal animation (press again to skip): gold, potions, items and sometimes ammo. |
| Patrons | `PatronDefinition` with likes, dislikes, favour thresholds (20/50/100 since the Dec 7 night playtest) and a power per tier. **Chef Grimtooth** likes fire, blast, trap, boss kills and finishers, hates potions; powers: damage, max HP, damage. **The Algorithm** likes ambushes, crits, sneak, leader and fleeing kills and finishers, hates bailouts and Guild Hall training ("tutorial content", since 2026-12-07; it used to be the Green Room); powers: crit, attack speed, cooldown recovery. Sign one (free) in the Green Room **Sponsors** tab; favour toasts show on the HUD. Validated. |
| Ally | First ally AI: the Hunter's **Trash Panda Handler** skill (needs Bear Trap) summons a raccoon for 14 s that stays leashed to you, bites visible enemies near you, and credits kills to its owner. Rank 3: two raccoons; rank 5: 20 s. Allies can't be targeted or killed in v0. |
| Achievements | 8 new run tiers (leader kills, panics caused, ghoul kills, boxes, finishers, dark floors), 3 career tiers and 6 one-offs (Viral, Ratings Bonanza, Legendary Unboxing, Brand Deal, Brand Ambassador, No Lights No Problem). |
| Tooling | `--org=`, `--open=shop_boxes\|shop_sponsors\|shop_unbox` (adds 3 boxes and hype), `dev.gd -- smoke gravemark`. |

Decisions and deviations:
- **Only one-off and career achievements award boxes.** A box for every run tier was far too much gold. A bot season now earns about 8 boxes (achievements, Gone Viral, the boss, Renewed).
- **Show-runners only talk about the show** (ratings, sponsors, production notes); the System AI keeps world, item and skill text.
- **Allies are untargeted and immortal** in v0; enemy targeting of allies comes with M8 pets and minions.
- **Ghouls give no loot**, so a generator can't be farmed.
- **Hype was toned down after the bot screenshots**: a floor-1 bot hit VIRAL in about 35 s (kill +2, streak bonus +1).
- Deferred: ~50 total achievements (now ~45), boxes upgradable by Fame (M5), more patrons (M8), finisher animation and feel (M6).

M4 exit-review playtest questions:
1. Hype: does it build and decay at a good pace? Is reaching VIRAL rare enough to feel special?
2. Is the finisher satisfying? Is H / L3 a good binding?
3. Loot boxes: too many or too few? Is the reveal fun, and are the contents worth it?
4. Are the two patrons understandable (what they like, what favour does)? Does signing one change how you play?
5. Gravemark: is the darkness too dark, or about right? Is stealth in dark rooms noticeable?
6. Are ghouls and the Inhuman Resources Rep readable? Do you kill the Rep first?
7. Do pack leaders and fleeing enemies read clearly?
8. Hunter: is the Trash Panda useful or just cute?
9. Is the ON AIR banner well placed, and is the Commentary level right (Mild / Snarky / Uncensored)?

### First M4 playtest (2026-12-11, crashes and readability)

| Feedback | Response |
|---|---|
| ON AIR sign is obtrusive | Now a small, semi-transparent lower-third chyron (bottom centre, 190 px, 3.5 s, show-runner name only). Toasts wrap at a fixed width. |
| Gravemark light change is unclear (light/dark vs fog) | Darkness is its own channel: dark tiles get a cool indigo wash, while unexplored/out-of-sight stays black fog. The vision radius eases between lit and dark instead of snapping. The player panel shows LIT / DIM / DARK, and the System AI's dark-floor line explains it. |
| Opening a Bronze Participation Box crashed (`_fill_box_rows` / `_open_box`) | The row was freed while its own `pressed` signal was still emitting. All UI rebuilds now use `UiUtil.clear` (detach now, free at end of frame), and deferred focus uses `UiUtil.focus_later`. |
| Gravemark FPS hit / less smooth | Found a fog leak affecting both orgs: fades compared a float32 alpha to a float64 goal, so cells never settled and the fog texture re-uploaded 30×/s forever. Fixed (`FogOfWar.fade_done`); darkness now costs ~0.5 ms a frame. |
| Crash: typed `Array[EnemyBase]` at `generator.gd:64` | Ghouls that had been freed broke a typed `filter`. They're now kept in an untyped list pruned by `live_ghouls()`. |
| Too many bugs: review test coverage | New **scenario** checks (`dev.gd -- scenario`, also in `ci`) drive the real game and press real buttons: `menus` (every pause/inventory/shop/guide button, opening and skipping loot boxes, the level-up picker), `show` (Gravemark: hype, finisher, ghoul generator incl. replacing freed ghouls) and `title` (every title and Options button, New Season, Casting Call). New unit tests cover the ghoul pruning and the fog fade. Scenarios redirect saves, settings and controls to `user://scenario_*` files. |

### Second M4 playtest (2026-12-12, readability, sets and stealth)

| Feedback | Response |
|---|---|
| Bottom-left text is obtrusive | Toasts are small boxed cards (dark, 72% opaque, coloured accent edge and title, 150 px wide), at most 3 at once, fading in. |
| Don't auto-switch to picked-up special arrows | Pickups and purchases no longer change the loaded ammo; the pickup text names the switch key (`+6 Fire Arrows [X]`). |
| Arrow count on the main HUD | A quiver row under the player panel: the switch key, then `Plain inf` and each held ammo type with its count; the loaded one is boxed in its colour. |
| Skill tree looks ugly | A real RPG tree (`SkillTreeView`): your kit on top, tiers I-III below, square icon nodes drawn by delivery, elbow connectors with arrows (gold = held, green = available, grey = locked), rank badges, tier bands. Pick your class, General or another class at the top; a detail pane shows the selected node. Works with mouse and pad. |
| Loot box hover text weirdly large | The shop's box rows used the default 16 px tooltip; their text now shows in the detail pane like every other row. |
| Gravemark feels like Velocorp; needs show-specific biomes, more than one per show | Orgs own an ordered list of **biomes** (`OrgDefinition.biomes`, floors split evenly): Velocorp = The Sewers → The Cubicle Farm; Gravemark = The Ossuary Set → Hollowmere Manor. Each set has its own palette, 12 rooms, four enemies and a boss (13 new enemies: Seasonal Temp, Reply-All Slinger, Middle Manager, VP of Synergy; Background Extra (Deceased), Candle-Lit Acolyte, Method Actor, Script Doctor, Ossuary Curator; Period-Accurate Footman, Grieving Governess, Brooding Heir, Lady Hollowmere). The System AI introduces each set. |
| Stealth has no incentive over hack and slash | Gravemark now pays for patience (`StealthRules`, org fields): an enemy that spots you raises an **alarm** (unaware enemies within 150 px that can see it come running, without passing it on); ambushes hit 3x in melee and **2x with every other attack** (bows, spells, grenades); **unseen kills** pay +75% XP and gold; reach the stairs spotted by at most 6 enemies and every contestant gets a Silver **Critics' Choice** box. The HUD shows `SPOTTED n/6`. Velocorp keeps the defaults. |
| Weapon skill-up seemed to stop after picking a class | It was only rare (one card in ~27 after the Casting Call). The level-up picker now always includes the weapon-training rank card until it is maxed. |
| Still too easy | Velocorp enemy health x1.5 (was 1.3), damage x1.4 (1.25), density x1.05 (0.9). Gravemark health x1.6 (1.4), damage x1.35 (1.2), density x0.9 (0.8), base XP x1.0 (1.2; unseen kills make up the rest). |

Questions for the next playtest:
1. Do the sets feel different enough with programmer-art palettes, or do they need unique props/hazards before M6?
2. Gravemark stealth: is the alarm radius fair, and is the Critics' Choice threshold (6 spotted) reachable without being tedious?
3. Difficulty: closer now, or still too easy? Which org?
4. Skill tree: is it readable on a pad, and does the detail pane say enough?

### Third M4 playtest (2026-12-13, quests and floor plans)

| Feedback | Response |
|---|---|
| Critics' Choice / show-runner quests should be visible in the pause screen / notebook | New pause page **The Show** (`ShowObjectives`): the show-runner, tagline, objective cards with live status (green on track, red blown, gold done) and the season's sets (floors, blurb once filmed). Each show now runs a floor quest: Gravemark **Critics' Choice** (Silver box), Velocorp **Express Delivery** (reach the stairs with half the strike timer left: Bronze box; `OrgDefinition.express_fraction`). Gravemark's card list also explains unseen kills, ambushes and alarms. Notebook entries: Critics' Choice, Express Delivery, Sets. Season counters: `critics_boxes`, `express_boxes`, `unseen_kills`. |
| Change the procedural generation per set, not just colours: open, closed, buildings, classic dungeon | `BiomeDefinition.layout_style`: **dungeon** (Sewers: rooms and corridors), **open_plan** (Cubicle Farm: one open floor, rows of partitions, walled meeting rooms entered through gaps), **caverns** (Ossuary Set: corridors and room edges eroded into organic caves, rock columns) and **manor** (Hollowmere Manor: rooms fill their space and share thick walls, joined by doorways; very closed). Green Room doors and hidden vaults work in every style; a test checks 120 seeds per style and that the styles measurably differ. |
| Small time gap on floor 2 before the class choice | The Casting Call opens on the first frame of the floor (it waited 0.8 s). |

Also fixed: loot could pop out into a wall or a cave column and become unreachable (it also stalled the smoke bot); the pop-out now stops at walls. Pause pages opened while the menu was already open didn't rebuild (the menus scenario had been pressing stale Inventory buttons on every page).

Questions for the next playtest:
1. Do the four floor plans feel like different places? Too open (office) or too boxy (manor)?
2. Is Express Delivery (half the timer) a fair Velocorp quest?
3. Is the Show page the right home for quests, or should the current quest also sit on the HUD for Velocorp?

### Fourth M4 playtest (2026-12-14, menus, controller and mob variety)

| Feedback | Response |
|---|---|
| Field Guide: can't back out of a page, unclear which page you're on; labels should stay on top with the text in its own viewport | Page tabs stay pinned at the top with the current page highlighted; the content scrolls in its own fixed viewport; B / Esc steps back out of a selected page to the tabs. |
| Notebook needs organisation | Entries are grouped into sections (The Set, Show Business, Technique) with headings; undiscovered entries stay hidden. |
| Switch HUD prompts between keyboard and controller; show what's on the d-pad | Video option **On-screen prompts**: Auto (follows the last device used, per player), Keyboard or Controller. Option **D-pad legend on the HUD**: a row under each player panel naming the four d-pad actions. Dev flag `--prompts=auto|keyboard|controller`. |
| Grenade aimer steering doesn't work on a controller | On a pad the target is a cursor that the right stick slides (it starts in front of you and is clamped to the skill's range) instead of the stick tilt setting the range. |
| Buying arrows jumps the selection to the top | The shop rebuilds the tab with focus kept on the same row, so you can buy another bundle or move on. |
| Arrow types don't display properly when you hold all of them | The quiver row lists every kind compactly, with the loaded kind boxed. |
| Gravemark description too large | The title screen's org description sits in a fixed scroll viewport. |
| Sneak quest is unrealistic | Critics' Choice is now **5 ambush attacks** on a floor (`OrgDefinition.critics_ambushes`; HUD shows AMBUSH n/N). New **Clean Exit**: leave a floor and collect half the XP of every resident that never noticed you (`clean_exit_xp`), shown live on The Show page. |
| After selling you're deselected | Focus stays on the same row, which is now the next item (or the first control if the list ran out). |
| Concierge panel changes size between tabs | One fixed-size panel for all tabs; content scrolls inside. |
| Unclear how much damage the primary attack does | The character sheet has a stats table, including the basic attack's damage, speed and type (`PlayerCharacter.basic_attack_report`). |
| Exits can be a door or a ladder | `BiomeDefinition.exit_styles`: stairs (hatch), ladder (manhole) or door (fire exit with an EXIT sign), picked per floor; prompts read DESCEND / CLIMB DOWN / GO THROUGH. |
| Manor before the ossuary | Gravemark films Hollowmere Manor first, then the Ossuary Set. |
| Field Guide needs a mob taxonomy and a page per mob | The bestiary groups mobs by family (workforce, management, wildlife, cast, crew, household, rehired) with a page each: stats, attack style, description. |
| Hype barely triggers outside bosses / offices | Slower decay (2/s after a 5 s grace), bigger gains (kills, sneak kills, ambushes, traps, close dodges), kill streaks, a multi-kill bonus (a second kill within 0.4 s) and a trickle from every hit. |
| Mobs need varied, show-themed attacks and animations, bosses included | Each mob's `attack_style` is now live. Melee: **lunge**, **double** (two lunges, re-aimed between them), **cleave** (plants and sweeps a wide circle in front), **slam** (ground-pound ring after a longer wind-up). Ranged: **lob**, **fan** (three straight shots), **bolt** (one fast shot down a lane marked during the wind-up), **puddle** (a lob that leaves a damaging pool). Bosses pick from their `boss_moves`: slam, charge, **cleave**, **barrage** (lobs scattered around you, markers shown in advance) and **line** (a marked lane, then a piercing shot), and shout each move in their show's voice ("PERFORMANCE REVIEW!", "FOR YOUR CONSIDERATION!"). Every new attack is telegraphed and gives the bots a danger zone; enemy pools are hazards. |
| Office biome a little open; furniture would help | Open-plan floors get desk clusters (two desks with monitors, sometimes a plant, water cooler or copier) in open space and unwalled rooms. Furniture blocks movement, can be smashed, almost never drops anything, and counts as a wall in the "nothing sealed off" floor check. Notebook: Office Furniture. |

Also fixed: data validation compiled the exit prop (and through it an autoload) inside tool scripts, which printed compile errors on every `dev.gd` run. Enemy pools are walked out of, not rolled out of: the bot used to burn its roll on every puddle and then eat the next intern lunge. Pools are softer (2.5 s, a tick every 0.6 s, a quarter of a glob's damage) and don't bite the instant they land. The `season` smoke suite now gets one bailout, like `floor`: the harder mobs and boss moves let the unclassed bot win about 4 seasons in 5 without one.

Tests: the `show` scenario now runs every mob's attack style and every boss move live (attack happens, danger zone published); unit tests cover boss move selection, shouts only for known moves, office furniture (offices furnished, nothing else) and furniture blocking in plan validation.

Questions for the next playtest:
1. Do the new mob attacks read clearly? Is any telegraph too short (double lunge, bolt) or too punishing (puddles, barrage)?
2. Is 5 ambushes the right Critics' Choice bar, and is Clean Exit XP worth sneaking for?
3. Does hype now build in ordinary fights without feeling free?
4. Pad aiming: does sliding the target with the right stick feel right, and is the speed OK?
5. Office furniture: enough to break up the space, or too cluttered for fights?

### Fifth M4 playtest (2026-12-15, readability, loot pace and difficulty)

| Feedback | Response |
|---|---|
| Adjustable text size and resolution in video settings | Video options **Text size** (80–150%, scales every menu and HUD label through `UiUtil.font_size`) and **Window size** (1280x720 up to 3840x2160, windowed mode; clamped to the screen and centred). Saved in `Settings`. |
| Long mob names run into the status on the big health bar | The status tag is placed first; the name gets the space left and shrinks, then trims with ".." (`UiUtil.fit_text`). |
| Species get their own starting weapons | `RaceDefinition.starting_weapon`: human **Folding Chair**, goblin **Hobby-Shop Shortbow**, hill dwarf **Claw Hammer**. Picking a class later swaps in the class weapon and keeps the species one in the bag. Validated. |
| New Throw Rock skill: noise that mobs investigate without revealing you | **Throw Rock** (general utility, cooldown 3 s, hold to throw further): the clack sends unaware mobs in earshot (through walls up close, else in sight) to search the spot without becoming aware of you. Lure radius 120, 165 at rank 3, 210 at rank 5 (plus range). The aim guide shows the lure ring. |
| Door exits should be on a wall, not in the middle of a floor | Door exits move to the nearest floor cell in the exit room that has a back wall behind it and open floor in front; the door is drawn on the wall face (on the y-sorted layer, skewed to the wall) with the mat on the floor. If no wall fits, the floor uses a hatch instead. |
| Too many bottom-left notices; fewer and longer | At most **2** notices on screen for **7 s**, the rest queue (up to 4); duplicates are skipped. Routine System AI chatter (alerts, traps, ambushes, waves, new bestiary and notebook entries, Common pick-ups) is an *aside*: at most one per 20 s, and dropped when the stack is busy. |
| Too many high-level items too early | Steeper rarity curve (70/22/6.5/1.3/0.2, shift 3 per depth); **Epic** is off on floor 1 and reaches full weight on floor 4, **Legendary** is off until floor 3 and full on floor 6 (boxes and bosses still guarantee their minimum). Rare+ on floors 1–3 is about 7–10% (was 14–18%). Default enemy item drop chance 4.5% (was 6%). |
| Show equipped items in the Concierge buy tab | Gear tab: with nothing picked, a **Currently worn** list (every slot); with an item picked, the worn item for that slot with its stats, then the comparison. |
| Gravemark lamp tops render below traps | Lamps are split: the light pool stays on the floor, the stand and bulb draw on the y-sorted world layer. |
| Still a little easy after floor 1 (keep floor 1) | Orgs get a **post-tutorial step**: +15% enemy health and +15% damage on floors 2 and up (`OrgDefinition.post_tutorial_health/_damage`). Floor 1, before the class pick, is unchanged, including its level-2 packs. |
| Office furniture too sparse | More clusters (90% of slots), half of them **pods** (a second, facing row of desks), and plants or coolers at partition ends: about 116 pieces per office floor (was about 65). Other sets' furniture comes later. |
| Sponsors feel irrelevant; already a lot of mechanics | **Shelved**: `Features.SPONSORS` is off, so the Concierge has no Sponsors tab and the Brand Deal achievement isn't listed. The code, data and the scenario coverage stay, ready to come back (see the backlog). Sponsor Bailouts are unaffected. |

Also fixed: enemies walked straight at you through crates and desks (props block their bodies but not the "can I just walk there" check), so a mob behind furniture could stall forever; they now path around props. The `show` scenario clears leftover enemies before each attack-style check (a crowd around the player body-blocked the slam test now and then).

Tests: unit tests for species weapons, door exits against a back wall, and the post-tutorial step; the `show` scenario throws a rock (a resident goes to search, unalerted). The furniture test now expects at least 80 pieces per office floor.

Questions for the next playtest:
1. Is the difficulty from floor 2 right now, or does it spike too hard?
2. Do drops feel more earned? Is a Rare on floor 1–2 now exciting rather than routine?
3. Notices: do 2 at a time for 7 s read well, or is something important missing?
4. Throw Rock: useful for setting up ambushes? Is the lure radius readable?
5. Offices: busier now; does fighting between desk pods feel good or cramped?

## M5 — Meta (as built, 2026-12-16)

### Status: implemented; awaiting its first playtest

### What was built
- **Profile save** (`systems/meta/profile.gd`, `user://profile.json`, versioned with `Profile.migrate`), separate from the
  run save. It absorbs the M1 `FieldNotes` (the bestiary, notebook and career achievements now live inside it; saving the
  notes saves the profile). On first launch an existing `field_notes.json` migrates into a **grandfathered** profile: every
  species and show stays unlocked, and the notes are kept. Perks still have to be bought, and Accounts Payable can revoke
  grandfathering for a clean start. Automated runs use an in-memory profile and never write.
- **Residuals** are paid at the end of every season, win or lose: 6 per floor, 1 per 6 kills, 3 per run achievement
  (up to 12), 1 per level and 30 for a win, times the show's pay rate (Gravemark ×1.35). The run summary shows the payout, the balance and the Fame change.
- **Fame** is derived, not banked: best floor per show, +3 per season won, +2 per retirement star and +1 per 4 career
  achievements (+5 for the Network Door). Titles: Background Extra, Recurring Guest (5), Fan Favourite (12), Household
  Name (25), Legend of Syndication (45).
- **Unlock pool** (`data/unlocks/*.tres`, `UnlockDefinition`: kind race / org / perk, cost, Fame needed). Goblin and Hill Dwarf
  cost R60 each; Gravemark costs R100 and needs 5 Fame. Perks: Signing Bonus (R80, 2 Fame, +40 starting gold), Green Room
  Loyalty Card (R150, 8 Fame, 10% off the Concierge) and Union Representation (R400, 25 Fame, +1 starting Bailout). The
  title screen and the Stage Door only offer what's unlocked; locked entries say what they cost.
- **The Lot** (`world/lot_hub.gd`): a walkable backlot between seasons (title → **The Lot**, or Enter / A on the run summary).
  Booths: **Stage Door** (pick show and species, start or resume), **Accounts Payable** (unlocks), the **Wall of Fame**
  (title, series records, retirees), **Training Guild**, **Merch Store**, the Gravemark **Prop Master** and the **Network
  Door**. Booths open a shared `LotMenu`; retirees stand about and bark in their own voices.
- **Retirement**: after a win, player 1 can retire (R / Y on the run summary), take a rolled stage name (re-rollable) and
  become an NPC in The Lot with their best piece of gear as a signature item. Stars: 1, +1 on a show that pays above
  base, +1 without using a Bailout. The class decides the facility (Fighter and Pyromancer → Training Guild; Hunter and
  the unclassed → Merch Store); a facility's tier is its retirees' stars, capped at 3.
- **Training Guild**: drills add a permanent attribute point to every new contestant (R40 × level, up to +tier per
  attribute); at tier 2 it teaches one general skill every contestant starts with (R120).
- **Merch Store**: a **pre-order** (one per season) of a retiree's signature item as a level-1 Replica, its rarity capped
  by the tier (Uncommon → Epic) and extra affixes trimmed (R60 + 50 per rarity); plus starting **loadout** consumables for
  the next season (health and mana potions; Flaming Arrows from tier 2). Orders go to player 1 only and are used up.
- **Central thread, first gate** (design §3): the Network Door needs the **Velocorp Staff Lanyard** (win a Velocorp season)
  and the **Gravemark Shooting Script**, sold by a Prop Master who appears in The Lot once a Gravemark season reaches
  floor 3. Opening it pays R150 and +5 Fame. What lies behind it is M8.
- Options: `--lot` (start in The Lot), `--demo-profile` (a sample in-memory career for screenshots), `--open=lot_stage|lot_tour|lot_accounts|lot_fame|lot_merch|lot_craft|lot_help_merch|lot_help_craft|lot_tavern|lot_help_tavern|lot_prop|lot_network`.
- Tests: `test_meta.gd` (Residuals, Fame, gating, retirement, facilities, replicas, outfit, the Network Door, save /
  load / migration, corrupt files, unpersisted profiles); unlock data validation; a `lot` scenario that walks the booths.

### Decisions and deferrals
- Only a win can retire a character, and only player 1 (co-op retirement comes with M7).
- The campaign series format, legacy / descendant starts, retirees appearing in runs, the Workshop / Library / Kennel
  facilities and the content behind the Network Door are deferred to M8.
- (Fixed since: The Lot is a furnished, painted space deck.)
- Resuming a floor-1 save can repeat the signing bonus. Accepted.
- Run length and skill-tree depth stay as noted in the backlog; Training Guild drills and starting skills are the first
  meta lever on them.

Questions for the playtest:
1. Do the Residuals feel fair? How many seasons should the first unlock and the first facility take?
2. Is locking species and the second show behind Residuals motivating, or just annoying?
3. Is The Lot easy to get around? Which booths need furniture, signs or merging?
4. Retiring: does it feel like a reward? Should a loss at a late floor also allow it?
5. Do drills, starting skills and pre-orders change how a new season starts enough to notice?

### First M5 playtest (meta, controller and visuals)
| Note | Response |
|---|---|
| Level-up prompt clashes with the HUD on a pad | The `LEVEL UP [key]` prompt has its own strip under the player panel. |
| Field Guide tabs on LB / RB | LB / RB (and Q / E) step the Field Guide and notebook tabs. |
| Stage Door and Dev Tools rows ignore left / right | Lot rows with choices step with left / right (D-pad, stick, A / D); the title's pickers too. |
| Grenade aim slow on a pad | The sliding target is faster (200 px/s) and ramps to 360 px/s while held. |
| Cracked walls invisible from the room above | The crack is drawn on the wall's top cap as well as its face. |
| Classes should be unlockable, Fighter only at first | `UnlockDefinition` kind `class`: Hunter (R50) and Pyromancer (R80) are bought at Accounts Payable; advanced classes will be **earned** by challenges (`MetaRules.CHALLENGES`: win a season, win Gravemark, retire two contestants, reach Fan Favourite), claimed at the end of a season or a retirement. The Casting Call only offers unlocked classes (all of them on grandfathered profiles). |
| Training guilds as class safe rooms in a run | The Lot's Training Guild is replaced by **Guild Halls**: from the Casting Call floor (not the boss floor), each floor may have a side room for the contestant's class (The Sweat Lodge, The Hide & Seek Lodge, The Burn Ward). It opens once a contestant of that class has retired; its tier is their stars (max 3). The coach sells skill ranks for gold (`MetaRules.guild_rank_cost`: 50 + 35 per rank), up to the tier per floor. Safe like the Green Room, but no autosave. `--open=guild`. |
| Gear should change how the character looks; species should look different | `ContestantLook` (pure, from the build) drives the sprite: species skin, **hair colour**, height and **width**, goblin **ears**, dwarf **beard**; worn gear recolours the hair (hats and helmets), tee (body armour) and sneakers (feet), and `ActorSprite` draws extras by base (hard-hat brim, tinfoil cone, bike-helmet stripe, hi-vis stripes, cardboard box, sequins, gloves or mitts, a pendant). Head and torso positions per frame are found from the sheet's authored colours. Also fixed: the palette shader multiplied every swapped colour by its key (`COLOR` already includes the texture), so sprites were darker and muddier than authored. |
| Inventory needs a redesign: the character with boxes for each slot and item pictures | The Inventory (and the shop's Sell tab) shows a **paper doll**: the contestant as they look now in a spotlight, a box per slot placed by the body part it covers with a line to it, code-drawn **item icons** (`ItemIcon`) in the boxes and bag cells, and the worn list in the detail box when nothing is picked. |
| Walls look blocky (tile size?) | Kept the 32x16 tiles and fixed what made each one read as a cube: wall caps are one seamless stone surface (no per-tile rim), the faces use smaller 6x3 bricks under a coping course, and walls pick from four worn variants (plain, slime drips, a rusty outflow pipe, cracks; `ArenaTiles.wall_source`, deterministic per cell) so runs don't repeat. Painted in `art/make_slice.py`; placeholder biomes keep their single wall. |
| (follow-up) Rooms feel too square: it's the grid, not the wall art | Dungeon-style floors (the Sewers) run `FloorGenerator._roughen_rooms` after corridors: angled corner cuts (up to 3 cells), short stretches of wall stepping in, and alcoves bulging out into the rock. Only plain floor in a room's outer band changes (never markers, the start, stairs or a corridor mouth); a room that would split is restored; the Green Room, Guild Hall and vault get no alcoves. Its own hashed RNG, so the rest of the floor is unchanged. Halving the tile size was considered and parked: it touches collision, fog, prefabs, budgets and art. |
| (follow-up) Non-square shapes in the existing grid | Diagonal steps in a wall (angled corners, corridor bends, notch ends) stand as **half blocks** cut along the diamond (`ArenaTiles.wedge_kind`: back, front, west, east, full and low), with half-cell collision (`wedge_polygon`), so stepped walls read as slants. **Wall-base clutter** (rubble, slime seeps) piles along about 40% of back-wall and pillar bases on a `WallBaseDecor` layer (`ArenaTiles.decor_source`), breaking the straight line where wall meets floor. All painted in `art/make_slice.py`; biomes without painted tiles are unchanged. |
| (follow-up) Curves and any angle, not just 45 degrees | Walls follow a **free-form outline** (WallOutline, pure and unit tested): staircases become straight slopes at their own angle (1:1, 2:1, 1:3...) through the step midpoints, every other corner is rounded with a curve of varying size, and doors, cracked walls and partitions keep square corners. Any cell the smoothed line would take over or crowd gets pinned and the loop is redone, so walkable cells and paths stay clear. SmoothWalls draws it: crossed cells get a y-sorted piece extruded from the wall part of the cell and textured from that cell's own wall tile (ssets/shaders/smooth_wall.gdshader), so painted biomes keep their walls; the floor's edge against the void is smoothed too. Collision is segment chains along the same outline. The generator now cuts rounded corners (radius 2-5) and 2:1 / 1:2 slopes as well as 45-degree ones (FloorGenerator.corner_cut). ArenaMap.smooth = false brings back tiles and wedges. |
| (follow-up) During play the character should show current equipment | It already followed the build (`refresh_build` rebuilds the look), but gear was too small to see in play. Now body armour takes over the **jacket** (the tee under it a darker shade; the P1/P2 tag and silhouette keep co-op players apart), and every slot draws a readable shape (`ActorSprite`): a hard hat with brim and ridge, a tall crinkled tinfoil cone, a vented bike helmet, a cap for anything else; hi-vis bands, a cardboard box with flaps and a label, moving sequin glitter, shoulder plates and a belt; oven mitts, rubber gloves up the forearm, fingerless gloves; work boots with a steel cap, foam clogs, socks with sandals (feet found from the sneaker pixels); a pendant on a cord. Swapping gear in the Inventory changes the sprite the same frame. |
| Ranger (Hunter) animations should be more complex | The bow has three beats (`PlayerCharacter._draw_bow`): carried low at rest; raised and drawn with bending limbs, the drawing hand and a nocked, fletched arrow, a tremble and a glint at full draw; then the release, where the string snaps and quivers, the bow kicks back and a streak follows the arrow. Still code-drawn until the bow gets sprite frames in `art/make_slice.py`. |
| Finishers need cool animations, probably class-specific | Each class names its finisher (`ClassDefinition.finisher` / `finisher_name`), played by `Finisher` as a short choreographed move with broadcast letterbox bars, the move's name and the contestant locked in place and shielded: the Fighter's **Main Event Slam** (leap, crash, shockwave, cracks, aftershock), the Hunter's **Ratings Downpour** (a volley skyward that lands on the nearest enemies, two arrows each, then scatters), the Pyromancer's **Pyrotechnic Finale** (flame spiral, ring of fire, fireworks over the crowd); unclassed keeps the confetti nova. Every style deals about one finisher's damage in the middle. |
| The Lot needs more structure; introduce the meta's concepts; retirees should look like their final sprites | The Lot is four districts around a plaza: Stage Street (Stage Door, the new **Studio Tour**), the Front Office (Accounts Payable, Wall of Fame), the Retiree Lounge (Merch Store, retirees) and the Back Lot through two gates (Prop Master, Network Door), with district signs. The Studio Tour explains seasons, Residuals, Fame, unlocks, classes, retirement, Guild Halls, the Merch Store and the Network Door with your own numbers, and the banner suggests a next step (`Profile.next_step`). Retirees are drawn with the contestant sprite in what they wore when they retired (`wear` in the retiree record; older retirees wear their signature item). `--open=lot_tour`. |
| (follow-up) Make The Lot better; some features should need staff from finished runs; a sci-fi space lot | The Lot is now **Station Deck 7**, a space deck with its own painted tiles and buildings (rt/lot_art.py: deck plates, bulkheads with light strips and viewports, hazard railings over a starfield; an ON AIR Stage Door, Accounts Payable terminal, Wall of Fame billboard, Studio Tour hologram, Merch kiosk, Craft Services shuttle, a Prop Master container, the Network Door blast door, Help Wanted signs, a construction plot and deck furniture), drawn by LotProp / LotKiosk.setup_building with pulsing lights and footprint collision. Tighter layout: buildings along the two back bulkheads, a lounge round a starfield skylight in the middle. **Help Wanted**: retirees no longer open facilities by class; they retire looking for work and are hired at a facility's Help Wanted sign (Profile.hire; since 2026-12-09 hires are permanent, up to 3 staff, tier = their stars). The Merch Store (replicas, prop arrows) and the new **Craft Services** (potions) stay dark and closed until staffed; the Prop Master is a construction plot that says what opens it. A **Lot HUD** replaces the run's player panels (Residuals, Fame, seasons, retirees, the next step), a bobbing **guide arrow** hangs over the booth the next step happens at (Profile.next_step_booth), retirees stroll about, crew drones fly over and the System AI makes deck announcements. `--open=lot_craft|lot_help_merch|lot_help_craft`. |
| A fresh player needs the mechanics introduced, in runs and in the meta | **Contestant Orientation** (contextual tips only; a Lobby tutorial floor is parked for M6): one-time tip cards shown the first time their moment comes up in a career. Tips are data (`data/tips/orientation.json`, checked by `Orientation.validate`): basics, telegraphs, stealth, potions, items, level-ups, the Casting Call, skills, Guild Halls, Green Room, strike timer, overtime, darkness, fear, ghouls, secrets, the boss, hype, finishers, loot boxes, Residuals, The Lot and each Lot booth. `TipTracker` turns EventBus events into moments (`EventBus.tip_moment` covers menus and booths) and remembers them in `Profile.tips_seen`; `TipCard` draws a System AI **RULES UPDATE** or show-runner **PRODUCTION NOTE** with the controls named from the live bindings (keys or pad), queued, held under the pause menu, and docked as a strip at the top over menus. Every tip seen is filed in the Notebook's **Rulebook** tab (`--open=notebook_rules`). Options: "Orientation tips" switch and "Show every tip again". Off for automated runs unless `--tips`, which keeps them for the session only. |

---

### Second M5 playtest (2026-12-21, art, enemy types, sponsors)
- **Done:** sprites for the Sewer Spitter, Rehired Intern, Crispy Rehire, Shift Supervisor and Regional Manager (all enemies now have sheets); a concierge clerk behind a desk at the Green Room terminal and a retired coach at a lectern in Guild Halls; Bestiary pictures (list icons, rest / wind-up / attack plates), an Armory with slot tabs and item cards, skill cards with tree icons; fire projectiles, explosions and finishers on a particle layer (`FxParticles`: flame, smoke, embers, scorch, dust, debris); Residuals cut (6/floor, kills/6, 3 per achievement capped at 12, level, +30 for a win) so one win buys a couple of unlocks; Manor walls stay square (`BiomeDefinition.square_walls`); dev-tool and settings rows move left/right on the d-pad.
- **Enemy types:** `EnemyDefinition.creature_type` (flesh, undead, construct, ooze) and `Damage.TYPE_CHART`: fire x1.5 on undead and ooze, x0.5 on constructs; blunt (skills tagged `blunt`: hammers, chairs, fists, rocks, shoulder check) x1.5 on constructs and undead, x0.5 on ooze; arcane x1.5 on constructs, x0.5 on undead. Burn ticks scale too. Hits show a SUPER EFFECTIVE / resisted tag, pay +1 hype, and get System AI asides; the Bestiary shows the type line and a Notebook note explains the chart.
- **Finishers are sponsor contracts:** Sponsors are back (`Features.SPONSORS`). Each patron's `finisher_tier` unlocks your class finisher for the run, billed by them, with a twist (Grimtooth: fire damage that leaves burns; The Algorithm: arcane damage and 30% hype back). Without one, full hype plays the confetti nova.
- **Season storylines** (Matt's pick 3A): each show tells a story of one chapter per floor, by its show-runner. `data/stories/<org>.json` (`StoryBook`, validated against the org's `season_floors`): each floor opens with "Previously on <story>: <last cliffhanger>" and the chapter's intro, held on the ON AIR banner (tagged with the story's name) long enough to read; ordinary barks wait. One **story prop** per floor (`StoryProp`: a memo, script page, letter, ledger... under a little spotlight) sits on `FloorPlan.story_cell`, a free, reachable cell in a visible combat room, chosen by hash so `_rng` and every existing floor stay the same. Walking over it pays the finder 8 hype (`HypeMeter.GAINS.story`), shows the document as a toast, plays the show-runner's reaction and files the chapter in the Notebook's new **Storylines** tab (FieldNotes discoveries `story_<org>_<n>`; the finale is filed when the boss dies). The checkpoint remembers a taken prop. Velocorp: *Hostile Takeover* (Paragon Synergistics buys the show and sends the VP of Synergy; Chad fights for his job). Gravemark: *The Hollowmere Inheritance* (the missing heir, Edmund, hid as the unpaid intern who winds the Curator; Lady Hollowmere needs an heir to sign for the house; rewritten 2026-12-10 so the contestant refuses the deed and lays her to rest). Tests: `test_story.gd` (files, recap, validator, story cells over many seeds) and a `show` scenario check (pickup pays hype, files the chapter, remembers it, goes on air).
- **Storyline rework (Matt's notes on the first pass):** a **season premiere** splash opens every run (`SeasonPremiere`, Broadcast look: the show, "Season N: <title>", the blurb and a STARRING row of the cast, the show's tagline on the ticker; pauses until Roll Camera, story lines wait for it). Picking up a story item holds the **document** up beside the action (`StoryDocument`, paper look, timed, no pause) and logs it in the pause menu's **The Show > Quests** tab (this season's items: found this run / on an earlier run / on this floor / missed / not aired, then the cast). **Seasons are persistent per show:** `data/stories/<org>.json` holds `seasons` in order; the next run plays season = wins on that show + 1 (`Profile.story_season`, saved on `RunState.story_season`). A season sets its `difficulty` (`enemy_health`, `enemy_damage`, `enemy_level`, applied in `FloorBuilder`) and can shoot on its own `biomes` mix (`StoryBook.biome_for`). Past the last written season the last one reruns, a notch harder each time (`RERUN_*`). Only season 1 is written; later seasons are a content run. Automated runs play season 1 unless `--story-season=N`; `--premiere` shows the splash in automated runs.
- **Playtest 2026-12-07 (fire pool, safe rooms):** the Fireball's burning ground (and Fire Wall, and any fire or blast zone) now burns like the fireball: flame tongues, embers and smoke on `FxParticles` with the fireball's colour ramps, over a charred patch and a glowing ember bed with a faint hot rim, flaring up as it catches and dying down over its last second (`SkillZone`; acid and sludge pools keep the flat look). The Green Room and Guild Halls are **furnished**: painted pieces (`art/biome_art.py`: a velvet couch, craft-services table, make-up mirror, costume rail and live-feed monitor, plus plants and a cooler; a weapon rack, straw dummy, dumbbell rack, gym bench, archery target and a playbook whiteboard) stand against the walls, about one per nine floor cells, clear of doors and the counter and never closing the room off (`FloorGenerator._furnish_safe_rooms`, own hash so every floor is otherwise unchanged; `FloorPlan.furniture`, built as solid `Furniture`), and a red carpet / blue sparring mat lies round the concierge / coach. `--open=green_room|guild_room` for a look.
- **Playtest 2026-12-07 (second batch):** the Sewer Spitter's sludge pool (and every non-fire pool) splats out from the impact with a ragged, slowly wobbling edge, stray droplets, a meniscus, glints and bubbles that swell and pop, then shrinks to a damp stain as it dries (`SkillZone._draw_pool`). **Finishers air from floor 2** (`HypeMeter.FINISHER_FLOOR`; a full meter on floor 1 holds, the HUD says FINISHER: FLOOR 2, the arena is ungated). **Level-ups are spent before the exit:** the stairs refuse while a human contestant has a pick or attribute points banked and open their picker (`Stairs.level_up_owed`; not on the finale exit). Hydration Break (any `buff` skill tagged `heal`, `SkillDefinition.safe_room_ok`) works in the Green Room and Guild Halls. Intellect gives +0.1 mana/s per point (was 0.05). A **closed Guild Hall** (no living contestant's class guild open) keeps its furniture under dust sheets (`dust_sheet.gdshader`) and its sign says so; they come off when it opens. The **map and minimap** tint the Green Room and Guild Hall floors and mark them (cross / pennant, named on the big map) once seen. Pause menu: left out of a page always lands on the open page's sidebar entry (`menus` scenario checks it). Fixed: the contestant's sprite reverted to the default look on a new floor until gear changed (`load_record` now re-dresses it).
- **Story notes (2026-12-07):** reruns keep the season number: "Season 1: Hostile Takeover (Rerun 1)" (`StoryBook.rerun`, saved on `RunState.story_rerun`; older saves past the last season load as reruns). The title screen's **Airing** row picks the season and rerun (`TitleScreen.airings`: each season up to the next unwon one, each won season's reruns up to `Profile.rerun_cap` = one per win, max 5); the career default is the next unwon season, else the hardest rerun. A rerun is +15% enemy health, +10% damage and +1 level per rerun and pays x1.25 XP (`LootDropper.xp_mult`, floor-clear XP) and Residuals per rerun; winning one sets `best_rerun` on the series, which adds to Fame. *Hostile Takeover* rewritten: Velocorp is buying the dungeon from Dungeon Management (Regional Manager, VP of Synergy), not being bought. Seasons have a `premise` (shown on the premiere and the Cast tab); cast entries name a `sprite` or a code-drawn `look` (`CastPortrait`: Chad the corporate bro, the System AI terminal, Viktor's beret, Edmund's missing poster, the contestant). The Show page has a **Cast** tab (`--open=show_cast`). `--rerun=N` for automated runs.
- **The Lot redesign (2026-12-07, "too small and too confusing"):** the deck nearly doubles (about 760 floor cells, was ~410) and becomes a hub and four districts (`LotLayout`, pure data with its own unit test): you arrive on the **Plaza** (Studio Tour, the retirees' lounge round the skylight) and a short corridor leads off each side to a district room: the **Soundstages** (Stage Door), the **Front Office** (Accounts Payable, Wall of Fame), the **Commissary** (Merch Store and Craft Services, each with its Help Wanted sign right beside it) and the **Backlot** (Prop Master, Network Door). Wayfinding: a **signpost** in each corridor names the district and what's in it, a **lit floor lane** of chevrons in the district's colour runs from the Plaza to every building, buildings show their full names when you're near (the painted signs say PAYABLE, PROPS, STAFF ONLY), The Lot gets a **minimap** with every building marked (named on the big map), and when the next step's building is off screen an **edge arrow** points to it with its name. The Studio Tour's first row, "Getting around", explains the layout.
- **Playtest 2026-12-07 (third batch):** the pause menu has **Back to The Lot** (keeps the career, drops the run) beside Quit to Title. **Level-up cards can be rerolled and banished:** Reroll all (R / pad Y) redraws the open offer, Banish (X / pad X) removes the focused card for the rest of the season and draws a replacement; charges are earned: the Concierge sells Focus Group Rerolls ($20 + $5/floor) and Standards & Practices Bans ($30 + $5/floor), up to 3 of each held (`LevelUpOffers.MAX_REROLLS/MAX_BANISHES`), and the **Writers' Room** unlock (120 Residuals, Fame 4) starts each contestant with one of each (`CharacterBuild.banished`, charges saved with the build). Hype already builds from the first kill at level 1; only the finisher waits for floor 2. The **loot box opening** plays fully (the opening press can't skip it for 0.4 s): the box shakes with light leaking from the seams, the lid flies off, a beam, rays and confetti, then the lines slide in (`LootBoxReveal`; the sheet has an open-body row and a lid row). The **compound bow** at rest has a riser, cams, cables and a stabiliser. Inventory **weapon icons** follow the weapon's look (chair, hammer, sledgehammer, tire iron, sword, katana, mop, selfie stick, bows, crossbow). The **right stick scrolls** long item text on gamepad (inventory, shop; `UiUtil.stick_scroll`). The Character page shows the **finisher** under the skills: key, charge, damage and how to unlock the class finisher.
- **Story notes, round 3 (2026-12-07):** chapters carry `set` (the biome the floor is shot on; `StoryBook.validate(floors, org)` fails when the story doesn't follow the floor order) and `objective` ("Infiltrate the Sewers and find..."), read as "THIS EPISODE: ..." after the floor intro and shown on the Quests tab. *Hostile Takeover* re-cut so episodes 1-3 happen in the Sewers (episode 3: the Regional Manager's corner office) and 4-5 in the Cubicle Farm. The Lot's Stage Door has the Airing row (season / rerun), shared with the title screen (`TitleScreen.step_airing` / `airing_detail`). The cast's "You" portrait is the player's own contestant sprite, dressed for their species and gear (`CastPortrait._dress_as_player`).
- **Lot staffing (2026-12-07, Matt: "all stuff in the Lot needs staffing, start with Accounts Payable"):** Accounts Payable is now a staffed facility (`MetaRules.STAFFED` = Accounts Payable, Merch Store, Craft Services, in that order; the guide sends your first retiree to Accounts Payable's new Help Wanted sign). Unstaffed it runs a **temp desk** (`MetaRules.TEMP_DESK`): species and classes only; staff open shows and the cheaper perks (`UnlockDefinition.staff_tier` 1) and two stars the pricier ones (tier 2). The Wall of Fame and Studio Tour need nobody; the Stage Door, Network Door and Prop Master are unchanged. **Hired staff walk to their building** round the walls (`LotRetiree.walk_to`, `ArenaMap.find_path`) and stand at their own post by the counter (`LotLayout.staff_cell`). Hires are permanent (2026-12-09): no moving or letting go. The **Studio Tour** is in five numbered sections (Start here, Getting paid, Retiring, Staffing the Lot, The big mystery) with a "Where:" line on each topic (`LotMenu` section headings: `{header}` rows).
- **Story notes, round 4 (2026-12-07):** Velocorp's premise and episode 1 say why you start in the Sewers (Management locked its head office, the Cubicle Farm, so you go in the back way and climb). The premiere and the Quests tab show **THE ROUTE**, the season's levels in order (`StoryBook.route`). The Stage Door has separate **Season** and **Rerun** rows (`TitleScreen.step_season` / `step_rerun`). The Algorithm now dislikes Guild Hall training (`guild_training` patron tag, from `guild_rank_bought`) instead of the Green Room.
- **Story notes, round 5 (2026-12-08):** one story beat per floor (`StoryBook.floor_beat`: intro + GOAL; no "Previously on" recap, no generic floor bark on top); finding the prop plays the reaction plus a NEXT tease from the cliffhanger (`found_beat`). *The Hollowmere Inheritance* rewritten in-world (the curse: nobody dies until an heir signs for the house, its debts and the gravy boat), no theatre self-reference. Show-runner barks and finisher callouts toned down (no "RATINGS GOLD"). Matt's story and tone rules collected in `docs/STORY_GUIDE.md`, linked from AGENTS.md.
- **Story notes, round 6 (2026-12-08):** plot beats stop the action and play as dialogue (`StoryDialogue`, `EventBus.story_dialogue`): the speaker pops up with a `CastPortrait`, name and role, and a typed-out speech bubble (host on the left, others on the right; A/Enter next, B/Esc skip; the floor's GOAL above). Chapters gained `dialogue` and `found_dialogue`, seasons `host` and `finale_dialogue` ([{speaker, text}], validated against the cast; the System AI can butt into any season). Both season-1 stories rewritten as short snarky exchanges. Automated runs keep the one-line ON AIR banner; `--dialogue` shows the box in one. STORY_GUIDE has a Dialogue section.
- **Playtest 2026-12-08:** the floor-start dialogue opens at once (it waited a second into the floor; `Announcer.STORY_DIALOGUE_DELAY`; the ON AIR banner for automated runs keeps its delay). **Gravemark loot:** drop rates and chest counts match Velocorp (every floor has a vault chest), but the loot was hard to see: crates were skinned as dust sheets (the manor) and skull piles (the ossuary), which read as scenery (dust sheets also mean "closed" in Guild Halls), and chests sat in unlit vaults, often behind a cracked wall in the dark. Now crates look like crates on every set (the two crate `prop_skins` are gone), a candle lights every vault chest and the near side of every cracked wall on dark floors (`LightMap.CHEST_LAMP_RADIUS`, `secret_approach`), and chests glint now and then. **Finishers:** the contestant can't be hurt for the whole move plus a quarter second (`Finisher.guard_of`; it used to be only the 0.25-0.6 s lock), and every enemy within reach is **stunned** when it airs: frozen, its wind-up or swing dropped, stars over its head (`stun_time` status on `Actor`, `EnemyBase._on_stunned`; bosses take half). The stun is the sponsor's (`PatronDefinition.finisher_stun`: Grimtooth 1 s, The Algorithm 1.3 s) plus 0.2 s per sponsorship tier (`Finisher.stun_of`). Difficulty is left as it is.
- **Cloud dev (2026-12-07):** the repo now builds and tests in a Linux cloud container (Godot 4.7.2 Linux; run `dev.gd -- setup` once after cloning). The `arena` smoke suite timed out once there (bot stuck until the 1,800 s cap) and passed on a rerun.
- **Playtest 2026-12-07 (evening):** **finishers belong to sponsors:** nobody starts with one (no confetti default; the HUD reads NO SPONSOR at full hype). Each patron owns its finisher (`PatronDefinition.finisher_kind` / `finisher_name`, played by `Finisher`): Chef Grimtooth's **Flambe Service** (a skillet swings down out of the rigging, the brandy goes up in a column of fire, flaming dishes are flung onto the nearest enemies, a grease flare rolls out) and The Algorithm's **Going Viral** (a scanline sweeps the floor, reticles lock on with view counters, data spikes come down on each mark, a pixel share-wave rolls out, the view count ticks to 2.4M); the class finisher fields are gone. **Level-ups deal two rows:** four skill cards (new skills, ranks, weapon training; Humans get a fifth) over four general upgrades (perks), picked with 1-9 or the D-pad, W/S between rows (`LevelUpOffers.deal`, `row_of`; `CardPicker` lays out cards with a `group` in titled rows). **Exits follow the geography** (`BiomeDefinition.elevation`, `StoryBook.exit_goes_up`): a ladder up to a manhole out of the sewers and stairs up in the office, stairs and ladders down from the manor into the ossuary, drawn upright on the y-sorted layer. **Weapons are drawn once** (`WeaponArt`): the contestant's hand, inventory and shop icons and the paper doll (which now holds its weapon) use the same shapes; the compound bow got bright metal, orange limbs and big cams so it no longer reads as its string. The title menu fits nine rows at 640x360; the 4th loot box no longer flashes white (cached box art); rules updates wait behind a story item's document. Dev: `--weapon=A,B,..`, `run_tests.gd -- --only=a,b`.
- **Playtest 2026-12-07 (night):** the first set's boss never spawned (only the last set's boss guarded the finale), so the Ossuary Curator and the Regional Manager were never met: now the last floor of every set has its boss at the exit (`StoryBook.is_boss_floor`; `FloorPlan.boss.finale` says whether the exit wins the run). Guild Halls: one per set (`StoryBook.has_guild`). Help Wanted rows say where each applicant works now. Hydration Break has a 50 s cooldown that ranks bring down to 27.5 s (`SkillDefinition.cooldown_at`, `cooldown_scale` breakpoints). Sponsor finishers are live on signing (it used to need favour tier 1, so the HUD said NO SPONSOR after signing; a signed contestant whose sponsor needs a tier now sees CONTRACT: TIER N) and the move grows with the sponsorship tier (`Finisher.tier`); tiers at 20/50/100. Strike timers about 25% shorter (Velocorp 3:50 on floor 1, Gravemark 5:20; Express Delivery at 40%). Packs panic after 75% losses, or 50% once their leader is down; fear lasts 2.5 s. Difficulty up (enemy health +10%, damage +15%, encounter budget +10%) with a faster XP curve (growth 1.4) and the next class-tree skill always on the level-up table.
### Gear and boss sprite notes (2026-12-07)
- **Gloves on both hands:** contestant sheets now carry `back_hands` anchors, and `ActorSprite` draws a glove (a shade
  darker, mirrored) on the back hand too.
- **No feet through boots:** contestant sheets carry a boot area per foot (`feet`: far foot first, leg top to sole), so
  boots, clogs and socks are drawn on each foot where it is in that frame instead of one box over both shoes.
- **New Shift Supervisor:** stockier, a supervisor's white hard hat with a headlamp, an open hi-vis vest over a shirt
  and short tie, a tool belt, a clipboard in the off hand and a megaphone to hit you with.
- **Bosses less "cut-out":** the rig's volume pass (bosses) shrinks heads to ~3.5 heads tall, lengthens legs (4 units of
  headroom in the frame), rounds shoulders and tapers the waist, draws sleeves with seams and rounded hands held clear
  of the body, gives faces whites and a nose, and shades each part from the upper left with contact shadows.

## Idea backlog (2026-12-02)

Ideas raised after the M2 playtest. Each one is folded into a milestone's scope notes below; this table is the index.

| Idea | Where it lands | Notes |
|---|---|---|
| Higher levels give higher stats, which raise damage (e.g. STR → physical hit damage) | ✅ M3 | Part of the attribute system: attribute → derived-stat formulas, level growth per race/class |
| Skills and weapons can be levelled/upgraded, improving damage **and changing behaviour** | ✅ M3 (skill ranks + breakpoints), M8 (weapon tiers, breadth) | Ability ranks with behaviour breakpoints (e.g. rank 3 grenade splits into clusters); weapon upgrade tiers |
| **Remote viewing** spell: silent, grants vision from the cast point, allows targeting from there | ✅ M3 | Needs a second vision source in fog/`VisionGrid` and targeting through it; a stealth tool |
| **Remote-control explosive**: quiet, player-triggered detonation | ✅ M3 (Remote Charge) | A variant of the grenade: place, then detonate on a second press; noise only on detonation |
| **Fear** for large mobs | M4 (morale v0), M8 (tuning) | Pack morale: heavy losses or a big hit make mobs flee for a while; bosses and elites resist |
| **Leader auras** for group mobs | M4 | Pack leader (elite) buffs nearby members; kill the leader to break the buff (and trigger fear) |
| **Ghoul generator** enemy: mobs that die near it rise as ghouls; type depends on how they died | M4 (first one), M8 (variants) | Death cause (fire/blunt/poison...) picks the ghoul type: burnt ghouls, shamblers, bloated poison ghouls |
| **Multi-series structure**: some show-runners run roguelike seasons (permadeath, fast builds), others run classical-RPG campaigns; the central storyline is gated by items/unlocks earned in other series (e.g. an item only sold by an Owl-people show-runner's vendor) | Design spike before M5; ✅ first gate in M5 (the Network Door); more series in M8 | See design §3 "Series and the central thread". The biggest structural change: it reshapes the hub, saves and org data |
| **Manual doors** (interact to open/close; lock, bar, peek) alongside the Green Room auto-doors | M8 (with stealth) | From the M3 playtest. Doors as sight and noise blockers you control; campaign series can lock them with keys |
| **Weapon looks and attack patterns** per family (chair slams, sword arcs, staff jabs, bow draws) | M6 (art), M8 (breadth) | From the M3 playtest. M3 has a drawn placeholder per weapon and per-weapon swing arcs |
| **Beautiful title screen**: key art, animated logo, a show "cold open", music sting | M6 (✅ key art + logo 2026-12-08), cold open + sting later | From the M3 playtest. Key art "Prime Time": `art/title_art.py` + `TitleBackdrop` |
| **Paper-doll equipment** (inventory mapped to a body shape) | M6 | From the second M3 playtest; replaces the equipment column with a figure |
| **Beautiful pause screen** | M6 | From the second M3 playtest; the M3 pause menu is functional and reorganised |
| **Necromancy / corpse magic** using the corpses enemies now leave | M4 (ghoul generator), M8 (player necromancy) | From the second M3 playtest. Corpses already record enemy id and killing damage type |
| **Ammo for more weapons** (crossbow bolts, thrown weapons) | M8 (breadth) | From the second M3 playtest. M3 ammo is bow-only (X / D-pad left since the third M3 playtest) |
| **Progression by series format**: roguelike seasons keep the Vampire Survivors-style card offers; campaign series use a persistent skill tree (same skills and categories, chosen not rolled) | M5 design spike, campaign series in M8 | From the fourth M3 playtest. Requirements and categories (M3) are the shared base |
| **Minions and pets** (Hunter pet, Necromancer ghouls, Influencer fans) | M4 (first ally AI), M8 (classes) | From the fourth M3 playtest. Allies reuse the enemy AI with a player faction and a leash; see design §4 |
| **Class concepts**: a Naruto-style substitution dash (enemies keep attacking where you were), a Super Saiyan spoof (magic missile + fists, a power-up scream), a Street Fighter subclass with a low-blow stun, a "Street Farter" pun subclass | M8 (content) | From the fourth M3 playtest. Crude kits sit behind the Broadcast Standards filter and get playtested; see design §4 |
| **Show-runners satirise different media** (reality TV vs prestige drama vs nature docs vs game shows) | M4 (voices), M8 | From the fourth M3 playtest; see design §3 |
| **Hype meter + finisher** (Hades-style call) | M4 (Hype), M6 (finisher feel) | From the fourth M3 playtest; see design §6 |
| **Quests** | M8+ (campaign series) | From the fourth M3 playtest; the Bureau's contracts are the roguelike-format version |
| **Sponsors / patrons** (shelved after the fifth M4 playtest: they felt irrelevant and the game already has many mechanics) | M5–M8, re-enable with `Features.SPONSORS` | Two patrons are built and tested; bring them back when they can matter (e.g. stronger tier powers, a sponsor-driven floor quest, or part of the M5 meta) |
| **Run length and skill-tree depth** (after the fifth M4 playtest): real runs are much shorter than the design targets (Velocorp aims for 60–75 min; the bot season takes about 8.5 game-minutes and human runs are short too), and players never get high up the skill tree | M6 (pacing pass), M8 (tuning) | Accepted for now. Tune later: floor size and count, XP curve and skill-point flow, tier requirements, or M5 meta (Training Guild drills, starting skills) that lets later runs start further up the tree |
| **Crafting** | M8+ (full RPG mode) | Fits the classical-RPG series and Hungering Deep Media; materials from salvage; not in roguelike seasons at first |

## M1–M10 scope notes

### M1 — One Floor
Done. See the detailed plan above.

### M2 — Run Loop
Done. See the detailed plan above. Original scope:
- Floor transitions, a 5-floor mini-season, strike timer with warnings, and a Green Room shop (consumables only).
  M1 already chains floors through the stairs, so this replaces its scene-reload carry with a proper
  run state that also saves explored fog memory.
- **XP and levels v0** (design §4 "Experience & levels"). Pulled forward from M3 so player power
  grows across floors while the difficulty curve is first tuned:
  - Enemies drop XP orbs (reusing the pickup/magnet system); bonus XP for floor clear and boss.
  - `LevelCurve` data Resource plus a pure-logic `Experience` component (per player, unit tested).
  - Each level grants flat stat growth through `StatBlock` modifiers (no choices yet).
  - HUD XP bar and level number per player panel; a level-up flash and announcer bark.
  - Co-op rule: every living player nearby gets full XP from a kill.
  - Tests: the curve is monotonic; a bot reaches the target level band (about level 6–8) by floor 5.
- `OrgDefinition` data with one org (Velocorp) driving multipliers (including XP).
- Death screen and victory screen with run stats. The System AI writes the notices; the "CANCELLED" stamp is the first small show-runner element (design §6 "Voices").
- **Run save/resume** at stairs and Green Rooms.
- One floor boss with 2 phases.
- **First difficulty-ramp pass** (playtest: M1 felt a little easy): per-depth enemy stat scaling, pack composition by depth, budget curve, and a bot benchmark (damage taken per floor) that should rise gently across floors.

### M3 — Builds
Done. See the detailed plan above. Original scope:
- Casting Call UI; races/classes as data; 3 of each to start (Human/Hill Dwarf/Goblin × Fighter/Pyromancer/Hunter).
- **Attributes (stat system)** (M2 playtest): a small set of primary attributes (STR / DEX / INT style, plus
  CON or similar) on the existing `StatBlock`, deriving secondary stats (max HP, damage per weapon type,
  crit, move and cast speed, max mana and regen). Races give a base spread, classes a growth per level, items
  add affixes. Level-ups grant attribute points alongside the level-up offers. Pure logic, unit tested.
- **Mana and resources** (M2 playtest): a resource component (max, regen, spend and refund) with mana first.
  Spells cost mana; martial skills keep cooldowns (and maybe stamina later). Mana bar in the player panel; mana
  potions in the shop. Built so other resources (rage, focus, show "hype" for the M4 spotlight) can reuse it.
- **Levels raise stats** (idea backlog): level growth feeds attributes, and attributes feed damage through
  explicit formulas (STR → physical melee/thrown damage, DEX → ranged and crit, INT → spell power and mana).
  The balance simulator checks that damage per level stays on the target curve.
- Ability = trigger + targeting + effects framework, with 12–15 skills built from it. Skills declare a cost
  (mana or cooldown) and scale from attributes.
  - **Skill and weapon ranks** (idea backlog): abilities have ranks that raise numbers and, at breakpoints,
    change behaviour (more projectiles, a split, a lingering field). Weapons get upgrade tiers the same way.
    Ranks come from level-up offers and (later) trainers and the Workshop.
  - Candidate first skills include **Remote Viewing** (silent; adds a temporary vision source at the cast
    point, so you can see and target from there; needs multi-source vision in `VisionGrid`/fog) and a
    **Remote-Control Explosive** (place quietly, detonate with a second press; noise only on detonation).
- Level-up offers (3 choices) on top of the M2 XP system. Picks are banked: no forced pause; a picker
  with slow-time in single player, and spending in Green Rooms. Race/class stat growth per level.
- Items, rarity, affixes, equipment slots, inventory UI, smart-loot weighting. All item names and descriptions are written in the System AI's voice.
- Content **data validators** (missing references, out-of-range values) and a first **balance simulator** (DPS/EHP vs. depth curves).

### M4 — The Show
- Hype meter with decay to a floor, achievements expanded to ~50 (M1 already has ~30 data-driven run/career tiers in `systems/progress`), and a bark system as data (event + cooldown + `speaker` + spice tag).
- **Voices** (design §6): the System AI's barks move into data, and the first **show-runner channel** arrives. That covers production notes, hype and ratings call-outs and sponsor messages, voiced per org and visually distinct from System AI text.
- Loot boxes (5 tiers) with opening animation.
- A second org (Gravemark: darkness rule script, using per-tile light levels that shrink vision radius for players and enemies).
- 2 patrons with likes/dislikes and favor powers.
- **Pack behaviours** (idea backlog), all as data on the enemy/pack definition:
  - **Leader auras**: an elite pack leader buffs nearby members (speed/damage). Killing it ends the buff.
  - **Fear / morale v0**: when a pack loses most of its members, or its leader, survivors may flee for a
    few seconds (not bosses or elites). Gives big packs a satisfying break point.
  - **Ghoul generator**: a stationary or slow enemy that raises nearby corpses as ghouls. The ghoul type
    depends on the cause of death (a damage-type tag carried on the death event). Killing the generator first is the puzzle.

### M5 — Meta (✅ built; see "M5 — Meta (as built)" above)
- Profile save, separate from run save, with versioned migration. Absorbs M1's `FieldNotes` (bestiary, notebook, career achievements; `user://field_notes.json`).
- Residuals and Fame, and an unlock tree.
- **The Lot** hub scene; retirement flow that turns a character into an NPC (name, look, signature item).
- 2 facilities (Training Guild, Merch Store) with tiered upgrades.
- **Multi-series structure** (idea backlog; design §3 "Series and the central thread"). Run a design spike
  at the start of M5, before the profile save is locked, because it decides the save and hub shape:
  - Profile save holds per-series progress plus a shared **key-item / unlock ledger**.
  - First cross-series gate: a central-thread door that needs an item bought from a vendor that only
    appears after a run in a specific series (e.g. the Owl-people show-runner).
  - Start with two series formats: the existing **roguelike season** and a stub **campaign** format
    (persistent character, no permadeath) to prove the gating works.

### M6 — Vertical Slice (✅ closed 2026-12-08)
- **Closed by Matt on 2026-12-08** after the Dec 8 playtest, with these gaps **deferred** (not dropped): the audio
  pass (no in-game audio yet; trial music and voice samples exist, see the audio plan), title key art / animated
  logo / cold open, an Act 1 special floor, and the 5+ person external playtest. Audio and title art can land in
  any later milestone without rework; the external playtest is Matt's call (before M8 content breadth at the latest).
- **Title key art and logo landed after closing (2026-12-08):** Matt picked "Prime Time" from four mockups: a
  contestant at bay in the Sewers under one work lamp, interns closing in, and a gold pixel logo
  (`art/title_art.py`, `ui/title_backdrop.gd`; ART_DIRECTION "Title key art"). The lamp flickers and the interns
  play their wind-ups. Still open: the cold open and the music sting (with the audio pass).
- **Started:** four art-direction options with concept mockups in [ART_DIRECTION.md](ART_DIRECTION.md).
  **Style locked**: A Prime-Time 16-bit base + B broadcast UI/lighting + D impact FX, with per-biome dials
  (accent ramps, ambient light, overlay strength, chyron, impact flavour, props).
  **First art slice landed** (ART_DIRECTION "First slice status"): the contestant sprite (all players and
  species, palette-swapped, front/back views, 7 animations, weapon on a hand anchor), the Unpaid Intern
  sprite and its corpse, the painted Sewers tileset, and a broadcast lower-third chyron. Source:
  `art/make_slice.py`; in game: `ActorSprite` + `actor_sprite.gdshader`, `EnemyDefinition.sprite`,
  `BiomeDefinition.tile_art`. Next: weapon sprites per family, the other Sewers enemies, Sewers props and
  lighting, then the Cubicle Farm dials. **Later biomes painted (2026-12-05):** the Cubicle Farm, Hollowmere
  Manor and the Ossuary Set have painted tilesets (with an inner-wall partition tile for the office), prop
  sprites and per-biome prop skins, candle lamps in Gravemark, and floor decoration (rugs, evacuation arrows,
  tape marks); see ART_DIRECTION "Biome concepts after the Sewers". Dev tooling landed first: title Options **Game** tab (reset career, reset all
  settings, Dev tools toggle, a season launcher for show/species/class/floor/level/gold/items/ranks/ammo,
  god mode), a pause-menu **Dev Tools** page (god mode, level, heal, gold, items, hype, kill all, reveal,
  teleport to exit, jump to floor), CLI `--dev-tools`, `--god`, `--open=dev`, and a `dev` scenario.
- Act 1 complete and polished: 3 floors, 1 special floor, an act boss.
- Final art direction locked: one biome tileset, the player character, 6 enemies.
- **Weapons look and attack differently** (M3 playtest): a sprite per weapon base, and per-family attack
  patterns and animations (chair overhead slam, sword arc combo, hammer wind-up, staff jab, bow draw).
- **Title screen**: painted key art, an animated logo, a short "cold open" from the show, a music sting and
  menu SFX. The M3 menu layout stays (Continue / New Season / Species / Quit; add Settings).
- **Pause menu and inventory art** (second M3 playtest): a styled pause screen, and a **paper-doll** equipment
  layout (slots placed on a body figure) in place of the equipment list, and a **graphical Skill Tree**
  (nodes and connectors) in place of the M3 text tab.
- Audio pass (SFX, 2 music tracks, announcer VO placeholder or TTS).
- External playtest with 5+ people. **Go/no-go gate before content breadth.**

### M7 — Local Co-op (next)
- **Already in (groundwork):** `PlayerRegistry` (no global player), START on a free pad joins, the camera zooms out
  to keep everyone on screen, a HUD panel per player, Sponsor Bailouts as the only respawn, the `coop` and
  `classes` smoke suites (2 and 3 bot players), and the pad binding for cycling ammo (D-pad left).
- 2–4 local players (drop in/out), shared camera with leash, per-player HUD panels.
- Downed/revive mechanic, enemy HP/count scaling per player, per-player instanced loot.
- Co-op-specific hype bonuses (synergy kills, "friendly fire incidents" as jokes).
- Co-op shopping without a pause (M2 decision) and co-op retirement (M5 deferral).
- **The Tavern (2026-12-09, CAMPAIGN.md C0), before M7:** the Holding Pen, a room off the Commissary's east
  wall (the deck widens to 56 columns; `LotLayout.TAVERN_ROOM`). Unhired retirees wait at its tables
  (`LotLayout.LOUNGE`) and up to half of them stroll out to the Plaza and back (`LotLayout.OUTINGS`,
  `Rng.stream(&"lot_tavern")`). It is the fourth staffed facility (`MetaRules.STAFFED`): a hired barman opens
  `MetaRules.TAVERN_MENU`, six dishes over three tiers (R30-90), **one per season**, which player 1 carries for
  the whole next season (`Profile.tavern_order` -> `CharacterBuild.boons`, a stat source saved with the run;
  Hair of the Dog adds a Bailout instead). Art: `tavern`, `bar_table`, `keg`, `jukebox` in `art/lot_art.py` (redone as a real tavern room after the
  Steam Deck playtest: see "Steam Deck playtest" below).
  Tests: `test_meta` (menu validator, barman, tiers, one order a season, outfit, save), `test_lot_layout`
  (lounge in the Tavern, outings on the Plaza, off the lanes) and the `lot` scenario (hire a barman, order,
  refuse a second order). Campaign decisions recorded the same day: the player chooses the ending, retirees can
  start a campaign, difficulty by zone. **Smoke note:** `floors3` moved from seed 7 to seed 8: since the
  class-affinity loot change (`31ec1ea`) seed 7's bot dies to the floor-3 boss; `bench` showed no difficulty
  regression.
- **Season-content visuals (2026-12-09):** every show-runner's seasons now have a poster and a
  season-arc strip in `docs/art/20261209_seasoncontent/` (`art/season_content_boards.py`), and
  CONCEPTS.md carries the level-design rule: a season's biomes must serve the show-runner's genre
  (Velocorp action, Gravemark horror) *and* that season's specific story. Then `art/season_content_visuals.py`
  added painted mockups of every set, enemy rosters, a storyboard per season and for the *Last Call*
  campaign, and an overview. The outdoor sets (`art/outdoor_sets.py`: Wychwood, Lowfield, Ashgate streets
  and Gravemark S2's Grounds, which replaced the Hedge Maze) are drawn as genuinely open ground, not
  enclosed mazes.
- **Season 2 concepts rewritten (2026-12-09):** the first drafts drifted back to meta (a production, a
  network acquiring the dungeon), against STORY_GUIDE. CONCEPTS.md now has three straight stories:
  Velocorp S2 *Asset Recovery* (repossess the furniture Velocorp bought from Facilities; Loading Docks,
  Showroom), Gravemark S2 *The Reading of the Will* (Lady Hollowmere's ghost, the relatives, the curse in
  the gravy; Grounds, Manor, Kitchens) and the Bureau of Spectacle (from GAME_DESIGN §3, replacing
  FAMEWORK) S1 *The Annual Inspection* (a missing safety inspector; Archive, Condemned Wing).
- **Steam Deck playtest (2026-12-09, 1280x800):** one commit per item.
  - *Title:* the backdrop holds a still tableau (the interns keep one pose); only the lamps flicker.
  - *Class at the start:* the Casting Call opens on floor 1 for every org.
  - *Fit:* card pickers and the premiere lay out inside a safe area so they fit the Deck; cards get a staged
    emblem and a facts footer.
  - *Concierge:* a wide two-pane layout with a readable selection panel; every weapon shows hits and DPS
    (no more equip-and-check on the character sheet).
  - *Cleave:* a full 360-degree spin that applies **bleed** (a new physical damage-over-time status).
  - *Dash:* dashes and dodges travel 10% further per rank.
  - *Retirement:* a winner retires automatically; the run summary only asks for a stage name (prefilled,
    ROLL NAME / SIGN; Esc keeps the suggestion).
  - *Finishers:* they hit harder (32 -> 42 base), hype grows about 20% slower, and the move plays as a
    cinematic (letterbox, title card, slow-mo). `--open=finisher` previews it (`--finisher=KIND` picks the move).
    Follow-up: every finisher is redrawn as pixel art in the sprites' style (`PixelBrush`: iso 2:1 pixel rings,
    outlined and shaded shapes, layered flame tongues, arrow and rocket sprites; its particles and blasts snap
    to the art-pixel grid) instead of smooth vector rings, wedges and flat polygons.
  - *Monsters:* three new Sewers enemies with new attack styles, Pipe Rat (`pounce`: leaps onto a marked circle),
    Fatberg (`burst`: a ring of slow shots) and Drain Unblocker (`spin`: a travelling whirl), across 16 mixed
    Sewers packs. Rats also turn up in the Ossuary and Hollowmere Manor. The `menus` scenario checks every style's
    telegraph and danger zone. **Smoke note:** the `gravemark` suite moved from seed 13 to seed 12. Bisected to this
    change: the rats reshuffle seed 13's Ossuary packs and its bot dies. Seeds 12, 14, 15 and 16 all descend
    (0-1 deaths, 108-300 damage taken), so difficulty didn't regress.
  - *Tavern:* now an enterable timber room, unlike the rest of the deck (see CAMPAIGN.md §2);
    `--open=tavern_room`.
- **Steam Deck playtest 2 (2026-12-10):** one commit per item.
  - *Retirement on a pad:* the paperwork couldn't be signed on the Deck. The focused stage-name field went
    straight into editing, and the Deck's on-screen keyboard took the pad. On a pad the dialog now focuses SIGN
    (the field stays reachable with the d-pad and doesn't pop the keyboard by itself). Pad buttons are read before
    the GUI, and the hints name pad buttons. A death says why there's no paperwork (survivors only). The `lot`
    scenario signs with real pad presses.
  - *Card picker prompts:* P1 plays as an ANY-device player, so the level-up picker showed `[R] Reroll` and
    keyboard hints on a pad. Pickers now follow that player's device (or the Prompts setting) through
    `Keybinds.pad_prompts_for`: `[Y] Reroll`, `D-pad: pick [A] Choose [B] Later`.
  - *Buff timers:* the player panel grows a timed-effects strip while one is running: a chip per buff
    (War Cry, Hydration Break; boxed in the skill colour) and per status on the player (burn, bleed, slow, root, stun),
    each with the seconds left and a draining bar (`PlayerCharacter.timed_effects`).
  - *Quest items in the conversation:* finding a story prop opened the dialogue while the document card sat
    behind it, so the item and the talk about it never shared the screen. The found exchange now holds the
    document up above the speech box (tagged FOUND) for as long as it's discussed; the HUD card only shows when
    there's no dialogue (automated runs). The `show` scenario checks the item is held up.
  - *Fewer Green Rooms:* one every other floor (floors 1, 3, 5) instead of every floor, set per show by
    `OrgDefinition.green_room_every` and read through `StoryBook.has_green_room`. Floor 1 keeps one so its gold
    is spent before floor 2 (floors 2/4/6 made `floors3` bots die on floor 2), and a shop is never more than a
    floor back. `--open=green_room` still forces one for screenshots.
  - *Hollowmere story unclear:* the season contradicted its own bosses (the Curator, floor 3's boss, was
    still "winding down" in floors 4-5; the finale boss "let go out of spite"). Rewritten so every boss is
    in the plot: the Curator guards the crypt stair Edmund went down, and its fall plays a new
    `boss_dialogue` (`StoryBook.boss_dialogue`, mid-season boss floors only, validated; played by
    `Announcer._on_died`); Edmund's timesheet gives the way out (refuse the deed, lay her to rest by force);
    the finale frees Edmund. CONCEPTS' Gravemark S2 picks up from the new ending.
  - *Outdoor buildings whose ceiling disappears when you walk in:* planned with the outdoor sets
    (CAMPAIGN.md §4, "Enterable buildings with roofs": `FloorPlan.buildings`, a fading `Roof` layer that
    opens while any player is inside, interiors sealed in the fog until then). It lands with C1 (`wilds`);
    there are no outdoor sets to put it on yet.
  - *A real object in every finisher* (Matt: the skillet was fine, the cartoony art wasn't; add something
    unusual per sponsor): each style now has one prop painted like the skillet (outlined, shaded, lit from the
    upper left, with a floor shadow). The Algorithm's broadcast camera lowers on a cable, projects the scan,
    flashes with each spike and blinks its tally light. Slam's stage light lights the leap, is shaken loose by
    the landing and comes down as the aftershock. Arrow rain drops a straw archery butt that takes three strays.
    Fireworks launch from a pyro rack whose tubes cough smoke. Confetti fires from a brass cannon swung in on a
    rope. Timings and damage are unchanged. The captures in `docs/art/20261210_finishers` are refreshed.
  - *Restart run on the death screen:* the deceased stamp now has a RESTART RUN action (`[R]` / pad `[Y]`,
    also a button) that starts a fresh season on the same show at floor 1 with a new seed, next to The Lot and
    the title screen. The `show` scenario dies, presses Y and checks the new run is live.
  - *Sell tab jumping on the d-pad:* not a scaling bug. The Sell panel was 179 px tall in a 170 px shop body
    whose scroll follows focus, so each d-pad move scrolled the list (headers and quiver row clipped). Bag cells
    are smaller in the side-by-side layout and the "+ = better" legend moved to the detail panel, so it fits;
    the `menus` scenario asserts the fit and that five d-pad presses don't scroll.
  - *Flame Nova like Diablo 2:* the nova was an instant blast disc. It is now `FlameNova`: a ring of pixel
    flame tongues that starts at the caster's feet and rolls out to the radius in 0.38 s, throwing embers and
    smoke and leaving a scorched ring. The hitbox grows with the front, so enemies burn when the fire reaches
    them. Damage, burn and radius are unchanged.
- **Enemy attack variety (2026-12-10), after "fun and accessible, not easy" replaced "every attack is
  telegraphed" (AGENTS.md rule 9):** wind-ups were a uniform 0.35-0.8 s whatever the hit weighed, recovery was
  flat and several mobs were clones. Now the wind-up matches the weight:
  - *Light and fast:* Unpaid Intern jabs with a 0.25 s wind-up for 5 (was 0.5 s / 10) and recovers in 0.55 s:
    chip damage you can't really dodge, so it has to stay light (a first pass at 0.2 s / 7 doubled floor 2's
    damage, since interns are the commonest mob).
    The ranged mobs (Sewer Spitter, Candle Acolyte, Reply-All Slinger: 0.2 s; HR Rep, Script Doctor: 0.25 s) lose
    the double warning: the projectile or the lob's landing marker is the tell.
  - *Heavy and slow:* Middle Manager (0.7 s, 21), Brooding Heir (0.65 s, 23), Method Actor (22) and Drain
    Unblocker (12) hit harder but stay open longer afterwards (recover 1.0-1.3 s); the Shift Supervisor's
    double lunge recovers in 0.9 s. Heavy hits are punishable instead of just slow.
  - *New patterns:* the Seasonal Temp is no longer an Intern clone: a new `flurry` style, three light jabs
    (0.35 s wind-up, 7 x 0.6 each) that re-aim between them. The Background Extra is `buried` (a dirt mound with a twitching
    hand, aggro 56 px) and climbs out on an **opener**: `EnemyDefinition.opener_telegraph` shortens the first
    wind-up within 1.5 s of noticing you (0 for the Extra; 0.25 s for the Pipe Rat's first pounce, in every
    show). The bestiary text says so.
  - *Bosses:* every boss has an unannounced **swipe** (0.12 s wind-up, 40% damage, 2.5 s cooldown, short
    recovery) for anyone hugging it; it isn't one of the shouted `boss_moves` and doesn't delay them. The
    `show` scenario forces it on every boss.
  - Kept as they were: the Governess's bolt, the Fatberg, ghouls and the big boss moves. The validator rejects
    openers on bosses and burial on non-grunts (`test_data_validation`).
  - `dev.gd -- bench 3` (Velocorp, bot seasons): before 1/3 won, damage taken by depth 155 / 65 / 92 / 153;
    after 2/3 won, 90 / 101 / 200 / 213. Floor 1 is gentler, the heavy hitters deeper in cost more. Smoke seeds
    unchanged.
- **Playtest 3 (2026-12-10, PC):** one commit per item.
  - *Title rows vanished under the mouse:* menus focus a row on hover, and a hovered button draws its hover
    colour even when focused, so the text went cyan on the solid cyan focus box. Solid `Term` buttons now
    hover exactly like the focus (dark text on cyan); the `title` scenario checks every row's hover contrast.
  - *Concierge Sell window stretching under the mouse:* moving off an item onto its description swapped in the
    empty-state hint, which was sized for the inventory page (772 px) rather than the narrower Sell detail column,
    and long worn-item names didn't clip. Both now fit the column; the `menus` scenario checks the width holds.
  - *FPS drops with many enemies (and in finishers):* a crowd of 59 aggroed enemies (`--crowd=40`) ran at 4-5 fps.
    Two causes: physics steps piling up (up to 8 per frame) and procedural `_draw`s redrawn every frame. Polygon
    commands cost ~10-15 us each (`draw_circle`, `draw_arc`, `draw_polyline`), textured quads ~0.5 us. Now: spitter
    pools are a pre-rendered sheet (`art/fx_art.py` -> `pools.png`, tinted, 8 wobble frames) redrawn every 3rd tick
    after the splat; circles and rings go through `FastDraw` (baked white disc/ring textures); enemies and their
    status bars redraw only when what they show changes; physics is capped at 4 steps a frame. Same crowd: 31-39 fps.
  - *Frozen during finishers:* the contestant was rooted for the pose and every enemy in reach was stunned, so the
    floor stopped. Now you walk and dodge through the move (the pose holds back attacks and skills only) and enemies
    in reach are slowed (`FINISHER_GAWP_SLOW`, for the sponsor's `finisher_stun` seconds); the `show` scenario
    checks both.
  - *No more boxers; male or female:* the contestant wore heart-print boxers, a trope borrowed too directly
    from Dungeon Crawler Carl. They now wear belted trousers. A second body (`contestant_f`: longer hair, a
    narrower waist) is drawn on the same rig with identical hand, boot and weapon anchors, so all gear fits
    both. Pick it on the title screen's **Body** row, the Lot's Stage Door or with `--body=male|female`.
    `CharacterBuild.body_type` is saved with the run and with retirees. `ActorSprite.set_look` swaps the
    sheet, so the player, paper doll, cast portraits, retirees and coaches all follow it. `test_art` checks
    that the rigs match.
  - *Difficulty setting; the gamepad played harder than mouse and keyboard:* a new **Play** settings page (title
    Options and the pause menu) has **Difficulty** (Story 50% / Relaxed 70% / Easier 85% / Standard / Harder 120% /
    Brutal 140% of the damage contestants take, applied in `HealthComponent.apply_damage` so hazards count too) and
    **Aim assist (gamepad)**: off / light / strong. `AimAssist.bend` turns a stick's aim (right stick or move
    direction) toward the living enemy nearest to it in angle (14 or 24 degree cone, 240 px), light only part way.
    Both only apply in a game a person plays (`Settings.gameplay_live`), so bots, smoke seeds and tests stay
    frame-exact whatever is saved. Enemies, loot and Residuals don't change with difficulty.
  - *HUD differed between pad and keyboard/mouse:* the quick-action strip under the player panel (potion, mana,
    ammo, level up) only showed on a pad. It now shows for every device, keyed by d-pad arrows on a pad and by
    the bound keys (F / T / X / L by default) otherwise; the option is now **Quick-action legend on the HUD**.
  - **Armour resistances** ("Armor should have the option of adding resistances"): three new stats, `resist_fire`,
    `resist_arcane` and `resist_acid` (capped at 75%, `Damage.RESIST_CAP`, applied after armour in `Damage.resolve` and to
    burns in `Combat.apply_dot`). Enemies now have a `damage_type`: Candle Acolytes and Crispy Rehires deal fire, Sewer
    Spitters and Fatbergs acid, Grieving Governesses and Reply-All Slingers arcane (the bestiary says so). Oven Mitts,
    Dish Gloves and the Tinfoil Hat carry a matching implicit; armour can roll *Flame-Retardant*, *of Hazmat Compliance*
    and *of Grounding*. The Character sheet's Defense block lists all three. Next: resist-flavoured uniques and a
    Hazmat Suit base in the item plan.
  - **Hollowmere loot** ("still doesn't have enough loot boxes for items"): finding a floor's story item now pays
    every contestant a box (OrgDefinition.story_box: Silver on Gravemark, which always holds an Uncommon+ item;
    Bronze on Velocorp), listed as *The Story Lead* on The Show page. Gravemark's fewer, tougher enemies also drop
    items 1.5x as often (item_drop_mult). The gravemark smoke run went from 3 to 9 items over three floors.
  - **Hollowmere ramp** ("mid points of hollowmere could be tougher, with more different enemies"): two new
    household enemies painted in rt/enemy_art.py: the **Suit of Armour** (slow, armoured, a long-telegraphed
    overhead *slam*) and the **Scullery Maid** (fast, fragile, a three-stab *flurry* with almost no wind-up).
    Candle Acolytes (fire puddles) now work the manor too. The manor's 13 packs became 22, and the mixed ones
    (armour, acolytes, supervisors, script doctors) start on floor 2-3 instead of floor 4, which the manor never
    reached. Budget per floor 6 -> 7. Bench (fighter bot, 5 Gravemark seeds): ~15-40% more damage taken over a
    season, same win rate (2/5; the bot is weak at stealth). Gravemark's Ossuary half is next if it still feels flat.
  - **Boss arenas lock** ("You need a boss room - which can lock during a boss battle"): the boss floor's
    stairs room is now at most 15 cells a side (`FloorGenerator.BOSS_ARENA_MAX`; it used to be the whole leaf, up to
    20 cells), picked from the roomiest of the farthest leaves. Every corridor mouth gets a portcullis (`BossGate`,
    `FloorPlan.boss_gates`; a long grazing opening is walled off unless it's the only way in). `BossArena` drops
    them once a contestant is inside with the boss, pulls co-op stragglers in, and lifts them when the boss falls or
    nobody alive is left inside (a respawn lands outside). System AI bark `arena_sealed`; unit test on every layout.
  - **Story-appropriate exits:** biomes have an `exit_theme` (office, sewer, manor, crypt) on top of the exit shape (stairs, ladder, door). The Sewers get grated hatches, manholes and iron hatch doors; Hollowmere gets cellar trapdoors, carpeted steps and oak servants' doors; the Ossuary gets skull-lined crypt steps and stone sepulchre arches. Each theme has its own System AI exit names.
  - **Meet the Hollowmere cast:** a chapter can put a story character on the floor (`npc`: label, outfit, lines; `StoryNpc`), standing a few steps from the start (`FloorPlan.npc_cell`). Hollowmere's unnamed, unpaid Intern (a new cast member with his own portrait) talks to you on floors 1-3, dropping hints about the key and the crypt; after the ledger gives him away, he is Edmund on floor 4, with the Intern's face (a line's `look` can override the portrait). Interact plays the lines in the dialogue box; automated runs read them over his head.
  - **Item content plan:** [ITEM_PLAN.md](ITEM_PLAN.md) (with a concept sheet in `docs/art/item_plan/`): armour weights, ~16 new affixes (mechanic and class-leaning), 12 Celebrity uniques with signature powers, four biome story sets, keepsakes from story props, pre-rendered item icons (`art/item_art.py`), pacing targets per depth and phases I1-I6.
- **Cards and shops (2026-12-09):** the picker cards (Casting Call classes, level-up skills, perks)
  carry painted emblems (`ui/card_art.gd`, keyed by skill delivery / item family / class id); item
  bases have a `class_affinity` tag that smart loot and the shop's gear stock lean toward for that
  class (drops, loot boxes and the Concierge all pass the player's class now); the Green Room and
  The Lot's booths share one chrome (`ui/shop_chrome.gd`: title band, segmented tabs, wallet chips,
  fixed-size list) and the shop window is clamped to the 640x360 pixel-art viewport.
- **Class concepts (2026-12-09):** base classes with earned subclass promotions (start base at the
  Casting Call, promote on a cleared floor; subclasses add skills, bonuses *and* downsides). Three
  new bases (Bard, Rogue, Monk) and three subclasses per base; concepts and boards in
  [CLASS_CONCEPTS.md](CLASS_CONCEPTS.md), rendered by `art/concept_classes.py`.
- **Content run (2026-12-08), before M7:** the end-of-run retire offer is a real button that opens a
  naming dialog (custom stage names, ROLL / SIGN / SKIP) instead of hotkey states; `checked_run.gd`
  now ignores the headless exit's "leaked at exit" RID ERROR lines (the engine tears the dummy
  renderer down before the TextServer; it is shutdown noise, not a game bug). Concepts for a third
  show-runner, second seasons for Velocorp and Gravemark, and their new biome/enemy sets: see
  [CONCEPTS.md](CONCEPTS.md).

### M8 — Content
- Acts 2–4 biomes, special floors (Cooking Show, Dating Show, Game Show), side branches.
- Full launch roster: 8 races, 10 classes, ~8 patrons, all 6 orgs, Celebrity uniques, sets.
- Balance simulator tuned against target curves; difficulty "Network Mandates".
- More series formats and show-runners for the central thread; more ghoul variants; skill and weapon rank
  breakpoints for the whole roster.
- **Campaign format and the central thread** (plan, decisions taken 2026-12-09: [CAMPAIGN.md](CAMPAIGN.md)): steps C0-C6.
  - ✅ C0, the Lot's **Tavern** (The Holding Pen: unemployed retirees, hired barman, a one-per-season Residuals menu) landed on 2026-12-09, before M7. Decisions: the player chooses the ending, retirees can start a campaign, campaign difficulty scales by zone.
  - C1, the **`wilds` outdoor layout** (soft cover, daylight) with Wychwood as the first outdoor biome, and C2, **corpse-run death**, can run alongside M7.
  - C3, the **hand-built `CampaignMap` -> `FloorPlan`** pipeline with a perf check on a big outdoor map.
  - C4, the `CampaignState` save with Pods, towns and quests, then C5, the Prologue + Act 1 *Wychwood*, are the campaign's vertical slice; C6 is Acts 2-4 (Lowfield, Ashgate streets, the Root).
- **Enemy variety follow-ups** (from the 2026-12-10 enemy review; the first pass is under M7 above):
  - *Secondary quick attacks:* an optional `quick_attack` on `EnemyDefinition` (a light, near-instant move
    used at point-blank range, like the bosses' swipe): Shift Supervisor shove (knockback, no damage),
    Period Footman jab, Method Actor slap; the Fatberg's burst as a 3-shot volley.
  - *De-clone the rest:* the Method Actor charges down a line instead of cleaving like the Heir; the Candle
    Acolyte lays a short fire line instead of the Spitter's puddle; the Script Doctor buffs nearby mobs
    (rewrites: faster, tougher) instead of raising ghouls like the HR Rep; the HR Rep's raiser stays unique.
  - *Fill the Cubicle Farm:* one ranged area-denial mob (a printer that jams the floor with paper) and one
    fast, fragile melee mob, so the set doesn't lean on Sewers reskins.
  - *Per-show tuning:* the Pipe Rat's fast opener applies on every show; a per-org override (Gravemark's
    stealth showing it off, Velocorp's not) needs `OrgDefinition` enemy overrides.
  - *Caveats:* bots dodge from `telegraph_progress()` / `danger_zone()`, so near-instant attacks land on them
    more often; smoke seeds can tip after any attack change (bisect, then re-seed), and check `dev.gd -- bench`
    damage per depth before and after.
- **Crafting** (idea backlog) for the classical-RPG series (and Hungering Deep Media): salvage materials,
  recipes as data, a Workshop facility. Kept out of fast roguelike seasons unless an org opts in.
- **Stealth** (design §7 "Vision, cover & stealth"):
  - an awareness meter and vision cones
  - a Stealth stat and sneak/rogue classes
  - backstab/ambush bonuses
  - "the audience hates stealth" hype rules
  - half and destructible cover
  - manual (interact) doors with lock, bar and peek states (M3 playtest), alongside the Green Room auto-doors
  - Can move earlier if a stealth class lands in M3.

### M9 — Online Co-op
- Host-authoritative model using Godot high-level multiplayer (ENet; Steam networking later).
- Sync: spawners for entities, synchronizers for transforms/state; RPCs for intents and events.
- Lobby/invite flow; reconnect at stairs transitions; floors reproduced from a host-sent seed.

### M10 — Polish & Release
- Accessibility (game speed, damage-taken slider, colorblind-safe telegraphs, reduce shake, remappable controls).
- "Broadcast Standards" filter, performance pass, save robustness and migration, achievements/platform integration, and a build/release pipeline.

## Top risks
| Risk | Mitigation |
|---|---|
| Scope creep | Vertical-slice gate (M6); content only in M8; strict out-of-scope lists per milestone |
| Isometric tech pitfalls | M0-03 spike first; keep entity origins at the feet; avoid tall overlapping colliders |
| Art bottleneck | Placeholders until M6; lock the style guide (palette, sizes) at M6 start (✅ style locked 2026-12-17, docs/ART_DIRECTION.md) |
| Balance across many combinations | Validators + simulator from M3; smart loot; the relaxed-difficulty target gives slack |
| Co-op retrofit cost | Readiness rules from M0; the M0-15 spike; local co-op before more content |
| Long runs feel grindy | Org-driven pacing, short early floors, suspend/resume, frequent loot boxes |
