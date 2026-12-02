# Dungeon Crawler (working title)

An isometric pixel-art action roguelike set on a satirical intergalactic dungeon game show.
Hack-and-slash combat, lots of builds and loot, and runs shaped by the show-runner org.

- Design: [docs/GAME_DESIGN.md](docs/GAME_DESIGN.md)
- Roadmap and milestone plans: [docs/ROADMAP.md](docs/ROADMAP.md)
- AI developers: [AGENTS.md](AGENTS.md)

**Status:** M1: procedurally generated Sewers floors (rooms, corridors, handcrafted prefabs, enemy packs,
crates, traps, a vault chest, stairs to the next floor), fog of war and a minimap. The M0 wave arena is still
available with `--arena`.

## Requirements
- **Godot 4.7.2-stable** (pinned, standard build, not .NET). Download it from
  <https://godotengine.org/download/archive/4.7.2-stable/>.

## Run
Open `game/project.godot` in Godot and press **F5**, or from the command line:

```powershell
godot --path game
```

## Controls
| Action | Keyboard + mouse | Gamepad |
|---|---|---|
| Move | WASD / arrows | Left stick / D-pad |
| Aim | Mouse | Right stick (else move direction) |
| Inspect an enemy (name, health, hunting/unaware) | Hover it, or hit it | Hit it |
| Attack (3-hit folding-chair combo; hold to keep swinging) | Left mouse / J | X / Right trigger |
| Sponsor Grenade: hold to aim (landing preview; range grows while held, movement slows), release to throw | Right mouse / K / Q | Y / RB |
| Sneak (slow; enemies notice you at 40% range; unaware enemies take 2.5× melee damage) | Ctrl / C (hold) | Left trigger (hold) |
| Dodge roll (i-frames) | Space / Shift | A / LB |
| Respawn when dead | Attack | Attack |
| Join as another player (local co-op) | — | START |
| Take the stairs (stand on the "Next Episode" hatch, whole party nearby) | E / Enter | B |
| Map: corner radar / full map | Tab | — |
| Pause (pages: controls, bestiary, notebook; 1/2/3 or ←/→) / restart | Esc / R | — |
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
godot --headless -s res://tools/dev.gd -- smoke     # bot smoke suites: floor, floors3, coop, arena
godot --headless -s res://tools/dev.gd -- ci        # everything CI runs
godot --headless -s res://tools/dev.gd -- run --smoke-test --seed=7 --players=4   # any checked game run
godot --headless -s res://tools/dev.gd -- dump --seed=42 --depth=1                # print a floor as ASCII
godot --headless -s res://tools/dev.gd -- help
```
Game options (after `--`): `--seed=N` (run seed), `--depth=N`, `--arena`, `--bot`, `--lazy-bot` (the bot
ignores telegraphs), `--players=N`, `--debug`, `--genview`, `--fog=hybrid|los|radius|off`, `--vision=PX`,
`--smoke-test`, `--floors=N`, `--screenshot=PATH --screenshot-frames=N`.

CI (GitHub Actions) runs the same commands on every push. AI assistants: start with [AGENTS.md](AGENTS.md).
## Project layout
```
game/
  core/       autoloads (EventBus, PlayerRegistry, Rng, GameFeel, DebugFlags) + shared constants
  systems/    stats, combat, loot, audience, vision (pure logic where possible)
  entities/   player (input → intents → character), enemies, props (crates, traps, stairs), projectiles, pickups, effects
  data/       content Resources (.tres): characters, enemies, biomes (room prefabs, packs, budgets)
  world/      layout/tiles/map, generation (pure-logic floor generator + scene builder), fog of war, camera, main scene
  ui/         HUD, player panels, minimap, debug overlay, generation debug tools
  tools/      dev.gd (checked test/smoke/CI entry point), checked_run.gd, dump_floor.gd
  tests/      headless test runner + unit tests
```

## License
GPL-3.0. See [LICENSE](LICENSE).
