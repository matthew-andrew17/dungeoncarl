class_name BiomeDefinition
extends Resource
## Everything the floor generator needs to know about one biome: rooms, encounters, size, props.
## Pure data; numbers here are what designers tune (see GAME_DESIGN §7 and §9).

const LAYOUT_STYLES: Array[String] = ["dungeon", "caverns", "open_plan", "manor"]
const EXIT_STYLES: Array[String] = ["stairs", "ladder", "door"]
## What the exits are made of and called (Stairs.THEMES): an office stairwell, a sewer manhole,
## the manor's cellar steps and servants' door, crypt steps.
const EXIT_THEMES: Array[String] = ["office", "sewer", "manor", "crypt"]

@export var id: StringName = &""
@export var display_name: String = ""
## System AI intro read out the first time a season enters this biome.
@export_multiline var blurb: String = ""
@export var prefabs: Array[RoomPrefab] = []

@export_group("Palette")
## Placeholder tile colours (ArenaTiles): floor A/B/C (C is the rare accent), wall top/left/right,
## pit deep/edge.
@export var floor_colors: PackedColorArray = PackedColorArray([Color("3d4650"), Color("394149"), Color("37452f")])
@export var wall_colors: PackedColorArray = PackedColorArray([Color("6b5d52"), Color("4a3f37"), Color("3a312b")])
@export var pit_colors: PackedColorArray = PackedColorArray([Color(0.02, 0.05, 0.04), Color(0.1, 0.18, 0.12)])
## Painted tile sheet (SpriteMeta.TILESETS, from art/make_slice.py); empty = the placeholder colours.
@export var tile_art: StringName = &""
## Painted floor decoration (FloorDecor.KINDS): "" none, "rug", "evac_arrows", "tape_marks".
@export var floor_decor: StringName = &""
## Breakable kind -> prop sprite (SpriteMeta.PROPS) that replaces its code-drawn look in this biome,
## e.g. {&"crate": &"dust_sheet"}.
@export var prop_skins: Dictionary = {}
## What a LightMap lamp looks like on a dark floor: "work_light" (code-drawn), or a prop sprite with
## flames ("candelabra", "candles").
@export var lamp_style: StringName = &"work_light"

@export_group("Layout")
## How the floor is put together (FloorGenerator): "dungeon" rooms joined by corridors; "caverns"
## the same, eroded into organic caves with rock columns (open); "open_plan" one open floor with
## partitions and some walled rooms entered through gaps (buildings in a hall); "manor" rooms that
## fill their space and share thick walls, joined by doorways (very closed).
@export_enum("dungeon", "caverns", "open_plan", "manor") var layout_style: String = "dungeon"
## Every wall keeps square corners (no free-form slopes or rounding): built interiors, like the Manor.
@export var square_walls: bool = false
## Floor size in cells at depth 1, and growth per extra depth.
@export var base_size: Vector2i = Vector2i(56, 56)
@export var size_per_depth: Vector2i = Vector2i(4, 4)
## BSP leaves are split until no side is longer than this.
@export var max_leaf: int = 22
@export var min_leaf: int = 11
## Chance that a plain combat room uses a handcrafted prefab instead of a procedural room.
@export_range(0.0, 1.0) var prefab_chance: float = 0.7
## Extra corridors beyond the spanning tree, as a fraction of rooms (loops make floors less linear).
@export_range(0.0, 1.0) var loop_fraction: float = 0.25

## How this set's floors are left: "door" (a fire exit), "ladder" or "stairs" (up or down, see
## elevation). One is picked per floor from the list.
@export var exit_styles: PackedStringArray = PackedStringArray(["stairs"])
## The exits' look and names (EXIT_THEMES), so a manor isn't left by an office fire door.
@export_enum("office", "sewer", "manor", "crypt") var exit_theme: String = "office"
## Where this set sits in the world, relative to the others (higher = further up): the sewers are
## under the office, the ossuary under the manor. An exit leads toward the next floor's set, so
## leaving the sewers for the office is a way UP (StoryBook.exit_goes_up; playtest 2026-12-07).
@export_range(-5, 5) var elevation: int = 0

@export_group("Encounters")
## Enemy kind -> EnemyDefinition (its budget_cost is what packs spend).
@export var enemies: Dictionary = {}
## Pack templates: {"enemies": {id: count}, "weight": float, "min_depth": int}.
@export var packs: Array[Dictionary] = []
@export var budget_base: int = 26
@export var budget_per_depth: int = 6
## No pack anchor closer than this to the player start (cells), so the floor opens calmly.
@export var safe_radius: int = 9
## Guards the stairs on the season's final floor (behavior "boss").
@export var boss: EnemyDefinition
## Encounter budget multiplier on the boss floor (the boss is the main event).
@export_range(0.0, 1.0) var boss_floor_budget: float = 0.6

@export_group("Props")
@export_range(0.0, 1.0) var crate_marker_chance: float = 0.4
@export_range(0.0, 1.0) var trap_marker_chance: float = 0.8
## Random traps per procedural room = depth * this (rounded down, at most 2).
@export var traps_per_depth: float = 0.5
## Chance that a dead-end vault is hidden behind a cracked, destructible wall.
@export_range(0.0, 1.0) var secret_room_chance: float = 0.75


func floor_size(depth: int) -> Vector2i:
	return base_size + size_per_depth * maxi(0, depth - 1)


func budget(depth: int) -> int:
	return budget_base + budget_per_depth * maxi(0, depth - 1)


func pack_cost(pack: Dictionary) -> int:
	var cost := 0
	var members: Dictionary = pack.get("enemies", {})
	for kind: StringName in members:
		cost += enemy_cost(kind) * int(members[kind])
	return cost


func enemy_cost(kind: StringName) -> int:
	var def := enemies.get(kind) as EnemyDefinition
	return def.budget_cost if def else 0


func prefabs_with_tag(tag: String, depth: int) -> Array[RoomPrefab]:
	var out: Array[RoomPrefab] = []
	for p in prefabs:
		if p.has_tag(tag) and p.min_depth <= depth:
			out.append(p)
	return out


## Returns a list of data problems; empty means valid.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	for tag: String in ["start", "stairs", "vault", "combat"]:
		if prefabs_with_tag(tag, 1).is_empty():
			errors.append("%s: no '%s' prefab available at depth 1" % [id, tag])
	for p in prefabs:
		errors.append_array(p.validate())
		var s := p.size()
		if s.x > max_leaf - 2 or s.y > max_leaf - 2:
			errors.append("%s: prefab %s (%dx%d) can never fit a leaf (max %d)" % [id, p.id, s.x, s.y, max_leaf - 2])
	if packs.is_empty():
		errors.append("%s: no packs" % id)
	if enemies.is_empty():
		errors.append("%s: no enemies" % id)
	elif not enemies.has(&"grunt"):
		errors.append("%s: needs a 'grunt' enemy (the boss summons them)" % id)
	for kind: StringName in enemies:
		var def := enemies[kind] as EnemyDefinition
		if def == null:
			errors.append("%s: enemy '%s' is not an EnemyDefinition" % [id, kind])
		else:
			errors.append_array(def.validate())
	for pack in packs:
		var members: Dictionary = pack.get("enemies", {})
		for kind: StringName in members:
			if not enemies.has(kind):
				errors.append("%s: pack uses unknown enemy '%s'" % [id, kind])
		if pack_cost(pack) <= 0:
			errors.append("%s: pack %s has no cost" % [id, pack])
	if floor_colors.size() != 3 or wall_colors.size() != 3 or pit_colors.size() != 2:
		errors.append("%s: palette needs 3 floor, 3 wall and 2 pit colours" % id)
	if tile_art != &"" and not SpriteMeta.TILESETS.has(tile_art):
		errors.append("%s: unknown tile_art '%s'" % [id, tile_art])
	if not FloorDecor.KINDS.has(floor_decor):
		errors.append("%s: unknown floor_decor '%s'" % [id, floor_decor])
	for kind: StringName in prop_skins:
		if not FloorPlan.SOLID_PROPS.has(kind):
			errors.append("%s: prop_skins for unknown prop '%s'" % [id, kind])
		if not SpriteMeta.PROPS.has(StringName(prop_skins[kind])):
			errors.append("%s: prop_skins sprite '%s' is not in SpriteMeta.PROPS" % [id, prop_skins[kind]])
	if lamp_style != &"work_light" and not SpriteMeta.PROPS.has(lamp_style):
		errors.append("%s: lamp_style '%s' is not work_light or a SpriteMeta.PROPS sprite" % [id, lamp_style])
	if not LAYOUT_STYLES.has(layout_style):
		errors.append("%s: unknown layout_style '%s'" % [id, layout_style])
	for s in exit_styles:
		if not EXIT_STYLES.has(s):
			errors.append("%s: unknown exit style '%s'" % [id, s])
	if not EXIT_THEMES.has(exit_theme):
		errors.append("%s: unknown exit theme '%s'" % [id, exit_theme])
	if min_leaf * 2 > max_leaf + 1:
		errors.append("%s: min_leaf too large for max_leaf" % id)
	if boss == null:
		errors.append("%s: no boss" % id)
	else:
		errors.append_array(boss.validate())
		if boss.behavior != &"boss":
			errors.append("%s: boss %s must use the 'boss' behavior" % [id, boss.id])
	return errors
