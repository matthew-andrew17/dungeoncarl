# Dungeon Crawler (working title)

An isometric pixel-art action roguelike set on a satirical intergalactic dungeon game show.
Hack-and-slash combat, lots of builds and loot, and runs shaped by the show-runner org.

- Design: [docs/GAME_DESIGN.md](docs/GAME_DESIGN.md)
- Roadmap and milestone plans: [docs/ROADMAP.md](docs/ROADMAP.md)

**Status:** M0 combat prototype: one test arena, one contestant, two enemy types, 5 waves.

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
| Attack (3-hit folding-chair combo; hold to keep swinging) | Left mouse / J | X / Right trigger |
| Skill: Sponsor Grenade (aimed at cursor) | Right mouse / K / Q | Y / RB |
| Dodge roll (i-frames) | Space / Shift | A / LB |
| Respawn when dead | Attack | Attack |
| Join as another player (local co-op) | — | START |
| Pause (shows this controls list) / restart | Esc / R | — |
| Debug overlay + hitboxes | F3 | — |
| Cycle fog of war (radius → line of sight → off) | F4 | — |
| Fog vision radius bigger / smaller (admin setting) | PageUp / PageDown | — |
| Add a bot player (co-op test) | F2 | — |

## Tests
```powershell
cd game
godot --headless --import                       # first time only (builds the class cache)
godot --headless -s res://tests/run_tests.gd    # unit tests
godot --headless --fixed-fps 60 --disable-vsync -- --smoke-test --seed=42             # bot clears the arena
godot --headless --fixed-fps 60 --disable-vsync -- --smoke-test --seed=7 --players=2  # co-op smoke test
```
Other arena options (after `--`): `--seed=N`, `--bot`, `--lazy-bot` (the bot ignores telegraphs),
`--players=N`, `--debug`, `--fog=radius|los|off`, `--vision=PX`, `--screenshot=PATH --screenshot-frames=N`.

CI (GitHub Actions) runs the same commands on every push.

## Project layout
```
game/
  core/       autoloads (EventBus, PlayerRegistry, Rng, GameFeel, DebugFlags) + shared constants
  systems/    stats, combat, loot, audience, vision (pure logic where possible)
  entities/   player (input → intents → character), enemies, projectiles, pickups, effects
  data/       content Resources (.tres): characters, enemies
  world/      arena layout/tiles/map, fog of war, wave spawner, camera, main scene
  ui/         HUD, player panels, debug overlay
  tests/      headless test runner + unit tests
```

## License
GPL-3.0. See [LICENSE](LICENSE).
