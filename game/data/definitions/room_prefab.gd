class_name RoomPrefab
extends Resource
## A handcrafted room stamped into generated floors. Authored as ASCII rows.
##
## Terrain: '.' floor, '#' wall, 'O' pillar, '~' pit (sludge).
## Markers (all stand on floor): 'P' player start, 'S' stairs, 'e' enemy pack anchor,
## 'b' breakable crate, 'c' loot chest, 't' trap.
## Rule (checked by tests): the outer ring is floor, so corridors can enter from any side.

const TERRAIN := ".#O~"
const MARKERS := "PSebct"

@export var id: StringName = &""
@export var display_name: String = ""
## Roles this room can fill: "start", "stairs", "vault", "combat".
@export var tags: PackedStringArray = []
@export var rows: PackedStringArray = []
@export var weight: float = 1.0
@export var min_depth: int = 1


func size() -> Vector2i:
	return Vector2i(rows[0].length() if not rows.is_empty() else 0, rows.size())


func has_tag(tag: String) -> bool:
	return tags.has(tag)


## Rows after an optional transpose and mirroring (rooms read fine in any orientation in iso).
func transformed_rows(transpose: bool, flip_x: bool, flip_y: bool) -> PackedStringArray:
	var src := rows
	if transpose:
		src = PackedStringArray()
		for x in size().x:
			var line := ""
			for y in rows.size():
				line += rows[y][x]
			src.append(line)
	var out := PackedStringArray()
	for y in src.size():
		var line: String = src[src.size() - 1 - y] if flip_y else src[y]
		out.append(line.reverse() if flip_x else line)
	return out


## Returns a list of authoring problems; empty means valid.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if rows.is_empty():
		errors.append("%s: no rows" % id)
		return errors
	var s := size()
	for y in rows.size():
		if rows[y].length() != s.x:
			errors.append("%s: row %d has length %d, expected %d" % [id, y, rows[y].length(), s.x])
			return errors
		for x in s.x:
			var ch := rows[y][x]
			if not (TERRAIN.contains(ch) or MARKERS.contains(ch)):
				errors.append("%s: illegal char '%s' at %d,%d" % [id, ch, x, y])
			var ring := x == 0 or y == 0 or x == s.x - 1 or y == s.y - 1
			if ring and ch != "." and not MARKERS.contains(ch):
				errors.append("%s: outer ring must be floor at %d,%d" % [id, x, y])
	if count("P") != (1 if has_tag("start") else 0):
		errors.append("%s: exactly one 'P' in start rooms, none elsewhere" % id)
	if count("S") != (1 if has_tag("stairs") else 0):
		errors.append("%s: exactly one 'S' in stairs rooms, none elsewhere" % id)
	if has_tag("vault") != (count("c") > 0):
		errors.append("%s: chests 'c' belong in vaults, and vaults need one" % id)
	if tags.size() != 1:
		errors.append("%s: give each prefab exactly one role tag" % id)
	if errors.is_empty():
		var layout_rows := PackedStringArray()
		for row in rows:
			layout_rows.append(_as_layout_row(row))
		var layout := ArenaLayout.new(layout_rows)
		var first := layout.walkable_cells()[0] if not layout.walkable_cells().is_empty() else Vector2i(-1, -1)
		var reach := layout.reachable_from(first)
		if reach.size() != layout.walkable_cells().size():
			errors.append("%s: floor is not fully connected" % id)
	return errors


func count(ch: String) -> int:
	var n := 0
	for row in rows:
		n += row.count(ch)
	return n


## Markers become floor for walkability checks.
static func _as_layout_row(row: String) -> String:
	var out := ""
	for ch in row:
		out += "." if MARKERS.contains(ch) else ch
	return out
