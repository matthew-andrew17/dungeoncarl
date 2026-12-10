class_name StoryDocument
extends PanelContainer
## The story item a contestant just picked up (StoryProp), held up to the camera: a sheet of paper
## with the document's title and text, and where it was filed. Doesn't pause; it slides in beside the
## action, stays long enough to read and fades. A newer one replaces it.

const WIDTH := 210.0
const PAPER := Color(0.95, 0.93, 0.86)
const INK := Color(0.13, 0.12, 0.16)
## Header strip colour by kind (matches the prop's look in the world).
const STRIP := {"memo": Color(0.8, 0.22, 0.22), "script": Color(0.75, 0.6, 0.15), "letter": Color(0.55, 0.12, 0.14),
	"report": Color(0.25, 0.45, 0.75), "ledger": Color(0.45, 0.28, 0.16), "slide": Color(0.2, 0.5, 0.95),
	"timesheet": Color(0.25, 0.45, 0.75), "deed": Color(0.55, 0.12, 0.14)}

var hold := 6.0
## Held by a dialogue box: fades in and stays until the box takes it down.
var stays := false


func setup(kind: String, title: String, text: String, chapter_title: String, tag := "STORY ITEM") -> StoryDocument:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("story_documents")
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = STRIP.get(kind, STRIP.memo)
	style.border_width_top = 6
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 4
	style.shadow_offset = Vector2(2, 3)
	style.content_margin_left = 9
	style.content_margin_right = 9
	style.content_margin_top = 5
	style.content_margin_bottom = 6
	add_theme_stylebox_override("panel", style)
	custom_minimum_size.x = WIDTH
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	add_child(col)
	col.add_child(Broadcast.wrapped(("%s  -  %s" % [chapter_title, tag]).to_upper(), 6, Color(style.border_color, 0.9), WIDTH - 18, &"bold"))
	col.add_child(Broadcast.wrapped(title.to_upper(), 16, INK, WIDTH - 18, &"head"))
	var rule := ColorRect.new()
	rule.color = Color(INK, 0.35)
	rule.custom_minimum_size = Vector2(WIDTH - 18, 1)
	col.add_child(rule)
	for line in text.split(" / "):
		col.add_child(Broadcast.wrapped(line.strip_edges(), 8, INK, WIDTH - 18))
	col.add_child(Broadcast.wrapped("Filed: Pause > The Show > Quests", 6, Color(INK, 0.55), WIDTH - 18, &"bold"))
	hold = StoryBook.read_time(text) + 2.0
	rotation_degrees = -1.5
	return self


func _ready() -> void:
	modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, 0.2)
	tween.parallel().tween_property(self, "position:x", position.x, 0.25).from(position.x + 40.0)
	if stays:
		return
	tween.tween_interval(hold)
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	tween.tween_callback(queue_free)
