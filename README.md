# Dungeon Crawler (working title)

An isometric pixel-art action roguelike set on a satirical intergalactic dungeon game show.
Hack-and-slash combat, lots of builds and loot, and runs shaped by the show-runner org.

- Design: [docs/GAME_DESIGN.md](docs/GAME_DESIGN.md)
- Roadmap and milestone plans: [docs/ROADMAP.md](docs/ROADMAP.md)
- AI developers: [AGENTS.md](AGENTS.md)

**Status:** M2: a full run loop. A 5-floor **Velocorp mini-season** of procedurally generated Sewers floors,
with XP and levels, a strike timer, a Green Room (safe room, shop and save point) on every floor, Sponsor
Bailouts (revives), a two-phase floor boss (The Regional Manager) guarding the final exit, death and victory
screens, and suspend/resume from a title screen. The M0 wave arena is still available with `--arena`.

## Requirements
- **Godot 4.7.2-stable** (pinned, standard build, not .NET). Download it from
  <https://godotengine.org/download/archive/4.7.2-stable/>.

## Run
Open `game/project.godot` in Godot and press **F5**, or from the command line:

```powershell
godot --path game
```
The title screen starts a new season or continues the saved one. The game saves at every stairs transition and
the first time you enter a floor's Green Room; quitting (Esc, then Quit to Title or Exit Game) resumes from the last save.

## Controls
Defaults below. Keyboard and mouse controls are rebindable from the pause menu (**Esc → Controls**: click a slot,
press the new key or mouse button); they're saved to `user://keybinds.cfg`. Gamepad buttons are fixed for now.

| Action | Keyboard + mouse | Gamepad |
|---|---|---|
| Move | WASD / arrows | Left stick / D-pad |
| Aim | Mouse | Right stick (else move direction) |
| Inspect an enemy (name, health, hunting/unaware) | Hover it, or hit it | Hit it |
| Attack (3-hit folding-chair combo; hold to keep swinging) | Left mouse / J | X / Right trigger |
| Sponsor Grenade: hold to aim (landing preview; range grows while held, movement slows), release to throw | Right mouse / Q | Y / RB |
| Sneak (slow; enemies notice you at 40% range; unaware enemies take 2.5× melee damage; you can aim and throw grenades while sneaking) | Ctrl / C (hold) | Left trigger (hold) |
| Dodge roll (i-frames) | Space / Shift | A / LB |
| Drink a health potion (bought in the Green Room) | F | Back |
| Use a Sponsor Bailout when dead (respawn at the floor start or the last Green Room) | Attack | Attack |
| Join as another player (local co-op) | — | START |
| Take the stairs (stand on the hatch, whole party nearby) / use the Green Room shop terminal | E / Enter | B |
| Map: corner radar / full map | Tab / M | — |
| Pause menu: Resume, Controls (rebinding), Bestiary, Notebook, Settings (fog), New Season, Quit to Title, Exit Game | Esc | — |
| Debug overlay + hitboxes | F3 | — |
| Cycle fog of war (radius → hybrid → line of sight → off) | F4 | — |
| Fog vision radius bigger / smaller (admin setting) | PageUp / PageDown | — |
| Add a bot player (co-op test) | F2 | — |
| New floor with a random seed (Shift: rebuild the same seed) | F5 | — |
| Generation visualizer (rooms, graph, critical path, packs) | F6 | — |
| Type a seed / skip to the next floor | F7 / F8 | — |

## Tests
Everything runs through one error-checked entry point (fails on any script/engine error, timeout, bad
exit code or missing expected output). From `game/`:
```powershell
godot --headless -s res://tools/dev.gd -- setup     # first time, and after adding class_name scripts
godot --headless -s res://tools/dev.gd -- test      # unit tests
godot --headless -s res://tools/dev.gd -- smoke     # bot smoke suites: floor, floors3, coop, arena, season
godot --headless -s res://tools/dev.gd -- ci        # everything CI runs
godot --headless -s res://tools/dev.gd -- bench 3   # difficulty benchmark: 3 bot seasons, averages per floor
godot --headless -s res://tools/dev.gd -- run --smoke-test --seed=7 --players=4   # any checked game run
godot --headless -s res://tools/dev.gd -- dump --seed=42 --depth=1                # print a floor as ASCII
godot --headless -s res://tools/dev.gd -- help
```
Game options (after `--`): `--seed=N` (run seed; skips the title screen), `--depth=N` (also skips it), `--arena`,
`--bot`, `--lazy-bot` (the bot ignores telegraphs), `--players=N`, `--debug`, `--genview`,
`--fog=hybrid|los|radius|off`, `--vision=PX`, `--smoke-test`, `--floors=N`, `--screenshot=PATH --screenshot-frames=N`.
Automated runs (bots, smoke tests, screenshots) never write the run save or the bestiary/notebook file.

CI (GitHub Actions) runs the same commands on every push. AI assistants: start with [AGENTS.md](AGENTS.md).
## Project layout
```
game/
  core/       autoloads (EventBus, PlayerRegistry, Rng, GameFeel, DebugFlags) + shared constants
  systems/    stats, combat, loot, audience, vision, progress (achievements, bestiary), progression (XP),
              run (run state + save, strike clock, shop catalog) — pure logic where possible
  entities/   player (input → intents → character), enemies (incl. the boss), props (crates, traps, stairs,
              Green Room, shop terminal, overtime rigs), projectiles, pickups (gold, health, XP), effects
  data/       content Resources (.tres): characters, enemies, biomes (room prefabs, packs, budgets, boss),
              orgs (show-runners), progression (level curves)
  world/      layout/tiles/map, generation (pure-logic floor generator + scene builder), fog of war, camera,
              run director (season rules), main scene
  ui/         title screen, HUD, player panels, shop, run summary, minimap, debug overlay, generation debug tools
  tools/      dev.gd (checked test/smoke/CI entry point), checked_run.gd, dump_floor.gd
  tests/      headless test runner + unit tests
```

## License
GPL-3.0. See [LICENSE](LICENSE).
