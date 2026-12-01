class_name Actor
extends CharacterBody2D
## Shared base for players and enemies: stats, health, hurtbox, knockback, hit flash.
## Origin is at the actor's feet so Y-sorting works in the isometric view.

const KNOCKBACK_FRICTION := 900.0
const FLASH_TIME := 0.1

var stats: StatBlock
var health: HealthComponent
var hurtbox: Hurtbox
var faction: int = Faction.ENEMY
var facing: Vector2 = Vector2.RIGHT
var body_radius: float = 6.0
var _knockback: Vector2 = Vector2.ZERO
var _flash: float = 0.0


func _setup_actor(base_stats: Dictionary, p_faction: int, hurt_radius: float, hurt_offset: Vector2) -> void:
	faction = p_faction
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	stats = StatBlock.new(base_stats)

	health = HealthComponent.new()
	health.name = "Health"
	add_child(health)
	health.set_max(int(stats.get_value(StatBlock.MAX_HEALTH)), true)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = body_radius
	shape.shape = circle
	add_child(shape)

	hurtbox = Hurtbox.new()
	hurtbox.name = "Hurtbox"
	add_child(hurtbox)
	hurtbox.setup(faction, health, stats, hurt_radius, hurt_offset)


func is_alive() -> bool:
	return health != null and health.is_alive()


func apply_knockback(impulse: Vector2) -> void:
	_knockback += impulse


func _tick_knockback(delta: float) -> Vector2:
	var current := _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, KNOCKBACK_FRICTION * delta)
	return current


func _tick_flash(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta


func _on_damaged(_result: DamageResult) -> void:
	_flash = FLASH_TIME


func _on_died() -> void:
	pass


func _draw_shadow(radius: float, alpha: float = 0.35) -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, radius, Color(0, 0, 0, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _body_color(base: Color) -> Color:
	return Color.WHITE if _flash > 0.0 else base
