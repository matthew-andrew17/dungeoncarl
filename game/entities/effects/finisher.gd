class_name Finisher
extends Node2D
## A contestant's finisher (full hype): a short choreographed move whose style belongs to the sponsor
## whose finisher contract is live (PatronDefinition.finisher_kind; no sponsor, no finisher). It
## schedules its hits (Explosions) on a timeline and draws the
## flourishes around them; the contestant stands still, shielded, while it plays (PlayerCharacter
## reads lift() for the jump). The total damage of every style is about one finisher_damage() on
## anything caught in the middle, so styles differ in shape and look, not in strength.
##   flambe    (Chef Grimtooth) a giant skillet swings down out of the rigging, the brandy goes up in a
##             column of fire, flaming dishes are flung onto the nearest enemies, a grease flare rolls out.
##   viral     (The Algorithm) a scanline sweeps the floor and reticles lock on with view counters, data
##             spikes come down out of the sky on each mark, then a pixel share-wave rolls out.
##             The Algorithm's camera lowers out of the rigging on a cable and projects the scan.
##   slam      leap, crash down: a big shockwave, cracks; the landing shakes a stage light out of the
##             rigging and it comes down as the aftershock.
##   arrow_rain a volley shot skyward lands on the nearest enemies, then the rest of the ring; a straw
##             archery butt drops in behind the contestant and takes a few strays.
##   fireworks a spiral of flame, a ring of fire, then fireworks over the crowd, launched from a pyro
##             rack dropped beside the contestant.
##   confetti  the classic nova in a burst of confetti, fired from a brass cannon swung in on a rope.
## Every style has one real object in it (the skillet, the camera, the light, the target, the rack, the
## cannon), painted like the prop sprites (outlined, shaded, lit from the upper left; playtest
## 2026-12-10: "something unusual appearing", not cartoony).
## The move grows with the sponsorship tier the contestant has reached (tier, 0..MAX_TIER; playtest
## 2026-12-07): flambe throws more dishes from a bigger pan, a second grease flare from tier 2 and the
## copper pan with fire pillars at tier 3; viral locks more marks, counts ten times the views per tier,
## sends a second share-wave from tier 2 and lifts its star higher at tier 3. Every style's letterbox
## and title grow with it.

const KINDS := PatronDefinition.FINISHER_KINDS
const DURATION := {&"confetti": 0.7, &"slam": 1.0, &"arrow_rain": 1.15, &"fireworks": 1.2, &"flambe": 1.45, &"viral": 1.5}
## Invulnerable this long after the move ends (guard_of).
const GUARD_TAIL := 0.25
## Extra gawp (slow) seconds per sponsorship tier (stun_of).
const TIER_STUN := 0.2
## Seconds the contestant holds the pose: free to move, but no attacks or skills.
const LOCK := {&"confetti": 0.25, &"slam": 0.6, &"arrow_rain": 0.45, &"fireworks": 0.5, &"flambe": 0.55, &"viral": 0.6}
## Flambe: when the brandy goes up, and when each flaming dish lands.
const FLAMBE_IGNITE := 0.42
const FLAMBE_DISHES: Array[int] = [5, 6, 8, 10]
const FLAMBE_FLARE := 1.15
## Tier 2+: a second flare this long after the first.
const FLARE_ECHO := 0.18
## Viral: the scan, the spikes (one per mark) and the share-wave.
const VIRAL_MARKS: Array[int] = [6, 8, 10, 12]
const VIRAL_SPIKE := 0.55
const VIRAL_WAVE := 1.15
## Spikes land between VIRAL_SPIKE and this, however many marks there are.
const VIRAL_LAST_SPIKE := 1.05
const VIRAL_CYAN := Color(0.3, 0.95, 1.0)
const VIRAL_PINK := Color(1.0, 0.3, 0.75)
## Height of the letterbox bars (base pixels); the move's name runs in the bottom bar, the billing in the top.
const LETTERBOX := 28.0
## The cinematic (Steam Deck playtest: "much more epic"): the move opens in slow motion for INTRO_TIME
## game seconds; the big hit flashes the screen, throws speed lines and shakes hard.
const INTRO_SLOW := 0.3
const INTRO_TIME := 0.16
const LINES_TIME := 0.45
const LINE_COUNT := 28
const IMPACT_SHAKE := 16.0
## The lower third (base pixels from the top of the 640x360 screen): under the contestant, above the
## announcer banner.
const RIBBON_Y := 252.0
const RIBBON_H := 26.0
const SHOW_COLORS: Array[Color] = [Color(1.0, 0.4, 0.85), Color(1.0, 0.85, 0.3), Color(0.4, 0.9, 1.0), Color(0.6, 1.0, 0.5)]

var kind: StringName = &"confetti"
## Sponsorship tier the move is performed at (0 = just signed .. MAX_TIER).
var tier := 0
const MAX_TIER := 3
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
var _layer: CanvasLayer
var _flash: ColorRect
var _lines: Control
var _lines_age := -1.0
var _slowed := false
## When the move's biggest hit lands (the impact: white flash, speed lines).
var _impact_t := 0.0


## spec carries the crit stats and source; its amount is scaled per hit. targets are enemy positions
## (world) inside the radius, nearest first; seed keeps the scatter deterministic.
func setup(p_kind: StringName, at: Vector2, p_radius: float, spec: DamageSpec, targets: Array[Vector2], seed_value: int,
		p_tier: int = 0) -> Finisher:
	kind = p_kind if KINDS.has(p_kind) else &"confetti"
	tier = clampi(p_tier, 0, MAX_TIER)
	# On whole pixels, so PixelBrush's art grid lines up with the sprites'.
	position = at.round()
	radius = p_radius
	_spec_base = spec
	damage = spec.amount
	source = spec.source as Node2D
	_rng.seed = seed_value
	_plan(targets)
	var best := -1.0
	for h: Dictionary in _hits:
		if float(h.mult) > best:
			best = float(h.mult)
			_impact_t = float(h.t)
	return self


static func duration_of(p_kind: StringName) -> float:
	return float(DURATION.get(p_kind, 0.7))


static func lock_of(p_kind: StringName) -> float:
	return float(LOCK.get(p_kind, 0.25))


## Seconds the contestant can't be hurt: the whole move plus a beat after (playtest 2026-12-08).
static func guard_of(p_kind: StringName) -> float:
	return duration_of(p_kind) + GUARD_TAIL


## Seconds enemies within reach are slowed (gawping) when the move airs: the sponsor's base
## (PatronDefinition.finisher_stun) plus TIER_STUN per sponsorship tier.
static func stun_of(base: float, p_tier: int) -> float:
	return maxf(0.0, base) + TIER_STUN * clampi(p_tier, 0, MAX_TIER)


## The timeline (pure: unit tested through hits()).
func _plan(targets: Array[Vector2]) -> void:
	_hits.clear()
	_marks.clear()
	match kind:
		&"flambe":
			_hit(FLAMBE_IGNITE, Vector2.ZERO, radius * 0.55, 0.3, Color(1.0, 0.55, 0.15))
			var dishes := FLAMBE_DISHES[tier]
			for i in dishes:
				var p := _target_or_scatter(targets, i, dishes, 0.4, 0.9)
				_marks.append(p)
				_hit(_dish_land(i), p, 34.0 + 3.0 * tier, 0.1, Color(1.0, 0.45, 0.1))
			_hit(FLAMBE_FLARE, Vector2.ZERO, radius, 0.2, Color(1.0, 0.65, 0.2))
			if tier >= 2:
				_hit(FLAMBE_FLARE + FLARE_ECHO, Vector2.ZERO, radius, 0.1, Color(1.0, 0.8, 0.3))
		&"viral":
			var marks := VIRAL_MARKS[tier]
			for i in marks:
				var p := _target_or_scatter(targets, i, marks, 0.3, 0.95)
				_marks.append(p)
				_hit(_spike_at(i), p, 30.0, 0.09, VIRAL_PINK if i % 2 == 0 else VIRAL_CYAN)
			_hit(VIRAL_WAVE, Vector2.ZERO, radius, 0.4, VIRAL_CYAN)
			if tier >= 2:
				_hit(VIRAL_WAVE + FLARE_ECHO, Vector2.ZERO, radius, 0.1, VIRAL_PINK)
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


## The i-th enemy in reach (nearest first), else a point scattered around the ring.
func _target_or_scatter(targets: Array[Vector2], i: int, count: int, near: float, far: float) -> Vector2:
	var p: Vector2
	if i < targets.size():
		p = targets[i] - position
	else:
		p = Vector2.from_angle(TAU * float(i) / count + _rng.randf() * 0.4) * radius * _rng.randf_range(near, far)
	return p.limit_length(radius)


static func _dish_land(i: int) -> float:
	return 0.62 + 0.07 * i


func _spike_at(i: int) -> float:
	return VIRAL_SPIKE + (VIRAL_LAST_SPIKE - VIRAL_SPIKE) * float(i) / float(maxi(1, VIRAL_MARKS[tier] - 1))


func _hit(t: float, p: Vector2, r: float, mult: float, color: Color) -> void:
	_hits.append({"t": t, "pos": p, "radius": r, "mult": mult, "color": color, "fired": false})


## The planned hits: [{t, pos, radius, mult}], for tests and the bot.
func hits() -> Array:
	return _hits


## How high the contestant is off the ground (slam), in pixels.
func lift() -> float:
	if kind == &"viral":
		# Boosted: the feed lifts its star off the floor while the spikes come down.
		return (10.0 + 4.0 * tier) * sin(clampf(_t / (VIRAL_WAVE + 0.1), 0.0, 1.0) * PI)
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
	_cinematic()
	if get_parent():
		_glow = FxParticles.make(get_parent(), true, 3)
		_glow.auto_free = false
		_glow.pixel = true
		_dust = FxParticles.make(get_parent(), false, 2)
		_dust.auto_free = false
		_dust.pixel = true
	_fire_due()
	_spawn_fx()


func _exit_tree() -> void:
	_end_slow()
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
		&"flambe":
			_flambe_fx(at)
		&"viral":
			_viral_fx(at)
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


func _flambe_fx(at: Vector2) -> void:
	var pan := at + _pan_offset()
	if _t < FLAMBE_IGNITE and _t > 0.15 and _due("pan_heat%d" % int(_t * 20.0), 0.0):
		# The pan is already smoking hot.
		_glow.emit(pan + Vector2(_rng.randf_range(-8.0, 8.0), -2.0), Vector2(_rng.randf_range(-10.0, 10.0), 0.0), 0.4, 2.0, 0.5,
			FxParticles.EMBER, {"z": 0.0, "vz": 40.0, "gravity": -30.0})
	if _due("ignite", FLAMBE_IGNITE):
		# The brandy goes up: a roaring column of fire out of the pan and down onto the contestant.
		for i in 26:
			var x := _rng.randf_range(-10.0, 10.0)
			_glow.emit(at + Vector2(x, _rng.randf_range(-3.0, 3.0)), Vector2(x * 0.5, 0.0), _rng.randf_range(0.35, 0.6),
				_rng.randf_range(4.0, 6.0), 1.5, FxParticles.FIRE,
				{"z": _rng.randf_range(0.0, 40.0), "vz": _rng.randf_range(50.0, 110.0), "gravity": -30.0, "drag": 1.5})
		for i in 18:
			var out := Vector2.from_angle(_rng.randf() * TAU) * Vector2(1.0, 0.55)
			_glow.emit(at + out * 6.0, out * _rng.randf_range(60.0, 140.0), _rng.randf_range(0.5, 0.9), 2.0, 0.6, FxParticles.EMBER,
				{"z": 10.0, "vz": _rng.randf_range(40.0, 120.0), "gravity": 160.0, "drag": 1.2})
		_glow.emit(at, Vector2.ZERO, 0.25, 10.0, radius * 0.55, FxParticles.FLASH, {"shape": FxParticles.Shape.RING, "spin": 2.0})
	for i in _marks.size():
		if _due("dish%d" % i, _dish_land(i)):
			var p := at + _marks[i]
			for j in 10:
				var out := Vector2.from_angle(_rng.randf() * TAU) * Vector2(1.0, 0.55)
				_glow.emit(p + out * 3.0, out * _rng.randf_range(15.0, 50.0), _rng.randf_range(0.35, 0.55), _rng.randf_range(3.5, 5.0), 1.0,
					FxParticles.FIRE, {"z": 2.0, "vz": _rng.randf_range(30.0, 80.0), "gravity": -30.0, "drag": 2.0})
			for j in 5:
				var out := Vector2.from_angle(_rng.randf() * TAU) * Vector2(1.0, 0.55)
				var crockery: Array[Color] = [Color(0.95, 0.93, 0.88), Color(0.95, 0.93, 0.88), Color(0.9, 0.9, 0.85, 0.0)]
				_dust.emit(p, out * _rng.randf_range(40.0, 90.0), 0.6, 2.2, 1.6, crockery,
					{"vz": _rng.randf_range(70.0, 130.0), "gravity": 380.0, "shape": FxParticles.Shape.SQUARE, "spin": 14.0, "shadow": true})
	for flare in (2 if tier >= 2 else 1):
		if _due("flare%d" % flare, FLAMBE_FLARE + FLARE_ECHO * flare):
			# A grease flare: tongues of flame run out in a ring along the floor (a second at tier 2+).
			for i in 28:
				var a := TAU * float(i) / 28.0 + 0.11 * flare
				var out := Vector2.from_angle(a) * Vector2(1.0, 0.55)
				_glow.emit(at + out * 12.0, out * radius * (1.5 - 0.3 * flare), 0.5, 4.5, 1.5, FxParticles.FIRE,
					{"z": 2.0, "vz": 15.0, "gravity": -20.0, "drag": 2.8})
	if tier >= 3:
		for i in _marks.size():
			if _due("pillar%d" % i, _dish_land(i) + 0.02):
				# The house special: every dish goes up in its own pillar of fire.
				for j in 12:
					_glow.emit(at + _marks[i] + Vector2(_rng.randf_range(-4.0, 4.0), 0.0), Vector2.ZERO, _rng.randf_range(0.4, 0.6),
						_rng.randf_range(3.5, 5.0), 1.2, FxParticles.FIRE, {"z": _rng.randf_range(0.0, 30.0), "vz": _rng.randf_range(80.0, 140.0),
						"gravity": -20.0, "drag": 1.0})


func _viral_fx(at: Vector2) -> void:
	if _due("boost", 0.0):
		for i in 24:
			var out := Vector2.from_angle(TAU * float(i) / 24.0) * Vector2(1.0, 0.55)
			var c := VIRAL_CYAN if i % 2 == 0 else VIRAL_PINK
			var px: Array[Color] = [Color(1, 1, 1), c, Color(c, 0.0)]
			_glow.emit(at + out * 8.0, out * 50.0, 0.5, 2.0, 1.0, px, {"z": 4.0, "vz": 60.0, "gravity": 0.0, "drag": 2.0,
				"shape": FxParticles.Shape.SQUARE})
	for i in _marks.size():
		if _due("spike%d" % i, _spike_at(i)):
			var p := at + _marks[i]
			var c := VIRAL_PINK if i % 2 == 0 else VIRAL_CYAN
			var px: Array[Color] = [Color(1, 1, 1), c, Color(c.darkened(0.4), 0.0)]
			for j in 16:
				var out := Vector2.from_angle(_rng.randf() * TAU) * Vector2(1.0, 0.55)
				_glow.emit(p, out * _rng.randf_range(30.0, 90.0), _rng.randf_range(0.35, 0.6), _rng.randf_range(1.5, 3.0), 1.0, px,
					{"z": 2.0, "vz": _rng.randf_range(50.0, 130.0), "gravity": 260.0, "shape": FxParticles.Shape.SQUARE})
			_glow.emit(p, Vector2.ZERO, 0.18, 4.0, 22.0, FxParticles.FLASH, {"shape": FxParticles.Shape.RING})
	for wave in (2 if tier >= 2 else 1):
		if _due("wave%d" % wave, VIRAL_WAVE + FLARE_ECHO * wave):
			for i in 48:
				var a := TAU * float(i) / 48.0
				var out := Vector2.from_angle(a) * Vector2(1.0, 0.55)
				var c := (VIRAL_CYAN if i % 3 else VIRAL_PINK) if wave == 0 else (VIRAL_PINK if i % 3 else VIRAL_CYAN)
				var px: Array[Color] = [Color(1, 1, 1), c, Color(c, 0.0)]
				_glow.emit(at + out * 10.0, out * radius * (1.7 - 0.4 * wave), 0.6, 3.0, 1.5, px, {"z": 2.0, "drag": 2.4, "shape": FxParticles.Shape.SQUARE})


func _physics_process(delta: float) -> void:
	_t += delta
	if _slowed and _t >= INTRO_TIME:
		_end_slow()
	if _lines_age >= 0.0:
		_lines_age += delta
		_lines.queue_redraw()
	if source and is_instance_valid(source) and kind == &"slam" and _t < 0.42:
		position = source.global_position.round()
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
			blast.own_fx = kind == &"flambe"
			blast.pixel = true
			parent.add_child(blast)
		if is_equal_approx(float(h.t), _impact_t) and not _fx_done.has("impact_cine"):
			_fx_done["impact_cine"] = true
			_impact()
		elif float(h.mult) >= 0.7:
			GameFeel.hitstop(0.1)
			GameFeel.shake(10.0, 0.4)
		elif float(h.radius) >= radius * 0.5:
			_flash_screen(Color(title_color, 0.22), 0.18)
			GameFeel.shake(6.0, 0.2)
		elif kind != &"arrow_rain":
			GameFeel.shake(4.0, 0.15)


## Broadcast letterbox bars slide in for the move (under the HUD), and its name pops over the contestant.
func _letterbox() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	_layer = layer
	var bars: Array[ColorRect] = []
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color(0, 0, 0, 0.85)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.custom_minimum_size.y = _bar()
		bar.offset_top = -_bar() if top else 0.0
		bar.offset_bottom = 0.0 if top else _bar()
		layer.add_child(bar)
		bars.append(bar)
	var total := duration_of(kind)
	if title != "":
		_lower_third()
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(bars[0], "offset_top", 0.0, 0.12)
	tween.tween_property(bars[0], "offset_bottom", _bar(), 0.12)
	tween.tween_property(bars[1], "offset_top", -_bar(), 0.12)
	tween.tween_property(bars[1], "offset_bottom", 0.0, 0.12)
	tween.chain().tween_interval(maxf(0.1, total - 0.3))
	tween.chain().tween_property(bars[0], "offset_top", -_bar(), 0.15)
	tween.parallel().tween_property(bars[0], "offset_bottom", 0.0, 0.15)
	tween.parallel().tween_property(bars[1], "offset_top", 0.0, 0.15)
	tween.parallel().tween_property(bars[1], "offset_bottom", _bar(), 0.15)


## The move's name as a broadcast lower third over the HUD (above the announcer banner): a ribbon
## unrolls under the contestant, the sponsor's billing above it, the name sweeping in.
func _lower_third() -> void:
	var top := CanvasLayer.new()
	top.layer = 35
	add_child(top)
	var ribbon := ColorRect.new()
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.color = Color(0.0, 0.0, 0.02, 0.72)
	ribbon.set_anchors_preset(Control.PRESET_TOP_WIDE)
	ribbon.offset_top = RIBBON_Y
	ribbon.offset_bottom = RIBBON_Y + RIBBON_H
	top.add_child(ribbon)
	var edge := ColorRect.new()
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.color = title_color
	edge.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	edge.offset_top = -1.0
	ribbon.add_child(edge)
	var name_label := _caption(title, title_color, 16 + tier)
	ribbon.add_child(name_label)
	var bill: Label = null
	if billing != "":
		bill = _caption(billing, billing_color, 9)
		bill.set_anchors_preset(Control.PRESET_TOP_WIDE)
		bill.offset_top = -13.0
		bill.offset_bottom = 0.0
		ribbon.add_child(bill)
	ribbon.pivot_offset = Vector2(320.0, RIBBON_H * 0.5)
	ribbon.scale = Vector2(0.0, 1.0)
	name_label.position.x = 200.0
	var hold := maxf(0.2, duration_of(kind) - 0.35)
	var tween := ribbon.create_tween()
	tween.tween_property(ribbon, "scale:x", 1.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(name_label, "position:x", 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(hold)
	tween.tween_property(ribbon, "modulate:a", 0.0, 0.2)


func _caption(text: String, color: Color, font_size: int) -> Label:
	var label := Broadcast.label(text, font_size, color, &"head", HORIZONTAL_ALIGNMENT_CENTER)
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	return label


## The screen side of the cinematic: a flash layer, speed lines, a sponsor-coloured opening flash
## and the slow-motion intro.
func _cinematic() -> void:
	if _layer == null:
		return
	_flash = ColorRect.new()
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1, 1, 1, 0)
	_layer.add_child(_flash)
	_layer.move_child(_flash, 0)
	_lines = Control.new()
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lines.draw.connect(_draw_lines)
	_layer.add_child(_lines)
	_layer.move_child(_lines, 1)
	_flash_screen(Color(title_color, 0.3), 0.22)
	if is_equal_approx(GameFeel.slow_motion, 1.0):
		GameFeel.set_slow_motion(INTRO_SLOW)
		_slowed = true


func _end_slow() -> void:
	if not _slowed:
		return
	_slowed = false
	# Only undo our own slow motion (a level-up picker may have taken over meanwhile).
	if is_equal_approx(GameFeel.slow_motion, INTRO_SLOW):
		GameFeel.set_slow_motion(1.0)


## The big hit: a white flash, speed lines out of the contestant, a long hit-stop and a heavy shake.
func _impact() -> void:
	_flash_screen(Color(1.0, 0.97, 0.9, 0.62), 0.3)
	_lines_age = 0.0
	GameFeel.hitstop(0.14)
	GameFeel.shake(IMPACT_SHAKE + 2.0 * tier, 0.55)


func _flash_screen(color: Color, fade: float) -> void:
	if _flash == null:
		return
	_flash.color = color
	var tween := _flash.create_tween()
	tween.tween_property(_flash, "color:a", 0.0, fade).set_ease(Tween.EASE_OUT)


## Speed lines: pixel streaks (dashes of 2 then 1 px, like a painted motion smear) rushing out of the
## contestant as they fade, and two iso pixel rings racing out with them.
func _draw_lines() -> void:
	if _lines_age < 0.0 or _lines_age > LINES_TIME:
		return
	var k := _lines_age / LINES_TIME
	var centre := get_global_transform_with_canvas().origin.floor()
	var far := _lines.size.length() * 0.5
	for i in LINE_COUNT:
		var jitter := sin(float(i) * 12.9898) * 0.5
		var dir := Vector2.from_angle(TAU * (float(i) + jitter) / float(LINE_COUNT)) * Vector2(1.0, 0.75)
		var start := lerpf(40.0, 150.0, k) * (1.0 + 0.4 * absf(jitter))
		var length := (60.0 + 50.0 * absf(sin(float(i) * 4.1))) * (1.0 - k * 0.6)
		var c := Color(Color.WHITE if i % 3 else title_color, 0.55 * (1.0 - k))
		PixelBrush.line(_lines, centre + dir * start, centre + dir * (start + length * 0.4), c, 2)
		PixelBrush.line(_lines, centre + dir * (start + length * 0.4), centre + dir * minf(far, start + length), Color(c, c.a * 0.6))
	for ring in 2:
		var r := lerpf(16.0, far * 0.9, clampf(k * (1.4 - 0.4 * ring), 0.0, 1.0))
		PixelBrush.ring(_lines, centre, r, Color(title_color.lightened(0.3), 0.7 * (1.0 - k)), 2 - ring)


## Letterbox bar height: the bigger the sponsorship, the more widescreen the moment.
func _bar() -> float:
	return LETTERBOX + 4.0 * tier


# --- Drawing -----------------------------------------------------------------------------------

func _draw() -> void:
	match kind:
		&"flambe":
			_draw_flambe()
		&"viral":
			_draw_viral()
		&"slam":
			_draw_slam()
		&"arrow_rain":
			_draw_arrows()
		&"fireworks":
			_draw_fireworks()
		_:
			_draw_confetti()


## Where the skillet hangs: it swings down out of the rigging above the contestant, tips at the
## ignition, then swings back up and away.
func _pan_offset() -> Vector2:
	var drop := clampf(_t / 0.3, 0.0, 1.0)
	var away := clampf((_t - 0.95) / 0.35, 0.0, 1.0)
	return Vector2(10.0 + 30.0 * away, lerpf(-140.0, -70.0, 1.0 - pow(1.0 - drop, 3.0)) - 120.0 * away * away)


func _draw_flambe() -> void:
	var pan := _pan_offset().round()
	var phase := _t * 24.0
	if _t < 1.3:
		# The pan's shadow on the floor, darker as it comes down.
		var near := clampf(1.0 - (-pan.y - 60.0) / 140.0, 0.2, 1.0)
		PixelBrush.disc(self, Vector2(pan.x, 0.0), 15.0 * near, 7.5 * near, Color(0, 0, 0, 0.28 * near))
	if _t < FLAMBE_IGNITE:
		# The telegraph: a hot ring closing in on the floor.
		var k := _t / FLAMBE_IGNITE
		_ring(Vector2.ZERO, radius * (1.0 - 0.45 * k), Color(1.0, 0.55, 0.2, 0.3 + 0.5 * k), 1.0 + roundf(k))
	elif _t < FLAMBE_IGNITE + 0.3:
		# The brandy goes up: a pillar of fire from the pan down onto the contestant, burning out.
		var k := (_t - FLAMBE_IGNITE) / 0.3
		PixelBrush.disc(self, Vector2.ZERO, 30.0 * (1.0 - k) + 8.0, 15.0 * (1.0 - k) + 4.0, Color(1.0, 0.6, 0.2, 0.35 * (1.0 - k)))
		PixelBrush.flame(self, Vector2(0, 3), 26.0 * (1.0 - k) + 10.0, (-pan.y + 14.0) * (1.0 - 0.4 * k), phase, 1.0 - 0.5 * k)
	for flare in (2 if tier >= 2 else 1):
		var at := FLAMBE_FLARE + FLARE_ECHO * flare
		if _t >= at and _t < at + 0.35:
			# A grease flare: a ring of flame tongues running out along the floor.
			var k := (_t - at) / 0.35
			var r := radius * k
			_ring(Vector2.ZERO, r, Color(1.0, 0.5 + 0.2 * flare, 0.15, 0.8 * (1.0 - k)), 2.0)
			for front in 2:
				for j in 20:
					var a := TAU * float(j) / 20.0 + 0.15 * flare
					if (sin(a) >= 0.0) != (front == 1):
						continue
					PixelBrush.flame(self, Vector2(cos(a) * r, sin(a) * r * PixelBrush.ISO), 6.0, 10.0 * (1.0 - k) + 3.0, phase + j, 1.0 - k)
	if tier >= 3:
		for i in _marks.size():
			var land := _dish_land(i)
			if _t >= land and _t < land + 0.4:
				# The house special: every dish goes up in its own pillar of fire.
				var k := (_t - land) / 0.4
				PixelBrush.flame(self, _marks[i], 12.0 * (1.0 - k) + 4.0, 64.0 * (1.0 - 0.5 * k), phase + i * 2.0, 1.0 - k)
	if _t < 1.3:
		_draw_skillet(pan, phase)
	# The dishes: flaming plates flung from the pan in arcs onto their marks.
	for i in _marks.size():
		var land := _dish_land(i)
		var start := land - 0.3
		if _t < start:
			if _t > start - 0.25:
				_ring(_marks[i], 8.0, Color(1.0, 0.5, 0.15, 0.6), 1.0)
			continue
		if _t >= land:
			continue
		var k := (_t - start) / 0.3
		var p := _dish_path(pan, i, k)
		PixelBrush.disc(self, Vector2(pan.x, 0.0).lerp(_marks[i], k), 4.0, 2.0, Color(0, 0, 0, 0.3))
		PixelBrush.fireball(self, p + Vector2(0, -3), 2.5, _dish_path(pan, i, k - 0.1) - p, phase + i)
		PixelBrush.disc(self, p, 6.0, 2.5, Color(0.3, 0.27, 0.27))
		PixelBrush.disc(self, p, 5.0, 1.8, Color(0.96, 0.94, 0.88))
		PixelBrush.flame(self, p + Vector2(0, -1), 6.0, 9.0, phase * 1.5 + i)


func _dish_path(pan: Vector2, i: int, k: float) -> Vector2:
	var kk := clampf(k, 0.0, 1.0)
	return pan.lerp(_marks[i], kk) + Vector2(0, -sin(kk * PI) * 46.0)


## The skillet, painted like a prop: an outlined cast-iron pan seen from above at the iso angle (its
## side wall, rim and inside), a wooden handle with an iron collar, the brandy heating up in it and
## flames over the rim once it's lit. Tipping towards the camera shows more of the inside.
func _draw_skillet(pan: Vector2, phase: float) -> void:
	var tip := clampf((_t - 0.3) / 0.15, 0.0, 1.0) * (1.0 - clampf((_t - 0.8) / 0.3, 0.0, 1.0))
	var rx := 13.0 + 2.0 * tier
	var ry := roundf(rx * lerpf(0.45, 0.7, tip))
	# Tier 3 brings out the good pan: copper.
	var metal := Color(0.72, 0.38, 0.18) if tier >= 3 else Color(0.24, 0.23, 0.27)
	var outline := Color(0.06, 0.04, 0.05)
	var wall := 4.0
	PixelBrush.line(self, pan + Vector2(0, -ry), pan + Vector2(0, -240), Color(0.32, 0.32, 0.36, 0.9))
	var collar := pan + Vector2(rx + 3.0, -1.0 - tip)
	var grip := pan + Vector2(rx + 19.0, -4.0 - 7.0 * tip)
	PixelBrush.line(self, pan + Vector2(rx - 2.0, 1.0), grip, outline, 4)
	PixelBrush.line(self, pan + Vector2(rx - 2.0, 1.0), collar, metal.lightened(0.15), 2)
	PixelBrush.line(self, collar, grip, Color(0.45, 0.27, 0.13), 2)
	PixelBrush.line(self, collar + Vector2(1, -1), grip + Vector2(0, -1), Color(0.62, 0.42, 0.24))
	PixelBrush.dot(self, grip + Vector2(-1, -1), Color(0.78, 0.74, 0.7), 2)
	PixelBrush.disc(self, pan + Vector2(0, wall), rx + 1.0, ry + 1.0, outline)
	draw_rect(Rect2((pan + Vector2(-rx - 1.0, 0.0)).floor(), Vector2(rx * 2.0 + 2.0, wall)), outline)
	PixelBrush.disc(self, pan + Vector2(0, wall), rx, ry, metal.darkened(0.3))
	draw_rect(Rect2((pan + Vector2(-rx, 0.0)).floor(), Vector2(rx * 2.0, wall)), metal.darkened(0.15))
	draw_rect(Rect2((pan + Vector2(-rx * 0.7, 1.0)).floor(), Vector2(roundf(rx * 0.5), 1.0)), metal.lightened(0.25))
	PixelBrush.disc(self, pan, rx + 1.0, ry + 1.0, outline)
	PixelBrush.disc(self, pan, rx, ry, metal.lightened(0.3))
	PixelBrush.disc(self, pan + Vector2(0, 1), rx - 2.0, ry - 1.5, metal.darkened(0.45))
	var heat := clampf(_t / FLAMBE_IGNITE, 0.0, 1.0)
	PixelBrush.disc(self, pan + Vector2(-1, 1), (rx - 4.0) * 0.8, maxf(1.0, (ry - 3.0) * 0.8),
		Color(0.45, 0.2, 0.07).lerp(Color(1.0, 0.55, 0.15), heat))
	if heat > 0.3:
		# Sizzle glints on the brandy.
		PixelBrush.dot(self, pan + Vector2(-3, 0), Color(1.0, 0.92, 0.65, heat))
		PixelBrush.dot(self, pan + Vector2(4, 1), Color(1.0, 0.92, 0.65, heat * 0.7))
	if _t >= FLAMBE_IGNITE - 0.05 and _t < 1.05:
		var fade := 1.0 - clampf((_t - 0.85) / 0.2, 0.0, 1.0)
		for i in 5:
			var x := -rx * 0.7 + i * rx * 0.35
			PixelBrush.flame(self, pan + Vector2(x, 1.0), 7.0, 10.0 + 6.0 * sin(phase * 0.6 + i * 1.7) + 4.0 * tier, phase + i * 1.3, fade)


func _draw_viral() -> void:
	var font := ThemeDB.fallback_font
	var ry := radius * PixelBrush.ISO
	var cam := _cam_offset().round()
	if _t < VIRAL_WAVE + 0.35:
		var near := clampf(1.0 - (-cam.y - 60.0) / 160.0, 0.2, 1.0)
		PixelBrush.disc(self, Vector2(cam.x, 0.0), 13.0 * near, 6.5 * near, Color(0, 0, 0, 0.25 * near))
	if _t < VIRAL_SPIKE and _t > 0.2:
		# The camera's beam: a faint cone from the lens down onto the scanline.
		var k := _t / VIRAL_SPIKE
		var y := lerpf(-ry, ry, k)
		var half := sqrt(maxf(0.0, 1.0 - pow(y / ry, 2.0))) * radius
		draw_colored_polygon(PackedVector2Array([cam + Vector2(-2, 4), cam + Vector2(2, 4), Vector2(half, y), Vector2(-half, y)]),
			Color(VIRAL_CYAN, 0.16 * clampf((_t - 0.2) / 0.1, 0.0, 1.0)))
	if _t < VIRAL_SPIKE:
		# The scan: a scanline sweeps down the reach, leaving a dotted floor grid behind it.
		var k := _t / VIRAL_SPIKE
		var y := roundf(lerpf(-ry, ry, k))
		var half := roundf(sqrt(maxf(0.0, 1.0 - pow(y / ry, 2.0))) * radius)
		draw_rect(Rect2(Vector2(-half, y), Vector2(half * 2.0, 2.0)), Color(VIRAL_CYAN, 0.85))
		draw_rect(Rect2(Vector2(-half, y - 3.0), Vector2(half * 2.0, 1.0)), Color(VIRAL_CYAN, 0.3))
		for gx in range(-4, 5):
			var x := roundf(gx * radius / 4.0)
			var yy := roundf(-sqrt(maxf(0.0, 1.0 - pow(x / radius, 2.0))) * ry)
			while yy < y:
				PixelBrush.dot(self, Vector2(x, yy), Color(VIRAL_CYAN, 0.35))
				yy += 3.0
		_ring(Vector2.ZERO, radius, Color(VIRAL_CYAN, 0.3 + 0.4 * k), 1.0)
	# Reticles lock on (pixel corner brackets closing in) with a view counter, until the spike lands.
	for i in _marks.size():
		var hit := _spike_at(i)
		var lock := 0.12 + 0.04 * i
		if _t < lock or _t > hit + 0.08:
			continue
		var k := clampf((_t - lock) / 0.18, 0.0, 1.0)
		var r := roundf(lerpf(18.0, 8.0, k))
		var c := VIRAL_PINK if i % 2 == 0 else VIRAL_CYAN
		var m := _marks[i].round()
		for corner in 4:
			var sx := -1.0 if corner % 2 == 0 else 1.0
			var sy := -1.0 if corner < 2 else 1.0
			var at := m + Vector2(sx * r, roundf(sy * r * 0.6))
			PixelBrush.line(self, at, at - Vector2(sx * 4.0, 0), c)
			PixelBrush.line(self, at, at - Vector2(0, sy * 3.0), c)
		var views := int(pow(10.0, 2.0 + 4.0 * clampf((_t - lock) / (hit - lock), 0.0, 1.0)) * (1.0 + 0.3 * i))
		draw_string(font, m + Vector2(r + 2.0, -roundf(r * 0.6)), _views(views), HORIZONTAL_ALIGNMENT_LEFT, -1, 6, c)
		if _t >= hit - 0.12 and _t < hit:
			# The spike coming down out of the sky: a white-hot bar with coloured edges.
			var d := (_t - (hit - 0.12)) / 0.12
			var bottom := (m + Vector2(0, -160.0 * (1.0 - d))).round()
			draw_rect(Rect2(bottom + Vector2(-2, -30), Vector2(4, 30)), c)
			draw_rect(Rect2(bottom + Vector2(-1, -30), Vector2(2, 30)), Color.WHITE)
	for i in _marks.size():
		var hit := _spike_at(i)
		if _t >= hit and _t < hit + 0.25:
			# The column it leaves, glitching out in pixel blocks.
			var k := (_t - hit) / 0.25
			var c := VIRAL_PINK if i % 2 == 0 else VIRAL_CYAN
			var m := _marks[i].round()
			var w := roundf(6.0 * (1.0 - k)) + 2.0
			draw_rect(Rect2(m + Vector2(-roundf(w * 0.5), -150.0), Vector2(w, 150.0)), Color(c, 0.8 * (1.0 - k)))
			PixelBrush.ring(self, m, 6.0 + 10.0 * k, Color(c, 1.0 - k), 2)
			for b in 4:
				var off := Vector2(float((i * 13 + b * 7) % 11) - 5.0, -float((i * 17 + b * 29) % 120))
				draw_rect(Rect2(m + off, Vector2(4, 2)), Color(1, 1, 1, 1.0 - k))
	for wave in (2 if tier >= 2 else 1):
		var start := VIRAL_WAVE + FLARE_ECHO * wave
		if _t >= start and _t < start + 0.35:
			# The share-wave: three stepped pixel rings (a second wave, pink-first, at tier 2+).
			var k := (_t - start) / 0.35
			for step in 3:
				var kk := clampf(k * 1.3 - step * 0.15, 0.0, 1.0)
				if kk > 0.0 and kk < 1.0:
					var pink := (step == 1) != (wave == 1)
					_ring(Vector2.ZERO, radius * kk, Color(VIRAL_PINK if pink else VIRAL_CYAN, 1.0 - kk), 3.0 - step)
	if _t >= VIRAL_SPIKE:
		# The verdict over the contestant: the total, ticking up.
		var k := clampf((_t - VIRAL_SPIKE) / (VIRAL_WAVE - VIRAL_SPIKE), 0.0, 1.0)
		var label := "%s VIEWS" % _views(int(2.4e4 * pow(10.0, tier) * k * k + 1000.0))
		draw_string(font, Vector2(-30, -84), label, HORIZONTAL_ALIGNMENT_CENTER, 60, 8, Color(1, 1, 1, 1.0 - clampf((_t - 1.35) / 0.15, 0.0, 1.0)))
	if _t < VIRAL_WAVE + 0.35:
		_draw_camera(cam)


## Where The Algorithm's camera hangs: it lowers out of the rigging beside the contestant on its
## cable, pans across the reach while the spikes land, then reels back up after the share-wave.
func _cam_offset() -> Vector2:
	var drop := clampf(_t / 0.3, 0.0, 1.0)
	var away := clampf((_t - VIRAL_WAVE - 0.05) / 0.3, 0.0, 1.0)
	var pan := sin(clampf((_t - VIRAL_SPIKE) / (VIRAL_LAST_SPIKE - VIRAL_SPIKE), 0.0, 1.0) * PI) * 8.0
	return Vector2(-58.0 + pan, lerpf(-200.0, -76.0, 1.0 - pow(1.0 - drop, 3.0)) - 140.0 * away * away)


## The Algorithm's camera, painted like a prop: a broadcast camera body on a pan-tilt yoke, its lens
## staring at the floor, a red tally light blinking, the glass flashing the colour of each spike as it lands.
func _draw_camera(c: Vector2) -> void:
	var outline := Color(0.06, 0.04, 0.05)
	var body := Color(0.22, 0.23, 0.27)
	var metal := Color(0.55, 0.57, 0.62)
	PixelBrush.line(self, c + Vector2(0, -15), c + Vector2(0, -260), Color(0.25, 0.25, 0.3, 0.9))
	# The yoke: a bar over the body with an arm down each side.
	PixelBrush.line(self, c + Vector2(-14, -14), c + Vector2(14, -14), outline, 3)
	PixelBrush.line(self, c + Vector2(-14, -14), c + Vector2(-14, -2), outline, 3)
	PixelBrush.line(self, c + Vector2(14, -14), c + Vector2(14, -2), outline, 3)
	PixelBrush.line(self, c + Vector2(-13, -14), c + Vector2(13, -14), metal)
	PixelBrush.line(self, c + Vector2(-14, -13), c + Vector2(-14, -3), metal)
	PixelBrush.line(self, c + Vector2(14, -13), c + Vector2(14, -3), metal.darkened(0.3))
	PixelBrush.dot(self, c + Vector2(-1, -16), metal, 2)
	# The body, lit from the upper left, with a hood over the lens.
	draw_rect(Rect2(c + Vector2(-12, -11), Vector2(24, 17)), outline)
	draw_rect(Rect2(c + Vector2(-11, -10), Vector2(22, 15)), body)
	draw_rect(Rect2(c + Vector2(-11, -10), Vector2(22, 2)), body.lightened(0.3))
	draw_rect(Rect2(c + Vector2(6, -8), Vector2(5, 13)), body.darkened(0.35))
	draw_rect(Rect2(c + Vector2(-10, -7), Vector2(1, 10)), body.lightened(0.15))
	PixelBrush.dot(self, c + Vector2(-8, -6), Color(0.85, 0.85, 0.8))
	PixelBrush.dot(self, c + Vector2(-6, -6), Color(0.85, 0.85, 0.8))
	# The lens barrel, staring down at the floor.
	var flash := Color(0.08, 0.1, 0.2)
	for i in _marks.size():
		var hit := _spike_at(i)
		if _t >= hit and _t < hit + 0.06:
			flash = VIRAL_PINK if i % 2 == 0 else VIRAL_CYAN
	PixelBrush.disc(self, c + Vector2(-1, 4), 8.0, 7.0, outline)
	PixelBrush.disc(self, c + Vector2(-1, 4), 7.0, 6.0, metal.darkened(0.2))
	PixelBrush.disc(self, c + Vector2(-2, 3), 6.0, 5.0, metal)
	PixelBrush.disc(self, c + Vector2(-1, 5), 4.0, 3.5, outline)
	PixelBrush.disc(self, c + Vector2(-1, 5), 3.0, 2.5, flash)
	PixelBrush.dot(self, c + Vector2(-3, 3), Color(VIRAL_CYAN, 0.9))
	PixelBrush.dot(self, c + Vector2(-2, 4), Color(1, 1, 1, 0.8))
	# The tally light: on air.
	var tally := Color(1.0, 0.15, 0.1) if fmod(_t, 0.24) < 0.16 else Color(0.35, 0.05, 0.05)
	draw_rect(Rect2(c + Vector2(7, -13), Vector2(4, 3)), outline)
	draw_rect(Rect2(c + Vector2(8, -12), Vector2(2, 1)), tally)


static func _views(n: int) -> String:
	if n >= 1000000:
		return "%.1fM" % (n / 1000000.0)
	if n >= 1000:
		return "%.1fK" % (n / 1000.0)
	return str(n)


func _draw_slam() -> void:
	_draw_spotlight()
	if _t < 0.42:
		# Wind-up: a target ring closing in on the landing spot.
		var k := _t / 0.42
		_ring(Vector2.ZERO, radius * (1.0 - 0.6 * k), Color(1.0, 0.8, 0.4, 0.3 + 0.4 * k), 1.0 + roundf(k))
		return
	var k := clampf((_t - 0.42) / 0.55, 0.0, 1.0)
	var fade := 1.0 - clampf((_t - 0.8) / 0.2, 0.0, 1.0)
	# The crater: a dark dip in the floor with a lit, broken rim.
	PixelBrush.disc(self, Vector2.ZERO, 18.0, 9.0, Color(0.1, 0.07, 0.06, 0.6 * fade))
	PixelBrush.disc(self, Vector2(0, 1), 12.0, 5.0, Color(0.04, 0.03, 0.03, 0.6 * fade))
	PixelBrush.ring(self, Vector2(0, -1), 18.0, Color(0.78, 0.68, 0.56, 0.55 * fade))
	# Cracks: jagged pixel fissures squashed onto the floor, each with a lit lower lip.
	for i in 9:
		var a := TAU * float(i) / 9.0 + 0.3
		var p := (Vector2.from_angle(a) * Vector2(16.0, 8.0)).round()
		var length := radius * (0.35 + 0.25 * float((i * 7) % 5) / 4.0) * minf(1.0, k * 4.0)
		for seg in 4:
			var q := (p + Vector2.from_angle(a + (0.35 if seg % 2 == 0 else -0.35)) * Vector2(1.0, PixelBrush.ISO) * length / 4.0).round()
			PixelBrush.line(self, p + Vector2(0, 1), q + Vector2(0, 1), Color(0.72, 0.62, 0.5, 0.5 * fade))
			PixelBrush.line(self, p, q, Color(0.07, 0.05, 0.04, 0.9 * fade), 2 if seg < 2 else 1)
			p = q
	# Shockwaves: dusty bands rolling out, each with a bright leading edge.
	for i in 3:
		var kk := clampf(k * 1.4 - i * 0.2, 0.0, 1.0)
		if kk > 0.0 and kk < 1.0:
			var r := radius * kk * (1.0 + i * 0.15)
			_ring(Vector2.ZERO, r, Color(0.85, 0.74, 0.58, 0.7 * (1.0 - kk)), 3.0 - i)
			_ring(Vector2(0, -1), r, Color(1.0, 0.95, 0.85, 0.8 * (1.0 - kk)), 1.0)
	# Rubble thrown up and falling back: shaded chunks with shadows on the floor.
	for i in 14:
		var a := TAU * float(i) / 14.0
		var d := radius * 0.5 * k * (0.6 + 0.4 * float(i % 3) / 2.0)
		var ground := Vector2.from_angle(a) * Vector2(1.0, PixelBrush.ISO) * d
		var up := sin(k * PI) * (18.0 + float(i % 4) * 6.0)
		var rock := Color(0.56, 0.47, 0.37).lerp(Color(0.38, 0.33, 0.3), float(i % 3) / 2.0)
		PixelBrush.disc(self, ground, 2.0, 1.0, Color(0, 0, 0, 0.3 * (1.0 - k)))
		PixelBrush.blob(self, ground - Vector2(0, up), 1.0 + float(i % 2), Color(rock, 1.0 - k * k))


## Slam: a stage light hangs in the rigging, lighting the leap; the landing shakes it loose and it
## comes down as the aftershock, lying smashed on its side until the move ends.
const LAMP_SPOT := Vector2(30, -6)
const LAMP_HANG := -78.0
const LAMP_LAND := 0.68


func _draw_spotlight() -> void:
	var outline := Color(0.06, 0.04, 0.05)
	var can := Color(0.16, 0.16, 0.18)
	var fall := clampf((_t - 0.45) / (LAMP_LAND - 0.45), 0.0, 1.0)
	if _t < LAMP_LAND:
		var shake := roundf(sin(_t * 70.0)) if _t >= 0.42 else 0.0
		var c := (LAMP_SPOT + Vector2(shake, LAMP_HANG * (1.0 - fall * fall))).round()
		var near := clampf(1.0 - (-c.y + LAMP_SPOT.y) / 100.0, 0.3, 1.0)
		PixelBrush.disc(self, LAMP_SPOT, 10.0 * near, 5.0 * near, Color(0, 0, 0, 0.28 * near))
		if fall <= 0.0:
			# The beam: a warm pool of light on the contestant.
			var pool := clampf(_t / 0.15, 0.0, 1.0)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-4, 6), c + Vector2(4, 6), Vector2(18, 4), Vector2(-18, 4)]), Color(1.0, 0.92, 0.7, 0.18 * pool))
			PixelBrush.disc(self, Vector2(0, 0), 20.0, 10.0, Color(1.0, 0.92, 0.7, 0.14 * pool))
			PixelBrush.line(self, c + Vector2(0, -12), c + Vector2(0, -220), Color(0.3, 0.3, 0.34, 0.9))
		else:
			# Its safety cable snapped: a frayed end whipping above it.
			PixelBrush.line(self, c + Vector2(0, -12), c + Vector2(3, -22), Color(0.3, 0.3, 0.34, 0.9))
		# The can hanging lens-down in its yoke.
		PixelBrush.line(self, c + Vector2(-9, -11), c + Vector2(9, -11), outline, 3)
		PixelBrush.line(self, c + Vector2(-9, -11), c + Vector2(-9, -2), outline, 3)
		PixelBrush.line(self, c + Vector2(9, -11), c + Vector2(9, -2), outline, 3)
		PixelBrush.line(self, c + Vector2(-8, -11), c + Vector2(8, -11), Color(0.5, 0.5, 0.55))
		draw_rect(Rect2(c + Vector2(-7, -9), Vector2(14, 15)), outline)
		draw_rect(Rect2(c + Vector2(-6, -8), Vector2(12, 13)), can)
		draw_rect(Rect2(c + Vector2(-5, -8), Vector2(2, 12)), can.lightened(0.3))
		draw_rect(Rect2(c + Vector2(3, -8), Vector2(3, 13)), can.darkened(0.4))
		draw_rect(Rect2(c + Vector2(-6, -4), Vector2(12, 1)), can.darkened(0.5))
		PixelBrush.disc(self, c + Vector2(0, 6), 7.0, 3.0, outline)
		PixelBrush.disc(self, c + Vector2(0, 6), 6.0, 2.0, Color(1.0, 0.95, 0.75) if fall <= 0.0 else Color(0.85, 0.8, 0.6))
		PixelBrush.dot(self, c + Vector2(-2, 5), Color(1, 1, 1))
		return
	var fade := 1.0 - clampf((_t - 0.85) / 0.15, 0.0, 1.0)
	var c := LAMP_SPOT.round()
	PixelBrush.disc(self, c + Vector2(0, 1), 13.0, 5.0, Color(0, 0, 0, 0.3 * fade))
	# Down on its side, lens towards the contestant, glass scattered and the filament still flickering.
	draw_rect(Rect2(c + Vector2(-8, -11), Vector2(18, 13)), Color(outline, fade))
	draw_rect(Rect2(c + Vector2(-7, -10), Vector2(16, 11)), Color(can, fade))
	draw_rect(Rect2(c + Vector2(-7, -10), Vector2(16, 2)), Color(can.lightened(0.3), fade))
	draw_rect(Rect2(c + Vector2(-7, -2), Vector2(16, 3)), Color(can.darkened(0.4), fade))
	draw_rect(Rect2(c + Vector2(1, -10), Vector2(1, 11)), Color(can.darkened(0.5), fade))
	PixelBrush.line(self, c + Vector2(10, -6), c + Vector2(15, -3), Color(outline, fade), 3)
	PixelBrush.disc(self, c + Vector2(-9, -5), 3.0, 6.0, Color(outline, fade))
	PixelBrush.disc(self, c + Vector2(-9, -5), 2.0, 5.0, Color(0.1, 0.1, 0.12, fade))
	var flicker := 1.0 if int(_t * 30.0) % 3 != 0 else 0.3
	PixelBrush.dot(self, c + Vector2(-9, -6), Color(1.0, 0.85, 0.5, flicker * fade))
	var k := clampf((_t - LAMP_LAND) / 0.2, 0.0, 1.0)
	for i in 8:
		var a := PI * 0.5 + (float(i) - 3.5) * 0.4
		var d := Vector2(-cos(a) * 30.0 - 6.0, 0.0) * k + Vector2(0, -sin(k * PI) * (6.0 + i % 3 * 3.0))
		var p := c + Vector2(-10, -2) + Vector2(d.x * (0.5 + 0.1 * i), d.y + (float(i % 4) - 1.5) * 2.0 * k)
		PixelBrush.dot(self, p, Color(0.85, 0.95, 1.0, fade) if i % 2 == 0 else Color(1.0, 0.95, 0.75, fade))


func _draw_arrows() -> void:
	_draw_target()
	if _t < 0.35:
		# The volley leaving the bow, climbing out of shot.
		for i in 7:
			var x := -9.0 + i * 3.0
			var h := (_t / 0.35) * 170.0 + i * 7.0
			PixelBrush.arrow(self, Vector2(x * 0.4, -20.0 - h), Vector2(x * 0.03, -1.0), 10.0)
	for i in _marks.size():
		var land := 0.4 + 0.045 * i
		var p := _marks[i]
		# Each comes down at a slant, the way it was loosed.
		var lean := Vector2(0.25 + 0.05 * float(i % 3), 1.0)
		if _t < land:
			# Telegraph: a shrinking target on the floor, the arrow dropping onto it.
			var k := clampf((_t - (land - 0.4)) / 0.4, 0.0, 1.0)
			if k > 0.0:
				_ring(p, 9.0 - 5.0 * k, Color(1.0, 0.9, 0.6, 0.7 * k), 1.0)
				PixelBrush.disc(self, p, 2.0, 1.0, Color(0, 0, 0, 0.3 * k))
				PixelBrush.arrow(self, p - lean * 110.0 * (1.0 - k), lean, 11.0)
		else:
			# Stuck in the floor at the angle it came in, quivering for a beat.
			var fade := 1.0 - clampf((_t - land) / 0.5, 0.0, 1.0)
			var quiver := sin((_t - land) * 60.0) * 0.15 * maxf(0.0, 1.0 - (_t - land) / 0.15)
			PixelBrush.disc(self, p + Vector2(-2, 0), 3.0, 1.0, Color(0, 0, 0, 0.3 * fade))
			PixelBrush.arrow(self, p, lean + Vector2(quiver, 0.0), 9.0, fade)


## Arrow rain: a straw archery butt drops out of the rigging behind the contestant on two ropes, takes
## a few strays of its own during the volley and is hauled back up at the end.
const TARGET_SPOT := Vector2(-40, -12)
const TARGET_HITS: Array[float] = [0.5, 0.64, 0.8]


func _draw_target() -> void:
	var drop := clampf(_t / 0.25, 0.0, 1.0)
	var away := clampf((_t - 0.95) / 0.2, 0.0, 1.0)
	var bounce := absf(sin(clampf((_t - 0.25) / 0.15, 0.0, 1.0) * PI)) * 3.0 * (1.0 - away)
	var c := (TARGET_SPOT + Vector2(0, -160.0 * pow(1.0 - drop, 2.0) - bounce - 170.0 * away * away)).round()
	var outline := Color(0.06, 0.04, 0.05)
	var wood := Color(0.45, 0.28, 0.14)
	var near := clampf(1.0 - (TARGET_SPOT.y - c.y) / 120.0, 0.2, 1.0)
	PixelBrush.disc(self, TARGET_SPOT + Vector2(0, 14), 14.0 * near, 5.0 * near, Color(0, 0, 0, 0.28 * near))
	for side in [-1.0, 1.0]:
		PixelBrush.line(self, c + Vector2(side * 9.0, -11), c + Vector2(side * 9.0, -240), Color(0.55, 0.45, 0.3, 0.9))
	# The easel: two legs and a back strut.
	PixelBrush.line(self, c + Vector2(-8, 4), c + Vector2(-11, 26), outline, 3)
	PixelBrush.line(self, c + Vector2(8, 4), c + Vector2(11, 26), outline, 3)
	PixelBrush.line(self, c + Vector2(-8, 4), c + Vector2(-11, 25), wood.lightened(0.2))
	PixelBrush.line(self, c + Vector2(8, 4), c + Vector2(11, 25), wood)
	PixelBrush.line(self, c + Vector2(0, 0), c + Vector2(3, 22), wood.darkened(0.3), 2)
	# The straw boss and its painted face, the rings on it slightly worn.
	PixelBrush.disc(self, c + Vector2(1, 1), 15.0, 14.0, outline)
	PixelBrush.disc(self, c + Vector2(1, 1), 14.0, 13.0, Color(0.62, 0.5, 0.26))
	PixelBrush.disc(self, c, 13.0, 12.0, Color(0.92, 0.9, 0.84))
	PixelBrush.disc(self, c, 10.0, 9.5, Color(0.12, 0.12, 0.14))
	PixelBrush.disc(self, c, 7.5, 7.0, Color(0.25, 0.55, 0.85))
	PixelBrush.disc(self, c, 5.0, 4.5, Color(0.85, 0.2, 0.15))
	PixelBrush.disc(self, c, 2.5, 2.5, Color(1.0, 0.82, 0.25))
	PixelBrush.dot(self, c + Vector2(-8, -7), Color(1, 1, 1, 0.6), 2)
	PixelBrush.dot(self, c + Vector2(10, 4), Color(0.75, 0.62, 0.3))
	PixelBrush.dot(self, c + Vector2(-11, 6), Color(0.75, 0.62, 0.3))
	for i in TARGET_HITS.size():
		var at := TARGET_HITS[i]
		if _t < at:
			continue
		# Stuck where it hit, quivering for a beat; the last one's a bullseye.
		var quiver := sin((_t - at) * 60.0) * 0.2 * maxf(0.0, 1.0 - (_t - at) / 0.15)
		var spot: Vector2 = [Vector2(-6, -5), Vector2(6, 3), Vector2(0, 0)][i]
		PixelBrush.arrow(self, c + spot, Vector2(-0.45 + quiver, 0.9), 9.0)


func _draw_fireworks() -> void:
	# The spiral, bursts and sparks are particles; drawn here: the pyro rack and each rocket climbing on its stick.
	_draw_pyro_rack()
	for i in _marks.size():
		var burst := 0.55 + 0.08 * i
		if _t < burst - 0.25 or _t >= burst:
			continue
		var k := (_t - (burst - 0.25)) / 0.25
		PixelBrush.disc(self, _marks[i], 2.0, 1.0, Color(0, 0, 0, 0.3 * (1.0 - k)))
		PixelBrush.rocket(self, _marks[i] + Vector2(0, -60.0 * k), SHOW_COLORS[i % SHOW_COLORS.size()], _t + i)


## Fireworks: a pyro rack dropped on the floor behind the contestant, a crate of mortar tubes with a
## lit fuse; each tube coughs smoke as its rocket goes up, and the crate is left smouldering.
const RACK_SPOT := Vector2(32, -10)


func _draw_pyro_rack() -> void:
	var fade := 1.0 - clampf((_t - 1.05) / 0.15, 0.0, 1.0)
	var drop := clampf(_t / 0.18, 0.0, 1.0)
	var c := (RACK_SPOT + Vector2(0, -90.0 * (1.0 - drop * drop))).round()
	var outline := Color(0.06, 0.04, 0.05, fade)
	var wood := Color(0.55, 0.36, 0.2, fade)
	PixelBrush.disc(self, RACK_SPOT + Vector2(0, 1), 15.0 * (0.4 + 0.6 * drop), 6.0 * (0.4 + 0.6 * drop), Color(0, 0, 0, 0.3 * fade))
	# The crate: a lit lid, plank front with a hazard band, shaded side.
	draw_rect(Rect2(c + Vector2(-14, -15), Vector2(28, 17)), outline)
	draw_rect(Rect2(c + Vector2(-13, -14), Vector2(26, 5)), wood.lightened(0.2))
	draw_rect(Rect2(c + Vector2(-13, -9), Vector2(26, 10)), wood)
	draw_rect(Rect2(c + Vector2(8, -9), Vector2(5, 10)), wood.darkened(0.3))
	draw_rect(Rect2(c + Vector2(-13, -5), Vector2(26, 1)), wood.darkened(0.45))
	for x in range(-12, 12, 4):
		draw_rect(Rect2(c + Vector2(x, -3), Vector2(2, 2)), Color(0.95, 0.78, 0.15, fade))
		draw_rect(Rect2(c + Vector2(x + 2, -3), Vector2(2, 2)), Color(0.1, 0.08, 0.06, fade))
	# The mortar tubes, each painted the colour of its shell.
	for j in 4:
		var x := -10.0 + j * 6.0
		var col := SHOW_COLORS[j % SHOW_COLORS.size()].darkened(0.25)
		draw_rect(Rect2(c + Vector2(x - 1, -23), Vector2(6, 10)), outline)
		draw_rect(Rect2(c + Vector2(x, -22), Vector2(4, 8)), Color(col, fade))
		draw_rect(Rect2(c + Vector2(x, -22), Vector2(1, 8)), Color(col.lightened(0.35), fade))
		draw_rect(Rect2(c + Vector2(x + 1, -22), Vector2(2, 1)), outline)
	# The fuse burning along the lid towards the tubes.
	var burn := clampf((_t - 0.15) / 0.2, 0.0, 1.0)
	if _t >= 0.15 and burn < 1.0:
		var spark := c + Vector2(16.0 - 26.0 * burn, -14.0)
		PixelBrush.line(self, spark, c + Vector2(16, -14), Color(0.25, 0.22, 0.2, fade))
		PixelBrush.dot(self, spark + Vector2(roundf(sin(_t * 80.0)), -1), PixelBrush.FLAME[3], 2)
		PixelBrush.dot(self, spark + Vector2(-1, -2), PixelBrush.FLAME[2])
	for i in _marks.size():
		var launch := 0.55 + 0.08 * i - 0.25
		if _t < launch:
			continue
		# The tube's cough of smoke, rising and thinning.
		var k := clampf((_t - launch) / 0.45, 0.0, 1.0)
		var mouth := c + Vector2(-8.0 + (i % 4) * 6.0, -24.0)
		if k < 0.25:
			PixelBrush.flame(self, mouth + Vector2(0, 2), 5.0, 8.0 * (1.0 - k * 4.0), _t * 30.0 + i, fade)
		for b in 3:
			var p := mouth + Vector2(sin(k * 4.0 + b) * 3.0 + (b - 1) * 2.0, -k * (22.0 + b * 8.0))
			PixelBrush.blob(self, p, 2.0 + k * 3.0 - b * 0.5, Color(0.7, 0.68, 0.66, (1.0 - k) * 0.85 * fade), false)


func _draw_confetti() -> void:
	# The confetti is particles (pixel flakes); a quick ring marks the reach.
	var k := clampf(_t / 0.3, 0.0, 1.0)
	if k < 1.0:
		_ring(Vector2.ZERO, radius * k, Color(1.0, 0.6, 0.9, 0.7 * (1.0 - k)), 2.0)
	_draw_confetti_cannon()


## Confetti: a brass confetti cannon hangs on a rope over the contestant's shoulder, fires down into
## the floor (the nova, at once), kicks back and swings away.
const CANNON_FIRE := 0.0


func _draw_confetti_cannon() -> void:
	var away := clampf((_t - 0.4) / 0.3, 0.0, 1.0)
	var c := Vector2(-40, -60).lerp(Vector2(-90, -230), away * away)
	var dir := (Vector2(0, -6) - c).normalized()
	var kick := maxf(0.0, 1.0 - absf(_t - CANNON_FIRE - 0.04) / 0.1)
	c = (c - dir * 6.0 * kick).round()
	var outline := Color(0.06, 0.04, 0.05)
	var brass := Color(0.82, 0.62, 0.25)
	var breech := c - dir * 15.0
	var muzzle := c + dir * 15.0
	PixelBrush.line(self, breech, breech + Vector2(-20, -220), Color(0.55, 0.45, 0.3, 0.9))
	# The barrel: outlined brass, shaded on its underside, banded, flaring at the mouth.
	var n := Vector2(-dir.y, dir.x)
	PixelBrush.line(self, breech, muzzle, outline, 9)
	PixelBrush.line(self, breech, muzzle, brass.darkened(0.3), 7)
	PixelBrush.line(self, breech - n * 1.5, muzzle - n * 1.5, brass, 4)
	PixelBrush.line(self, breech - n * 2.5, muzzle - n * 2.5, brass.lightened(0.4), 1)
	for band in [0.25, 0.6]:
		var b := breech.lerp(muzzle, band)
		PixelBrush.line(self, b - n * 4.0, b + n * 4.0, Color(0.35, 0.18, 0.08), 2)
	PixelBrush.blob(self, breech - dir * 2.0, 3.5, brass.darkened(0.15))
	PixelBrush.disc(self, muzzle, 6.0, 6.0, outline)
	PixelBrush.disc(self, muzzle, 5.0, 5.0, brass.darkened(0.1))
	PixelBrush.disc(self, muzzle + dir, 3.0, 3.0, Color(0.12, 0.06, 0.06))
	if _t >= CANNON_FIRE and _t < CANNON_FIRE + 0.3:
		# The blast: a puff at the mouth and a spray of paper down onto the floor.
		var f := (_t - CANNON_FIRE) / 0.3
		PixelBrush.blob(self, muzzle + dir * (4.0 + 8.0 * f), 4.0 + 5.0 * f, Color(0.95, 0.93, 0.9, 0.8 * (1.0 - f)), false)
		for i in 10:
			var spread := n * (float(i) - 4.5) * 2.2 * (0.4 + f)
			var p := muzzle + dir * (10.0 + 60.0 * f * (0.6 + 0.08 * (i % 5))) + spread
			PixelBrush.dot(self, p, Color(SHOW_COLORS[i % SHOW_COLORS.size()], 1.0 - f), 2)


func _ring(center: Vector2, r: float, color: Color, width: float) -> void:
	PixelBrush.ring(self, center, r, color, maxi(1, roundi(width)))
