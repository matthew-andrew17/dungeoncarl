class_name GuildCoach
extends LotKiosk
## The Guild Hall's coach: a painted oak lectern with the guild pennant (PropSprite "guild_lectern")
## and, behind it, the retired contestant who coaches there, drawn as they retired (species, class,
## gear: ContestantLook.for_retiree), like the retirees in The Lot. The coach is whoever coaches the
## class of the first contestant whose guild is open; with none, the lectern stands empty. Interact
## opens the Guild Hall's menu (GuildHall.open_for), as the kiosk did.

## How often the coach is re-checked (a co-op partner can arrive or die).
const RECHECK := 1.0

var coach_name := ""
var _figure: ActorSprite
var _check := 0.0


func setup_coach(p_position: Vector2) -> GuildCoach:
	setup(p_position, "Guild Coach", "", GuildHall.ACCENT, Callable())
	return self


func _ready() -> void:
	super()
	_prompt.position = Vector2(0, -46)


func _physics_process(delta: float) -> void:
	super(delta)
	_check -= delta
	if _check <= 0.0:
		_check = RECHECK
		_refresh_coach()
	if _figure:
		_figure.advance(delta)


func _refresh_coach() -> void:
	var data := {}
	if Profile.active:
		for p in PlayerRegistry.get_alive_players():
			var klass := GuildHall.class_for(p as PlayerCharacter)
			if klass and Profile.active.guild_tier(klass.id) > 0:
				data = Profile.active.guild_coach(klass.id)
				break
	var who := str(data.get("name", ""))
	if who == coach_name and (_figure != null) == not data.is_empty():
		return
	coach_name = who
	if _figure:
		_figure.queue_free()
		_figure = null
	idle_text = "GUILD COACH" if data.is_empty() else "COACH %s" % who.to_upper()
	if data.is_empty():
		queue_redraw()
		return
	var look := ContestantLook.for_retiree(data, GameContent.item_bases())
	_figure = ActorSprite.create(&"contestant")
	if _figure == null:
		return
	_figure.set_look(look)
	_figure.scale = Vector2(look.width, look.height)
	# Behind the lectern, over its left shoulder from the camera.
	_figure.show_behind_parent = true
	_figure.position = Vector2(5, -6)
	_figure.set_facing(Vector2(-0.5, 1.0))
	_figure.play(&"idle")
	add_child(_figure)
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2(0, 2), 11.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	if SpriteMeta.PROPS.has(&"guild_lectern"):
		PropSprite.draw(self, &"guild_lectern", Vector2(0, 4), Color.WHITE if _figure else Color(0.7, 0.7, 0.75))
		return
	super()
