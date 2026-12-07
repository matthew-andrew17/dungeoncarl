class_name DevTools
extends RefCounted
## Developer shortcuts (Options > Game > Dev tools, then the title-screen launcher and the pause menu's
## Dev Tools page). Static, session only: god mode and a pending launch never touch the disk. The
## command-line debug options (--class, --ranks, --items, --ammo) share these helpers.

const LAUNCH_KEYS: Array[String] = ["class", "level", "gold", "items", "ranks", "ammo"]

## Players take no damage (enemies, traps, falls). Session only; resets on restart.
static var god_mode := false
## Extras for the contestants of a season started from the launcher: class, level, gold, items,
## ranks, ammo. Applied to brand-new contestants once, then cleared.
static var launch: Dictionary = {}


static func enabled() -> bool:
	return bool(Settings.get_value("dev_tools"))


## Starts a season from the launcher: show, species, starting floor and bailouts now; the rest when
## the contestants spawn. The caller changes scene.
static func launch_season(cfg: Dictionary) -> void:
	if cfg.has("org"):
		RunState.chosen_org = StringName(str(cfg.org))
	if cfg.has("race"):
		RunState.chosen_race = StringName(str(cfg.race))
	TitleScreen.begin_season()
	var run := RunState.current
	run.begin_floor(clampi(int(cfg.get("depth", 1)), 1, run.season_floors))
	if cfg.has("bailouts"):
		run.default_bailouts = maxi(0, int(cfg.bailouts))
	god_mode = bool(cfg.get("god", god_mode))
	launch = {}
	for key: String in LAUNCH_KEYS:
		if cfg.has(key):
			launch[key] = cfg[key]


## Applies the pending launch to a brand-new contestant.
static func outfit(player: PlayerCharacter) -> void:
	if launch.is_empty():
		return
	var want := StringName(str(launch.get("class", "")))
	if want != &"" and not player.build.has_class() and player.build.set_class(want):
		player.refresh_build()
	if int(launch.get("ranks", 0)) > 0:
		grant_ranks(player, int(launch.ranks))
	if int(launch.get("level", 1)) > 1:
		reach_level(player, int(launch.level))
	player.gold += maxi(0, int(launch.get("gold", 0)))
	if int(launch.get("items", 0)) > 0:
		grant_items(player, int(launch.items), RunState.current.depth if RunState.current else 1)
	if int(launch.get("ammo", 0)) > 0:
		grant_ammo(player, int(launch.ammo))


## XP needed to go from the player's current total to the start of `level` (0 if already there).
static func xp_to_level(experience: Experience, level: int) -> int:
	var need := -experience.into_level
	for l in range(experience.level, mini(level, experience.curve.max_level)):
		need += experience.curve.xp_to_next(l)
	return maxi(0, need)


## Levels up through the normal path, so each level banks its pick and attribute points.
static func reach_level(player: PlayerCharacter, level: int) -> void:
	player.gain_xp(xp_to_level(player.experience, level))


## The class's whole skill pool learned, every skill (and the basic attack and dodge) at rank r.
static func grant_ranks(player: PlayerCharacter, r: int) -> void:
	var b := player.build
	if b.class_def() == null:
		return
	for _pass in 2:  # twice: tree skills unlock once their requirement is ranked
		for s in b.class_def().skill_pool:
			b.learn(s)
		for s: StringName in b.skills.keys():
			b.skills[s] = clampi(r, 1, GameContent.skill(s).max_rank)
	b.basic_rank = clampi(r, 1, 5)
	b.dodge_rank = clampi(r, 1, 5)
	player.refresh_build()


static func grant_items(player: PlayerCharacter, count: int, depth: int) -> void:
	var rng := Rng.stream(&"debug_items")
	for _i in count:
		var item := LootRoller.roll(rng, depth, GameContent.item_bases().values(), GameContent.affixes().values())
		if item:
			player.take_item(item)


## Puts a plain copy of a weapon base in the player's hands (--weapon=ID; art checks).
static func wield(player: PlayerCharacter, base_id: StringName) -> void:
	var base := GameContent.item_bases().get(base_id) as ItemBaseDefinition
	if base == null:
		push_warning("--weapon: no item base %s" % base_id)
		return
	player.build.bag.append(LootRoller.make_basic(base, 1))
	player.build.equip_from_bag(player.build.bag.size() - 1)
	player.refresh_build()


static func grant_ammo(player: PlayerCharacter, count: int) -> void:
	for def: AmmoDefinition in GameContent.ammo_list():
		player.build.add_ammo(def.id, count)
	player.build.cycle_ammo()


## Every living enemy on the floor dies (kill credit, XP and loot as usual).
static func kill_all(tree: SceneTree) -> int:
	var count := 0
	for node in tree.get_nodes_in_group("enemies"):
		var enemy := node as EnemyBase
		if enemy == null or not enemy.health.is_alive():
			continue
		var result := DamageResult.new()
		result.amount = enemy.health.current
		result.position = enemy.global_position
		enemy.health.invulnerable = false
		enemy.health.shielded = false
		if enemy.health.apply_damage(result):
			count += 1
	return count
