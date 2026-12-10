extends TestCase
## Content data checks: every shipped data file passes its validator, and the validators catch mistakes.


func _resources_in(dir: String) -> Array[Resource]:
	var out: Array[Resource] = []
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".tres"):
			out.append(load("%s/%s" % [dir, file]))
	return out


func test_all_enemy_data_is_valid() -> void:
	var defs := _resources_in("res://data/enemies")
	assert_true(defs.size() >= 2, "found enemy data")
	for def in defs:
		assert_true(def is EnemyDefinition, "%s is an EnemyDefinition" % def.resource_path)
		assert_eq((def as EnemyDefinition).validate(), PackedStringArray(), def.resource_path)


func test_all_biome_data_is_valid() -> void:
	var biomes := _resources_in("res://data/biomes")
	assert_true(biomes.size() >= 1, "found biome data")
	for biome in biomes:
		assert_true(biome is BiomeDefinition, "%s is a BiomeDefinition" % biome.resource_path)
		assert_eq((biome as BiomeDefinition).validate(), PackedStringArray(), biome.resource_path)


func test_all_org_and_curve_data_is_valid() -> void:
	var orgs := _resources_in("res://data/orgs")
	assert_true(orgs.size() >= 1, "found org data")
	for org in orgs:
		assert_true(org is OrgDefinition, "%s is an OrgDefinition" % org.resource_path)
		assert_eq((org as OrgDefinition).validate(), PackedStringArray(), org.resource_path)
	var curves := _resources_in("res://data/progression")
	assert_true(curves.size() >= 1, "found level curves")
	for curve in curves:
		assert_true(curve is LevelCurve, "%s is a LevelCurve" % curve.resource_path)
		assert_eq((curve as LevelCurve).validate(), PackedStringArray(), curve.resource_path)


func test_all_unlock_data_is_valid_and_targets_real_content() -> void:
	var unlocks := _resources_in("res://data/unlocks")
	assert_true(unlocks.size() >= 1, "found unlock data")
	for res in unlocks:
		var def := res as UnlockDefinition
		assert_true(def != null, "%s is an UnlockDefinition" % res.resource_path)
		assert_eq(def.validate(), PackedStringArray(), res.resource_path)
		match def.kind:
			&"race": assert_true(GameContent.race(def.target) != null, "%s unlocks a real species" % def.id)
			&"org": assert_true(GameContent.orgs().has(def.target), "%s unlocks a real show" % def.id)
			&"class":
				var klass := GameContent.get_class_def(def.target)
				assert_true(klass != null and klass.selectable, "%s unlocks a real Casting Call class" % def.id)
			&"perk": assert_true(def.target in [&"signing_bonus", &"green_room_discount", &"union_rep", &"writers_room"], "%s is a perk Profile knows" % def.id)
	assert_true(Profile.gate_for(&"race", GameContent.DEFAULT_RACE) == null, "the default species is never locked")
	assert_true(Profile.gate_for(&"org", &"velocorp") == null, "the first show is never locked")
	assert_true(Profile.gate_for(&"class", &"fighter") == null, "the Fighter is never locked")


func test_bosses_only_pick_their_own_moves() -> void:
	var curator: EnemyDefinition = load("res://data/enemies/ossuary_curator.tres")
	var boss := Boss.new()
	boss.definition = curator
	assert_eq(boss.move_candidates(20.0, true), [Boss.Move.SLAM] as Array[Boss.Move], "close: slam only (no cleave)")
	assert_eq(boss.move_candidates(150.0, true), [Boss.Move.CHARGE, Boss.Move.LINE] as Array[Boss.Move], "ranged: no barrage")
	assert_eq(boss.move_candidates(150.0, false), [] as Array[Boss.Move], "ranged moves need sight")
	for id: StringName in Boss.SHOUTS:
		var def: EnemyDefinition = load("res://data/enemies/%s.tres" % id)
		for move: StringName in Boss.SHOUTS[id]:
			assert_true(def.boss_moves.has(move), "%s shouts for a move it knows: %s" % [id, move])
	boss.free()


func test_enemy_validator_reports_problems() -> void:
	var def := EnemyDefinition.new()
	def.behavior = &"interpretive_dance"
	def.telegraph_time = -0.1
	def.gold_min = 5
	def.gold_max = 2
	def.attack_range = 200.0
	def.aggro_radius = 100.0
	def.budget_cost = 0
	def.move_speed = 0.0
	var text := " | ".join(def.validate())
	for expected: String in ["missing id", "unknown behavior", "telegraph_time can't be negative", "gold range",
			"aggro_radius", "budget_cost", "move_speed must be > 0", "description are required"]:
		assert_true(text.contains(expected), "expected '%s' in: %s" % [expected, text])


func test_enemy_validator_checks_openers_and_burial() -> void:
	var boss: EnemyDefinition = load("res://data/enemies/regional_manager.tres").duplicate()
	boss.opener_telegraph = 0.1
	boss.buried = true
	var text := " | ".join(boss.validate())
	assert_true(text.contains("bosses don't ambush"), text)
	assert_true(text.contains("only grunts can be buried"), text)
	var extra: EnemyDefinition = load("res://data/enemies/background_extra.tres")
	assert_true(extra.attack_text().contains("buried"), extra.attack_text())
	assert_true(extra.attack_text().contains("first strike comes fast"), extra.attack_text())


func test_biome_validator_reports_problems() -> void:
	var huge := RoomPrefab.new()
	huge.id = &"ballroom"
	huge.tags = PackedStringArray(["combat"])
	var row := ".".repeat(30)
	huge.rows = PackedStringArray([row, row, row])
	var biome := BiomeDefinition.new()
	biome.id = &"broken"
	biome.prefabs = [huge]
	biome.min_leaf = 15
	biome.packs = [{"enemies": {&"ghost": 2}}]
	var text := " | ".join(biome.validate())
	for expected: String in ["no 'start' prefab", "can never fit", "unknown enemy 'ghost'", "no enemies",
			"has no cost", "min_leaf too large"]:
		assert_true(text.contains(expected), "expected '%s' in: %s" % [expected, text])


func test_biome_validator_checks_its_enemy_definitions() -> void:
	var bad := EnemyDefinition.new()
	bad.id = &"lazy_intern"
	bad.telegraph_time = -1.0
	var biome: BiomeDefinition = (load("res://data/biomes/sewers.tres") as BiomeDefinition).duplicate()
	biome.enemies = {&"grunt": bad}
	var text := " | ".join(biome.validate())
	assert_true(text.contains("lazy_intern: telegraph_time"), text)
	assert_true(text.contains("unknown enemy 'spitter'"), text)


func test_all_build_content_is_valid() -> void:
	var skills := GameContent.skills()
	assert_true(skills.size() >= 16, "found %d skills" % skills.size())
	for s: SkillDefinition in skills.values():
		assert_eq(s.validate(), PackedStringArray(), String(s.id))
	assert_true(GameContent.races().size() >= 3, "found races")
	for r: RaceDefinition in GameContent.races().values():
		assert_eq(r.validate(GameContent.item_bases()), PackedStringArray(), String(r.id))
	assert_true(GameContent.selectable_classes().size() >= 3, "found selectable classes")
	assert_true(GameContent.classes().has(GameContent.UNCLASSED), "the unclassed kit exists")
	for c: ClassDefinition in GameContent.classes().values():
		assert_eq(c.validate(skills, GameContent.item_bases()), PackedStringArray(), String(c.id))
	assert_true(GameContent.item_bases().size() >= 12, "found item bases")
	for b: ItemBaseDefinition in GameContent.item_bases().values():
		assert_eq(b.validate(), PackedStringArray(), String(b.id))
		for k in b.class_affinity:
			assert_true(GameContent.classes().has(k), "%s: class_affinity names unknown class %s" % [b.id, k])
	for slot in Item.SLOTS:
		assert_true(GameContent.item_bases().values().any(func(b: ItemBaseDefinition) -> bool: return b.slot == slot),
			"some item base fills %s" % slot)
	for a: AffixDefinition in GameContent.affixes().values():
		assert_eq(a.validate(), PackedStringArray(), String(a.id))
	assert_true(GameContent.ammo().size() >= 3, "found ammo types")
	for ammo: AmmoDefinition in GameContent.ammo_list():
		assert_eq(ammo.validate(), PackedStringArray(), String(ammo.id))
	assert_eq(Perks.validate(), PackedStringArray(), "perks")
	# Every selectable class's weapon family can actually drop.
	for c: ClassDefinition in GameContent.selectable_classes():
		for family in c.weapon_families:
			assert_true(GameContent.item_bases().values().any(func(b: ItemBaseDefinition) -> bool: return b.family == family),
				"%s: some item has family %s" % [c.id, family])


func test_build_validators_report_problems() -> void:
	var skill := SkillDefinition.new()
	skill.delivery = &"interpretive_dance"
	skill.scaling = &"luck"
	skill.breakpoints = {9: {}}
	var text := " | ".join(skill.validate())
	for expected: String in ["description are required", "unknown delivery", "not an attribute", "need a mana_cost or a cooldown",
			"breakpoint rank 9"]:
		assert_true(text.contains(expected), "expected '%s' in: %s" % [expected, text])
	var klass := ClassDefinition.new()
	klass.id = &"mime"
	klass.signature_attacks = {&"mime": &"invisible_box"}
	klass.dodge_skill = &"grenade"
	klass.starting_skill = &"folding_chair"
	klass.skill_pool = [&"grenade"]
	klass.starting_weapon = &"hard_hat"
	text = " | ".join(klass.validate(GameContent.skills(), GameContent.item_bases()))
	for expected: String in ["signature attack 'invisible_box'", "is not a movement skill", "can't be a basic attack", "must be a class skill", "total growth",
			"weapon_families", "starting_weapon 'hard_hat' is not a weapon"]:
		assert_true(text.contains(expected), "expected '%s' in: %s" % [expected, text])
	var weapon := ItemBaseDefinition.new()
	weapon.id = &"spork"
	weapon.slot = &"weapon"
	weapon.basic_attack = &"cleave"
	text = " | ".join(weapon.validate(GameContent.skills()))
	assert_true(text.contains("basic_attack 'cleave'"), text)
	weapon.basic_attack = &"shortbow"
	text = " | ".join(weapon.validate(GameContent.skills()))
	assert_true(text.contains("must be plain"), "only a class signature may charge: " + text)
	var mana_swing := (GameContent.skill(&"cleave") as SkillDefinition).duplicate() as SkillDefinition
	mana_swing.id = &"mana_swing"
	mana_swing.basic = true
	mana_swing.cooldown = 0.0
	mana_swing.mana_cost = 2.0
	text = " | ".join(mana_swing.validate())
	assert_true(text.contains("may cost mana"), "only spell signatures cost mana: " + text)
	var tree := SkillDefinition.new()
	tree.delivery = &"dodge"
	tree.requires_rank = 7
	text = " | ".join(tree.validate())
	for expected: String in ["movement", "requires_rank"]:
		assert_true(text.contains(expected), "expected '%s' in: %s" % [expected, text])
	var race := RaceDefinition.new()
	race.id = &"demigod"
	race.might = 16
	race.modifiers = PackedStringArray(["luck +9000"])
	text = " | ".join(race.validate())
	for expected: String in ["sum to 56", "bad modifier 'luck +9000'"]:
		assert_true(text.contains(expected), "expected '%s' in: %s" % [expected, text])
