class_name FloorPlan
extends RefCounted
## Output of the FloorGenerator: pure data, no scene access. The scene builder turns it into nodes.

## Props that block movement (they count as walls for the "nothing sealed off" check).
const SOLID_PROPS: Array[StringName] = [&"crate", &"chest", &"desk", &"plant", &"cooler", &"copier"]

var biome_id: StringName
var depth: int = 1
var floor_seed: int = 0
## Generation attempts used (1 = first try passed validation).
var attempts: int = 1
var width: int = 0
var height: int = 0
## ArenaLayout rows (terrain plus a single 'P' at the start cell).
var rows: PackedStringArray = []
## [{rect: Rect2i, role: String, prefab: StringName, center: Vector2i}]
var rooms: Array[Dictionary] = []
## Room index pairs (x = a, y = b) joined by a corridor.
var edges: Array[Vector2i] = []
## Room indices from start to stairs through the room graph.
var critical_path: PackedInt32Array = []
var start_cell: Vector2i
var stairs_cell: Vector2i
## The exit's look ("stairs", "ladder", "door"; "" = the builder decides). A door stands against the
## wall at door_wall (a back wall: one cell up-left or up-right of stairs_cell on screen).
var exit_style: String = ""
var door_wall: Vector2i = Vector2i(-1, -1)
## Index of the Green Room in rooms (-1 = none) and its shop terminal cell.
var green_room: int = -1
var terminal_cell: Vector2i = Vector2i(-1, -1)
## Index of the Guild Hall in rooms (-1 = none) and its coach's cell.
var guild_room: int = -1
var guild_cell: Vector2i = Vector2i(-1, -1)
## Where the floor's story prop lies (StoryBook; (-1, -1) = none): a free, reachable cell in a combat room.
var story_cell: Vector2i = Vector2i(-1, -1)
## Where a chapter's story character stands (StoryNpc); (-1, -1) = nowhere free near the start.
var npc_cell: Vector2i = Vector2i(-1, -1)
## {kind: StringName, cell: Vector2i} on the boss floor, else empty.
var boss: Dictionary = {}
## Green Room doors: each an Array[Vector2i] of adjacent '+' cells (one door per corridor mouth).
var doors: Array[Array] = []
## Boss floors: the arena (the stairs room) and its gates, each an Array[Vector2i] of adjacent floor
## cells in a corridor mouth (BossGate shuts them during the fight).
var boss_arena: Rect2i = Rect2i()
var boss_gates: Array[Array] = []
## Cracked walls hiding a room: each an Array[Vector2i] of adjacent '%' cells, smashed together.
var secrets: Array[Array] = []
## [{id: int, room: int, anchor: Vector2i, level: int (EnemyLevel), enemies: [{kind: StringName, cell: Vector2i}]}]
var packs: Array[Dictionary] = []
## [{kind: StringName, cell: Vector2i}] with kind in crate / chest / trap.
var props: Array[Dictionary] = []
## Safe-room furniture (Green Room, Guild Hall): [{kind: StringName (a SpriteMeta.PROPS sprite), cell}].
## Solid and unbreakable; blocks pathing like a crate.
var furniture: Array[Dictionary] = []
var budget: int = 0
var budget_spent: int = 0


func layout() -> ArenaLayout:
	return ArenaLayout.new(rows)


func enemy_count() -> int:
	var n := 0
	for pack in packs:
		n += (pack.enemies as Array).size()
	return n


func props_of(kind: StringName) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for p in props:
		if p.kind == kind:
			out.append(p.cell)
	return out


func room_at(cell: Vector2i) -> int:
	for i in rooms.size():
		if (rooms[i].rect as Rect2i).has_point(cell):
			return i
	return -1


## Stable text form used by determinism tests and the dump tool.
func fingerprint() -> String:
	var parts := PackedStringArray()
	parts.append("\n".join(rows))
	parts.append(str(start_cell) + str(stairs_cell) + str(terminal_cell) + str(guild_cell) + str(story_cell) + str(boss))
	for pack in packs:
		parts.append(str(pack.anchor) + str(pack.enemies))
	for p in props:
		parts.append("%s%s" % [p.kind, p.cell])
	for f in furniture:
		parts.append("%s%s" % [f.kind, f.cell])
	return "|".join(parts)


## ASCII picture of the plan with markers overlaid (debug dumps).
func to_ascii() -> String:
	var grid: Array[String] = []
	for row in rows:
		grid.append(row)
	var put := func(cell: Vector2i, ch: String) -> void:
		var line := grid[cell.y]
		grid[cell.y] = line.substr(0, cell.x) + ch + line.substr(cell.x + 1)
	for p in props:
		put.call(p.cell, {&"crate": "b", &"chest": "c", &"trap": "t", &"desk": "d", &"plant": "f", &"cooler": "w", &"copier": "x"}.get(p.kind, "?"))
	for pack in packs:
		for e: Dictionary in pack.enemies:
			put.call(e.cell, {&"spitter": "s", &"supervisor": "v"}.get(e.kind, "g"))
	for f in furniture:
		put.call(f.cell, "h")
	if green_room >= 0:
		put.call(terminal_cell, "G")
	if guild_room >= 0:
		put.call(guild_cell, "K")
	if not boss.is_empty():
		put.call(boss.cell, "B")
	if story_cell.x >= 0:
		put.call(story_cell, "Q")
	put.call(stairs_cell, "S")
	put.call(start_cell, "P")
	return "\n".join(grid)


## Problems with the plan; empty means it is playable. Crates count as blocking (bots and A* path
## around them), so they must never seal off part of the floor.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var lay := layout()
	errors.append_array(lay.validate())
	if not errors.is_empty():
		return errors
	var blocked := {}
	for p in props:
		if SOLID_PROPS.has(p.kind):
			blocked[p.cell] = true
	for f in furniture:
		blocked[f.cell] = true
	var reach := _reachable(lay, start_cell, blocked)
	if not reach.has(stairs_cell):
		errors.append("stairs %s unreachable from start %s" % [stairs_cell, start_cell])
	for cell in lay.walkable_cells():
		if not blocked.has(cell) and not reach.has(cell):
			errors.append("cell %s sealed off by props" % cell)
			break
	var occupied := {}
	for pack in packs:
		for e: Dictionary in pack.enemies:
			if not reach.has(e.cell):
				errors.append("enemy %s at %s unreachable" % [e.kind, e.cell])
			occupied[e.cell] = true
	for p in props:
		if not lay.is_walkable(p.cell):
			errors.append("prop %s on non-floor %s" % [p.kind, p.cell])
		if occupied.has(p.cell) or p.cell == start_cell or p.cell == stairs_cell:
			errors.append("prop %s overlaps something at %s" % [p.kind, p.cell])
		occupied[p.cell] = true
	for f in furniture:
		if not lay.is_walkable(f.cell) or occupied.has(f.cell) or f.cell == start_cell or f.cell == stairs_cell \
				or f.cell == terminal_cell or f.cell == guild_cell or f.cell == story_cell or f.cell == npc_cell:
			errors.append("furniture %s overlaps something at %s" % [f.kind, f.cell])
		occupied[f.cell] = true
	if rooms.size() < 4:
		errors.append("only %d rooms" % rooms.size())
	if green_room >= 0:
		if not reach.has(terminal_cell):
			errors.append("green room terminal %s unreachable" % terminal_cell)
		for pack in packs:
			if int(pack.room) == green_room:
				errors.append("pack %d spawned inside the green room" % pack.id)
	if guild_room >= 0:
		if not reach.has(guild_cell):
			errors.append("guild coach %s unreachable" % guild_cell)
		for pack in packs:
			if int(pack.room) == guild_room:
				errors.append("pack %d spawned inside the guild hall" % pack.id)
	if story_cell.x >= 0 and (not reach.has(story_cell) or occupied.has(story_cell)):
		errors.append("story prop at %s unreachable or on top of something" % story_cell)
	if npc_cell.x >= 0 and (not reach.has(npc_cell) or occupied.has(npc_cell) or npc_cell == story_cell):
		errors.append("story character at %s unreachable or on top of something" % npc_cell)
	if not boss.is_empty() and not reach.has(boss.cell):
		errors.append("boss at %s unreachable" % boss.cell)
	for gate in boss_gates:
		for c: Vector2i in gate:
			if not lay.is_walkable(c) or blocked.has(c) or occupied.has(c) or boss_arena.has_point(c):
				errors.append("boss gate cell %s isn't a clear doorway" % c)
	if not boss_gates.is_empty() and boss_arena.has_point(start_cell):
		errors.append("start %s inside the boss arena" % start_cell)
	return errors


static func _reachable(lay: ArenaLayout, start: Vector2i, blocked: Dictionary) -> Dictionary:
	var seen := {start: true}
	var frontier: Array[Vector2i] = [start]
	while not frontier.is_empty():
		var c: Vector2i = frontier.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if lay.is_passable(n) and not blocked.has(n) and not seen.has(n):
				seen[n] = true
				frontier.append(n)
	return seen
