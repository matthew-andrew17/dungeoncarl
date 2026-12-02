# AGENTS.md — quick start for AI developers

You are working on **Dungeon Crawler (working title)**: an isometric pixel-art action roguelike set on a
satirical dungeon game show, built in **Godot 4.7.2** with statically typed GDScript. Read this file
first; it is the shortest path to being productive and not breaking things.

## 1. Orient yourself (5 minutes)
| Read | Why |
|---|---|
| [`docs/ROADMAP.md`](docs/ROADMAP.md) | What's done, what's next, and the plan/status of the current milestone |
| [`docs/GAME_DESIGN.md`](docs/GAME_DESIGN.md) | Design intent: pillars, systems, tone (§6 **Voices**), tech structure (§10), decisions log (§12) |
| [`README.md`](README.md) | Controls, run options, project layout |

**Current state:** M0 (combat) and M1 (procedural floors) are done. Next up is M2 (run loop, XP v0).

## 2. Commands
Godot 4.7.2 standard build (not .NET). On this dev machine it lives at
`%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe`; below it's just `godot`.
Use the **console** executable on Windows so output is visible.

Everything goes through one error-checked entry point. Run from the `game/` folder:
```
godot --headless -s res://tools/dev.gd -- setup        # import; needed after cloning and after adding a class_name script
godot --headless -s res://tools/dev.gd -- test         # unit tests (~1 min)
godot --headless -s res://tools/dev.gd -- smoke        # bot smoke suites: floor, floors3, coop, arena (~2-3 min)
godot --headless -s res://tools/dev.gd -- smoke floor  # one suite
godot --headless -s res://tools/dev.gd -- ci           # exactly what CI runs: setup + test + all smoke suites
godot --headless -s res://tools/dev.gd -- run --smoke-test --seed=7 --players=4   # any game run, checked
godot --headless -s res://tools/dev.gd -- dump --seed=42 --depth=2                # print a generated floor
```
A run **fails** on any `SCRIPT ERROR` / `ERROR:` line, a timeout, a non-zero exit, or missing expected
output (see `game/tools/checked_run.gd`). Never call a change done while `dev.gd -- ci` fails.

Playing / screenshots (windowed, not headless):
```
godot --path game                                                   # play (P1 = keyboard+mouse or pad)
godot --path game -- --bot --seed=42 --screenshot=out.png --screenshot-frames=600
```
Useful game options (after `--`): `--seed=N --depth=N --arena --bot --players=N --lazy-bot --debug
--genview --fog=los|radius|off --vision=PX --smoke-test --floors=N`. In-game admin keys are listed on the
pause screen (Esc).

## 3. Architecture in one screen
```
game/
  core/       autoloads: EventBus (all gameplay events), PlayerRegistry (no global player!), Rng (named seeded streams),
              GameFeel, DebugFlags; constants (Layers, Faction, Tuning)
  data/       content as Resources (.tres): enemies, characters, biomes (room prefabs as ASCII, packs, budgets)
  systems/    pure-ish logic: stats (StatBlock/Modifier), combat (DamageSpec → Combat.apply_hit), vision (VisionGrid),
              loot, audience (System AI barks), progress (AchievementBook, Achievements data, FieldNotes
              bestiary/notebook saved to user://, ProgressTracker wiring events to them)
  entities/   player (PlayerInput → intents → PlayerCharacter; BotBrain produces the same intents), enemies
              (EnemyBase state machine + Grunt/Spitter, EnemyFactory), props, projectiles, pickups, effects
  world/      main.gd (the only scene; builds everything in code), ArenaLayout/ArenaMap (grid, tiles, collision, A*),
              generation/ (FloorGenerator → FloorPlan → FloorBuilder), fog_of_war, camera, wave spawner (arena)
  ui/         HUD (pause pages: controls/bestiary/notebook), TargetFrame, WorldPrompt (on-top world text),
              minimap, debug overlay, generation debug tools
  tools/      dev.gd (entry point), checked_run.gd, dump_floor.gd
  tests/      run_tests.gd (runner) + unit/test_*.gd
```
Data flow: input → intents → character → Hitbox/Hurtbox → `Combat.apply_hit` → `EventBus` → listeners
(HUD, announcer, loot, effects). Floors: `FloorGenerator` (pure) → `FloorPlan` (data) → `ArenaMap.build`
+ `FloorBuilder.populate` (nodes).

## 4. Rules (these are load-bearing)
1. **Co-op ready:** never assume a single player. Use `PlayerRegistry` (nearest/alive players); input only
   via `PlayerInput` intents.
2. **Events over references:** gameplay emits on `EventBus`; presentation, audience and meta systems listen.
3. **Determinism:** all gameplay randomness comes from `Rng.stream(&"name")` (or an RNG passed into pure
   logic). Never use `randf()` / `randi()` in gameplay or generation. The same seed must give the same floor.
4. **Pure logic stays pure:** generators, validators, stats, damage and vision are `RefCounted` scripts with
   no scene or autoload access, so the unit tests can run them. Scripts run with `-s` (tests, tools) **cannot use
   autoloads**; touching one makes the script fail to compile. Anything that references `Rng`, `EventBus`,
   `DebugFlags` etc. (e.g. Hitbox, enemies) can't be loaded from a unit test.
5. **Data over code:** new content = new/edited `.tres` data. Every data type has a `validate()`, and
   `tests/unit/test_data_validation.gd` checks every file in `data/`. Extend the validator when you add fields.
6. **Static typing everywhere**, Godot 4 style (`var x := ...`, typed arrays, return types). Don't name
   methods `_get`, `_set`, `_init`-like Object virtuals by accident (`_get(cell)` broke the build once).
7. **Two voices** (GAME_DESIGN §6): world text, item descriptions, achievements and barks are written by the
   **System AI**: sarcastic, insulting, bureaucratic, indifferent to ratings. Only show-runner components
   talk about the show (hype, ratings, sponsors). Satire punches at systems and the show, not real groups.
8. **Placeholder art** is drawn in code until M6; don't add art assets without a plan.
9. **Relaxed difficulty:** every enemy attack is telegraphed (validator enforces ≥ 0.25 s); nothing hits
   from outside the vision radius.

## 5. Adding things
| Task | How |
|---|---|
| New enemy type | `data/enemies/<id>.tres` (EnemyDefinition, incl. `behavior` + `budget_cost`); add it to a biome's `enemies` and `packs`. New behaviour = subclass `EnemyBase`, add it to `EnemyDefinition.KNOWN_BEHAVIORS` and `EnemyFactory`. |
| New room prefab | Add a `RoomPrefab` sub-resource to `data/biomes/<biome>.tres`: ASCII legend in `room_prefab.gd`, outer ring must be floor, exactly one role tag. Run `dev.gd -- test` (validator + 1,000-seed test) and `dev.gd -- dump`. |
| New biome | New `BiomeDefinition` `.tres`; the data test picks it up automatically. |
| New gameplay event | Signal on `core/event_bus.gd`; emit from gameplay, listen in UI/audience. |
| New System AI bark | `systems/audience/announcer.gd` (moves to data in M4). Keep the voice. |
| New achievement | A row in `systems/progress/achievements.gd` (`RUN` tiers, `CAREER` tiers or `ONE_OFFS`); new counters go in `Achievements.validate` and get counted in `ProgressTracker`. Unit tests validate the tables. |
| New interaction prompt / world label | Child `WorldPrompt` (draws above walls and fog, hidden outside vision), not `draw_string` on a floor node. |
| New notebook entry | `FieldNotes.NOTEBOOK` + a `_discover(id)` call in `ProgressTracker`. Enemies need `display_name` + `description` (validator enforces). Automated runs (bots, smoke, screenshots) never write the player's notes file. |
| New unit test | `tests/unit/test_<area>.gd`, `extends TestCase`, methods `test_*`; pure logic only (see rule 4). |
| New class_name script | Run `dev.gd -- setup` afterwards or other scripts won't resolve it. |

## 6. Pitfalls we have hit
- **A parse error in the main scene makes headless Godot hang** instead of exiting. `dev.gd` kills it and
  reports the error; raw `godot --headless ...` runs will just sit there.
- **The Godot editor can re-save `.tres` files.** Once it wiped every room's `rows` while a script failed
  to compile. If you have the editor open while scripts are mid-edit, check `git diff data/` afterwards;
  `test_data_validation` catches the damage.
- **Physics rays don't hit a shape they start inside**; cover checks rely on that, so keep actor origins at their feet.
- **Expected failures in pure logic should use `push_warning`, not `push_error`.** The checker treats every
  `ERROR:` line as a failure.
- Git warns about CRLF → LF on Windows; harmless.
- Headless runs with `--fixed-fps 60` are uncapped, so wall time vs game time is a quick CPU budget check.

## 7. Definition of done for a change
- [ ] `godot --headless -s res://tools/dev.gd -- ci` passes (from `game/`).
- [ ] New behaviour has focused tests (pure logic: unit tests; gameplay: at least a smoke run or a checked `run`).
- [ ] Visual changes checked with a windowed `--screenshot` run.
- [ ] Docs updated where they describe the changed behaviour (ROADMAP status, GAME_DESIGN decisions, README controls/options).
- [ ] No secrets or large binaries committed. Commit messages say what and why.
