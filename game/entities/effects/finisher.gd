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
## The sponsor's billing above the title ("CHEF GRIMTOOTH PRESENTS"); empty without a contract.
var billing := ""
var billing_color := Color.WHITE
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
## Particle layers in the world (glow and plain) and which timed bursts have gone off.
var _glow: FxParticles
var _dust: FxParticles
var _fx_done := {}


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
	if get_parent():
		_glow = FxParticles.make(get_parent(), true, 3)
		_glow.auto_free = false
		_dust = FxParticles.make(get_parent(), false, 2)
		_dust.auto_free = false
	_fire_due()
	_spawn_fx()


func _exit_tree() -> void:
	for fx: FxParticles in [_glow, _dust]:
		if fx and is_instance_valid(fx):
			fx.auto_free = true


## Once per event: true the first time it's asked for at or after time t.
func _due(id: String, t: float) -> bool:
	if _t < t or _fx_done.has(id):
		return false
	_fx_done[id] = true
	return true


## The particle side of each style: real debris, dust, flame and sparks on the move's beats.
func _spawn_fx() -> void:
	if _glow == null:
		return
	var at := global_position
	match kind:
		&"slam":
			if _due("takeoff", 0.0):
				for i in 8:
					var out := Vector2.from_angle(_rng.randf() * TAU) * Vector2(1.0, 0.55)
					_dust.emit(at + out * 6.0, out * 40.0, 0.5, 4.0, 9.0, FxParticles.DUST, {"z": 1.0, "vz": 8.0, "gravity": -6.0, "drag": 3.0})
			if _due("impact", 0.42):
				# A ring of dust rolling out over the floor, chunks of floor thrown up, a ground shockwave.
				for i in 26:
					var a := TAU * float(i) / 26.0 + _rng.randf() * 0.2
					var out := Vector2.from_angle(a) * Vector2(1.0, 0.55)
					_dust.emit(at + out * 10.0, out * radius * _rng.randf_range(1.6, 2.4), _rng.randf_range(0.6, 0.9), 6.0, 14.0,
						FxParticles.DUST, {"z": 2.0, "vz": _rng.randf_range(6.0, 20.0), "gravity": -8.0, "drag": 3.2})
				for i in 22:
					var out := Vector2.from_angle(_rng.randf() * TAU) * Vector2(1.0, 0.55)
					var rock := Color(0.5, 0.42, 0.34).lerp(Color(0.3, 0.26, 0.22), _rng.randf())
					var rock_ramp: Array[Color] = [rock, rock, Color(rock, 0.0)]
					_dust.emit(at + out * 4.0, out * _rng.randf_range(40.0, 150.0), _rng.randf_range(0.7, 1.1), _rng.randf_range(2.0, 4.5), 2.0,
						rock_ramp, {"vz": _rng.randf_range(90.0, 190.0), "gravity": 420.0, "drag": 0.6,
						"shape": FxParticles.Shape.SQUARE, "spin": _rng.randf_range(-12.0, 12.0), "shadow": true})
				_glow.emit(at, Vector2.ZERO, 0.45, radius * 0.15, radius * 1.1, FxParticles.FLASH,
					{"shape": FxParticles.Shape.RING, "spin": 3.0})
			if _due("after", 0.7):
				for i in 12:
					var out := Vector2.from_angle(_rng.randf() * TAU) * Vector2(1.0, 0.55)
					_dust.emit(at + out * radius * 0.3, out * radius * 0.9, 0.6, 5.0, 11.0, FxParticles.DUST, {"z": 1.0, "drag": 3.0})
		&"arrow_rain":
			for i in _marks.size():
				if _due("arrow%d" % i, 0.4 + 0.045 * i):
					var p := at + _marks[i]
					for j in 4:
						var out := Vector2.from_angle(_rng.randf() * TAU) * Vector2(1.0, 0.55)
						_dust.emit(p + out * 2.0, out * 30.0, 0.4, 2.0, 5.0, FxParticles.DUST, {"z": 1.0, "drag": 3.0})
					for j in 2:
						var out := Vector2.from_angle(_rng.randf() * TAU) * Vector2(1.0, 0.55)
						var splinter: Array[Color] = [Color(0.75, 0.62, 0.42), Color(0.75, 0.62, 0.42, 0.0)]
						_dust.emit(p, out * 50.0, 0.45, 1.6, 1.0, splinter,
							{"vz": 60.0, "gravity": 300.0, "shape": FxParticles.Shape.SQUARE, "spin": 15.0})
		&"fireworks":
			if _due("spiral", 0.0):
				# The flame spiral: flames laid out along two turns, lit one after another.
				for i in 28:
					var f := float(i) / 28.0
					var a := TAU * 2.0 * f
					var r := 8.0 + radius * 0.8 * f
					var p := at + Vector2.from_angle(a) * Vector2(1.0, 0.6) * r
					_glow.emit(p, Vector2.from_angle(a + PI * 0.5) * 30.0, 0.35, 5.0, 2.0, FxParticles.FIRE,
						{"z": 4.0, "vz": 30.0, "gravity": -60.0, "drag": 2.0, "delay": f * 0.3})
			for i in _marks.size():
				var burst := 0.55 + 0.08 * i
				if _due("rocket%d" % i, burst - 0.25):
					# The rocket's spark trail on the way up.
					var p := at + _marks[i]
					for j in 10:
						_glow.emit(p, Vector2(_rng.randf_range(-6.0, 6.0), 0.0), 0.35, 1.6, 0.6, FxParticles.EMBER,
							{"z": 6.0 * j, "vz": -10.0, "gravity": 60.0, "delay": 0.025 * j})
				if _due("burst%d" % i, burst):
					var p := at + _marks[i]
					var color := SHOW_COLORS[i % SHOW_COLORS.size()]
					var ramp: Array[Color] = [Color(1, 1, 1, 1), color, Color(color.darkened(0.3), 0.0)]
					for j in 34:
						var dir := Vector2.from_angle(TAU * float(j) / 34.0 + _rng.randf() * 0.15)
						var spd := _rng.randf_range(55.0, 95.0)
						_glow.emit(p, Vector2(dir.x, 0.0) * spd, _rng.randf_range(0.7, 1.0), 2.2, 0.8, ramp,
							{"z": 60.0, "vz": -dir.y * spd, "gravity": 70.0, "drag": 1.6, "shape": FxParticles.Shape.STREAK})
					_glow.emit(p, Vector2.ZERO, 0.15, 6.0, 12.0, FxParticles.FLASH, {"z": 60.0})
		_:
			if _due("confetti", 0.0):
				for i in 70:
					var out := Vector2.from_angle(_rng.randf() * TAU) * Vector2(1.0, 0.6)
					var c := SHOW_COLORS[i % SHOW_COLORS.size()]
					var paper: Array[Color] = [c, c, Color(c, 0.0)]
					_dust.emit(at + out * 4.0, out * _rng.randf_range(30.0, radius * 1.3), _rng.randf_range(1.0, 1.5), 3.2, 3.0,
						paper, {"z": 8.0, "vz": _rng.randf_range(80.0, 170.0), "gravity": 160.0, "drag": 2.4,
						"shape": FxParticles.Shape.FLAKE, "spin": _rng.randf_range(-14.0, 14.0), "shadow": true})


func _physics_process(delta: float) -> void:
	_t += delta
	if source and is_instance_valid(source) and kind == &"slam" and _t < 0.42:
		position = source.global_position
	_fire_due()
	_spawn_fx()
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
		spec.status = _spec_base.status
		if kind == &"fireworks" and spec.damage_type == &"blast":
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
	if billing != "" and get_parent():
		get_parent().add_child.call_deferred(FloatingText.new().setup(global_position + Vector2(0, -58), billing, billing_color, 7, 1.6))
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
	# The spiral, bursts and sparks are particles; drawn here: each rocket's bright head as it climbs.
	for i in _marks.size():
		var burst := 0.55 + 0.08 * i
		if _t < burst - 0.25 or _t >= burst:
			continue
		var k := (_t - (burst - 0.25)) / 0.25
		var p := _marks[i] + Vector2(0, -60.0 * k)
		draw_line(p, p + Vector2(0, 7.0), Color(1, 0.75, 0.4, 0.7), 2.0)
		draw_circle(p, 1.8, Color(1, 1, 0.85))


func _draw_confetti() -> void:
	# The confetti is particles (FxParticles flakes); a quick ring marks the reach.
	var k := clampf(_t / 0.3, 0.0, 1.0)
	if k < 1.0:
		_ring(Vector2.ZERO, radius * k, Color(1.0, 0.6, 0.9, 0.6 * (1.0 - k)), 2.0)

func _ring(center: Vector2, r: float, color: Color, width: float) -> void:
	var points := PackedVector2Array()
	for i in 33:
		var a := TAU * float(i) / 32.0
		points.append((center + Vector2.from_angle(a) * r))
	draw_polyline(points, color, width)
