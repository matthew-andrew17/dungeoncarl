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


func test_enemy_validator_reports_problems() -> void:
	var def := EnemyDefinition.new()
	def.behavior = &"interpretive_dance"
	def.telegraph_time = 0.1
	def.gold_min = 5
	def.gold_max = 2
	def.attack_range = 200.0
	def.aggro_radius = 100.0
	def.budget_cost = 0
	def.move_speed = 0.0
	var text := " | ".join(def.validate())
	for expected: String in ["missing id", "unknown behavior", "too short to react", "gold range",
			"aggro_radius", "budget_cost", "move_speed must be > 0", "description are required"]:
		assert_true(text.contains(expected), "expected '%s' in: %s" % [expected, text])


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
	bad.telegraph_time = 0.0
	var biome: BiomeDefinition = (load("res://data/biomes/sewers.tres") as BiomeDefinition).duplicate()
	biome.enemies = {&"grunt": bad}
	var text := " | ".join(biome.validate())
	assert_true(text.contains("lazy_intern: telegraph_time"), text)
	assert_true(text.contains("unknown enemy 'spitter'"), text)
