# AGENTS.md — quick start for AI developers

You are working on **Dungeon Crawler (working title)**: an isometric pixel-art action roguelike set on a
satirical dungeon game show, built in **Godot 4.7.2** with statically typed GDScript. Read this file
first; it is the shortest path to being productive and not breaking things.

## 1. Orient yourself (5 minutes)
| Read | Why |
|---|---|
| [`docs/ROADMAP.md`](docs/ROADMAP.md) | What's done, what's next, and the plan/status of the current milestone |
| [`docs/CONCEPTS.md`](docs/CONCEPTS.md) | Season 2 concepts, played straight per STORY_GUIDE: Velocorp S2 *Asset Recovery*, Gravemark S2 *The Reading of the Will*, the third show-runner (The Bureau of Spectacle, *The Annual Inspection*), their new biomes/enemies, and the implementation plan |
| [`docs/CAMPAIGN.md`](docs/CAMPAIGN.md) | Plan (decided 2026-12-09: player-chosen ending, retirees can start a campaign, difficulty by zone): the Lot's Tavern (**built**, C0: unemployed retirees, barman, one Residuals dish a season), the central thread *Last Call* (played straight: the System AI wants to burn the growing Dungeon down before it swallows a city), the Continuity Engine, outdoor sets (woods, fields, city; the `wilds` layout) and the campaign format (persistent character, corpse-run death, large hand-built levels) |
| [`docs/CLASS_CONCEPTS.md`](docs/CLASS_CONCEPTS.md) | Base classes and earned subclass promotions: Mage/Bard/Rogue/Monk bases, 3 subclasses each, the promotion flow and data model |
| [`docs/ITEM_PLAN.md`](docs/ITEM_PLAN.md) | Item roadmap: armour weights, affix pass, Celebrity uniques, story sets, keepsakes, pre-rendered icons, phases I1-I6 |
| [`docs/MODEL_GUIDE.md`](docs/MODEL_GUIDE.md) | **If you are qwen4:latest or another small-context model:** work little by little — one task per session, minimal file reads, smallest test first, commit between steps |
| [`docs/GAME_DESIGN.md`](docs/GAME_DESIGN.md) | Design intent: pillars, systems, tone (§6 **Voices**), tech structure (§10), decisions log (§12) |
| [`README.md`](README.md) | Controls, run options, project layout |
| [`docs/STORY_GUIDE.md`](docs/STORY_GUIDE.md) | **Before writing any story, cast, bark or flavour text:** Matt's story and tone rules (low show self-reference, stories played straight, one beat per floor, rerun labels) |

**Current state:** M0 (combat), M1 (procedural floors), M2 (run loop: XP, Velocorp mini-season, Green Room shop,
strike timer, boss, save/resume) and M3 (builds: species, Casting Call classes, attributes, mana, data-driven skills
with ranks, level-up cards, items with affixes, inventory) and M4 (the show: Gravemark org with LightMap darkness,
hype meter and finisher, data-driven barks with an ON AIR show-runner banner, loot boxes, two patrons, pack leaders,
morale/fear, the ghoul-raising Generator, the Trash Panda ally, M4 achievements) and M5 (meta: Profile save with
Residuals/Fame/unlocks in `systems/meta`, The Lot space-deck hub, retirement, Help Wanted staffing of the Merch Store and Craft Services, the Network Door, the Tavern (Holding Pen: idle retirees, a hired barman, one Residuals dish a season); retirees also open in-run class Guild Halls) are
done, with seven M3 and five M4 playtest passes (see the ROADMAP). M6 (vertical slice) was closed on 2026-12-08 with audio, an Act 1 special floor and the external playtest deferred; the title key art and logo landed just after. Next: M7 (local co-op).

## 2. Commands
Godot 4.7.2 standard build (not .NET). On this dev machine it lives at
`%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe`; below it's just `godot`.
Use the **console** executable on Windows so output is visible.

Everything goes through one error-checked entry point. Run from the `game/` folder:
```
godot --headless -s res://tools/dev.gd -- setup        # import; needed after cloning and after adding a class_name script
godot --headless -s res://tools/dev.gd -- test         # unit tests (~11 min)
godot --headless -s res://tests/run_tests.gd -- --only=meta,builds   # only the test files whose names contain these words
godot --headless -s res://tools/dev.gd -- smoke        # bot smoke suites: floor, floors3, coop, arena, season, classes, gravemark (~8-9 min)
godot --headless -s res://tools/dev.gd -- smoke floor  # one suite
godot --headless -s res://tools/dev.gd -- scenario     # in-game scripted checks that press real buttons: menus, show, title, lot, dev (~40 s)
godot --headless -s res://tools/dev.gd -- ci           # exactly what CI runs: setup + test + scenarios + all smoke suites
godot --headless -s res://tools/dev.gd -- bench 3      # difficulty benchmark: N bot seasons, average damage/time/level per floor
godot --headless -s res://tools/dev.gd -- balance 5    # paper balance table (BalanceSim): kit DPS and seconds-to-kill by depth
godot --headless -s res://tools/dev.gd -- run --smoke-test --seed=7 --players=4   # any game run, checked
godot --headless -s res://tools/dev.gd -- dump --seed=42 --depth=2                # print a generated floor
```
A run **fails** on any `SCRIPT ERROR` / `ERROR:` line, a timeout, a non-zero exit, or missing expected
output (see `game/tools/checked_run.gd`). Never call a change done while `dev.gd -- ci` fails.

Playing / screenshots (windowed, not headless):
```
godot --path game                                                   # play (P1 = keyboard+mouse or pad)
godot --path game -- --bot --seed=42 --screenshot=out.png --screenshot-frames=600
godot --path game -- --seed=7 --class=fighter --items=12 --open=inventory --screenshot=out.png --screenshot-frames=120
godot --path game -- --seed=7 --depth=2 --screenshot=out.png --screenshot-frames=200     # the Casting Call picker
```
Useful game options (after `--`): `--seed=N --depth=N --arena --bot --players=N --lazy-bot --debug
--genview --fog=los|radius|off --vision=PX --smoke-test --floors=N --org=velocorp|gravemark --race=ID --body=male|female --class=A,B,C --items=N --weapon=A,B --ranks=N --prompts=auto|keyboard|controller --perf=N --crowd=N --scenario=menus|show|title|lot|dev --story-season=N --rerun=N --premiere --dialogue --dev-tools --god --title --lot --demo-profile --tips --open-lead=N --finisher=KIND --screenshot-burst=N --screenshot-step=S --open=inventory|character|controls|guide|guide_tree|guide_armory|guide_bestiary|exit|shop|shop_gear|shop_sell|shop_boxes|shop_sponsors|shop_unbox|level_up|summary_death|summary_win|finisher|guild|green_room|guild_room|lot_stage|lot_tour|lot_accounts|lot_fame|lot_merch|lot_craft|lot_help_merch|lot_help_craft|lot_tavern|lot_help_tavern|tavern_room|lot_prop|lot_network|notebook_rules|notebook_story|show_quests|show_cast|dev|options_game` (`dev` needs `--dev-tools`; `options_game` needs `--title`). Without `--seed`/`--depth` or an automation
flag, the game opens the title screen (new season / continue). In-game admin keys are listed on the pause menu's Controls page (Esc).

## 3. Architecture in one screen
```
game/
  core/       autoloads: EventBus (all gameplay events), PlayerRegistry (no global player!), Rng (named seeded streams),
              GameFeel, DebugFlags; constants (Layers, Faction, Tuning); Keybinds (rebindable keyboard/mouse
              and gamepad, user://keybinds.cfg; install_ui_actions adds pad A/B to ui_accept/ui_cancel); Settings (volumes and video options,
              user://settings.cfg, applied to audio buses / window / GameFeel; UI in ui/settings_panel.gd)
  data/       content as Resources (.tres): races, classes, skills, items/bases, items/affixes, ammo, enemies, characters, biomes (room prefabs as ASCII, packs, budgets, boss),
              orgs (show-runner season rules: multipliers + difficulty ramp, residuals_mult, victory key), patrons (PatronDefinition), unlocks (UnlockDefinition: the meta unlock pool), barks/*.json (System AI + per-org show-runner lines),
              progression (level curves)
  systems/    pure-ish logic: stats (StatBlock/Modifier, Attributes, ResourcePool for mana, ModifierText "armor +4"),
              build (GameContent loads all build data; CharacterBuild = race + class + skills/ranks + slots + perks +
              equipment + bag + banked picks; LevelUpOffers; Perks; BalanceSim; SkillTree lays out the Field Guide tree), combat (DamageSpec → Combat.apply_hit), vision (VisionGrid, LightMap darkness),
              loot (incl. LootBox tiers/rolls), audience (HypeMeter, BarkBook + Announcer, ShowTracker: hype/patron favour/
              boxes from gameplay events), progress (AchievementBook, Achievements data, FieldNotes
              bestiary/notebook/armory/seen skills saved to user://, ProgressTracker wiring events to them), progression (Experience),
              run (RunState: the season + JSON save; StrikeClock; ShopCatalog), meta (Profile: the career save in
              user://profile.json that owns FieldNotes, with migration; MetaRules: Residuals, Fame, retirement, facility prices)
  entities/   player (PlayerInput → intents → PlayerCharacter, which owns a CharacterBuild; SkillCaster turns a skill
              def into nodes; BotBrain produces the same intents), skills (SkillProjectile, SkillZone, SkillTrap,
              VisionBeacon, RemoteCharge), enemies
              (EnemyBase state machine + Grunt/Spitter/Boss/Generator, pack leaders + morale, EnemyFactory),
              allies (Ally: leashed summon that credits its owner), props (incl. GreenRoom safe zone,
              ShopTerminal, Door (Green Room doors), BossArena/BossGate (the boss room's portcullises), SecretWall (cracked walls), FallingRig overtime hazard), projectiles, pickups (gold/health/XP), effects
  world/      main.gd (the game scene; builds everything in code), RunDirector (season rules on a floor: timer,
              saves, shop, XP bonuses, end of run), ArenaLayout/ArenaMap (grid, tiles, collision, A*),
              generation/ (FloorGenerator → FloorPlan → FloorBuilder), fog_of_war, camera, wave spawner (arena), LotHub (The Lot:
              main.gd builds it instead of a floor when LotHub.pending; the deck plan (Plaza + four districts, lanes, signposts) is LotLayout; buildings are LotKiosk.setup_building over LotProp art from art/lot_art.py, retirees LotRetiree)
  ui/         two looks: Term (System Terminal: VT323, cyan, TermBox bracket panels, scanlines; every menu sets
              `theme = Term.theme()`, sizes fonts with Term.size and colours with Term.tint) and Broadcast (show-runner
              moments: run summary, CardPicker, TipCard; chyrons, LIVE bug, tiles, ticker);
              title screen (own scene; species picker), HUD (strike timer, boss bar, level-up picker hook),
              CardPicker (level-up cards, Casting Call), PauseMenu (sidebar, Inventory, Character sheet, key
              rebinding, pages, settings, exit), InventoryPanel (equipment + bag + compare; also the shop's Sell tab),
              ShopMenu (Services / Gear / Sell / Loot Boxes tabs; Sponsors behind Features.SPONSORS), LootBoxReveal, RunSummary
              (death/victory, Residuals payout, retirement), LotMenu (booth rows with blockers), TargetFrame, WorldPrompt (on-top world text), minimap, debug overlay, generation debug tools
  tools/      dev.gd (entry point), checked_run.gd, dump_floor.gd
  tests/      run_tests.gd (runner) + unit/test_*.gd
```
Data flow: input → intents → character → Hitbox/Hurtbox → `Combat.apply_hit` → `EventBus` → listeners
(HUD, announcer, loot, effects, run director). Floors: `FloorGenerator` (pure) → `FloorPlan` (data) → `ArenaMap.build`
+ `FloorBuilder.populate` (nodes). Runs: `RunState.current` (static) survives scene reloads between floors; the
`RunDirector` writes player records into it at the stairs and saves it (stairs, first Green Room visit).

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
   talk about the show (hype, ratings, sponsors), and sparingly: see `docs/STORY_GUIDE.md`. Satire punches at systems and the show, not real groups.
8. **Placeholder art** is drawn in code until M6; don't add art assets without a plan.
9. **Fun and accessible, not easy:** fights should be fair and readable, not uniform. Vary enemy attacks
   (quick jabs, bursts, sweeps, charges, lobs, area denial, ambushes): a heavy hit needs a tell to match its
   weight, a light one doesn't need a wind-up at all (`telegraph_time` can be 0). Nothing hits from outside
   the vision radius. Accessibility comes from settings and safety nets (game speed, damage slider,
   bailouts), not from making every attack slow (decided 2026-12-10).

## 5. Adding things
| Task | How |
|---|---|
| New enemy type | `data/enemies/<id>.tres` (EnemyDefinition, incl. `behavior`, an `attack_style` from `MELEE_STYLES` / `RANGED_STYLES` (vary them: a set with one style per pack plays flat), `budget_cost` and `creature_type`: flesh/undead/construct/ooze for `Damage.TYPE_CHART`); add it to a biome's `enemies` and `packs`. New behaviour = subclass `EnemyBase`, add it to `EnemyDefinition.KNOWN_BEHAVIORS` and `EnemyFactory`. |
| New room prefab | Add a `RoomPrefab` sub-resource to `data/biomes/<biome>.tres`: ASCII legend in `room_prefab.gd`, outer ring must be floor, exactly one role tag. Run `dev.gd -- test` (validator + 1,000-seed test) and `dev.gd -- dump`. |
| New biome | New `BiomeDefinition` `.tres` with prefabs (start/stairs/vault/combat), `enemies` (must include a `grunt`: the boss summons them; the kind keys `grunt`/`spitter`/`supervisor`/`hr_rep` are what packs use), `packs`, a `boss`, a palette (`floor_colors` x3, `wall_colors` top/left/right, `pit_colors` deep/edge; `ArenaTiles.create_tileset(biome)`), a `layout_style` (`dungeon`, `caverns`, `open_plan`, `manor`; see `FloorGenerator` "Layout styles"; `dungeon` rooms get irregular outlines from `_roughen_rooms`) an `elevation` (where the set sits relative to the others: exits lead toward the next floor's set, `StoryBook.exit_goes_up`) and a System AI `blurb` (read when a season first enters it). Optional looks: `tile_art` (a painted sheet from `art/biome_art.py`; source 21 is the inner wall, 22/23 the cracked wall and cracked inner wall for secret walls; an empty region leaves a source out), `floor_decor` (`FloorDecor.KINDS`), `prop_skins` (prop kind -> `SpriteMeta.PROPS` sprite) and `lamp_style` (Gravemark lamps). Add it to an org's `biomes` list (floors are split evenly by `OrgDefinition.biome_for`; the last set hosts the boss floor). The data test validates every biome; `test_show` checks each org's sets. |
| New layout style | Add it to `BiomeDefinition.LAYOUT_STYLES` and the `layout_style` enum, then branch in `FloorGenerator._build` (after rooms are stamped, before `_wrap_walls`). Keep room rects meaningful (packs, props and the Green Room use them), give the Green Room and vault clean openings of at most `DOOR_MAX_WIDTH` (doors and cracked walls are made from them) and only carve VOID. Extend `test_layout_styles_are_playable_and_distinct`; eyeball with `godot --headless -s res://tools/dump_floor.gd -- --seed=7 --depth=2 --biome=<id>`. |
| New show quest | A field on `OrgDefinition` (like `express_fraction` / `critics_alerts`), applied in `ShowObjectives.configure` (or `StealthRules`), checked and rewarded in `RunDirector._on_stairs_used` (count it with `run.add_stat`), a row in `ShowObjectives.rows` (the pause menu's Show page) and a `FieldNotes.NOTEBOOK` entry discovered in `ProgressTracker._on_floor_started`. |
| New gameplay event | Signal on `core/event_bus.gd`; emit from gameplay, listen in UI/audience. |
| New bark | `data/barks/<speaker or org>.json`: `{"speaker", "org"?, "barks": [{"event", "cooldown", "spice" (0-2), "lines"}]}`. System AI lines go in `system.json`; show-runner lines in the org's file, mostly about the action and the plot, rarely the show itself (`docs/STORY_GUIDE.md` "Tone"). Hook new events up in `Announcer._ready` (EventBus signal → `_system(event)` / `_showrunner(event)`); `BarkBook.validate_dir` (unit test) checks every file and that each org is voiced. |
| New patron | `data/patrons/<id>.tres` (`PatronDefinition`): likes / dislikes (ShowTracker event -> favour), `tier_thresholds`, `tier_powers` (modifier strings), `tier_power_text` and a finisher contract (`finisher_kind` from `PatronDefinition.FINISHER_KINDS` and `finisher_name`: their own move, drawn in `Finisher`; `finisher_tier`, billing, damage type, status, hype refund, text and line; no contract, no finisher). It appears in the Sponsors tab automatically; the validator runs in `test_show.gd`. New favour events are emitted from `ShowTracker`. |
| New achievement | A row in `systems/progress/achievements.gd` (`RUN` tiers, `CAREER` tiers or `ONE_OFFS`); new counters go in `Achievements.validate` and get counted in `ProgressTracker`. Unit tests validate the tables. |
| New interaction prompt / world label | Child `WorldPrompt` (draws above walls and fog, hidden outside vision), not `draw_string` on a floor node. |
| New notebook entry | `FieldNotes.NOTEBOOK` + a `_discover(id)` call in `ProgressTracker`. Enemies need `display_name` + `description` (validator enforces). Automated runs (bots, smoke, screenshots) never write the player's notes file. |
| New unit test | `tests/unit/test_<area>.gd`, `extends TestCase`, methods `test_*`; pure logic only (see rule 4). |
| New org (show-runner) | `data/orgs/<id>.tres` (`OrgDefinition`): multipliers, strike timer, difficulty ramp, bailouts, and the show-runner lines for the death/victory stamp. The data test validates it. It appears on the title screen's Show row automatically. It needs at least one biome in `biomes` (its sets, in order). Darkness (`darkness`, 0-1), `elite_chance`, the stealth fields (`alarm_radius`, `melee_ambush`, `ranged_ambush`, `unseen_bonus`, `critics_alerts`; applied through `StealthRules.configure` when a floor starts) and `showrunner_name` give it its feel; add `data/barks/<id>.json` for its show-runner (the bark validator requires it) and consider a smoke suite in `tools/dev.gd`. |
| New skill | `data/skills/<id>.tres` (`SkillDefinition`): `delivery` (one of `SkillDefinition.DELIVERIES`: projectile, lob, nova, zone, trap, strike, dash, buff, melee_combo, remote_view, remote_charge, dodge, summon), `category` (`CATEGORIES`; `basic` skills are `attack`, `dodge` delivery is `movement`), optional `requires` / `requires_rank` (class tree), `scaling` attribute, `mana_cost`/`cooldown`, `damage`, `params` (delivery-specific, read in `SkillCaster`) and rank `breakpoints` (params merged in at that rank) with `breakpoint_text`. Add it to a class's `skill_pool` or set `generic`; the Field Guide's Skill Tree (`SkillTree.layout` + `ui/skill_tree_view.gd`, icon drawn by delivery) picks it up automatically. The validator checks params per delivery; `dev.gd -- balance` shows the effect. A new delivery = a branch in `SkillCaster.cast` (plus a node in `entities/skills/` if needed), `BotBrain._worth_casting` and the aim guide in `PlayerCharacter`. |
| New race | `data/races/<id>.tres` (`RaceDefinition`): attribute spread, `modifiers` (`ModifierText` strings), `passive_text`, `skin_color`/`height`. It appears on the title screen automatically. |
| New weapon attack | A `basic` skill (`melee_combo` or `projectile`, category `attack`, `params.weapon` = look) named by weapon bases' `basic_attack`, or by a class's `signature_attacks` (family -> skill). Only bow-tagged attacks use ammo; only skills with `charge_time` draw. A weapon base's own attack must be plain (no `charge_time`, no breakpoints; the validator checks): charging and rank breakpoints belong in class signatures or earned skills. All weapon attacks share `CharacterBuild.basic_rank`. Basic attacks never have a cooldown; only a non-bow projectile signature (a spell, e.g. Fire Bolt) may have a `mana_cost`, and when the pool can't pay, `PlayerCharacter.basic_def` falls back to `CharacterBuild.plain_attack()` (the weapon's own attack). |
| Enemy levels | Packs get `level` from `EnemyLevel.roll` in `FloorGenerator` (hashed from seed + pack id, so `_rng` isn't shifted); `FloorBuilder` calls `EnemyBase.set_level` and scales by `org.enemy_health_scale(level)`. XP: `EnemyLevel.xp_mult(level_gap)` in `LootDropper`. |
| New setting | Add a key to `Settings.DEFAULTS` (sanitised in `_sanitize`, pushed live in `apply()`) and a row in `SettingsPanel._build`. Tests set `Settings.path = ""`. |
| New dodge | A `dodge`-delivery skill (category `movement`; params `speed`/`duration`/`iframes`, optional `blink`, `radius`+damage (hits on the way), `root_time`, `arrival_blast`, `quickdraw`, `cooldown_scale`), set as a class's `dodge_skill`. Ranked by `CharacterBuild.dodge_rank`; behaviour lives in `PlayerCharacter._try_dodge` / `_process_dodge`. |
| New class | `data/classes/<id>.tres` (`ClassDefinition`): `signature_attacks` (weapon family -> basic skill, families must be in `weapon_families`), `dodge_skill`, `starting_skill`, `skill_pool` (tree via the skills' `requires`), `weapon_families`, attribute bonus/growth (total 0.3..2 per level; players also get 2 points a level), attribute bonus/growth, `accent`, `role_text`. It appears at the Casting Call automatically; check `dev.gd -- balance` and add it to the `classes` smoke suite. |
| New ammo type | `data/ammo/<id>.tres` (`AmmoDefinition`): `tag` (the basic-attack skill tag it fits, `bow` today), damage multiplier, pierce, `status` (burn_dps/burn_time, slow/slow_time, root_time), explosion, bundle size and price, `trail` (in-flight look: fire, glue, steel, confetti or none). `SkillCaster.apply_ammo` merges it into the shot; shop, drops, quiver UI and the Armory pick it up automatically. |
| New item base / affix | `data/items/bases/<id>.tres` (slot, family, implicit mods, min depth, `basic_attack` + `attack_speed` for weapons (0.5–1.6), a System AI `description`; `Item.flavor_text` adds a quoted appraisal on its own line, signed by one of `Item.APPRAISAL_AUTHORS`) or `data/items/affixes/<id>.tres` (prefix/suffix, slots, tiers of `ModifierText`). The System AI writes the names. Stats must be ones `ModifierText.is_known_stat` knows. |
| New storyline season | Follow [`docs/STORY_GUIDE.md`](docs/STORY_GUIDE.md). Append to `seasons` in `data/stories/<org>.json` (`StoryBook`; numbered in order): `season`, `title`, `blurb` (logline), `premise` (2-3 sentences: who everyone is and what's going on), `cast` [{`name`, `role` (who they are to the story), `line`, and a portrait: `sprite` (an ActorSprite sheet) or `look` (`StoryBook.PORTRAIT_LOOKS`, drawn in `CastPortrait`)}] for the premiere and the Cast tab, `difficulty` {`enemy_health`, `enemy_damage`, `enemy_level`}, optional `biomes` (biome ids: the season's set mix), `finale`, and one chapter per floor of the org's season (`title`, `set` (the biome that floor is shot on: the story must follow the floor order), `objective` ("Infiltrate the Sewers and find..."), `intro`, `found`, `cliffhanger` on all but the last, `prop` {`kind` from `StoryBook.PROP_KINDS`, `title`, `text`}, and the plot beats as dialogue: `dialogue` (floor start) and `found_dialogue` (prop found), [{`speaker` (a cast name or "The System AI"), `text` (≤ 200 chars)}], 2-4 snarky lines each, an optional `npc` per chapter ({`label`, `outfit` from `StoryBook.NPC_OUTFITS`, `lines`}: a story character standing near the start, `StoryNpc`; a line's `look` can override the speaker's portrait), plus the season's `host` (the show-runner's cast name) and `finale_dialogue`; a mid-season boss floor's chapter also gets a `boss_dialogue` for the set boss's fall). With a person playing, beats pause the game in `StoryDialogue` (portrait + speech bubble); automated runs put the one-line `intro`/`found`/`finale` on the ON AIR banner instead. Look with `--dialogue`. Show-runner voice for intro/found/finale; the prop text is an in-world document. Play the show's format straight (a satirical take on a normal TV show); only Velocorp S1 is about the show itself. Players reach season N after N-1 wins on that show; won seasons can air as reruns (harder, better paid; title screen Airing row). Test with `--story-season=N --rerun=N`. `test_story.gd` validates it. |
| New tip (onboarding) | A row in `data/tips/orientation.json` (id, `event`, `voice` system/showrunner, `chapter`, title, text with `{action}` tokens for controls). A new moment: add it to `Orientation.EVENTS`, then map a bus event to it in `TipTracker._ready` or emit `EventBus.tip_moment.emit("<moment>")` where it happens. `test_orientation` validates the file. |
| New perk | A row in `Perks.ALL` (System AI text). |
| New Tavern dish | A row in `MetaRules.TAVERN_MENU` (name, cost, tier 1-3, `mods` as `ModifierText` strings, System AI `text`, optional `bailouts`); `validate_tavern_menu` (run by `test_meta`) checks it. `Profile.outfit` serves it to player 1 as `CharacterBuild.boons` for the season. |
| New stat | A constant on `StatBlock`, a base in `CharacterDefinition.to_stats`, a label in `ModifierText.LABELS`, and the code that **reads** it (a stat nobody reads does nothing; `gold_find` was silently ignored until M3 shipped). |
| New shop item | A row in `ShopCatalog.ITEMS` (System AI text) and a `match` branch in `RunDirector.buy`. Gear stock (`ShopCatalog.roll_stock`, seeded per floor) and skill licenses (generic skills) need no code. |
| Tuning XP / difficulty | `data/progression/contestant_curve.tres`, the org's ramp fields, enemy `xp_value`. Check with the `season` smoke suite (asserts the level band) and `dev.gd -- bench`. |
| New run-state field | Add it to `RunState` (`to_dict`/`from_dict`, keep old saves loading or bump `VERSION`) and to `test_run_loop.gd`. |
| New class_name script | Run `dev.gd -- setup` afterwards or other scripts won't resolve it. |
| New player action | Add it to `Keybinds.ACTIONS` (label, two key defaults, two pad defaults; Start and Guide are reserved), read it in `PlayerInput._read_kbm` (`Keybinds.is_pressed`) / `_read_pad` (`Keybinds.is_pad_pressed`) as an intent. `ControlsPanel` (pause menu and title Options) picks it up automatically. Prompts should use `Keybinds.short_label(action)` / `pad_label`, never a hard-coded key. |
| New weapon look | Draw it in `WeaponArt` (`draw_held`, or `draw_bow` for bows) and map the base in `PlayerCharacter.WEAPON_LOOKS`: the hand, the inventory icon and the paper doll all use it. Check with `--weapon=<base>,<base> --open=inventory --screenshot=...`. |
| New sprite / art | Edit the part grids, poses or tiles in `art/make_slice.py`, run `py art\make_slice.py` from the repo root (Pillow), then `dev.gd -- setup` to import. Never hand-edit its outputs (`game/assets/sprites/*`, `sprite_meta.gd`, `game/assets/tiles/*`, `palette_keys.gdshaderinc`). Enemies opt in with `EnemyDefinition.sprite` (sheet needs idle/run/windup/attack/hurt/death); the later biomes' cast is dressed on one rig in `art/enemy_art.py` (`ENEMIES`: a costume + attack style, painted at k = body radius / 6); biomes with `BiomeDefinition.tile_art`. `ActorSprite` plays sheets; `test_art.gd` checks sheet sizes, hands per frame and tile shapes. The Lot's deck tiles and buildings are `art/lot_art.py` (run by make_slice.py; it writes `lot_art.png` and `lot_art_meta.gd` for `LotProp`). The title key art and logo are `art/title_art.py` (run alone or last by make_slice.py; writes `game/assets/title/*` and `TitleArtMeta` for `TitleBackdrop`). Pre-rendered effects (the hazard pool sheet `pools.png`, tinted by `SkillZone`) are `art/fx_art.py`. See docs/ART_DIRECTION.md "Pipeline". |
| New safe-room furniture | Paint it in `art/biome_art.py` (`SAFE_ROOM_PROPS`, one 48x64 prop frame, feet at the anchor, facing down-left), run `make_slice.py` (commit only `props.png` and `sprite_meta.gd`), then add the id to `FloorGenerator.SAFE_ROOM_FURNITURE` (`green_room` / `guild`). The generator puts pieces against the walls, clear of doors and the counter, never closing off the room (`FloorPlan.furniture`, built as `Furniture`). Look with `--open=green_room` / `--open=guild_room`. |
| New terrain char | `ArenaLayout` legend (`+` door: walkable, listed in `door_cells`; `%` cracked wall: a wall until `open_cell`, but `is_passable` for reachability). Keep `FloorPlan.validate`, `ArenaMap.build`, the minimap colour and `FogOfWar` opacity in sync. |

## 6. Pitfalls we have hit
- **`EnemyBase.is_aware()` is the ambush test, not the hunting test.** It returns false during the 0.7 s
  `EnemyBase.AMBUSH_GRACE` window after an enemy notices you (`_aware_for`), so the blow that wakes an
  enemy and the follow-ups inside the window all ambush (`Combat.apply_hit` reads it before the hit).
  Searching / investigating enemies (a thrown rock's "?") also read unaware. Anything that must mean
  "after you" asks `target != null` (close-dodge hype, bot targeting, ghouls) or `is_hunting()` (target or
  searching: minimap, boss bar, debug overlay), not `is_aware()`. The "!" (AlertMark) outlives the window by 0.2 s.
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
- **`draw_circle` / `draw_arc` / `draw_polyline` / `draw_colored_polygon` cost ~10-15 us each; a textured quad ~0.5 us.**
  Per-frame drawing of crowds multiplied that into 4 fps. Use `FastDraw.disc` / `FastDraw.ring` (baked textures),
  pre-render looping effects into a sheet (`art/fx_art.py`), and only `queue_redraw()` when the picture changes
  (`EnemyBase._wants_redraw`). Stress it with `--crowd=N --perf=N` (windowed: the GPU path matters).
- **Bot runs are frame-exact:** a smoke seed plays the same every time. Keep it so: nothing gameplay-facing
  (bots, hit-stop, timers) may read the wall clock or the global `randf()`; a fixed `--fixed-fps` run must not
  depend on how fast the machine is.
- **Typed-array lambdas crash on freed objects:** `array.filter(func(e: EnemyBase) ...)` errors once an element
  has been freed, and so does assigning a filtered result to an `Array[EnemyBase]`. Keep lists of nodes that can die
  untyped and prune them with a Variant loop (`is_instance_valid`, `is_queued_for_deletion`), like `Generator.live_ghouls()`.
- **Never `free()` UI children in a rebuild.** A button rebuilding its own list is still emitting `pressed`. Use
  `UiUtil.clear(node)` (detach now, `queue_free`), and `UiUtil.focus_later(control)` instead of
  `grab_focus.call_deferred()`, because a later rebuild can detach the control before the deferred call runs.
- **Scenarios** (`game/world/scenario_runner.gd`, `--scenario=menus|show|title`) drive the real game. Add a check
  there when you add a menu or button flow; they redirect saves/settings/keybinds (`RunState.save_path`,
  `Settings.path`, `Keybinds`) to `user://scenario_*` so the player's files are never touched.
- **Modals pause the tree** (shop, run summary, seed prompt) and join the `modal_prompt` group; HUD input and
  the pause menu ignore keys while one is open. Anything that must run during a modal needs `PROCESS_MODE_ALWAYS`.
- **Physics layers:** `DOORS` is solid for enemies only (players don't mask it); `SIGHT` blocks enemy sight
  (`EnemyBase.SIGHT_MASK`) and is set on a door only while it's closed. Enemy pathing uses
  `map.find_path(from, to, false)`, which treats door cells as solid for that query.
- **Visual probes:** a windowed `-s` SceneTree script that `change_scene_to_file("res://world/main.tscn")` works for
  screenshots, but must stay **untyped** (no class names that touch autoloads) and load classes at runtime with
  `load()`. Pass `--players=0` so the run counts as automated and never writes the player's save or notes.
- **Build changes need `refresh_build()`:** after changing a `CharacterBuild` (class, offer, equip, sell), call
  `PlayerCharacter.refresh_build()`; it re-derives stats (keeping the health/mana ratio) and emits `build_changed`.
- **Shop windows share `ui/shop_chrome.gd`** (title band, segmented tab bar, wallet chips, fixed-size
  list): the Green Room (`shop_menu.gd`) and The Lot's booths (`lot_menu.gd`) both build through it,
  and the shop's list heights are clamped to the 640x360 pixel-art viewport — a tall minimum pushes
  the window's top off-screen. Picker cards carry painted emblems (`ui/card_art.gd`, keyed by skill
  delivery / item family / class id via the card dict's `icon`); item bases have a `class_affinity`
  tag that smart loot, loot boxes and the shop's gear stock lean toward for that class.
- **Card pickers** (`CardPicker`) pause the tree only with one player (the level-up picker sets `slow_time` and
  runs the game at 15% through `GameFeel.set_slow_motion` instead); they always lock that player's input
  (`PlayerInput.menu_lock`). Queue them; the Casting Call opens one player at a time.
- **Time scale goes through `GameFeel`:** `base_time_scale` × `slow_motion`, with hit-stop on top. Don't set
  `Engine.time_scale` directly or hit-stop will undo it.
- **Draw order:** the World node is y-sorted and the tile map draws under it, so `z_index = -1` on a world child
  hides it *under the floor*. Ground effects (zones, corpses) go on the `FloorDecals` layer via
  `SkillZone.ground_layer(world)`. Player-owned objects that enemies can't see (traps, Remote Charges) add an
  `OwnedMarker` child, which draws above the fog (z 6) so the player always knows where they are.
- **Walls are free-form:** the grid (`ArenaLayout`) stays the truth for pathing, fog, minimap and `wall_height`, but what is drawn and collided with is `WallOutline`'s smoothed outline (`SmoothWalls` pieces + segment-chain collision on `WallCollision`). A cell the outline crosses has no wall tile. Cells that must stay square (doors, cracked walls, partitions) are pinned in `ArenaMap._is_pinned`; after changing walls at runtime go through `ArenaMap.open_cell`, which re-cuts the area. Wall tile art must keep the block layout (32x16 cap on top, left face x 0-15, right face x 16-31) because the shader samples it.
- **Corpses** (group `corpses`) are left by every enemy, with `enemy_id` and the killing `damage_type`; capped
  per floor. They're inert for now, reserved for ghoul generators and necromancy.
- **Gamepad and key events go only to the focused Control's `gui_input`; they don't bubble to parents.**
  Container-level handling (B to deselect, B back to the sidebar) uses `_input` plus a focus-ancestor check.
  Scroll lists that need to track the selection set `follow_focus = true`; long text goes in a fixed-size
  ScrollContainer so the layout doesn't resize as the selection changes.
- **Cover rays hit the target's own collider** if it's a wall-like body (secret walls). Targets that are also
  cover expose `cover_exclusions()`; `Hitbox._is_covered` skips those RIDs.
- **Hidden rooms are sealed in the fog** (`FogOfWar.seal_hidden_rooms`, `VisionGrid.set_sealed`) until a secret
  wall opens (`unseal_near`); line of sight alone won't reveal them.
- **Pad 0 belongs to an ANY-device P1**, so co-op needs a second pad; START on an unowned pad joins
  (`Main.join_gamepad`), START on your own pad pauses.
- **Some files are CRLF.** Scripted string replacements with LF needles fail silently; normalise first.
- **StringName `<` isn't alphabetical.** Sort ids with `String(a) < String(b)`.
- **Unit tests run before the scene tree is live**: nodes added there never get `_ready`, physics rays don't
  work and `TestCase` has no `get_tree()`. Anything needing live nodes (sight, alarms, UI buttons) belongs in a
  `ScenarioRunner` check (`dev.gd -- scenario`).
- **A smoke seed can tip after any loot or RNG-order change** (`floors3` moved from seed 7 to 8 after class-affinity
  loot). Bisect first; if the change is innocent and `bench` shows no regression, pick a nearby seed with margin.
- The `season` smoke suite is the slowest (~3 min) and depends on bot skill; if a balance change breaks it,
  check `dev.gd -- bench` before loosening the assertion.

## 7. Definition of done for a change
- [ ] `godot --headless -s res://tools/dev.gd -- ci` passes (from `game/`).
- [ ] New behaviour has focused tests (pure logic: unit tests; gameplay: at least a smoke run or a checked `run`).
- [ ] Visual changes checked with a windowed `--screenshot` run.
- [ ] Docs updated where they describe the changed behaviour (ROADMAP status, GAME_DESIGN decisions, README controls/options).
- [ ] No secrets or large binaries committed. Commit messages say what and why.
