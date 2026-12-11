class_name Generator
extends Spitter
## Inhuman Resources Rep (behavior "generator"): hangs back like a spitter, lobbing weak memos, and
## every RAISE_INTERVAL seconds rehires the nearest corpse within RAISE_RADIUS: a beam telegraphs it
## for RAISE_TIME, then the corpse gets up as a ghoul. Fire / blast corpses come back as fast,
## fragile Crispy Rehires; everything else as shambling Rehired Interns. Ghouls drop no gold or
## loot, give little XP and can't be raised again. At most MAX_GHOULS alive per rep.

const RAISE_INTERVAL := 4.5
const RAISE_TIME := 0.8
const RAISE_RADIUS := 160.0
const MAX_GHOULS := 4
const SHAMBLER: EnemyDefinition = preload("res://data/enemies/rehired_intern.tres")
const CRISPY: EnemyDefinition = preload("res://data/enemies/crispy_rehire.tres")
const BEAM_COLOR := Color(0.5, 1.0, 0.7)

var _raise_timer := RAISE_INTERVAL * 0.5
var _raising: Corpse = null
var _raise_left := 0.0
## Untyped on purpose: entries can be freed (ghoul killed and queue_freed), and typed arrays /
## typed lambda params choke on freed instances.
var _ghouls: Array = []
var _health_mult := 1.0


## The ghoul a corpse of this damage type comes back as (pure; unit tested).
static func ghoul_for(damage_type: StringName) -> EnemyDefinition:
	return CRISPY if damage_type == &"fire" or damage_type == &"blast" else SHAMBLER


## Everything a rep can raise (bestiary roster).
static func raised_defs() -> Array[EnemyDefinition]:
	return [SHAMBLER, CRISPY]


static func is_ghoul_id(id: StringName) -> bool:
	return id == SHAMBLER.id or id == CRISPY.id


func scale_for_depth(health_mult: float, damage_mult: float) -> void:
	super(health_mult, damage_mult)
	_health_mult = health_mult


func _physics_process(delta: float) -> void:
	super(delta)
	if ai == AI.DEAD:
		_raising = null
		return
	if is_stunned():
		return
	if _raising != null:
		if not is_instance_valid(_raising):
			_raising = null
			return
		_raise_left -= delta
		queue_redraw()
		if _raise_left <= 0.0:
			_raise(_raising)
			_raising = null
		return
	if not is_aware() or is_fleeing():
		return
	_raise_timer -= delta
	if _raise_timer > 0.0:
		return
	_raise_timer = RAISE_INTERVAL
	if live_ghouls() >= MAX_GHOULS:
		return
	var corpse := _pick_corpse()
	if corpse:
		_raising = corpse
		_raise_left = RAISE_TIME


## Drops dead / freed ghouls and returns how many are still on the payroll.
func live_ghouls() -> int:
	var keep: Array = []
	for g: Variant in _ghouls:
		if is_instance_valid(g) and not (g as Object).is_queued_for_deletion() and (g as EnemyBase).is_alive():
			keep.append(g)
	_ghouls = keep
	return _ghouls.size()


func _pick_corpse() -> Corpse:
	var best: Corpse = null
	var best_d := RAISE_RADIUS
	for node in get_tree().get_nodes_in_group("corpses"):
		var c := node as Corpse
		if c == null or c.is_queued_for_deletion() or is_ghoul_id(c.enemy_id):
			continue
		var d := global_position.distance_to(c.global_position)
		if d <= best_d and map.has_line_of_sight(global_position, c.global_position, 0.0, Layers.WORLD):
			best = c
			best_d = d
	return best


func _raise(corpse: Corpse) -> void:
	var def := ghoul_for(corpse.damage_type)
	var spot := corpse.global_position
	var from_type := corpse.damage_type
	corpse.remove_from_group("corpses")
	corpse.queue_free()
	var ghoul := EnemyFactory.create(def, world, map, spot)
	ghoul.is_ghoul = true
	ghoul.always_aggro = true
	ghoul.set_level(level, level_gap)
	world.add_child(ghoul)
	ghoul.scale_for_depth(_health_mult, damage_scale)
	_ghouls.append(ghoul)
	world.add_child(Puff.new().setup(spot, BEAM_COLOR))
	world.add_child(FloatingText.new().setup(spot + Vector2(0, -20), "REHIRED!", BEAM_COLOR, 8, 0.9))
	EventBus.ghoul_raised.emit(ghoul, from_type)


func _wants_redraw() -> bool:
	return super() or (_raising != null and is_instance_valid(_raising))


func _draw() -> void:
	super()
	if sprite == null:
		# A tie and a clipboard: unmistakably HR.
		draw_rect(Rect2(Vector2(-1, -5), Vector2(2, 4)), Color(0.8, 0.15, 0.2))
		draw_rect(Rect2(Vector2(facing.x * 5.0 - 2.0, -7), Vector2(4, 5)), Color(0.9, 0.85, 0.7))
	if _raising != null and is_instance_valid(_raising):
		var k := 1.0 - _raise_left / RAISE_TIME
		var to := to_local(_raising.global_position)
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 60.0)
		draw_line(Vector2(0, -8), to, Color(BEAM_COLOR, 0.4 + 0.5 * pulse), 1.0 + k * 2.0)
		FastDraw.ring(self, to, 6.0 + 4.0 * (1.0 - k), Color(BEAM_COLOR, 0.8), 1.0)
