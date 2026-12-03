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
const HIDDEN_ROOM_CRATES := 2

var biome: BiomeDefinition
## Optional season org: scales floor size and encounter budget.
var org: OrgDefinition = null
## The season's final floor: the biome boss guards the stairs room (and the budget shrinks).
var boss_floor := false
## Most floors get a Green Room (safe room with the shop and a save point).
var with_green_room := true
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

	var leaves := _partition(Rect2i(1, 1, _w - 2, _h - 2))
	var adjacency := _room_graph(leaves)
	var roles := _assign_roles(leaves, adjacency)
	for i in leaves.size():
		_place_room(leaves[i], roles[i], depth)
	for e in _plan.edges:
		_carve_corridor(_plan.rooms[e.x].center, _plan.rooms[e.y].center)
	_wrap_walls()
	_add_green_room_doors()
	_hide_vault(adjacency)
	_place_props(depth)
	_place_boss()
	_populate(depth)
	_plan.rows = _to_rows()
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
	return roles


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
	_plan.rooms.append({"rect": Rect2i(pos, size), "role": role, "prefab": prefab_id, "center": pos + size / 2})
	_stamp(rows, pos)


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
## the whole leaf.
func _procedural_room(avail: Vector2i, role: String) -> PackedStringArray:
	var w := _rng.randi_range(maxi(MIN_ROOM, int(avail.x * 0.6)), avail.x)
	var h := _rng.randi_range(maxi(MIN_ROOM, int(avail.y * 0.6)), avail.y)
	if role == "stairs" and boss_floor:
		w = avail.x
		h = avail.y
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
				"e", "b", "t", "c":
					(markers[ch] as Array).append(cell)
					ch = "."
			_set_cell(cell, ch.unicode_at(0))
	_markers.append(markers)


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
	if _plan.green_room < 0:
		return
	for run in _openings(_plan.rooms[_plan.green_room].rect):
		var is_door := run.size() <= DOOR_MAX_WIDTH
		for c: Vector2i in run:
			_set_cell(c, DOOR if is_door else WALL)
		if is_door:
			_plan.doors.append(run.duplicate())


## Sometimes the vault is a hidden room: when it's a dead end with a single corridor mouth, that
## mouth becomes a cracked (destructible) wall. Hidden vaults get no guards and extra crates.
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


func _add_prop(kind: StringName, cell: Vector2i) -> void:
	if _occupied.has(cell) or cell == _plan.start_cell or cell == _plan.stairs_cell or _cell_at(cell) != FLOOR:
		return
	if kind == &"trap" and _cell_distance(cell, _plan.start_cell) < 4.0:
		return
	_occupied[cell] = true
	_plan.props.append({"kind": kind, "cell": cell})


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
		_plan.boss = {"kind": biome.boss.id, "cell": best}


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
