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
| 5 | Choosing a class on floor 3 risks two dull opening floors. | Floors 1–2 are short, and the unclassed contestant gets a fun gimmick weapon (a folding chair). Velocorp holds its Casting Call on floor 2. Revisit after M3 playtests. |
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
| M0 | Combat Prototype | Combat feels good; core architecture skeletons exist | 3–5 min arena fight vs. 2 enemy types feels responsive and readable (see M0 plan) |
| M1 | One Floor | Procedural floor generation | Seeded Sewers floor: rooms, corridors, prefabs, enemies, drops, stairs; same seed gives the same floor |
| M2 | Run Loop | Floors chain into a run | 5-floor mini-season with strike timer, **XP and levels (v0)**, Green Room shop, death/victory screens, suspend/resume |
| M3 | Builds | Build variety | Casting Call, 3 races, 3 classes, level-up offers (banked picks), items with affixes, inventory/equipment, data validators |
| M4 | The Show | Game identity | Hype meter, ~30 achievements, announcer, loot boxes, 2 orgs, 2 patrons |
| M5 | Meta | Long-term goal | Profile save, Residuals, The Lot hub, retirement creates an NPC + 2 facilities, unlock pool |
| M6 | Vertical Slice | Quality bar | Act 1 (3 floors + boss) with final art for one biome, audio, juice; external playtest |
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
  world/test_arena.tscn          # the only scene file; everything else is built in code for M0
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

## M1–M10 scope notes

### M1 — One Floor
- Generator pipeline (design §7) as pure-logic steps plus a scene builder: plan → room graph → prefabs → connect → populate → decorate → validate.
- One biome (**Sewers**) with 8–12 handcrafted room prefabs, including start, stairs, and one vault.
- Encounter budget by depth; enemy packs; breakables and traps (1–2 types).
- Fog of war: carry explored memory per floor (in the save), add a minimap built from the same `VisionGrid`, and decide radius vs. line-of-sight vision in procgen rooms.
- Enemy perception v1: packs aggro only with line of sight or noise (no aggro through walls into other rooms). Add a noise event on the EventBus for attacks/explosions.
- Cover-aware AI basics: ranged enemies reposition for a clear shot.
- Debug tools: seed input, regenerate key, a generation visualizer.
- Tests: the same seed produces an identical layout; 1,000 random seeds all pass the reachability check.

### M2 — Run Loop
- Floor transitions, a 5-floor mini-season, strike timer with warnings, and a Green Room shop (consumables only).
- **XP and levels v0** (design §4 "Experience & levels"). Pulled forward from M3 so player power
  grows across floors while the difficulty curve is first tuned:
  - Enemies drop XP orbs (reusing the pickup/magnet system); bonus XP for floor clear and boss.
  - `LevelCurve` data Resource plus a pure-logic `Experience` component (per player, unit tested).
  - Each level grants flat stat growth through `StatBlock` modifiers (no choices yet).
  - HUD XP bar and level number per player panel; a level-up flash and announcer bark.
  - Co-op rule: every living player nearby gets full XP from a kill.
  - Tests: the curve is monotonic; a bot reaches the target level band (about level 6–8) by floor 5.
- `OrgDefinition` data with one org (Velocorp) driving multipliers (including XP).
- Death screen (with "CANCELLED" satire) and victory screen with run stats.
- **Run save/resume** at stairs and Green Rooms.
- One floor boss with 2 phases.

### M3 — Builds
- Casting Call UI; races/classes as data; 3 of each to start (Human/Hill Dwarf/Goblin × Fighter/Pyromancer/Hunter).
- Ability = trigger + targeting + effects framework, with 12–15 skills built from it.
- Level-up offers (3 choices) on top of the M2 XP system. Picks are banked: no forced pause; a picker
  with slow-time in single player, and spending in Green Rooms. Race/class stat growth per level.
- Items, rarity, affixes, equipment slots, inventory UI, smart-loot weighting.
- Content **data validators** (missing references, out-of-range values) and a first **balance simulator** (DPS/EHP vs. depth curves).

### M4 — The Show
- Hype meter with decay to a floor, ~30 achievements, announcer bark system (event + cooldown + spice tag).
- Loot boxes (5 tiers) with opening animation.
- A second org (Gravemark: darkness rule script, using per-tile light levels that shrink vision radius for players and enemies).
- 2 patrons with likes/dislikes and favor powers.

### M5 — Meta
- Profile save, separate from run save, with versioned migration.
- Residuals and Fame, and an unlock tree.
- **The Lot** hub scene; retirement flow that turns a character into an NPC (name, look, signature item).
- 2 facilities (Training Guild, Merch Store) with tiered upgrades.

### M6 — Vertical Slice
- Act 1 complete and polished: 3 floors, 1 special floor, an act boss.
- Final art direction locked: one biome tileset, the player character, 6 enemies.
- Audio pass (SFX, 2 music tracks, announcer VO placeholder or TTS).
- External playtest with 5+ people. **Go/no-go gate before content breadth.**

### M7 — Local Co-op
- 2–4 local players (drop in/out), shared camera with leash, per-player HUD panels.
- Downed/revive mechanic, enemy HP/count scaling per player, per-player instanced loot.
- Co-op-specific hype bonuses (synergy kills, "friendly fire incidents" as jokes).

### M8 — Content
- Acts 2–4 biomes, special floors (Cooking Show, Dating Show, Game Show), side branches.
- Full launch roster: 8 races, 10 classes, ~8 patrons, all 6 orgs, Celebrity uniques, sets.
- Balance simulator tuned against target curves; difficulty "Network Mandates".
- **Stealth** (design §7 "Vision, cover & stealth"):
  - an awareness meter and vision cones
  - a Stealth stat and sneak/rogue classes
  - backstab/ambush bonuses
  - "the audience hates stealth" hype rules
  - half and destructible cover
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
| Art bottleneck | Placeholders until M6; lock the style guide (palette, sizes) at M6 start |
| Balance across many combinations | Validators + simulator from M3; smart loot; the relaxed-difficulty target gives slack |
| Co-op retrofit cost | Readiness rules from M0; the M0-15 spike; local co-op before more content |
| Long runs feel grindy | Org-driven pacing, short early floors, suspend/resume, frequent loot boxes |
