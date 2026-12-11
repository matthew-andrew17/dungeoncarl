class_name StoryNpc
extends Node2D
## A story character standing on the floor (a chapter's `npc`, StoryBook.floor_npc): the people a plot
## talks about, met in person. Drawn on the contestant rig in a costume (OUTFITS), with a name tag and a
## speech mark until someone has talked to them. Walk up and press Interact: with a person playing, the
## lines play in the dialogue box (EventBus.story_dialogue); in automated runs they're read one at a time
## over their head instead, so nothing ever waits on a button. Not a combatant: enemies ignore them.

const TALK_RADIUS := 30.0
const LABEL_RADIUS := 80.0
const TAG := Color(1.0, 0.9, 0.6)
## Costumes by `outfit` (StoryBook.NPC_OUTFITS): ContestantLook colours.
const OUTFITS := {
	"intern": {"skin": Color("e2b896"), "hair": Color("2e2420"), "jacket": Color("2b2630"), "shirt": Color("e8e4da"),
		"shoes": Color("1c1a1e"), "accent": Color("b08a3a")},
}

var label := ""
var outfit := "intern"
## [{speaker, text}], played when talked to.
var lines: Array[Dictionary] = []
var talked := false
var _line := -1
var _near := false
var _t := 0.0
var _sprite: ActorSprite
var _prompt: WorldPrompt


func setup(p_position: Vector2, npc: Dictionary) -> StoryNpc:
	position = p_position
	label = str(npc.get("label", ""))
	outfit = str(npc.get("outfit", "intern"))
	for l: Variant in npc.get("lines", []):
		if l is Dictionary:
			lines.append(l)
	name = "StoryNpc"
	return self


static func look_for(p_outfit: String) -> ContestantLook:
	var look := ContestantLook.new()
	var dress: Dictionary = OUTFITS.get(p_outfit, OUTFITS.intern)
	look.skin = dress.skin
	look.hair = dress.hair
	look.outfit = dress.jacket
	look.jacket = dress.jacket
	look.shirt = dress.shirt
	look.shoes = dress.shoes
	look.accent = dress.accent
	return look


func _ready() -> void:
	add_to_group("story_npcs")
	var look := look_for(outfit)
	_sprite = ActorSprite.create(look.sheet())
	if _sprite:
		_sprite.set_look(look)
		_sprite.scale = Vector2(look.width, look.height)
		_sprite.set_facing(Vector2(-0.5, 1.0))
		_sprite.play(&"idle")
		add_child(_sprite)
	_prompt = WorldPrompt.new()
	_prompt.position = Vector2(0, -42)
	_prompt.color = TAG
	add_child(_prompt)


func _physics_process(delta: float) -> void:
	_t += delta
	if _sprite:
		_sprite.advance(delta)
	var was_near := _near
	_near = false
	var in_range := false
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc == null:
			continue
		var d := pc.global_position.distance_to(global_position)
		in_range = in_range or d <= LABEL_RADIUS
		if d <= TALK_RADIUS:
			_near = true
			if _sprite:
				_sprite.set_facing((pc.global_position - global_position).normalized() + Vector2(0, 0.3))
			if pc.input.interact_pressed and get_tree().get_first_node_in_group("modal_prompt") == null:
				talk()
	if was_near and not _near:
		_line = -1
	_prompt.text = _prompt_text(in_range)
	_prompt.color = TAG if _near else Color(TAG, 0.6)
	if not talked:
		queue_redraw()


func _prompt_text(in_range: bool) -> String:
	if _line >= 0 and _line < lines.size():
		return "%s: \"%s\"" % [str(lines[_line].get("speaker", label)), str(lines[_line].get("text", ""))]
	if _near:
		return "[%s] TALK TO %s" % [Keybinds.short_label(&"interact"), label.to_upper()]
	return label.to_upper() if in_range else ""


## Talked to (Interact, or a scenario check): the whole exchange in the dialogue box, or the next line
## over their head when nobody is watching the dialogue box.
func talk() -> void:
	if lines.is_empty():
		return
	if not talked:
		talked = true
		queue_redraw()
	if StoryDialogue.enabled:
		EventBus.story_dialogue.emit(lines.duplicate(), "", "")
	else:
		_line = (_line + 1) % lines.size()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, 7.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	if talked:
		return
	# A speech mark over the head until someone talks to them.
	var at := Vector2(9, -38 - 1.5 * sin(_t * 3.0))
	draw_rect(Rect2(at + Vector2(-5, -4), Vector2(10, 7)), Color(0.97, 0.96, 0.92))
	draw_rect(Rect2(at + Vector2(-5, -4), Vector2(10, 7)), Color(0.08, 0.08, 0.13), false, 1.0)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-3, 3), at + Vector2(0, 3), at + Vector2(-4, 6)]), Color(0.97, 0.96, 0.92))
	for i in 3:
		draw_rect(Rect2(at + Vector2(-3 + i * 2.5, -1), Vector2(1, 1)), Color(0.08, 0.08, 0.13))
