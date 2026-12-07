class_name Finisher
extends Node2D
## A contestant's finisher (full hype): a short choreographed move whose style comes from the class
## (ClassDefinition.finisher). It schedules its hits (Explosions) on a timeline and draws the
## flourishes around them; the contestant stands still, shielded, while it plays (PlayerCharacter
## reads lift() for the jump). The total damage of every style is about one finisher_damage() on
## anything caught in the middle, so styles differ in shape and look, not in strength.
##   slam      (Fighter) leap, crash down: a big shockwave, cracks, an aftershock.
##   arrow_rain (Hunter) a volley shot skyward lands on the nearest enemies, then the rest of the ring.
##   fireworks (Pyromancer) a spiral of flame, a ring of fire, then fireworks over the crowd.
##   confetti  (unclassed) the classic nova in a burst of confetti.

const KINDS := ClassDefinition.FINISHERS
const DURATION := {&"confetti": 0.7, &"slam": 1.0, &"arrow_rain": 1.15, &"fireworks": 1.2}
## Seconds the contestant is locked and shielded.
const LOCK := {&"confetti": 0.25, &"slam": 0.6, &"arrow_rain": 0.45, &"fireworks": 0.5}
## Height of the letterbox bars (base pixels).
const LETTERBOX := 22.0
const SHOW_COLORS: Array[Color] = [Color(1.0, 0.4, 0.85), Color(1.0, 0.85, 0.3), Color(0.4, 0.9, 1.0), Color(0.6, 1.0, 0.5)]

var kind: StringName = &"confetti"
## The move's name, shown in the letterbox ("MAIN EVENT SLAM").
var title := ""
var title_color := Color(1.0, 0.5, 0.9)
var radius := 120.0
var damage := 30.0
var source: Node2D
var _spec_base: DamageSpec
var _t := 0.0
## {t, pos (relative), radius, mult, color, fired}
var _hits: Array = []
## Points the arrows / fireworks land on (relative), for the flourishes.
var _marks: Array[Vector2] = []
var _rng := RandomNumberGenerator.new()


## spec carries the crit stats and source; its amount is scaled per hit. targets are enemy positions
## (world) inside the radius, nearest first; seed keeps the scatter deterministic.
func setup(p_kind: StringName, at: Vector2, p_radius: float, spec: DamageSpec, targets: Array[Vector2], seed_value: int) -> Finisher:
	kind = p_kind if KINDS.has(p_kind) else &"confetti"
	position = at
	radius = p_radius
	_spec_base = spec
	damage = spec.amount
	source = spec.source as Node2D
	_rng.seed = seed_value
	_plan(targets)
	return self


static func duration_of(p_kind: StringName) -> float:
	return float(DURATION.get(p_kind, 0.7))


static func lock_of(p_kind: StringName) -> float:
	return float(LOCK.get(p_kind, 0.25))


## The timeline (pure: unit tested through hits()).
func _plan(targets: Array[Vector2]) -> void:
	_hits.clear()
	_marks.clear()
	match kind:
		&"slam":
			_hit(0.42, Vector2.ZERO, radius, 1.0, Color(1.0, 0.75, 0.35))
			_hit(0.7, Vector2.ZERO, radius * 0.65, 0.3, Color(1.0, 0.6, 0.3))
		&"arrow_rain":
			var count := 14
			for i in count:
				var p: Vector2
				if i < targets.size() * 2:
					# Every enemy in range gets two arrows (nearest first), the rest scatter.
					p = targets[i % targets.size()] - position + Vector2(_rng.randf_range(-4.0, 4.0), _rng.randf_range(-4.0, 4.0))
				else:
					var a := _rng.randf() * TAU
					p = Vector2.from_angle(a) * radius * sqrt(_rng.randf_range(0.05, 1.0))
				p = p.limit_length(radius)
				_marks.append(p)
				_hit(0.4 + 0.045 * i, p, 30.0, 0.45, Color(0.95, 0.9, 0.7))
		&"fireworks":
			_hit(0.3, Vector2.ZERO, radius * 0.9, 0.7, Color(1.0, 0.45, 0.1))
			for i in 6:
				var p: Vector2
				if i < targets.size():
					p = targets[i] - position
				else:
					p = Vector2.from_angle(TAU * float(i) / 6.0 + _rng.randf() * 0.5) * radius * _rng.randf_range(0.45, 0.85)
				p = p.limit_length(radius)
				_marks.append(p)
				_hit(0.55 + 0.08 * i, p, 40.0, 0.3, SHOW_COLORS[i % SHOW_COLORS.size()])
		_:
			_hit(0.0, Vector2.ZERO, radius, 1.0, Color(1.0, 0.4, 0.85))
			for i in 24:
				_marks.append(Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(20.0, radius))


func _hit(t: float, p: Vector2, r: float, mult: float, color: Color) -> void:
	_hits.append({"t": t, "pos": p, "radius": r, "mult": mult, "color": color, "fired": false})


## The planned hits: [{t, pos, radius, mult}], for tests and the bot.
func hits() -> Array:
	return _hits


## How high the contestant is off the ground (slam), in pixels.
func lift() -> float:
	if kind != &"slam":
		return 0.0
	if _t < 0.3:
		return sin(_t / 0.3 * PI * 0.5) * 30.0
	if _t < 0.42:
		return lerpf(30.0, 0.0, (_t - 0.3) / 0.12)
	return 0.0


func _ready() -> void:
	z_index = 2
	_letterbox()
	_fire_due()


func _physics_process(delta: float) -> void:
	_t += delta
	if source and is_instance_valid(source) and kind == &"slam" and _t < 0.42:
		position = source.global_position
	_fire_due()
	queue_redraw()
	if _t >= duration_of(kind):
		queue_free()


func _fire_due() -> void:
	for h: Dictionary in _hits:
		if h.fired or _t < float(h.t):
			continue
		h.fired = true
		var spec := DamageSpec.new(damage * float(h.mult), _spec_base.knockback * (1.0 if float(h.mult) >= 0.7 else 0.35))
		spec.damage_type = _spec_base.damage_type
		spec.crit_chance = _spec_base.crit_chance
		spec.crit_multiplier = _spec_base.crit_multiplier
		spec.hitstop = _spec_base.hitstop if float(h.mult) >= 0.7 else 0.0
		spec.shake = _spec_base.shake * float(h.mult)
		spec.source = _spec_base.source
		if kind == &"fireworks":
			spec.damage_type = &"fire"
		var parent := get_parent()
		if parent:
			var blast := Explosion.new().setup(Faction.PLAYER, global_position + Vector2(h.pos), float(h.radius), spec, h.color, 0.0)
			# The big blasts centred on the contestant are rings, so the hero of the moment stays in view.
			blast.ring_only = float(h.radius) >= radius * 0.5
			parent.add_child(blast)
		if float(h.mult) >= 0.7:
			GameFeel.hitstop(0.1)
			GameFeel.shake(10.0, 0.4)
		elif kind != &"arrow_rain":
			GameFeel.shake(4.0, 0.15)


## Broadcast letterbox bars slide in for the move (under the HUD), and its name pops over the contestant.
func _letterbox() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	var bars: Array[ColorRect] = []
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color(0, 0, 0, 0.85)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.custom_minimum_size.y = LETTERBOX
		bar.offset_top = -LETTERBOX if top else 0.0
		bar.offset_bottom = 0.0 if top else LETTERBOX
		layer.add_child(bar)
		bars.append(bar)
	if title != "" and get_parent():
		get_parent().add_child.call_deferred(FloatingText.new().setup(global_position + Vector2(0, -44), title, title_color, 11, 1.6))
	var total := duration_of(kind)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(bars[0], "offset_top", 0.0, 0.12)
	tween.tween_property(bars[0], "offset_bottom", LETTERBOX, 0.12)
	tween.tween_property(bars[1], "offset_top", -LETTERBOX, 0.12)
	tween.tween_property(bars[1], "offset_bottom", 0.0, 0.12)
	tween.chain().tween_interval(maxf(0.1, total - 0.3))
	tween.chain().tween_property(bars[0], "offset_top", -LETTERBOX, 0.15)
	tween.parallel().tween_property(bars[0], "offset_bottom", 0.0, 0.15)
	tween.parallel().tween_property(bars[1], "offset_top", 0.0, 0.15)
	tween.parallel().tween_property(bars[1], "offset_bottom", LETTERBOX, 0.15)


# --- Drawing -----------------------------------------------------------------------------------

func _draw() -> void:
	match kind:
		&"slam":
			_draw_slam()
		&"arrow_rain":
			_draw_arrows()
		&"fireworks":
			_draw_fireworks()
		_:
			_draw_confetti()


func _draw_slam() -> void:
	if _t < 0.42:
		# Wind-up: dust kicked up at the take-off spot and a target ring closing in.
		var k := _t / 0.42
		_ring(Vector2.ZERO, radius * (1.0 - 0.6 * k), Color(1.0, 0.8, 0.4, 0.25 + 0.35 * k), 1.5)
		return
	var k := clampf((_t - 0.42) / 0.55, 0.0, 1.0)
	for i in 3:
		var kk := clampf(k * 1.4 - i * 0.2, 0.0, 1.0)
		if kk > 0.0 and kk < 1.0:
			_ring(Vector2.ZERO, radius * kk * (1.0 + i * 0.15), Color(1.0, 0.85 - i * 0.15, 0.5, 1.0 - kk), 3.0 - i)
	# Cracks radiating out of the impact, fading.
	var crack := Color(0.15, 0.1, 0.08, 0.85 * (1.0 - k))
	for i in 9:
		var a := TAU * float(i) / 9.0 + 0.3
		var p := Vector2.ZERO
		var length := radius * (0.35 + 0.25 * float((i * 7) % 5) / 4.0) * minf(1.0, k * 4.0)
		for s in 4:
			var q := p + Vector2.from_angle(a + (0.35 if s % 2 == 0 else -0.35)) * length / 4.0
			draw_line((p), (q), crack, 2.0)
			p = q
	# Debris thrown up and falling back.
	for i in 14:
		var a := TAU * float(i) / 14.0
		var d := radius * 0.5 * k * (0.6 + 0.4 * float(i % 3) / 2.0)
		var up := sin(k * PI) * (18.0 + float(i % 4) * 6.0)
		draw_rect(Rect2((Vector2.from_angle(a) * d) - Vector2(1.5, 1.5 + up), Vector2(3, 3)), Color(0.55, 0.45, 0.35, 1.0 - k))


func _draw_arrows() -> void:
	# Shots fired skyward from the bow.
	if _t < 0.35:
		for i in 7:
			var x := -12.0 + i * 4.0
			var h := (_t / 0.35) * 160.0 + i * 6.0
			draw_line(Vector2(x * 0.3, -14.0 - h), Vector2(x * 0.3, -6.0 - h), Color(1, 1, 1, 0.9), 1.0)
	for i in _marks.size():
		var land := 0.4 + 0.045 * i
		var p := (_marks[i])
		if _t < land:
			# Telegraph: a shrinking target on the ground, then the arrow coming down.
			var k := clampf((_t - (land - 0.4)) / 0.4, 0.0, 1.0)
			if k > 0.0:
				draw_arc(p, 10.0 - 6.0 * k, 0.0, TAU, 12, Color(1.0, 0.9, 0.6, 0.6 * k), 1.0)
				var top := p + Vector2(-8.0, -90.0) * (1.0 - k)
				draw_line(top, top + Vector2(2.0, 12.0), Color(0.9, 0.85, 0.75), 1.5)
		else:
			# Stuck in the floor for a moment.
			var fade := 1.0 - clampf((_t - land) / 0.5, 0.0, 1.0)
			draw_line(p, p + Vector2(-2.0, -8.0), Color(0.75, 0.6, 0.4, fade), 1.5)
			draw_line(p + Vector2(-2.0, -8.0), p + Vector2(-3.0, -10.0), Color(1, 1, 1, fade), 2.0)


func _draw_fireworks() -> void:
	if _t < 0.32:
		# A spiral of flame wound around the contestant.
		var k := _t / 0.32
		for i in 18:
			var a := TAU * 2.0 * float(i) / 18.0 + k * 6.0
			var r := 8.0 + radius * 0.8 * k * float(i) / 18.0
			draw_circle((Vector2.from_angle(a) * r) + Vector2(0, -6), 3.0, Color(1.0, 0.5 + 0.03 * i, 0.1, 0.8))
	for i in _marks.size():
		var burst := 0.55 + 0.08 * i
		if _t < burst - 0.25:
			continue
		var p := (_marks[i])
		var color := SHOW_COLORS[i % SHOW_COLORS.size()]
		if _t < burst:
			# The rocket climbing to its burst point.
			var k := (_t - (burst - 0.25)) / 0.25
			draw_line(p + Vector2(0, -60.0 * k), p + Vector2(0, -60.0 * k + 8.0), Color(1, 0.9, 0.6, 0.9), 2.0)
		else:
			var k := clampf((_t - burst) / 0.45, 0.0, 1.0)
			var c := p + Vector2(0, -60.0 + 20.0 * k)
			for s in 12:
				var dir := Vector2.from_angle(TAU * float(s) / 12.0)
				draw_line(c + dir * 20.0 * k, c + dir * (20.0 * k + 6.0), Color(color, 1.0 - k), 2.0)
			draw_circle(c, 4.0 * (1.0 - k), Color(1, 1, 1, 1.0 - k))


func _draw_confetti() -> void:
	var k := clampf(_t / duration_of(kind), 0.0, 1.0)
	for i in _marks.size():
		var color := SHOW_COLORS[i % SHOW_COLORS.size()]
		var p := (_marks[i] * (0.3 + 0.7 * k)) + Vector2(0, -30.0 * sin(k * PI) - 4.0)
		var spin := float(i) + k * 12.0
		var size := Vector2(3, 1.5) if int(spin) % 2 == 0 else Vector2(1.5, 3)
		draw_rect(Rect2(p, size), Color(color, 1.0 - k * 0.8))


func _ring(center: Vector2, r: float, color: Color, width: float) -> void:
	var points := PackedVector2Array()
	for i in 33:
		var a := TAU * float(i) / 32.0
		points.append((center + Vector2.from_angle(a) * r))
	draw_polyline(points, color, width)
