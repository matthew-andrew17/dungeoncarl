class_name GuildHall
extends GreenRoom
## A class Guild Hall (replaced The Lot's Training Guild): a safe room met on floors from the Casting
## Call on. Same union rules as the Green Room (no violence, doors keep enemies out) but no save and
## no shop: its coach (a LotKiosk) sells skill ranks for gold. Each contestant is served by their own
## class's guild (Sweat Lodge, Burn Ward, ...), which opens once a contestant of that class has
## retired; the tier (that class's retirement stars) is how many ranks each may buy per floor.

const ACCENT := Color(1.0, 0.62, 0.3)
const HALL_TINT := Color(1.0, 0.6, 0.25, 0.11)
const HALL_EDGE := Color(1.0, 0.7, 0.35, 0.5)

var coach: LotKiosk:
	set(value):
		coach = value
		if coach:
			coach.open = open_for
## Ranks bought this floor, "p<index>" -> count (the run checkpoint's "guild" entry, so reloading the
## floor doesn't refill it).
var ledger: Dictionary = {}


func _ready() -> void:
	add_to_group("safe_zones")
	add_to_group("guild_halls")
	_sign = WorldPrompt.new()
	_sign.text = "GUILD HALL - MEMBERS ONLY, NO VIOLENCE"
	_sign.color = ACCENT
	_sign.position = map.cell_to_world(rect.position) + Vector2(0, -12)
	add_child(_sign)


## No autosave and no Green Room events: a Guild Hall is only a safe room with a coach. The sign says
## whether it serves anyone on the cast.
func _physics_process(_delta: float) -> void:
	var open := any_open()
	_sign.text = "GUILD HALL - MEMBERS ONLY, NO VIOLENCE" if open else "GUILD HALL - CLOSED UNTIL A RETIREE COACHES"
	_sign.color = ACCENT if open else Color(0.62, 0.6, 0.66)


## True when the hall serves someone: a living contestant whose class guild is open (a retiree of that
## class coaches). Closed halls keep their furniture under dust sheets.
static func any_open() -> bool:
	if Profile.active == null:
		return false
	for p in PlayerRegistry.get_alive_players():
		var klass := class_for(p as PlayerCharacter)
		if klass and Profile.active.guild_tier(klass.id) > 0:
			return true
	return false


func _draw() -> void:
	_draw_zone(HALL_TINT, HALL_EDGE)
	_draw_rug(Color(0.16, 0.3, 0.55, 0.85), Color(0.92, 0.92, 0.88, 0.85), true)


## The guild serving this contestant (their class; unclassed contestants have none yet).
static func class_for(pc: PlayerCharacter) -> ClassDefinition:
	return pc.build.class_def() if pc and pc.build.has_class() else null


func bought(pc: PlayerCharacter) -> int:
	return int(ledger.get("p%d" % pc.player_index, 0))


func open_for(pc: PlayerCharacter) -> LotMenu:
	var klass := class_for(pc)
	var profile := Profile.active
	var tier := profile.guild_tier(klass.id) if klass and profile else 0
	var title := ("%s  (tier %d)" % [klass.guild_name.to_upper(), tier]) if klass else "GUILD HALL"
	var said := ""
	if klass == null:
		said = "The System AI: \"Members only. You aren't a member of anything yet. The Casting Call fixes that.\""
	elif tier <= 0:
		said = "The System AI: \"%s is closed. It opens when a %s retires and comes back to coach. Win a season as one, then choose Retire.\"" % [
			klass.guild_name, klass.display_name]
	else:
		var who := str(profile.guild_coach(klass.id).get("name", "The coach"))
		said = "%s: \"%s\"" % [who, klass.guild_line]
	var menu := LotMenu.new().setup(title, said, ACCENT, rows_for.bind(pc), func() -> String:
		return "P%d gold $%d   Ranks bought here this floor: %d of %d" % [pc.player_index + 1, pc.gold, bought(pc), tier])
	menu.saves_profile = false
	get_tree().current_scene.add_child(menu)
	EventBus.tip_moment.emit("booth_guild_coach")
	return menu


func rows_for(pc: PlayerCharacter) -> Array:
	var klass := class_for(pc)
	var tier := Profile.active.guild_tier(klass.id) if klass and Profile.active else 0
	var rows: Array = []
	if klass == null or tier <= 0:
		rows.append({"text": "Closed", "color": Color(0.6, 0.6, 0.68),
			"detail": "Retire a contestant of this class (win a season, then Retire on the summary) to open its Guild Hall for every future season."})
		return rows
	for id: StringName in MetaRules.guild_skills(pc.build):
		var def := GameContent.skill(id)
		var rank := pc.build.rank(id)
		var cost := MetaRules.guild_rank_cost(rank)
		var blocker := ""
		if bought(pc) >= tier:
			blocker = "Tier %d: %d rank%s per floor. Retire more %ss to raise it." % [tier, tier, "" if tier == 1 else "s", klass.display_name]
		elif pc.gold < cost:
			blocker = "Needs $%d." % cost
		rows.append({"text": "%s: rank %d -> %d  -  $%d" % [def.display_name, rank, rank + 1, cost], "color": def.color,
			"detail": def.description, "blocker": blocker,
			"action": func() -> String: return buy(pc, id)})
	if rows.is_empty():
		rows.append({"text": "Nothing left to teach", "detail": "Every skill you know is at its max rank. The coach is impressed, then suspicious."})
	return rows


## Buys one rank of `skill` for gold. Returns the status line.
func buy(pc: PlayerCharacter, skill: StringName) -> String:
	var klass := class_for(pc)
	var tier := Profile.active.guild_tier(klass.id) if klass and Profile.active else 0
	var cost := MetaRules.guild_rank_cost(pc.build.rank(skill))
	if tier <= 0 or bought(pc) >= tier or pc.gold < cost or not MetaRules.guild_skills(pc.build).has(skill):
		return "No."
	if not pc.build.rank_up(skill):
		return "No."
	pc.gold -= cost
	ledger["p%d" % pc.player_index] = bought(pc) + 1
	pc.refresh_build()
	EventBus.guild_rank_bought.emit(pc, skill)
	return "%s is now rank %d. Practise it on something that deserves it." % [GameContent.skill(skill).display_name, pc.build.rank(skill)]
