class_name FloorGenerator
extends RefCounted
## Seeded, reproducible floor generation (pure logic: no scene access, unit tested).
## Pipeline (GAME_DESIGN §7): plan -> partition (BSP) -> room graph -> roles -> rooms (prefabs or
## procedural) -> corridors -> walls -> props -> encounters -> validate. If validation fails the
## floor is rebuilt from a derived sub-seed, so a seed always yields the same playable floor.

const MAX_ATTEMPTS := 16
const MIN_ROOM := 6
## Rooms at least this big can host a second pack.
const BIG_ROOM_AREA := 110
const PACK_SPREAD := 2
const NO_CELL := Vector2i(-1, -1)
const VOID := 32
const FLOOR := 46
const WALL := 35
const DOOR := 43
const SECRET := 37
## Corridor mouths up to this wide get a door (or a secret wall); corridors are two cells wide.
const DOOR_MAX_WIDTH := 3
## The boss arena: at most this many cells a side (big enough to dodge a charge, small enough to
## stay frantic), in the roomiest leaf among the farthest from the start. Its openings get gates
## (BossGate) that shut once a contestant is inside with the boss; a side opening wider than
## BOSS_GATE_MAX is walled off unless it's the only way in.
const BOSS_ARENA_MAX := 15
const BOSS_ARENA_GOOD := 12
const BOSS_GATE_MAX := 5
const HIDDEN_ROOM_CRATES := 2
## Open plan: share of combat rooms walled in as meeting rooms.
const OPEN_PLAN_WALLED := 0.45
## Open plan cubicle banks (_cubicle_bank): cubicles per side, aisle width between banks, share of
## grid slots used, and the chance a bank has desks on one side only.
const BANK_CUBICLES := 3
const BANK_AISLE := 3
const BANK_CHANCE := 0.85
const BANK_ONE_SIDED := 0.25
## Chance of a plant, cooler or copier standing at the end of a bank.
const PARTITION_PROP_CHANCE := 0.35
const CLUSTER_ENDS: Array[StringName] = [&"plant", &"cooler", &"copier", &"plant"]
## Safe-room furniture (FloorPlan.furniture, SpriteMeta.PROPS sprites): the Green Room is a TV green
## room, the Guild Hall a training gym. Pieces stand against the walls, clear of doors and the
## concierge / coach, never closing off the room; each kind once before any repeats.
const SAFE_ROOM_FURNITURE := {
	"green_room": [&"gr_sofa", &"gr_snacks", &"gr_vanity", &"gr_rack", &"gr_tv", &"plant", &"cooler"],
	"guild": [&"gh_weapon_rack", &"gh_dummy", &"gh_weights", &"gh_bench", &"gh_target", &"gh_playbook"],
}
## About one piece per this many floor cells, at most SAFE_ROOM_FURNITURE_MAX.
const SAFE_ROOM_FURNITURE_CELLS := 9
const SAFE_ROOM_FURNITURE_MAX := 10
## Manor: rooms this far apart (the shared wall) are joined by a doorway instead of a corridor.
const MANOR_WALL_MAX := 3
## Caverns: per-pass chance that open-adjacent rock is eaten, and the rock column chance.
const CAVE_EROSION: Array[float] = [0.45, 0.3, 0.2]
const CAVE_COLUMNS := 0.04
## Dungeon rooms (_roughen_rooms): chance per corner of a shaped cut (up to this many cells), per
## side of the wall stepping in, and per side of an alcove.
const ROUGH_CORNER_CHANCE := 0.8
const ROUGH_CORNER_MAX := 3
## Largest rounded corner (radius in cells).
const ROUGH_ROUND_MAX := 5
const ROUGH_NOTCH_CHANCE := 0.45
const ROUGH_ALCOVE_CHANCE := 0.4

var biome: BiomeDefinition
## Optional season org: scales floor size and encounter budget.
var org: OrgDefinition = null
## The season's final floor: the biome boss guards the stairs room (and the budget shrinks).
var boss_floor := false
## Whether the boss floor is the season's final one (its exit wins the run) rather than the last
## floor of an earlier set (its exit leads on to the next set).
var finale := true
## Whether the floor gets a Green Room (safe room with the shop and a save point; the run sets it from
## StoryBook.has_green_room).
var with_green_room := true
## A class Guild Hall (safe room with a coach who sells skill ranks for gold; it opens for a class
## once a contestant of that class has retired). The run turns it on from the Casting Call floor.
var with_guild := false
## Validation errors of the last attempt (empty when generation succeeded).
var last_errors := PackedStringArray()

var _rng := RandomNumberGenerator.new()
var _w := 0
var _h := 0
var _cells := PackedByteArray()
var _plan: FloorPlan
## Per room: marker cells from its prefab, keyed by marker char.
var _markers: Array[Dictionary] = []
var _occupied := {}
var _prefab_uses := {}
## Open plan: furniture clusters to place once props are placed ({cells, kinds}).
var _furniture_rows: Array[Dictionary] = []
## Open plan: meeting rooms (grown past their wall ring); furniture stays out of them.
var _walled_rects: Array[Rect2i] = []


func _init(p_biome: BiomeDefinition, p_org: OrgDefinition = null) -> void:
	biome = p_biome
	org = p_org


func generate(depth: int, floor_seed: int) -> FloorPlan:
	var plan: FloorPlan = null
	for attempt in MAX_ATTEMPTS:
		_rng.seed = hash("%s:%d:%d:%d" % [biome.id, floor_seed, depth, attempt])
		plan = _build(depth, floor_seed)
		plan.attempts = attempt + 1
		last_errors = plan.validate()
		if last_errors.is_empty():
			return plan
	push_warning("FloorGenerator: seed %d depth %d failed validation: %s" % [floor_seed, depth, last_errors])
	return plan


func _build(depth: int, floor_seed: int) -> FloorPlan:
	_plan = FloorPlan.new()
	_plan.biome_id = biome.id
	_plan.depth = depth
	_plan.floor_seed = floor_seed
	var size := biome.floor_size(depth)
	if org:
		size = Vector2i(roundi(size.x * org.floor_size_mult), roundi(size.y * org.floor_size_mult))
	_w = size.x
	_h = size.y
	_plan.width = _w
	_plan.height = _h
	_cells = PackedByteArray()
	_cells.resize(_w * _h)
	_cells.fill(VOID)
	_markers.clear()
	_occupied.clear()
	_prefab_uses.clear()
	_furniture_rows.clear()
	_walled_rects.clear()

	var leaves := _partition(Rect2i(1, 1, _w - 2, _h - 2))
	var adjacency := _room_graph(leaves)
	var roles := _assign_roles(leaves, adjacency)
	for i in leaves.size():
		_place_room(leaves[i], roles[i], depth)
	match biome.layout_style:
		"open_plan":
			_open_plan()
		"manor":
			for e in _plan.edges:
				_manor_doorway(e.x, e.y)
		_:
			for e in _plan.edges:
				_carve_corridor(_plan.rooms[e.x].center, _plan.rooms[e.y].center)
			if biome.layout_style == "dungeon":
				_roughen_rooms()
	if biome.layout_style == "caverns":
		_erode_caverns()
	_wrap_walls()
	_add_green_room_doors()
	_gate_boss_arena()
	_pick_exit()
	_hide_vault(adjacency)
	_place_props(depth)
	_place_boss()
	_populate(depth)
	_plan.rows = _to_rows()
	_place_story()
	_place_npc()
	_furnish_safe_rooms()
	return _plan


# --- Partition and room graph ---

func _partition(root: Rect2i) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	var stack: Array[Rect2i] = [root]
	while not stack.is_empty():
		var r: Rect2i = stack.pop_back()
		var split_x := r.size.x > biome.max_leaf
		var split_y := r.size.y > biome.max_leaf
		if not split_x and not split_y:
			out.append(r)
			continue
		if split_x and split_y:
			split_x = r.size.x > r.size.y or (r.size.x == r.size.y and _rng.randf() < 0.5)
		if split_x:
			var cut := _rng.randi_range(biome.min_leaf, r.size.x - biome.min_leaf)
			stack.append(Rect2i(r.position, Vector2i(cut, r.size.y)))
			stack.append(Rect2i(r.position + Vector2i(cut, 0), Vector2i(r.size.x - cut, r.size.y)))
		else:
			var cut := _rng.randi_range(biome.min_leaf, r.size.y - biome.min_leaf)
			stack.append(Rect2i(r.position, Vector2i(r.size.x, cut)))
			stack.append(Rect2i(r.position + Vector2i(0, cut), Vector2i(r.size.x, r.size.y - cut)))
	return out


## Minimum spanning tree over leaf centres (Prim) plus a few short extra edges for loops.
func _room_graph(leaves: Array[Rect2i]) -> Array[PackedInt32Array]:
	var n := leaves.size()
	var adjacency: Array[PackedInt32Array] = []
	adjacency.resize(n)
	var in_tree := {0: true}
	var linked := {}
	while in_tree.size() < n:
		var best := Vector2i(-1, -1)
		var best_d := INF
		for a: int in in_tree:
			for b in n:
				if in_tree.has(b):
					continue
				var d := _leaf_distance(leaves, a, b)
				if d < best_d:
					best_d = d
					best = Vector2i(a, b)
		in_tree[best.y] = true
		_link(adjacency, linked, best)
	var extra: Array[Dictionary] = []
	for a in n:
		for b in range(a + 1, n):
			if not linked.has(Vector2i(a, b)):
				extra.append({"pair": Vector2i(a, b), "d": _leaf_distance(leaves, a, b)})
	extra.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.d < q.d)
	var loops := roundi(n * biome.loop_fraction)
	for i in mini(loops, extra.size()):
		_link(adjacency, linked, extra[i].pair)
	return adjacency


func _link(adjacency: Array[PackedInt32Array], linked: Dictionary, pair: Vector2i) -> void:
	var key := Vector2i(mini(pair.x, pair.y), maxi(pair.x, pair.y))
	linked[key] = true
	adjacency[pair.x].append(pair.y)
	adjacency[pair.y].append(pair.x)
	_plan.edges.append(key)


func _leaf_distance(leaves: Array[Rect2i], a: int, b: int) -> float:
	return Vector2(leaves[a].get_center()).distance_to(Vector2(leaves[b].get_center()))


## Start and stairs sit at the two ends of the graph's longest path; a dead end becomes the vault.
func _assign_roles(leaves: Array[Rect2i], adjacency: Array[PackedInt32Array]) -> PackedStringArray:
	var n := leaves.size()
	var a := _farthest(leaves, adjacency, _rng.randi() % n)
	var b := _farthest(leaves, adjacency, a)
	if _rng.randf() < 0.5:
		var t := a
		a = b
		b = t
	var roles := PackedStringArray()
	roles.resize(n)
	roles.fill("combat")
	if boss_floor:
		b = _roomiest_far_leaf(leaves, adjacency, a, b)
	roles[a] = "start"
	roles[b] = "stairs"
	_plan.critical_path = _path(adjacency, a, b)
	var dead_ends: Array[int] = []
	var off_path: Array[int] = []
	for i in n:
		if i == a or i == b:
			continue
		if adjacency[i].size() == 1:
			dead_ends.append(i)
		if not _plan.critical_path.has(i):
			off_path.append(i)
	var pool := dead_ends if not dead_ends.is_empty() else off_path
	if not pool.is_empty():
		roles[pool[_rng.randi() % pool.size()]] = "vault"
	if with_green_room:
		var green := _pick_green_room(roles, adjacency, a)
		if green >= 0:
			roles[green] = "green_room"
	if with_guild:
		var guild := _pick_guild(roles, adjacency)
		if guild >= 0:
			roles[guild] = "guild"
	return roles


## A plain combat room off the critical path, ideally a dead end (a side trip, like the vault).
func _pick_guild(roles: PackedStringArray, adjacency: Array[PackedInt32Array]) -> int:
	var best := -1
	var best_score := INF
	for i in roles.size():
		if roles[i] != "combat":
			continue
		var score := (0.0 if adjacency[i].size() == 1 else 1.0) + (3.0 if _plan.critical_path.has(i) else 0.0) + _rng.randf()
		if score < best_score:
			best_score = score
			best = i
	return best


## A plain combat room roughly halfway (in room hops) between start and stairs, preferably off the
## critical path, so the safe room is a detour you choose rather than a corridor you run through.
func _pick_green_room(roles: PackedStringArray, adjacency: Array[PackedInt32Array], start: int) -> int:
	var dist := _bfs(adjacency, start)
	var half := (_plan.critical_path.size() - 1) * 0.5
	var best := -1
	var best_score := INF
	for i in roles.size():
		if roles[i] != "combat" or dist[i] <= 1:
			continue
		var score := absf(dist[i] - half) + (1.5 if _plan.critical_path.has(i) else 0.0) + _rng.randf() * 0.5
		if score < best_score:
			best_score = score
			best = i
	return best


func _bfs(adjacency: Array[PackedInt32Array], from: int) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(adjacency.size())
	dist.fill(-1)
	dist[from] = 0
	var queue: Array[int] = [from]
	while not queue.is_empty():
		var c: int = queue.pop_front()
		for nb in adjacency[c]:
			if dist[nb] < 0:
				dist[nb] = dist[c] + 1
				queue.append(nb)
	return dist


func _farthest(leaves: Array[Rect2i], adjacency: Array[PackedInt32Array], from: int) -> int:
	var dist := _bfs(adjacency, from)
	var best := from
	for i in dist.size():
		if dist[i] > dist[best] or (dist[i] == dist[best] and _leaf_distance(leaves, from, i) > _leaf_distance(leaves, from, best)):
			best = i
	return best


## Boss floors: the leaf (as far from the start as b, or one step closer) with the most room for
## an arena, capped at BOSS_ARENA_GOOD so a huge leaf doesn't beat a far one; b wins ties.
func _roomiest_far_leaf(leaves: Array[Rect2i], adjacency: Array[PackedInt32Array], a: int, b: int) -> int:
	var dist := _bfs(adjacency, a)
	var room := func(i: int) -> int: return mini(mini(leaves[i].size.x, leaves[i].size.y) - 2, BOSS_ARENA_GOOD)
	var best := b
	for i in leaves.size():
		if i != a and dist[i] >= dist[b] - 1 and room.call(i) > room.call(best):
			best = i
	return best


func _path(adjacency: Array[PackedInt32Array], from: int, to: int) -> PackedInt32Array:
	var parent := {from: -1}
	var queue: Array[int] = [from]
	while not queue.is_empty():
		var c: int = queue.pop_front()
		if c == to:
			break
		for nb in adjacency[c]:
			if not parent.has(nb):
				parent[nb] = c
				queue.append(nb)
	var path := PackedInt32Array()
	var c := to
	while c != -1:
		path.insert(0, c)
		c = parent[c]
	return path


# --- Rooms ---

func _place_room(leaf: Rect2i, role: String, depth: int) -> void:
	var avail := leaf.size - Vector2i(2, 2)
	var rows := PackedStringArray()
	var prefab_id := &"procedural"
	var boss_arena := role == "stairs" and boss_floor
	if not boss_arena and (role != "combat" or _rng.randf() < biome.prefab_chance):
		var picked := _pick_prefab(role, depth, avail)
		if not picked.is_empty():
			rows = picked.rows
			prefab_id = picked.id
	if rows.is_empty():
		rows = _procedural_room(avail, role)
	var size := Vector2i(rows[0].length(), rows.size())
	var pos := leaf.position + Vector2i.ONE + Vector2i(_rng.randi_range(0, avail.x - size.x), _rng.randi_range(0, avail.y - size.y))
	if role == "green_room":
		_plan.green_room = _plan.rooms.size()
	if role == "guild":
		_plan.guild_room = _plan.rooms.size()
	var rect := Rect2i(pos, size)
	_stamp(rows, pos)
	if biome.layout_style == "manor" and not boss_arena:
		# Manor rooms fill their whole leaf (the prefab sits inside), so neighbours share thick walls.
		rect = Rect2i(leaf.position + Vector2i.ONE, avail)
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				if _cell_at(Vector2i(x, y)) == VOID:
					_set_cell(Vector2i(x, y), FLOOR)
	_plan.rooms.append({"rect": rect, "role": role, "prefab": prefab_id, "center": rect.position + rect.size / 2})


func _pick_prefab(role: String, depth: int, avail: Vector2i) -> Dictionary:
	var options: Array[Dictionary] = []
	var total := 0.0
	for p in biome.prefabs_with_tag(role, depth):
		var s := p.size()
		# Each earlier use on this floor quarters the weight, so floors don't repeat one room.
		var w := p.weight * pow(0.25, int(_prefab_uses.get(p.id, 0)))
		for transpose: bool in [false, true]:
			var ts := Vector2i(s.y, s.x) if transpose else s
			if ts.x <= avail.x and ts.y <= avail.y:
				options.append({"prefab": p, "transpose": transpose, "weight": w})
				total += w
	if options.is_empty():
		return {}
	var roll := _rng.randf() * total
	var choice: Dictionary = options[options.size() - 1]
	for o in options:
		roll -= float(o.weight)
		if roll <= 0.0:
			choice = o
			break
	var prefab: RoomPrefab = choice.prefab
	_prefab_uses[prefab.id] = int(_prefab_uses.get(prefab.id, 0)) + 1
	var rows := prefab.transformed_rows(choice.transpose, _rng.randf() < 0.5, _rng.randf() < 0.5)
	return {"rows": rows, "id": prefab.id}


## A plain rectangle with optional pillars or a sludge pool and a few crates. The boss arena uses
## the whole leaf, up to BOSS_ARENA_MAX a side.
func _procedural_room(avail: Vector2i, role: String) -> PackedStringArray:
	var w := _rng.randi_range(maxi(MIN_ROOM, int(avail.x * 0.6)), avail.x)
	var h := _rng.randi_range(maxi(MIN_ROOM, int(avail.y * 0.6)), avail.y)
	if role == "stairs" and boss_floor:
		w = mini(avail.x, BOSS_ARENA_MAX)
		h = mini(avail.y, BOSS_ARENA_MAX)
	var grid: Array[PackedByteArray] = []
	for y in h:
		var line := PackedByteArray()
		line.resize(w)
		line.fill(FLOOR)
		grid.append(line)
	var center := Vector2i(w / 2, h / 2)
	if w >= 10 and h >= 10 and _rng.randf() < 0.6:
		for c: Vector2i in [Vector2i(2, 2), Vector2i(w - 3, 2), Vector2i(2, h - 3), Vector2i(w - 3, h - 3)]:
			grid[c.y][c.x] = "O".unicode_at(0)
	elif role == "combat" and w >= 9 and h >= 9 and _rng.randf() < 0.5:
		var pool := Vector2i(maxi(2, w / 3), maxi(2, h / 3))
		for y in pool.y:
			for x in pool.x:
				grid[center.y - pool.y / 2 + y][center.x - pool.x / 2 + x] = "~".unicode_at(0)
	match role:
		"start": grid[center.y][center.x] = "P".unicode_at(0)
		"stairs": grid[center.y][center.x] = "S".unicode_at(0)
		"vault": grid[center.y][center.x] = "c".unicode_at(0)
		"green_room": grid[center.y][center.x] = "G".unicode_at(0)
		"guild": grid[center.y][center.x] = "K".unicode_at(0)
	if role == "combat":
		for n in _rng.randi_range(0, 1):
			var c := Vector2i(_rng.randi_range(1, w - 2), _rng.randi_range(1, h - 2))
			if grid[c.y][c.x] == FLOOR:
				grid[c.y][c.x] = "b".unicode_at(0)
	var rows := PackedStringArray()
	for line in grid:
		rows.append(line.get_string_from_ascii())
	return rows


func _stamp(rows: PackedStringArray, pos: Vector2i) -> void:
	var markers := {"e": [], "b": [], "t": [], "c": []}
	for y in rows.size():
		for x in rows[y].length():
			var ch := rows[y][x]
			var cell := pos + Vector2i(x, y)
			match ch:
				"P":
					_plan.start_cell = cell
					ch = "."
				"S":
					_plan.stairs_cell = cell
					ch = "."
				"G":
					_plan.terminal_cell = cell
					_occupied[cell] = true
					ch = "."
				"K":
					_plan.guild_cell = cell
					_occupied[cell] = true
					ch = "."
				"e", "b", "t", "c":
					(markers[ch] as Array).append(cell)
					ch = "."
			_set_cell(cell, ch.unicode_at(0))
	_markers.append(markers)


# --- Layout styles ---

## Open plan: the whole floor is open. Some rooms (always the Green Room and the vault) get a wall
## ring with gaps, like meeting rooms on an office floor; the open space between them gets banks of
## cubicles on a grid with straight aisles between them (spaced so they can never close anything off).
func _open_plan() -> void:
	for i in _plan.rooms.size():
		var role: String = _plan.rooms[i].role
		var safe := role == "green_room" or role == "guild"
		var walled := safe or role == "vault" or (role == "combat" and _rng.randf() < OPEN_PLAN_WALLED)
		if walled:
			_walled_rects.append((_plan.rooms[i].rect as Rect2i).grow(3))
			_wall_ring(_plan.rooms[i].rect, 1 if role == "vault" else _rng.randi_range(1, 2) if safe else 2)
	for y in range(1, _h - 1):
		for x in range(1, _w - 1):
			if _cell_at(Vector2i(x, y)) == VOID:
				_set_cell(Vector2i(x, y), FLOOR)
	# Cubicle banks in the open space between rooms, on a grid so the gaps between them line up into
	# straight aisles (BANK_AISLE wide) that run the length of the floor.
	# Banks stand in columns (so the gaps between columns are long straight aisles) and stack down
	# each column wherever they fit, a cross aisle apart. A spot too cramped for a full bank tries a
	# shorter one; nothing else stands in the aisles.
	var pitch_x := BANK_CUBICLES * 3 + 1 + BANK_AISLE
	for x0 in range(2 + _rng.randi_range(0, BANK_AISLE), _w - 4, pitch_x):
		var y := 2
		while y < _h - 4:
			var placed := false
			for cubicles in range(BANK_CUBICLES, 1, -1):
				if _cubicle_bank(Vector2i(x0, y + 1), cubicles, _rng.randf() < BANK_CHANCE):
					placed = true
					break
			y += 3 + BANK_AISLE if placed else 1


## One bank of `cubicles` cubicles a side: a partition spine along `spine` (x from spine.x), short
## partitions every third cell on both sides, and a desk against the spine in each cubicle, with
## the cell beside it left open (the chair); its monitor faces away from the spine. Sometimes one-sided, sometimes with a plant, cooler or
## copier at an end. False unless the whole footprint and a one-cell ring round it is bank space,
## so it never closes anything off. With `build` false it only checks (the spot stays empty).
func _cubicle_bank(spine: Vector2i, cubicles: int, build: bool) -> bool:
	var width := cubicles * 3 + 1
	for y in range(spine.y - 2, spine.y + 3):
		for x in range(spine.x - 1, spine.x + width + 1):
			if not _bank_space(Vector2i(x, y)):
				return false
	if not build:
		return true
	var sides: Array[int] = [-1, 1]
	if _rng.randf() < BANK_ONE_SIDED:
		sides.remove_at(_rng.randi_range(0, 1))
	for x in range(spine.x, spine.x + width):
		_set_cell(Vector2i(x, spine.y), WALL)
	for side in sides:
		for i in cubicles + 1:
			_set_cell(Vector2i(spine.x + i * 3, spine.y + side), WALL)
		# One row per desk: a desk that can't stand (the exit landed beside it) leaves only its own
		# cubicle empty.
		for i in cubicles:
			_furniture_rows.append({"cells": [Vector2i(spine.x + i * 3 + 1, spine.y + side)], "kinds": [&"desk"], "snug": true, "facing": Vector2i(0, side)})
	if _rng.randf() < PARTITION_PROP_CHANCE:
		var end := Vector2i(spine.x - 1, spine.y) if _rng.randf() < 0.5 else Vector2i(spine.x + width, spine.y)
		_furniture_rows.append({"cells": [end], "kinds": [CLUSTER_ENDS[_rng.randi_range(0, CLUSTER_ENDS.size() - 1)]], "snug": true})
	return true


## Floor a cubicle bank may cover: open floor outside meeting rooms, in the open, an open combat room
## or the start room, clear of the start cell and the stairs (whose room is never used: the exit is
## picked after the layout).
func _bank_space(cell: Vector2i) -> bool:
	if _cell_at(cell) != FLOOR or cell.x < 2 or cell.y < 2 or cell.x >= _w - 2 or cell.y >= _h - 2:
		return false
	if _cell_distance(cell, _plan.start_cell) < 6.0 or _cell_distance(cell, _plan.stairs_cell) < 5.0:
		return false
	for r in _walled_rects:
		if r.has_point(cell):
			return false
	var room := _plan.room_at(cell)
	if room < 0:
		return true
	if not _plan.rooms[room].role in ["combat", "start"]:
		return false
	for cells: Array in (_markers[room] as Dictionary).values():
		if cells.has(cell):
			return false
	return true


## A wall ring just outside a room with `gaps` two-cell openings on random sides that face open floor.
func _wall_ring(rect: Rect2i, gaps: int) -> void:
	var ring := rect.grow(1)
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			_set_cell(Vector2i(x, y), WALL)
	for y in range(ring.position.y, ring.end.y):
		for x: int in [ring.position.x, ring.end.x - 1]:
			_set_cell(Vector2i(x, y), WALL)
	var sides := [0, 1, 2, 3]
	for i in range(sides.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t: int = sides[i]
		sides[i] = sides[j]
		sides[j] = t
	var made := 0
	for side: int in sides:
		if made >= gaps:
			break
		var horizontal := side < 2
		var span := rect.size.x if horizontal else rect.size.y
		if span < 4:
			continue
		var at := _rng.randi_range(1, span - 3)
		var a: Vector2i
		var outward: Vector2i
		match side:
			0: a = Vector2i(rect.position.x + at, ring.position.y); outward = Vector2i.UP
			1: a = Vector2i(rect.position.x + at, ring.end.y - 1); outward = Vector2i.DOWN
			2: a = Vector2i(ring.position.x, rect.position.y + at); outward = Vector2i.LEFT
			_: a = Vector2i(ring.end.x - 1, rect.position.y + at); outward = Vector2i.RIGHT
		var b := a + (Vector2i.RIGHT if horizontal else Vector2i.DOWN)
		var out := a + outward
		if out.x < 1 or out.y < 1 or out.x >= _w - 1 or out.y >= _h - 1:
			continue
		_set_cell(a, FLOOR)
		_set_cell(b, FLOOR)
		made += 1


## True if no room (or its wall ring) is within `margin` cells and the cell is off the outer border.
func _open_space(cell: Vector2i, margin: int) -> bool:
	if cell.x < margin or cell.y < margin or cell.x >= _w - margin or cell.y >= _h - margin:
		return false
	for room in _plan.rooms:
		if (room.rect as Rect2i).grow(margin).has_point(cell):
			return false
	return true


## Manor: neighbouring rooms share a thick wall, so an edge becomes a two-cell doorway straight
## through it where the rooms overlap; rooms that don't face each other get a corridor instead.
func _manor_doorway(a: int, b: int) -> void:
	var ra: Rect2i = _plan.rooms[a].rect
	var rb: Rect2i = _plan.rooms[b].rect
	var lo := maxi(ra.position.x, rb.position.x)
	var hi := mini(ra.end.x, rb.end.x)
	if hi - lo >= 4:
		var top := ra if ra.position.y < rb.position.y else rb
		var bottom := rb if top == ra else ra
		if bottom.position.y - top.end.y <= MANOR_WALL_MAX:
			var x := _rng.randi_range(lo + 1, hi - 3)
			_carve_line(Vector2i(x, top.end.y - 1), Vector2i(x, bottom.position.y))
			return
	lo = maxi(ra.position.y, rb.position.y)
	hi = mini(ra.end.y, rb.end.y)
	if hi - lo >= 4:
		var left := ra if ra.position.x < rb.position.x else rb
		var right := rb if left == ra else ra
		if right.position.x - left.end.x <= MANOR_WALL_MAX:
			var y := _rng.randi_range(lo + 1, hi - 3)
			_carve_line(Vector2i(left.end.x - 1, y), Vector2i(right.position.x, y))
			return
	_carve_corridor(_plan.rooms[a].center, _plan.rooms[b].center)


## Caverns: corridors and room edges are eaten away into organic caves, nooks are filled in and a
## few rock columns stand in the open. The Green Room and the vault keep their clean walls (doors
## and the secret wall depend on them).
func _erode_caverns() -> void:
	var keep: Array[Rect2i] = []
	for room in _plan.rooms:
		if room.role in ["green_room", "guild", "vault"] or (room.role == "stairs" and boss_floor):
			keep.append((room.rect as Rect2i).grow(2))
	var protected := func(c: Vector2i) -> bool:
		if c.x < 2 or c.y < 2 or c.x >= _w - 2 or c.y >= _h - 2:
			return true
		for r in keep:
			if r.has_point(c):
				return true
		return false
	for chance: float in CAVE_EROSION:
		var eat: Array[Vector2i] = []
		for y in _h:
			for x in _w:
				var c := Vector2i(x, y)
				if _cell_at(c) == VOID and _open_neighbours(c, false) > 0 and not protected.call(c) and _rng.randf() < chance:
					eat.append(c)
		for c in eat:
			_set_cell(c, FLOOR)
	var nooks: Array[Vector2i] = []
	for y in _h:
		for x in _w:
			var c := Vector2i(x, y)
			if _cell_at(c) == VOID and _open_neighbours(c, true) >= 5 and not protected.call(c):
				nooks.append(c)
	for c in nooks:
		_set_cell(c, FLOOR)
	for y in range(2, _h - 2):
		for x in range(2, _w - 2):
			var c := Vector2i(x, y)
			if _cell_at(c) == FLOOR and _open_neighbours(c, true) == 8 and _open_space(c, 1) and _rng.randf() < CAVE_COLUMNS:
				_set_cell(c, "O".unicode_at(0))


## Dungeon floors: rooms lose their rectangle. Corners are cut at an angle, short stretches of wall
## step in, and alcoves bulge out into the rock. Only plain floor in the room's outer band changes
## (never a marker, the start, the stairs or a corridor mouth), a room that would split into pieces
## is put back as it was, and the Green Room, Guild Hall and vault get no alcoves (their openings
## become doors and cracked walls). Uses its own hashed RNG so the rest of the floor doesn't shift.
func _roughen_rooms() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:rough" % _rng.seed)
	for i in _plan.rooms.size():
		var room: Dictionary = _plan.rooms[i]
		var rect: Rect2i = room.rect
		if mini(rect.size.x, rect.size.y) < MIN_ROOM:
			continue
		var keep := {}
		for cells: Array in (_markers[i] as Dictionary).values():
			for c: Vector2i in cells:
				keep[c] = true
		for c: Vector2i in [_plan.start_cell, _plan.stairs_cell, _plan.terminal_cell, _plan.guild_cell]:
			keep[c] = true
		var before := _floor_components(rect)
		var cut: Array[Vector2i] = []
		var try_cut := func(c: Vector2i) -> void:
			if rect.has_point(c) and _cell_at(c) == FLOOR and not keep.has(c) and not _occupied.has(c) \
					and not _touches_outside(c, rect) and not cut.has(c):
				cut.append(c)
		# Shaped corners: a 45-degree cut, a rounded one, or a long slope (2:1 either way). The walls
		# draw the steps as straight slopes and curves (WallOutline).
		var biggest := clampi(mini(rect.size.x, rect.size.y) / 4, 1, ROUGH_CORNER_MAX)
		var round_max := clampi(mini(rect.size.x, rect.size.y) / 3, 2, ROUGH_ROUND_MAX)
		for corner: Vector2i in [rect.position, Vector2i(rect.end.x - 1, rect.position.y),
				Vector2i(rect.position.x, rect.end.y - 1), rect.end - Vector2i.ONE]:
			if rng.randf() >= ROUGH_CORNER_CHANCE:
				continue
			var dir := Vector2i(1 if corner.x == rect.position.x else -1, 1 if corner.y == rect.position.y else -1)
			for c in corner_cut(rng.randi_range(0, 3), rng.randi_range(1, biggest), round_max, rng):
				try_cut.call(corner + Vector2i(c.x * dir.x, c.y * dir.y))
		# Wall stepping in along a side.
		for side in 4:
			if rng.randf() >= ROUGH_NOTCH_CHANCE:
				continue
			var along := rect.size.x if side < 2 else rect.size.y
			var length := rng.randi_range(2, 3)
			if along < length + 6:
				continue
			var start := rng.randi_range(3, along - 3 - length)
			var depth := 2 if mini(rect.size.x, rect.size.y) >= 12 and rng.randf() < 0.3 else 1
			for n in length:
				for d in depth:
					try_cut.call(_side_cell(rect, side, start + n, d))
		for c in cut:
			_set_cell(c, VOID)
		if _floor_components(rect) > before:
			for c in cut:
				_set_cell(c, FLOOR)
		# Alcoves bulging outward, clear of everything else.
		if room.role in ["green_room", "guild", "vault"]:
			continue
		for side in 4:
			if rng.randf() >= ROUGH_ALCOVE_CHANCE:
				continue
			var along := rect.size.x if side < 2 else rect.size.y
			var length := rng.randi_range(2, 4)
			if along < length + 4:
				continue
			var start := rng.randi_range(2, along - 2 - length)
			var depth := rng.randi_range(1, 2)
			var cells: Array[Vector2i] = []
			var ok := true
			for n in length:
				if _cell_at(_side_cell(rect, side, start + n, 0)) != FLOOR:
					ok = false
				for d in depth:
					cells.append(_side_cell(rect, side, start + n, -1 - d))
			for n in range(-2, length + 2):
				for d in depth + 2:
					var c := _side_cell(rect, side, start + n, -1 - d)
					if c.x < 2 or c.y < 2 or c.x >= _w - 2 or c.y >= _h - 2 or _cell_at(c) != VOID:
						ok = false
			if ok:
				for c in cells:
					_set_cell(c, FLOOR)


## Cells (offsets from the corner, pointing into the room) cut away by a corner shape: 0 a 45-degree
## chamfer of k cells, 1 a quarter circle of radius 2..round_max, 2 and 3 a slope two cells along one
## side for each cell along the other.
static func corner_cut(shape: int, k: int, round_max: int, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	match shape:
		1:
			var r := rng.randi_range(2, round_max)
			var c := r - 0.5
			for dy in r:
				for dx in r:
					if Vector2(dx - c, dy - c).length() > r - 0.5:
						cells.append(Vector2i(dx, dy))
		2, 3:
			var reach := k * 2 + 1
			for dy in reach:
				for dx in reach:
					var a := dx if shape == 2 else dy
					var b := dy if shape == 2 else dx
					if a + 2 * b < reach:
						cells.append(Vector2i(dx, dy))
		_:
			for dy in k:
				for dx in k - dy:
					cells.append(Vector2i(dx, dy))
	return cells

## A cell `inset` steps in from one side of a rect (side 0 top, 1 bottom, 2 left, 3 right), `along`
## cells from that side's start; a negative inset is outside the rect.
func _side_cell(rect: Rect2i, side: int, along: int, inset: int) -> Vector2i:
	match side:
		0: return Vector2i(rect.position.x + along, rect.position.y + inset)
		1: return Vector2i(rect.position.x + along, rect.end.y - 1 - inset)
		2: return Vector2i(rect.position.x + inset, rect.position.y + along)
	return Vector2i(rect.end.x - 1 - inset, rect.position.y + along)


## True when any neighbour outside the rect is open (a corridor mouth or a corridor alongside).
func _touches_outside(cell: Vector2i, rect: Rect2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := cell + Vector2i(dx, dy)
			if not rect.has_point(n) and _cell_at(n) != VOID:
				return true
	return false


## 4-connected pieces of floor inside a rect.
func _floor_components(rect: Rect2i) -> int:
	var seen := {}
	var pieces := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := Vector2i(x, y)
			if _cell_at(c) != FLOOR or seen.has(c):
				continue
			pieces += 1
			var stack: Array[Vector2i] = [c]
			seen[c] = true
			while not stack.is_empty():
				var p: Vector2i = stack.pop_back()
				for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var q := p + d
					if rect.has_point(q) and _cell_at(q) == FLOOR and not seen.has(q):
						seen[q] = true
						stack.append(q)
	return pieces


## Floor neighbours (4-way, or all 8 with `diagonal`).
func _open_neighbours(cell: Vector2i, diagonal: bool) -> int:
	var n := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if (dx == 0 and dy == 0) or (not diagonal and dx != 0 and dy != 0):
				continue
			if _cell_at(cell + Vector2i(dx, dy)) == FLOOR:
				n += 1
	return n


# --- Corridors and walls ---

func _carve_corridor(a: Vector2i, b: Vector2i) -> void:
	var corner := Vector2i(b.x, a.y) if _rng.randf() < 0.5 else Vector2i(a.x, b.y)
	_carve_line(a, corner)
	_carve_line(corner, b)


## Corridors are two cells wide and only replace void, so prefab interiors stay intact; because
## every prefab's outer ring is floor, a corridor reaching a room is always connected to it.
func _carve_line(from: Vector2i, to: Vector2i) -> void:
	var step := (to - from).sign()
	var c := from
	while true:
		for dy in 2:
			for dx in 2:
				var p := c + Vector2i(dx, dy)
				if p.x >= 1 and p.y >= 1 and p.x < _w - 1 and p.y < _h - 1 and _cell_at(p) == VOID:
					_set_cell(p, FLOOR)
		if c == to:
			break
		c += step


func _wrap_walls() -> void:
	var walls: Array[Vector2i] = []
	for y in _h:
		for x in _w:
			var cell := Vector2i(x, y)
			if _cell_at(cell) == VOID and _touches_open(cell):
				walls.append(cell)
	for cell in walls:
		_set_cell(cell, WALL)


func _touches_open(cell: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var v := _cell_at(cell + Vector2i(dx, dy))
			if v != VOID and v != WALL:
				return true
	return false


# --- Doors and secrets ---

## Floor runs in the ring of cells just outside a room's rect: the room's openings (corridor mouths).
func _openings(rect: Rect2i) -> Array[Array]:
	var sides: Array[Array] = [[], [], [], []]
	for x in range(rect.position.x, rect.end.x):
		sides[0].append(Vector2i(x, rect.position.y - 1))
		sides[1].append(Vector2i(x, rect.end.y))
	for y in range(rect.position.y, rect.end.y):
		sides[2].append(Vector2i(rect.position.x - 1, y))
		sides[3].append(Vector2i(rect.end.x, y))
	var runs: Array[Array] = []
	for side in sides:
		var run: Array[Vector2i] = []
		for c: Vector2i in side:
			if _cell_at(c) == FLOOR:
				run.append(c)
			elif not run.is_empty():
				runs.append(run)
				run = []
		if not run.is_empty():
			runs.append(run)
	return runs


## The Green Room gets a door in every corridor mouth (doors block sight, and enemies can't pass
## them). A corridor that merely grazes the room along a side is walled off on that side instead.
func _add_green_room_doors() -> void:
	for room: int in [_plan.green_room, _plan.guild_room]:
		if room < 0:
			continue
		for run in _openings(_plan.rooms[room].rect):
			var is_door := run.size() <= DOOR_MAX_WIDTH
			for c: Vector2i in run:
				_set_cell(c, DOOR if is_door else WALL)
			if is_door:
				_plan.doors.append(run.duplicate())


## Boss floors: every corridor mouth of the arena becomes a gate (plan.boss_gates); a long side
## opening (a corridor grazing the room) is walled off unless it's the only one.
func _gate_boss_arena() -> void:
	if not boss_floor or biome.boss == null:
		return
	var room := _plan.room_at(_plan.stairs_cell)
	if room < 0:
		return
	_plan.boss_arena = _plan.rooms[room].rect
	var runs := _openings(_plan.boss_arena)
	var gated: Array[Array] = []
	for run in runs:
		if run.size() <= BOSS_GATE_MAX:
			gated.append(run)
	if gated.is_empty() and not runs.is_empty():
		gated.append(runs[0])
	for run in runs:
		if not gated.has(run):
			for c: Vector2i in run:
				_set_cell(c, WALL)
	for run in gated:
		_plan.boss_gates.append(run.duplicate())


## Sometimes the vault is a hidden room: when it's a dead end with a single corridor mouth, that
## mouth becomes a cracked (destructible) wall. Hidden vaults get no guards and extra crates.
## Picks the exit's look. A fire door moves to a cell of the stairs room with a back wall behind it
## (doors belong in walls, not the middle of the floor); with no such cell it falls back to stairs.
func _pick_exit() -> void:
	var styles := biome.exit_styles
	if styles.is_empty():
		return
	var s := _plan.stairs_cell
	_plan.exit_style = styles[absi(s.x * 7 + s.y * 13 + _plan.depth) % styles.size()]
	if _plan.exit_style != "door":
		return
	var room := _plan.room_at(s)
	var best := Vector2i(-1, -1)
	var best_wall := Vector2i(-1, -1)
	var best_d := INF
	var rect: Rect2i = _plan.rooms[room].rect if room >= 0 else Rect2i(s - Vector2i(4, 4), Vector2i(9, 9))
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := Vector2i(x, y)
			if _cell_at(c) != FLOOR or _occupied.has(c) or c == _plan.start_cell:
				continue
			for back: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0)]:
				# Wall behind, open floor in front and to both sides, so the door never plugs a gap.
				var side := Vector2i(back.y, back.x)
				if _cell_at(c + back) != WALL or _cell_at(c - back) != FLOOR \
						or _cell_at(c + side) != FLOOR or _cell_at(c - side) != FLOOR:
					continue
				var d := _cell_distance(c, s)
				if d < best_d:
					best_d = d
					best = c
					best_wall = c + back
	if best.x < 0:
		_plan.exit_style = "stairs"
		return
	_plan.stairs_cell = best
	_plan.door_wall = best_wall


func _hide_vault(adjacency: Array[PackedInt32Array]) -> void:
	if _rng.randf() >= biome.secret_room_chance:
		return
	for i in _plan.rooms.size():
		if _plan.rooms[i].role != "vault" or adjacency[i].size() != 1:
			continue
		var runs := _openings(_plan.rooms[i].rect)
		if runs.size() != 1 or runs[0].size() > DOOR_MAX_WIDTH:
			return
		for c: Vector2i in runs[0]:
			_set_cell(c, SECRET)
		_plan.secrets.append(runs[0].duplicate())
		_plan.rooms[i].hidden = true
		return


# --- Props and encounters ---

func _place_props(depth: int) -> void:
	for row in _furniture_rows:
		var cells: Array = row.cells
		if cells.all(_snug_fits if row.get("snug", false) else _furniture_fits):
			for i in cells.size():
				_add_prop(row.kinds[i], cells[i], row.get("facing", Vector2i.ZERO))
	for i in _plan.rooms.size():
		var m: Dictionary = _markers[i]
		for c: Vector2i in m.b:
			if _rng.randf() < biome.crate_marker_chance:
				_add_prop(&"crate", c)
		for c: Vector2i in m.c:
			_add_prop(&"chest", c)
		for c: Vector2i in m.t:
			if _rng.randf() < biome.trap_marker_chance:
				_add_prop(&"trap", c)
		var room: Dictionary = _plan.rooms[i]
		if room.get("hidden", false):
			for n in HIDDEN_ROOM_CRATES:
				var c := _random_room_cell(i, false)
				if c != NO_CELL:
					_add_prop(&"crate", c)
		if room.prefab == &"procedural" and room.role == "combat":
			for n in mini(2, int(depth * biome.traps_per_depth)):
				var c := _random_room_cell(i, true)
				if c != NO_CELL:
					_add_prop(&"trap", c)


## Furniture goes on clear floor (all eight neighbours floor too) outside meeting rooms, the start,
## stairs and Green Room, and off prefab markers.
func _furniture_fits(cell: Vector2i) -> bool:
	if _occupied.has(cell) or _cell_distance(cell, _plan.start_cell) < 4.0 or _cell_distance(cell, _plan.stairs_cell) < 3.0:
		return false
	for r in _walled_rects:
		if r.has_point(cell):
			return false
	var room := _plan.room_at(cell)
	if room >= 0:
		if _plan.rooms[room].role != "combat":
			return false
		for cells: Array in (_markers[room] as Dictionary).values():
			if cells.has(cell):
				return false
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if _cell_at(cell + Vector2i(dx, dy)) != FLOOR:
				return false
	return true


## Cubicle desks sit against their partitions, so only the cell itself has to be free floor.
func _snug_fits(cell: Vector2i) -> bool:
	if _occupied.has(cell) or _cell_at(cell) != FLOOR:
		return false
	return _cell_distance(cell, _plan.start_cell) >= 4.0 and _cell_distance(cell, _plan.stairs_cell) >= 3.0


## `facing` (a grid direction, or zero) is which way a prop with a front looks: a desk's monitor.
func _add_prop(kind: StringName, cell: Vector2i, facing := Vector2i.ZERO) -> void:
	if _occupied.has(cell) or cell == _plan.start_cell or cell == _plan.stairs_cell or _cell_at(cell) != FLOOR:
		return
	if kind == &"trap" and _cell_distance(cell, _plan.start_cell) < 4.0:
		return
	_occupied[cell] = true
	var prop := {"kind": kind, "cell": cell}
	if facing != Vector2i.ZERO:
		prop["facing"] = facing
	_plan.props.append(prop)


func _place_boss() -> void:
	if not boss_floor or biome.boss == null:
		return
	var room := _plan.room_at(_plan.stairs_cell)
	var rect: Rect2i = _plan.rooms[room].rect
	var best := NO_CELL
	var best_score := INF
	for y in range(rect.position.y + 1, rect.end.y - 1):
		for x in range(rect.position.x + 1, rect.end.x - 1):
			var c := Vector2i(x, y)
			if _cell_at(c) != FLOOR or _occupied.has(c) or c == _plan.stairs_cell:
				continue
			var score := absf(_cell_distance(c, _plan.stairs_cell) - 3.5)
			if score < best_score:
				best_score = score
				best = c
	if best != NO_CELL:
		_occupied[best] = true
		_plan.boss = {"kind": biome.boss.id, "cell": best, "finale": finale}


func _populate(depth: int) -> void:
	_plan.budget = biome.budget(depth)
	if org:
		_plan.budget = roundi(_plan.budget * org.budget_mult)
	if boss_floor:
		_plan.budget = roundi(_plan.budget * biome.boss_floor_budget)
	var remaining := _plan.budget
	var order: Array[int] = []
	var others: Array[int] = []
	for i in _plan.rooms.size():
		match _plan.rooms[i].role:
			"stairs":
				if not boss_floor:
					order.append(i)
			"vault":
				if not _plan.rooms[i].get("hidden", false):
					order.append(i)
			"combat":
				others.append(i)
	for i in range(others.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t := others[i]
		others[i] = others[j]
		others[j] = t
	order.append_array(others)
	var pack_id := 0
	for pass_index in 2:
		for r in order:
			var rect: Rect2i = _plan.rooms[r].rect
			if pass_index == 1 and rect.get_area() < BIG_ROOM_AREA:
				continue
			var pack := _pick_pack(remaining, depth)
			if pack.is_empty():
				break
			var anchor := _pick_anchor(r)
			if anchor == NO_CELL:
				continue
			var enemies := _place_members(pack, anchor)
			if enemies.is_empty():
				continue
			for e: Dictionary in enemies:
				remaining -= biome.enemy_cost(e.kind)
			# Hashed, not drawn from _rng, so levels never shift the rest of the floor.
			var level := EnemyLevel.roll(depth, hash("%d:%d" % [_rng.seed, pack_id]))
			_plan.packs.append({"id": pack_id, "room": r, "anchor": anchor, "enemies": enemies, "level": level})
			pack_id += 1
	_plan.budget_spent = _plan.budget - remaining


func _pick_pack(remaining: int, depth: int) -> Dictionary:
	var options: Array[Dictionary] = []
	var total := 0.0
	for pack in biome.packs:
		if int(pack.get("min_depth", 1)) <= depth and biome.pack_cost(pack) <= remaining:
			options.append(pack)
			total += float(pack.get("weight", 1.0))
	if options.is_empty():
		return {}
	var roll := _rng.randf() * total
	for pack in options:
		roll -= float(pack.get("weight", 1.0))
		if roll <= 0.0:
			return pack
	return options[options.size() - 1]


func _pick_anchor(room: int) -> Vector2i:
	var markers: Array = _markers[room].e
	while not markers.is_empty():
		var c: Vector2i = markers.pop_front()
		if not _occupied.has(c) and _cell_distance(c, _plan.start_cell) >= biome.safe_radius:
			return c
	for attempt in 30:
		var c := _random_room_cell(room, false)
		if c != NO_CELL and _cell_distance(c, _plan.start_cell) >= biome.safe_radius:
			return c
	return NO_CELL


## Members fill the floor cells nearest the anchor: cheap melee first, ranged on the outside.
func _place_members(pack: Dictionary, anchor: Vector2i) -> Array[Dictionary]:
	var cells: Array[Vector2i] = []
	for dy in range(-PACK_SPREAD, PACK_SPREAD + 1):
		for dx in range(-PACK_SPREAD, PACK_SPREAD + 1):
			var c := anchor + Vector2i(dx, dy)
			if _cell_at(c) == FLOOR and not _occupied.has(c) and c != _plan.stairs_cell:
				cells.append(c)
	cells.sort_custom(func(p: Vector2i, q: Vector2i) -> bool:
		var dp := (p - anchor).length_squared()
		var dq := (q - anchor).length_squared()
		return dp < dq or (dp == dq and (p.y < q.y or (p.y == q.y and p.x < q.x))))
	var kinds: Array = (pack.enemies as Dictionary).keys()
	kinds.sort_custom(func(a: StringName, b: StringName) -> bool:
		var ca := biome.enemy_cost(a)
		var cb := biome.enemy_cost(b)
		return ca < cb or (ca == cb and String(a) < String(b)))
	var out: Array[Dictionary] = []
	var next := 0
	for kind: StringName in kinds:
		for n in int(pack.enemies[kind]):
			if next >= cells.size():
				return out
			_occupied[cells[next]] = true
			out.append({"kind": kind, "cell": cells[next]})
			next += 1
	return out


## The story prop's cell (StoryBook): a reachable, empty floor cell in a visible combat room other than
## the start, picked by its own hash so _rng (and so every existing floor) is untouched. Open cells
## (floor all round) first, so it never hides in a wall nook.
func _place_story() -> void:
	var blocked := {}
	for p in _plan.props:
		if FloorPlan.SOLID_PROPS.has(p.kind):
			blocked[p.cell] = true
	var reach := FloorPlan._reachable(_plan.layout(), _plan.start_cell, blocked)
	var start_room := _plan.room_at(_plan.start_cell)
	var taken := {_plan.start_cell: true, _plan.stairs_cell: true, _plan.terminal_cell: true, _plan.guild_cell: true}
	if not _plan.boss.is_empty():
		taken[_plan.boss.cell] = true
	var open: Array[Vector2i] = []
	var any: Array[Vector2i] = []
	for i in _plan.rooms.size():
		var room: Dictionary = _plan.rooms[i]
		if room.role != "combat" or room.get("hidden", false) or i == start_room:
			continue
		var rect: Rect2i = room.rect
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var c := Vector2i(x, y)
				if _cell_at(c) != FLOOR or not reach.has(c) or _occupied.has(c) or taken.has(c) or _plan.room_at(c) != i:
					continue
				any.append(c)
				if _open_neighbours(c, true) == 8:
					open.append(c)
	var pool := open if not open.is_empty() else any
	if pool.is_empty():
		return
	var pick := absi(hash("story:%s:%d:%d" % [biome.id, _plan.floor_seed, _plan.depth])) % pool.size()
	_plan.story_cell = pool[pick]


## Where a story character waits to be talked to (a chapter's `npc`, StoryNpc): an open floor cell a few
## steps from the start, in the start room when it has one, picked by its own hash like the story prop.
func _place_npc() -> void:
	var blocked := {}
	for p in _plan.props:
		if FloorPlan.SOLID_PROPS.has(p.kind):
			blocked[p.cell] = true
	var reach := FloorPlan._reachable(_plan.layout(), _plan.start_cell, blocked)
	var start_room := _plan.room_at(_plan.start_cell)
	var taken := {_plan.start_cell: true, _plan.stairs_cell: true, _plan.terminal_cell: true, _plan.guild_cell: true,
		_plan.story_cell: true}
	var open: Array[Vector2i] = []
	var any: Array[Vector2i] = []
	for y in range(_plan.start_cell.y - 4, _plan.start_cell.y + 5):
		for x in range(_plan.start_cell.x - 4, _plan.start_cell.x + 5):
			var c := Vector2i(x, y)
			if maxi(absi(x - _plan.start_cell.x), absi(y - _plan.start_cell.y)) < 2:
				continue
			if _cell_at(c) != FLOOR or not reach.has(c) or _occupied.has(c) or taken.has(c):
				continue
			if start_room >= 0 and _plan.room_at(c) != start_room:
				continue
			any.append(c)
			if _open_neighbours(c, true) == 8:
				open.append(c)
	var pool := open if not open.is_empty() else any
	if pool.is_empty():
		return
	_plan.npc_cell = pool[absi(hash("npc:%s:%d:%d" % [biome.id, _plan.floor_seed, _plan.depth])) % pool.size()]


func _random_room_cell(room: int, interior_only: bool) -> Vector2i:
	var rect: Rect2i = _plan.rooms[room].rect
	var inset := 1 if interior_only else 0
	if rect.size.x <= inset * 2 or rect.size.y <= inset * 2:
		return NO_CELL
	for attempt in 40:
		var c := rect.position + Vector2i(_rng.randi_range(inset, rect.size.x - 1 - inset), _rng.randi_range(inset, rect.size.y - 1 - inset))
		if _cell_at(c) == FLOOR and not _occupied.has(c) and c != _plan.start_cell and c != _plan.stairs_cell:
			return c
	return NO_CELL


# --- Grid helpers ---

func _cell_at(cell: Vector2i) -> int:
	if cell.x < 0 or cell.y < 0 or cell.x >= _w or cell.y >= _h:
		return VOID
	return _cells[cell.y * _w + cell.x]


func _set_cell(cell: Vector2i, value: int) -> void:
	_cells[cell.y * _w + cell.x] = value


func _cell_distance(a: Vector2i, b: Vector2i) -> float:
	return Vector2(a).distance_to(Vector2(b))


func _to_rows() -> PackedStringArray:
	var rows := PackedStringArray()
	for y in _h:
		var line := _cells.slice(y * _w, (y + 1) * _w)
		if y == _plan.start_cell.y:
			line[_plan.start_cell.x] = "P".unicode_at(0)
		rows.append(line.get_string_from_ascii())
	return rows


## Dresses the Green Room and Guild Hall (SAFE_ROOM_FURNITURE), picked by its own hash so _rng (and so
## every existing floor) is untouched. A piece goes on floor against a wall, two cells or more from the
## concierge / coach (the respawn spots), not next to a door or another piece, and only if the rest of
## the room's floor stays connected.
func _furnish_safe_rooms() -> void:
	for room: int in [_plan.green_room, _plan.guild_room]:
		if room < 0:
			continue
		var role: String = _plan.rooms[room].role
		var rect: Rect2i = _plan.rooms[room].rect
		var center := _plan.terminal_cell if role == "green_room" else _plan.guild_cell
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("furniture:%s:%d:%d:%s" % [biome.id, _plan.floor_seed, _plan.depth, role])
		var floor_cells: Array[Vector2i] = []
		var candidates: Array[Vector2i] = []
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var c := Vector2i(x, y)
				if _cell_at(c) != FLOOR:
					continue
				floor_cells.append(c)
				if _furniture_spot(c, rect, center):
					candidates.append(c)
		# Fisher-Yates with the room's own RNG.
		for i in range(candidates.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t := candidates[i]
			candidates[i] = candidates[j]
			candidates[j] = t
		# Against the back walls (up / left: the camera sees the piece's front) before the front walls.
		var back: Array[Vector2i] = []
		var front: Array[Vector2i] = []
		for c in candidates:
			(back if _cell_at(c + Vector2i.UP) == WALL or _cell_at(c + Vector2i.LEFT) == WALL else front).append(c)
		candidates = back + front
		var kinds: Array = (SAFE_ROOM_FURNITURE[role] as Array).duplicate()
		for i in range(kinds.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t: Variant = kinds[i]
			kinds[i] = kinds[j]
			kinds[j] = t
		var placed := {}
		var count := mini(clampi(floor_cells.size() / SAFE_ROOM_FURNITURE_CELLS, 3, SAFE_ROOM_FURNITURE_MAX), candidates.size() / 2)
		for c in candidates:
			if placed.size() >= count:
				break
			var crowded := false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if placed.has(c + Vector2i(dx, dy)):
						crowded = true
			if crowded:
				continue
			placed[c] = true
			if not _room_connected(floor_cells, placed, center):
				placed.erase(c)
				continue
			_occupied[c] = true
			# Sprites face down-left; one with its back to a left-hand wall is mirrored to face down-right.
			var flip := _cell_at(c + Vector2i.LEFT) == WALL and _cell_at(c + Vector2i.UP) != WALL
			_plan.furniture.append({"kind": kinds[(placed.size() - 1) % kinds.size()], "cell": c, "flip": flip})


func _furniture_spot(c: Vector2i, rect: Rect2i, center: Vector2i) -> bool:
	if _occupied.has(c) or c == _plan.story_cell or c == _plan.npc_cell or maxi(absi(c.x - center.x), absi(c.y - center.y)) < 2:
		return false
	var against_wall := false
	for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if _cell_at(c + d) == WALL:
			against_wall = true
	if not against_wall:
		return false
	# Keep doorways and corridor mouths clear: no door, cracked wall or outside floor next to it.
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := c + Vector2i(dx, dy)
			var ch := _cell_at(n)
			if ch == DOOR or ch == SECRET or (ch == FLOOR and not rect.has_point(n)):
				return false
	return true


## Whether every floor cell of the room not under furniture is reachable from `start`.
func _room_connected(floor_cells: Array[Vector2i], blocked: Dictionary, start: Vector2i) -> bool:
	var open := {}
	for c in floor_cells:
		if not blocked.has(c):
			open[c] = true
	if not open.has(start):
		return false
	var seen := {start: true}
	var frontier: Array[Vector2i] = [start]
	while not frontier.is_empty():
		var c: Vector2i = frontier.pop_back()
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n := c + d
			if open.has(n) and not seen.has(n):
				seen[n] = true
				frontier.append(n)
	return seen.size() == open.size()
