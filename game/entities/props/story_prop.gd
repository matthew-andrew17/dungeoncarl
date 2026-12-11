class_name StoryProp
extends Node2D
## A floor's story prop (StoryBook): a memo, script page or letter the show-runner "accidentally"
## left on set, under a little spotlight. Walk over it to pick it up: it files the chapter in the
## Notebook and pays the finder some hype (EventBus.story_found). One per floor; drawn in code.

const PICKUP_RADIUS := 12.0
const LABEL_RADIUS := 70.0
## Paper colours by kind.
const PAPER := {
	"memo": Color("eef0f2"), "script": Color("f3e7a6"), "letter": Color("e9dcc0"), "report": Color("dfe7ee"),
	"ledger": Color("7a4a2c"), "slide": Color("cfe6ff"), "timesheet": Color("f2f2e6"), "deed": Color("e6d6a8"),
}
const INK := Color(0.2, 0.22, 0.3, 0.8)
const GLOW := Color(1.0, 0.92, 0.55)

var depth := 1
var org: StringName = &""
var kind := "memo"
var title := ""
var _t := 0.0
var _taken := false
var _prompt: WorldPrompt


func setup(p_position: Vector2, p_org: StringName, p_depth: int, p_kind: String, p_title: String) -> StoryProp:
	position = p_position
	org = p_org
	depth = p_depth
	kind = p_kind
	title = p_title
	name = "StoryProp"
	return self


func _ready() -> void:
	add_to_group("story_props")
	_prompt = WorldPrompt.new()
	_prompt.position = Vector2(0, -22)
	_prompt.color = GLOW
	add_child(_prompt)


func _physics_process(delta: float) -> void:
	_t += delta
	if _taken:
		return
	var near := false
	for p in PlayerRegistry.get_alive_players():
		var d := p.global_position.distance_to(global_position)
		if d <= LABEL_RADIUS:
			near = true
		if d <= PICKUP_RADIUS:
			take(p)
			return
	_prompt.text = title.to_upper() if near else ""
	queue_redraw()


## Picked up by a contestant (or a scenario check): emits story_found once and fades out.
func take(by: Node) -> void:
	if _taken:
		return
	_taken = true
	_prompt.text = ""
	EventBus.story_found.emit(by, org, depth)
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.4)
	tween.parallel().tween_property(self, "position:y", position.y - 10.0, 0.4)
	tween.tween_callback(queue_free)


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 2.5)
	# Spotlight pool on the floor.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, 15.0, Color(GLOW, 0.10 + 0.08 * pulse))
	FastDraw.disc(self, Vector2.ZERO, 9.0, Color(GLOW, 0.16 + 0.08 * pulse))
	draw_set_transform(Vector2.ZERO)
	var bob := -6.0 - 2.0 * sin(_t * 2.0)
	var paper: Color = PAPER.get(kind, PAPER.memo)
	# Shadow, then the page floating above it, tilted a little.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, 5.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2(0, bob), sin(_t * 1.3) * 0.12)
	if kind == "ledger":
		draw_rect(Rect2(-6, -8, 12, 15), paper)
		draw_rect(Rect2(-6, -8, 2, 15), paper.darkened(0.35))
		draw_rect(Rect2(-2, -4, 6, 1), Color(0.95, 0.8, 0.4))
		draw_rect(Rect2(-6, -8, 12, 15), Color(0, 0, 0, 0.5), false, 1.0)
	else:
		draw_rect(Rect2(-5, -8, 10, 14), paper)
		draw_rect(Rect2(-5, -8, 10, 14), Color(0, 0, 0, 0.35), false, 1.0)
		for i in 4:
			draw_rect(Rect2(-3, -5 + i * 3, 6 - (i % 2) * 2, 1), INK)
		match kind:
			"script":
				draw_rect(Rect2(-4, -7, 1, 1), Color(0.6, 0.5, 0.2))
				draw_rect(Rect2(-4, 4, 1, 1), Color(0.6, 0.5, 0.2))
			"letter", "deed":
				FastDraw.disc(self, Vector2(0, 4), 2.0, Color(0.7, 0.1, 0.12))
			"memo", "timesheet", "report":
				draw_rect(Rect2(-5, -8, 10, 2), Color(0.85, 0.25, 0.25) if kind == "memo" else Color(0.3, 0.5, 0.8))
			"slide":
				draw_rect(Rect2(-3, -1, 2, 4), Color(0.3, 0.6, 1.0))
				draw_rect(Rect2(0, -3, 2, 6), Color(0.3, 0.6, 1.0))
	draw_set_transform(Vector2.ZERO)
	# A few sparkles so it reads as "pick me up" in the dark.
	for i in 3:
		var a := _t * 1.7 + i * TAU / 3.0
		var at := Vector2(cos(a) * 9.0, bob - 2.0 + sin(a) * 4.0)
		draw_rect(Rect2(at - Vector2.ONE * 0.5, Vector2.ONE), Color(GLOW, 0.5 + 0.5 * sin(_t * 4.0 + i)))
