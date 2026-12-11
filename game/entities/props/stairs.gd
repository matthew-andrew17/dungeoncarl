class_name Stairs
extends Node2D
## The way to the next floor: a stairwell (a hatch down, or a flight of steps up), a ladder (down a
## hole, or up to a manhole) or a fire-exit door (style, from the biome's exit_styles). Up or down follows
## the sets' elevation (StoryBook.exit_goes_up): the sewers are under the office, so you climb out. A contestant standing on it presses Interact to end the floor, as long as
## the whole (living) cast is gathered nearby and nobody has a level-up left to spend. Deliberate input, so fights near the hatch never
## end a floor by accident. On the season's final floor it's the finale exit, sealed while the boss
## lives. Lives on the floor-decal layer, under actors.

const RADIUS := 26.0
const GATHER_RADIUS := 140.0
const NAG_COOLDOWN := 3.0

var depth: int = 1
var used := false
## The season finale exit (final floor): using it wins the run.
var final := false
## "stairs", "ladder" or "door" (looks and wording only).
var style := "stairs"
## The set's look and names for it (BiomeDefinition.EXIT_THEMES, THEMES): "office", "sewer", "manor", "crypt".
var theme := "office"
## The next floor is above this one (stairs rise, the ladder goes up to a manhole).
var up := false
## Doors: offset from the exit cell's centre to the wall edge behind it (the door is drawn there).
var wall_offset := Vector2.ZERO
## Doors: the upright leaf lives on the y-sorted world layer (the hatch layer draws under walls).
var _leaf: Node2D = null
## While this boss is alive the hatch is sealed.
var locked_by: Node = null
var _someone_on := false
var _t := 0.0
var _last_nag := -100.0
var _prompt: WorldPrompt


func setup(p_position: Vector2, p_depth: int) -> Stairs:
	position = p_position
	depth = p_depth
	return self


func _ready() -> void:
	add_to_group("stairs")
	_prompt = WorldPrompt.new()
	_prompt.position = Vector2(0, -14)
	add_child(_prompt)


## The door's upright leaf, for the y-sorted world layer (see floor_builder). Drawn by this exit.
func make_door_leaf() -> Node2D:
	_leaf = Node2D.new()
	_leaf.name = "ExitDoor"
	_leaf.position = position + wall_offset
	_leaf.draw.connect(_draw_door_leaf)
	return _leaf


func _exit_tree() -> void:
	if is_instance_valid(_leaf):
		_leaf.queue_free()


func _physics_process(delta: float) -> void:
	_t += delta
	if is_instance_valid(_leaf):
		_leaf.queue_redraw()
	if used:
		return
	_someone_on = false
	var alive := PlayerRegistry.get_alive_players()
	for p in alive:
		var pc := p as PlayerCharacter
		if pc and is_on_hatch(pc.global_position):
			_someone_on = true
			if pc.input.interact_pressed:
				_try_use(alive)
	queue_redraw()


func is_on_hatch(point: Vector2) -> bool:
	var d := point - global_position
	return Vector2(d.x, d.y * 2.0).length() <= RADIUS


func is_locked() -> bool:
	return is_instance_valid(locked_by) and locked_by.has_method("is_alive") and locked_by.is_alive()


func _try_use(alive: Array[Node2D]) -> void:
	if used:
		return
	if is_locked():
		if _t - _last_nag >= NAG_COOLDOWN:
			_last_nag = _t
			EventBus.announcer_line.emit("Exit sealed pending a meeting with management. Management is the large angry one.")
		return
	for p in alive:
		if p.global_position.distance_to(global_position) > GATHER_RADIUS:
			if _t - _last_nag >= NAG_COOLDOWN:
				_last_nag = _t
				EventBus.announcer_line.emit("Stairwell access denied: all living contestants must be present. Count harder.")
			return
	# Level-ups are spent before the floor ends (playtest 2026-12-07): the picker opens for whoever owes one.
	var owing: PlayerCharacter = null if final else level_up_owed()
	if owing:
		if _t - _last_nag >= NAG_COOLDOWN:
			_last_nag = _t
			EventBus.announcer_line.emit("Descent denied: P%d has an unspent level-up. Management doesn't send unopened paperwork downstairs. Pick something." % (owing.player_index + 1))
		EventBus.level_up_requested.emit(owing)
		return
	used = true
	EventBus.stairs_used.emit(depth)


## The first living human contestant with a level-up (card pick or attribute points) still banked;
## null when everyone has spent theirs. Bots spend their own as they level.
static func level_up_owed() -> PlayerCharacter:
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc and pc.input.source != PlayerInput.Source.BOT and pc.build.has_level_up():
			return pc
	return null


const STYLES := BiomeDefinition.EXIT_STYLES
const VERBS := {"stairs": "DESCEND", "ladder": "CLIMB DOWN", "door": "EXIT"}
const VERBS_UP := {"stairs": "ASCEND", "ladder": "CLIMB UP", "door": "EXIT"}
## Per exit theme: the signpost names (down / up, by style) and the palette the exit is drawn in.
const THEMES := {
	"office": {
		"down": {"stairs": "STAIRS (DOWN, OBVIOUSLY)", "ladder": "LADDER (DOWN, CAREFULLY)", "door": "FIRE EXIT (STAFF ONLY)"},
		"up": {"stairs": "STAIRS (UP, FOR ONCE)", "ladder": "LADDER (UP, TOWARD MANAGEMENT)", "door": "FIRE EXIT (STAFF ONLY)"},
		"frame": Color("2b2f36"), "tread": Color("8a7a6a"), "riser": Color("4a423b"), "side": Color("2e2a27"),
		"nose": Color("b8a68f"), "rail": Color("a08a5c"),
	},
	"sewer": {
		"down": {"stairs": "STORM DRAIN STEPS (DOWN, WADE)", "ladder": "MANHOLE (DOWN, HOLD YOUR BREATH)", "door": "SLUICE HATCH (AUTHORISED SLUDGE ONLY)"},
		"up": {"stairs": "MAINTENANCE STEPS (UP, TOWARD AIR)", "ladder": "MANHOLE (UP, TOWARD DAYLIGHT)", "door": "SLUICE HATCH (AUTHORISED SLUDGE ONLY)"},
		"frame": Color("2c3830"), "tread": Color("5f6b5c"), "riser": Color("3a443a"), "side": Color("232a24"),
		"nose": Color("7f8c78"), "rail": Color("8a5a3a"),
	},
	"manor": {
		"down": {"stairs": "CELLAR STEPS (DOWN, MIND THE DAMP)", "ladder": "WINE CELLAR LADDER (DOWN)", "door": "SERVANTS' DOOR (NOT FOR FAMILY)"},
		"up": {"stairs": "BACK STAIRS (UP, SERVANTS' USE)", "ladder": "ATTIC LADDER (UP, PAST THE PORTRAITS)", "door": "SERVANTS' DOOR (NOT FOR FAMILY)"},
		"frame": Color("3b2a1e"), "tread": Color("7a2230"), "riser": Color("4a2a1a"), "side": Color("2a1a10"),
		"nose": Color("c9a24a"), "rail": Color("8a5a32"),
	},
	"crypt": {
		"down": {"stairs": "CRYPT STEPS (DOWN, NATURALLY)", "ladder": "BONE LADDER (DOWN, DON'T ASK WHOSE)", "door": "SEPULCHRE DOOR (OCCUPIED)"},
		"up": {"stairs": "CRYPT STEPS (UP, AGAINST TRADITION)", "ladder": "GRAVE SHAFT (UP, TOWARD THE LIVING)", "door": "SEPULCHRE DOOR (OCCUPIED)"},
		"frame": Color("46423b"), "tread": Color("7d776c"), "riser": Color("504b43"), "side": Color("2f2c27"),
		"nose": Color("a49d8e"), "rail": Color("d8cfb8"),
	},
}


func _pal(key: String) -> Color:
	return (THEMES.get(theme, THEMES.office) as Dictionary)[key]


## The signpost name for this exit (theme, style, up or down).
func exit_name() -> String:
	var names: Dictionary = (THEMES.get(theme, THEMES.office) as Dictionary)["up" if up else "down"]
	return String(names.get(style, names.stairs))


func _draw() -> void:
	var outer := PackedVector2Array([Vector2(0, -9), Vector2(18, 0), Vector2(0, 9), Vector2(-18, 0)])
	var pulse := 0.6 + 0.4 * sin(_t * 4.0)
	var locked := is_locked()
	var col := Color(1.0, 0.35, 0.3) if locked else (Color(1.0, 0.85, 0.3) if final else Color(0.3, 1.0, 0.6))
	match style:
		"ladder": draw_colored_polygon(outer, _pal("frame")) if up else _draw_ladder(outer)
		"door": _draw_door(outer, col, pulse)
		_: draw_colored_polygon(outer, _pal("frame")) if up else _draw_hatch(outer)
	if up and style != "door" and not is_instance_valid(_leaf):
		_paint_up(self)
	draw_polyline(outer + PackedVector2Array([outer[0]]), Color(col, pulse), 1.0)
	if locked:
		_prompt.text = "SEALED: DEFEAT THE MANAGEMENT"
	elif final:
		_prompt.text = "[%s] FINALE EXIT" % Keybinds.short_label(&"interact") if _someone_on else "EXIT (SEASON FINALE)"
	elif _someone_on and not final and level_up_owed():
		_prompt.text = "[%s] LEVEL UP FIRST" % Keybinds.short_label(&"level_up")
	else:
		var verbs := VERBS_UP if up else VERBS
		_prompt.text = "[%s] %s" % [Keybinds.short_label(&"interact"), verbs.get(style, "DESCEND")] if _someone_on else exit_name()
	_prompt.color = Color(col, 1.0 if _someone_on else pulse)


func _draw_hatch(outer: PackedVector2Array) -> void:
	var inner := PackedVector2Array([Vector2(0, -6), Vector2(12, 0), Vector2(0, 6), Vector2(-12, 0)])
	draw_colored_polygon(outer, _pal("frame"))
	if theme == "manor":
		# The cellar trapdoor's lid, swung open and lying back on the boards.
		draw_colored_polygon(PackedVector2Array([Vector2(-12, 0), Vector2(0, -6), Vector2(-4, -14), Vector2(-16, -8)]), Color("5a3a22"))
		draw_line(Vector2(-6, -3), Vector2(-10, -11), Color("3b2a1e"), 1.0)
		draw_circle(Vector2(-11, -9), 1.0, _pal("nose"))
	draw_colored_polygon(inner, Color("07060a"))
	for i in 3:
		var y := -3.0 + i * 2.5
		var half := 8.0 - absf(y) * 1.4
		draw_line(Vector2(-half, y), Vector2(half, y), _pal("tread").darkened(0.15) if theme != "office" else Color("6b5d52"), 1.0)
	if theme == "crypt":
		_draw_skull(self, Vector2(10, -5), 1.0)
	elif theme == "sewer":
		# A grate lid propped against the rim.
		for x: float in [-14.0, -11.0, -8.0]:
			draw_line(Vector2(x, -2), Vector2(x + 3, -8), _pal("rail"), 1.0)


## A flight of steps rising out of the floor toward the back, lit from the landing above.
func _draw_steps_up(c: CanvasItem) -> void:
	var light := 0.6 + 0.4 * sin(_t * 3.0)
	const STEPS := 5
	var width := Vector2(14, 7)
	var depth := Vector2(5, -2.5)
	var rise := Vector2(0, -5)
	var start := Vector2(-9, 1)
	# A shaft of light falling onto the flight from the landing above.
	var top := start + (depth + rise) * STEPS
	c.draw_colored_polygon(PackedVector2Array([top + Vector2(-2, -24), top + width + Vector2(2, -24), start + width + Vector2(2, 4), start + Vector2(-2, 4)]),
		Color(1.0, 0.95, 0.75, 0.12 * light))
	# Back to front, so nearer steps overlap the ones behind: a lit tread on a darker riser, the end face darkest.
	for i in range(STEPS - 1, -1, -1):
		var b := start + (depth + rise) * i
		var tread := PackedVector2Array([b + rise, b + width + rise, b + width + depth + rise, b + depth + rise])
		var riser := PackedVector2Array([b, b + width, b + width + rise, b + rise])
		var side := PackedVector2Array([b + width, b + width + depth, b + width + depth + rise, b + width + rise])
		c.draw_colored_polygon(side, _pal("side"))
		c.draw_colored_polygon(riser, _pal("riser").lightened(0.05 * i))
		c.draw_colored_polygon(tread, _pal("tread").lightened(0.05 * i))
		if theme == "manor":
			# A carpet runner up the middle, the bare oak showing at both ends of each tread.
			for edge: float in [0.0, 1.0]:
				var e := b + rise + width * edge
				c.draw_line(e, e + depth, Color("6e4a2c"), 2.0)
		c.draw_line(b + rise, b + width + rise, _pal("nose").lightened(0.04 * i), 1.0)
	var rail := _pal("rail")
	var lo := start + width + Vector2(0, -12)
	var hi := top + width + Vector2(0, -12)
	if theme == "crypt":
		# No handrail in a crypt: a skull on the bottom step keeps count instead.
		_draw_skull(c, start + width + Vector2(-2, -3), 1.0)
		return
	# The handrail along the open side, with posts at the bottom and the top (balusters in the manor).
	c.draw_line(lo, hi, rail, 1.0)
	c.draw_line(lo, start + width, rail, 1.0)
	c.draw_line(hi, top + width, rail, 1.0)
	if theme == "manor":
		for i in range(1, STEPS):
			var b := start + width + (depth + rise) * i
			c.draw_line(b, lo.lerp(hi, float(i) / STEPS), rail.darkened(0.2), 1.0)


## A ladder bolted upright, climbing to a manhole of daylight overhead.
func _draw_ladder_up(c: CanvasItem) -> void:
	var light := 0.6 + 0.4 * sin(_t * 3.0)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-7, -46), Vector2(7, -46), Vector2(12, 3), Vector2(-12, 3)]),
		Color(1.0, 0.97, 0.8, 0.12 * light))
	# The manhole: a bright ring of sky above.
	var hole := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		hole.append(Vector2(cos(a) * 9.0, -48.0 + sin(a) * 3.5))
	c.draw_colored_polygon(hole, Color(0.95, 0.92, 0.78, 0.85))
	c.draw_polyline(hole + PackedVector2Array([hole[0]]), _pal("frame").lightened(0.25), 1.5)
	var rail := _pal("rail")
	for x: float in [-4.0, 4.0]:
		c.draw_line(Vector2(x, 3), Vector2(x, -46), rail, 1.0)
	for y in range(0, 46, 6):
		c.draw_line(Vector2(-4, -float(y)), Vector2(4, -float(y)), rail.darkened(0.2), 1.0)
	if theme == "crypt":
		_draw_skull(c, Vector2(0, -50), 1.0)


## A round hole with a ladder's rails poking up out of it.
func _draw_ladder(outer: PackedVector2Array) -> void:
	draw_colored_polygon(outer, _pal("frame"))
	var hole := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		hole.append(Vector2(cos(a) * 11.0, sin(a) * 5.5))
	draw_colored_polygon(hole, Color("07060a"))
	if theme == "sewer":
		# The manhole cover, slid aside.
		var lid := PackedVector2Array()
		for i in 16:
			var a := TAU * i / 16.0
			lid.append(Vector2(-13 + cos(a) * 7.0, -4 + sin(a) * 3.5))
		draw_colored_polygon(lid, Color("4a5048"))
		draw_line(Vector2(-17, -4), Vector2(-9, -4), Color("2c3830"), 1.0)
	var rail := _pal("rail")
	for x: float in [-4.0, 4.0]:
		draw_line(Vector2(x, 4), Vector2(x, -9), rail, 1.0)
	for y: float in [2.0, -2.0, -6.0]:
		draw_line(Vector2(-4, y), Vector2(4, y), rail.darkened(0.2), 1.0)


## A mat on the floor; the door itself is the leaf (or drawn here when there's no leaf, e.g. tests).
func _draw_door(outer: PackedVector2Array, _col: Color, _pulse: float) -> void:
	draw_colored_polygon(outer, Color("3a3430"))
	if not is_instance_valid(_leaf):
		_paint_door(self, wall_offset)


func _draw_door_leaf() -> void:
	if style == "door":
		_paint_door(_leaf, Vector2.ZERO)
	else:
		_paint_up(_leaf)


## Whether this exit needs an upright piece on the y-sorted world layer (make_door_leaf): a door set in
## a wall, or a way up (steps or a ladder stand up out of the floor, so walls and actors must overlap them
## properly).
func needs_leaf() -> bool:
	return (style == "door" and wall_offset != Vector2.ZERO) or (up and style != "door")


func _paint_up(c: CanvasItem) -> void:
	if style == "ladder":
		_draw_ladder_up(c)
	else:
		_draw_steps_up(c)


## An upright fire door with a glowing EXIT sign above it, set into the wall behind the exit cell.
func _paint_door(c: CanvasItem, at: Vector2) -> void:
	var pulse := 0.6 + 0.4 * sin(_t * 4.0)
	var col := Color(1.0, 0.35, 0.3) if is_locked() else (Color(1.0, 0.85, 0.3) if final else Color(0.3, 1.0, 0.6))
	# Skewed to lie along the wall face (iso walls slope half a pixel per pixel).
	var slope := 0.0 if wall_offset == Vector2.ZERO else (0.5 if wall_offset.x > 0.0 else -0.5)
	c.draw_set_transform_matrix(Transform2D(Vector2(1, slope), Vector2(0, 1), at))
	if theme != "office":
		_paint_themed_door(c, col, pulse)
		c.draw_set_transform(Vector2.ZERO)
		return
	var frame := Rect2(-8, -24, 16, 26)
	c.draw_rect(frame, Color("4a4f58"))
	c.draw_rect(Rect2(frame.position + Vector2(2, 2), frame.size - Vector2(4, 2)), Color("1c1a1f") if not _someone_on else Color("0a090c"))
	c.draw_line(Vector2(3, -11), Vector2(5, -11), Color("c9b26a"), 1.0)
	c.draw_rect(Rect2(-6, -30, 12, 5), Color(0.1, 0.12, 0.1))
	c.draw_string(ThemeDB.fallback_font, Vector2(-5.5, -26), "EXIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 4, Color(col, pulse))
	c.draw_set_transform(Vector2.ZERO)


## The door in the set's own style, in wall space (see _paint_door). The pulsing light (col) is the
## exit cue: a candle sconce in the manor, a carved glow in the crypt, a warning lamp in the sewer.
func _paint_themed_door(c: CanvasItem, col: Color, pulse: float) -> void:
	var dark := Color("0a090c") if _someone_on else Color("1c1a1f")
	match theme:
		"manor":
			c.draw_rect(Rect2(-9, -26, 18, 28), _pal("frame"))
			c.draw_rect(Rect2(-7, -24, 14, 26), Color("0a090c") if _someone_on else Color("5a3a22"))
			if not _someone_on:
				c.draw_rect(Rect2(-5, -22, 10, 9), Color("6e4a2c"))
				c.draw_rect(Rect2(-5, -11, 10, 11), Color("6e4a2c"))
				c.draw_circle(Vector2(4, -11), 1.0, _pal("nose"))
			# The sconce beside the frame.
			c.draw_line(Vector2(11, -16), Vector2(11, -22), _pal("nose"), 1.0)
			c.draw_circle(Vector2(11, -24), 1.5, Color(col, pulse))
		"crypt":
			var arch := PackedVector2Array([Vector2(-9, 2), Vector2(-9, -20), Vector2(-5, -27), Vector2(5, -27), Vector2(9, -20), Vector2(9, 2)])
			c.draw_colored_polygon(arch, _pal("frame").lightened(0.15))
			c.draw_colored_polygon(PackedVector2Array([Vector2(-6, 2), Vector2(-6, -19), Vector2(-3, -24), Vector2(3, -24), Vector2(6, -19), Vector2(6, 2)]), dark)
			c.draw_line(Vector2(-5, -1), Vector2(5, -1), Color(col, pulse), 1.0)
			_draw_skull(c, Vector2(0, -30), 1.0)
		_:
			c.draw_rect(Rect2(-8, -22, 16, 24), _pal("frame").lightened(0.1))
			c.draw_rect(Rect2(-6, -20, 12, 22), dark if _someone_on else Color("4a5048"))
			for p: Vector2 in [Vector2(-5, -19), Vector2(5, -19), Vector2(-5, 0), Vector2(5, 0)]:
				c.draw_rect(Rect2(p, Vector2.ONE), _pal("rail"))
			c.draw_line(Vector2(-4, -9), Vector2(4, -9), _pal("rail"), 1.0)
			c.draw_circle(Vector2(0, -26), 2.0, Color(col, pulse))


## A small skull: the crypt exits' signpost.
func _draw_skull(c: CanvasItem, at: Vector2, size: float) -> void:
	var bone := Color("d8cfb8")
	c.draw_circle(at, 3.0 * size, bone)
	c.draw_rect(Rect2(at + Vector2(-2, 1.5) * size, Vector2(4, 2.5) * size), bone)
	for x: float in [-1.2, 1.2]:
		c.draw_circle(at + Vector2(x, -0.2) * size, 0.9 * size, Color("1a1714"))
