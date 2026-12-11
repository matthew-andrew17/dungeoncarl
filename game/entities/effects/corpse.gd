class_name Corpse
extends Node2D
## What's left after an enemy's death animation: a flattened body and a splat coloured by how it
## died. Pure decoration for now, but tracked (group "corpses", enemy id, damage type) so corpse
## magic can find them later. Lives on the FloorDecals layer; the oldest go when a floor has too many.

const MAX_PER_FLOOR := 60
const SPLATS := {
	&"physical": Color(0.45, 0.05, 0.06),
	&"fire": Color(0.08, 0.06, 0.05),
	&"frost": Color(0.55, 0.75, 0.95),
	&"blast": Color(0.2, 0.12, 0.1),
	&"poison": Color(0.35, 0.6, 0.15),
}

var enemy_id: StringName = &""
var damage_type: StringName = &"physical"
var body_radius: float = 6.0
var color: Color = Color(0.5, 0.5, 0.5)
var _splat := PackedVector2Array()
var _flip := 1.0
## Sprite enemies leave their last death frame (texture, region within it, scale, feet offset).
var sprite_texture: Texture2D
var sprite_region := Rect2()
var sprite_scale := Vector2.ONE
var sprite_offset := Vector2.ZERO


## Spawns a corpse for an enemy (at the ground layer of its world), trimming the oldest over the cap.
static func spawn(enemy: EnemyBase, p_damage_type: StringName) -> Corpse:
	if enemy == null or enemy.world == null or enemy.definition == null:
		return null
	var existing := enemy.get_tree().get_nodes_in_group("corpses")
	for i in range(0, existing.size() - MAX_PER_FLOOR + 1):
		existing[i].queue_free()
	var corpse := Corpse.new()
	corpse.enemy_id = enemy.definition.id
	corpse.damage_type = p_damage_type
	corpse.body_radius = enemy.body_radius
	corpse.color = enemy.definition.color
	corpse.position = enemy.global_position
	corpse._flip = -1.0 if enemy.facing.x < 0.0 else 1.0
	if enemy.sprite:
		var spr := enemy.sprite
		spr.show_progress(&"death", 1.0)
		corpse.sprite_texture = spr.texture
		var size := spr.frame_size()
		corpse.sprite_region = Rect2(Vector2(spr.frame % spr.hframes, spr.frame / spr.hframes) * size, size)
		corpse.sprite_scale = spr.scale * Vector2(-1.0 if spr.flip_h else 1.0, 1.0)
		corpse.sprite_offset = spr.offset - size * 0.5
	SkillZone.ground_layer(enemy.world).add_child(corpse)
	return corpse


func _ready() -> void:
	add_to_group("corpses")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(position)
	var r := body_radius * 1.4
	for i in 10:
		var a := TAU * i / 10.0
		_splat.append(Vector2.from_angle(a) * r * rng.randf_range(0.6, 1.2) * Vector2(1.0, 0.5))


func splat_color() -> Color:
	return SPLATS.get(damage_type, SPLATS[&"physical"])


func _draw() -> void:
	draw_colored_polygon(_splat, Color(splat_color(), 0.55))
	if sprite_texture:
		var burnt := damage_type == &"fire" or damage_type == &"blast"
		draw_set_transform(Vector2.ZERO, 0.0, sprite_scale)
		draw_texture_rect_region(sprite_texture, Rect2(sprite_offset, sprite_region.size), sprite_region,
				Color(0.35, 0.3, 0.28) if burnt else Color(0.8, 0.8, 0.8))
		draw_set_transform(Vector2.ZERO)
		return
	var s := body_radius / 6.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(s * _flip, s * 0.45))
	var body := color.darkened(0.45)
	if damage_type == &"fire" or damage_type == &"blast":
		body = body.lerp(Color(0.12, 0.1, 0.08), 0.6)
	FastDraw.disc(self, Vector2(-1, -2), 6.0, body)
	FastDraw.disc(self, Vector2(6, -3), 3.5, body.lightened(0.08))
	draw_set_transform(Vector2.ZERO)
	# Crossed-out eyes: the System AI's universal symbol for "processed".
	var eye := Vector2(6 * s * _flip, -1.4 * s)
	draw_line(eye + Vector2(-1, -1), eye + Vector2(1, 1), Color(0, 0, 0, 0.8), 1.0)
	draw_line(eye + Vector2(-1, 1), eye + Vector2(1, -1), Color(0, 0, 0, 0.8), 1.0)
