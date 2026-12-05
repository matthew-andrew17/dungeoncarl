class_name LotHub
extends Node
## The Lot (M5, GAME_DESIGN §8): the walkable studio backlot between seasons. main.gd builds the map
## from ROWS (no fog, no monsters, no run) and this node puts up the booths: the Stage Door (pick a
## show and species, start or resume a season), Accounts Payable (unlocks), the Wall of Fame, the
## Training Guild and Merch Store (opened by retirees), the Gravemark Prop Master and the Network Door
## (central thread), plus every retiree standing about. A banner shows Residuals and Fame.

## True while the game scene should build The Lot instead of a floor (static: survives reloads).
static var pending := false
## --lot is read once, so starting a season from The Lot doesn't send you straight back.
static var arg_consumed := false

const ROWS := [
	"##########################",
	"#........................#",
	"#........................#",
	"#..O..................O..#",
	"#........................#",
	"#........................#",
	"#........................#",
	"#...........P............#",
	"#........................#",
	"#........................#",
	"#..O..................O..#",
	"#........................#",
	"#........................#",
	"##########################",
]
const FLOOR_COLORS := [Color("4a4038"), Color("463d36"), Color("4d443a")]
const WALL_COLORS := [Color("7a6a5a"), Color("5c4f43"), Color("463b32")]
const STAGE_DOOR := Vector2i(12, 2)
const ACCOUNTS := Vector2i(6, 11)
const FAME_WALL := Vector2i(19, 11)
const TRAINING := Vector2i(5, 4)
const MERCH := Vector2i(20, 4)
const PROP_MASTER := Vector2i(19, 7)
const NETWORK := Vector2i(12, 12)
const STAGE_COLOR := Color(1.0, 0.85, 0.3)
const ACCOUNTS_COLOR := Color(0.55, 0.9, 1.0)
const FAME_COLOR := Color(1.0, 0.6, 0.85)
const TRAINING_COLOR := Color(1.0, 0.55, 0.35)
const MERCH_COLOR := Color(0.6, 1.0, 0.6)
const PROP_COLOR := Color(0.75, 0.6, 1.0)
const NETWORK_COLOR := Color(0.9, 0.9, 0.95)

var game: Node
var map: ArenaMap
var world: Node2D
var _banner: Label
var _confirm := ""


## The backlot's look, made in code (no floor generator runs here).
static func biome() -> BiomeDefinition:
	var b := BiomeDefinition.new()
	b.id = &"the_lot"
	b.display_name = "The Lot"
	b.floor_colors = PackedColorArray(FLOOR_COLORS)
	b.wall_colors = PackedColorArray(WALL_COLORS)
	return b


func setup(p_game: Node, p_map: ArenaMap, p_world: Node2D) -> LotHub:
	game = p_game
	map = p_map
	world = p_world
	return self


func _ready() -> void:
	add_to_group("lot_hub")
	var profile := Profile.active
	_kiosk(STAGE_DOOR, "Stage Door", ">", STAGE_COLOR, _open_stage)
	_kiosk(ACCOUNTS, "Accounts Payable", "R", ACCOUNTS_COLOR, _open_accounts)
	_kiosk(FAME_WALL, "Wall of Fame", "*", FAME_COLOR, _open_fame)
	if profile.facility_tier(&"training_guild") > 0:
		_kiosk(TRAINING, "Training Guild", "T", TRAINING_COLOR, _open_training)
	if profile.facility_tier(&"merch_store") > 0:
		_kiosk(MERCH, "Merch Store", "$", MERCH_COLOR, _open_merch)
	if profile.prop_master_open():
		_kiosk(PROP_MASTER, "Prop Master", "P", PROP_COLOR, _open_prop_master)
	_kiosk(NETWORK, "Network Door", "N", NETWORK_COLOR, _open_network)
	var counts := {}
	for i in profile.retirees.size():
		var r: Dictionary = profile.retirees[i]
		var facility := StringName(str(r.get("facility", "")))
		var anchor: Vector2i = {&"training_guild": TRAINING, &"merch_store": MERCH}.get(facility, Vector2i(12, 7))
		var n := int(counts.get(facility, 0))
		counts[facility] = n + 1
		var offset := Vector2i(2 + n % 3, n / 3 - 1) if facility != &"" else Vector2i(-3 + n % 6, 2 + n / 6)
		world.add_child(LotRetiree.new().setup(map.cell_to_world(anchor + offset), r, i))
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_banner = Label.new()
	_banner.add_theme_font_size_override("font_size", UiUtil.font_size(9))
	_banner.add_theme_color_override("font_color", STAGE_COLOR)
	_banner.add_theme_color_override("font_outline_color", Color.BLACK)
	_banner.add_theme_constant_override("outline_size", 4)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.position.y = 4
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	layer.add_child(_banner)
	_refresh_banner()
	if profile.seasons == 0 and profile.retirees.is_empty():
		get_tree().create_timer(1.0).timeout.connect(func() -> void:
			EventBus.announcer_line.emit("Welcome to The Lot. Walk to the Stage Door to start a season. Everything else here costs Residuals, which you don't have."))


func _kiosk(cell: Vector2i, label: String, glyph: String, color: Color, open: Callable) -> void:
	world.add_child(LotKiosk.new().setup(map.cell_to_world(cell), label, glyph, color, open))


func header() -> String:
	var p := Profile.active
	var next := MetaRules.next_title_at(p.fame())
	return "Residuals R%d   Fame %d: %s%s   Seasons %d" % [p.residuals, p.fame(), p.fame_title(),
		" (next at %d)" % next if next > 0 else "", p.seasons]


func _refresh_banner() -> void:
	if _banner:
		_banner.text = "THE LOT   -   %s" % header()


func _menu(title: String, blurb: String, color: Color, rows: Callable) -> LotMenu:
	_confirm = ""
	var menu := LotMenu.new().setup(title, blurb, color, rows, header)
	menu.changed.connect(_refresh_banner)
	game.add_child(menu)
	return menu


## Opens a booth by name (scenario runner and screenshots).
func open_booth(id: String) -> LotMenu:
	var opener: Callable = {"stage": _open_stage, "accounts": _open_accounts, "fame": _open_fame, "training": _open_training,
		"merch": _open_merch, "prop": _open_prop_master, "network": _open_network}.get(id, Callable())
	return opener.call(null) if opener.is_valid() else null


# --- Stage Door -------------------------------------------------------------------------------------

func _open_stage(_pc: PlayerCharacter) -> LotMenu:
	return _menu("STAGE DOOR", "The System AI: \"Pick a show. Pick a body. Sign here, here and, regrettably, here.\"", STAGE_COLOR, _stage_rows)


func _stage_rows() -> Array:
	var p := Profile.active
	var rows: Array = []
	if RunState.has_save():
		var saved := RunState.load_from()
		if saved:
			var org := GameContent.org(saved.org_id)
			rows.append({"text": "Resume: %s, floor %d of %d" % [org.display_name, saved.depth, saved.season_floors],
				"detail": "Your saved season, exactly where you left it.", "color": Color(0.6, 1.0, 0.7),
				"action": func() -> String: return _resume(saved)})
	var org := GameContent.org(RunState.chosen_org)
	if not p.is_available(&"org", org.id):
		RunState.chosen_org = p.available_orgs()[0]
		org = GameContent.org(RunState.chosen_org)
	var race := GameContent.race(RunState.chosen_race)
	if race == null or not p.is_available(&"race", race.id):
		RunState.chosen_race = p.available_races()[0]
		race = GameContent.race(RunState.chosen_race)
	var orgs := p.available_orgs()
	var races := p.available_races()
	rows.append({"text": "Show:  < %s >" % org.display_name, "color": org.accent,
		"detail": "%s. Show-runner: %s. \"%s\"\n%s%s" % [org.genre, org.showrunner_name, org.tagline, TitleScreen.org_summary(org), ""],
		"action": func() -> String: return _step_org(orgs, 1),
		"step": func(dir: int) -> String: return _step_org(orgs, dir)})
	rows.append({"text": "Species:  < %s >" % race.display_name, "color": Color(0.75, 0.9, 1.0),
		"detail": "%s\n%s\nMIG %d  AGI %d  INT %d  VIT %d  CHA %d" % [race.description, race.passive_text, race.might,
			race.agility, race.intellect, race.vitality, race.charisma],
		"action": func() -> String: return _step_race(races, 1),
		"step": func(dir: int) -> String: return _step_race(races, dir)})
	var replacing := RunState.has_save()
	rows.append({"text": "Start the season" if _confirm != "start" else "Start the season: sure? (replaces your save)",
		"color": STAGE_COLOR, "detail": "%d floors of %s. %s" % [org.season_floors, org.display_name, _outfit_note()],
		"action": func() -> String:
			if replacing and _confirm != "start":
				_confirm = "start"
				return "Press again to replace your saved season."
			_start()
			return ""})
	return rows


func _step_org(orgs: Array, dir: int) -> String:
	RunState.chosen_org = orgs[wrapi(orgs.find(RunState.chosen_org) + dir, 0, orgs.size())]
	return "" if orgs.size() > 1 else "Only one show is taking your calls. Accounts Payable sells introductions."


func _step_race(races: Array, dir: int) -> String:
	RunState.chosen_race = races[wrapi(races.find(RunState.chosen_race) + dir, 0, races.size())]
	return "" if races.size() > 1 else "Only humans on the books. Accounts Payable can fix that, for a fee."


## What the profile adds to a fresh contestant (Stage Door detail).
func _outfit_note() -> String:
	var p := Profile.active
	var bits := PackedStringArray()
	for attr: String in p.training:
		if int(p.training[attr]) > 0:
			bits.append("+%d %s" % [int(p.training[attr]), attr.capitalize()])
	if p.starting_skill != "":
		bits.append(GameContent.skill(StringName(p.starting_skill)).display_name)
	if p.has_perk(&"signing_bonus"):
		bits.append("$%d signing bonus" % MetaRules.SIGNING_BONUS_GOLD)
	if p.has_perk(&"union_rep"):
		bits.append("a union Bailout")
	if not p.preorder.is_empty():
		bits.append(str(p.preorder.get("name", "a pre-order")))
	for id: String in p.loadout:
		bits.append("%dx %s" % [int(p.loadout[id]), MetaRules.LOADOUT[StringName(id)].name])
	return "You start with: %s." % (", ".join(bits) if not bits.is_empty() else "your species' weapon and nothing else")


func _start() -> void:
	TitleScreen.begin_season()
	pending = false
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()


func _resume(saved: RunState) -> String:
	TitleScreen.resume_season(saved)
	pending = false
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()
	return ""


# --- Accounts Payable -------------------------------------------------------------------------------

func _open_accounts(_pc: PlayerCharacter) -> LotMenu:
	return _menu("ACCOUNTS PAYABLE", "The System AI: \"Residuals are paid after every season, win or lose. Spend them here. Refunds are a myth.\"",
		ACCOUNTS_COLOR, _accounts_rows)


func _accounts_rows() -> Array:
	var p := Profile.active
	var rows: Array = []
	for def: UnlockDefinition in GameContent.unlock_list():
		var bought := p.is_bought(def)
		rows.append({"text": "%s%s" % [def.display_name, "  (yours)" if bought else "  -  R%d%s" % [def.cost,
			", Fame %d" % def.fame if def.fame > 0 else ""]],
			"color": Color(0.6, 1.0, 0.7) if bought else Color.WHITE, "detail": def.description,
			"blocker": p.unlock_blocker(def),
			"action": func() -> String:
				return "Signed: %s. A copy of the contract has been lost for you." % def.display_name if p.buy_unlock(def) else "No."})
	if p.grandfathered:
		rows.append({"text": "Revoke grandfathered contracts" if _confirm != "revoke" else "Revoke: sure? Species and shows lock again",
			"color": Color(1.0, 0.6, 0.4),
			"detail": "You played before The Lot opened, so every species and show was signed over for free. Revoke that to earn them with Residuals instead. Perks you bought stay.",
			"action": func() -> String:
				if _confirm != "revoke":
					_confirm = "revoke"
					return "Press again to give it all back. Legal is thrilled."
				p.grandfathered = false
				_confirm = ""
				return "Contracts revoked. You now own exactly what you paid for."})
	return rows


# --- Wall of Fame -----------------------------------------------------------------------------------

func _open_fame(_pc: PlayerCharacter) -> LotMenu:
	return _menu("WALL OF FAME", "The System AI: \"Fame: best floors, wins, retirements and achievements, weighed by a committee of one.\"",
		FAME_COLOR, _fame_rows)


func _fame_rows() -> Array:
	var p := Profile.active
	var rows: Array = []
	var next := MetaRules.next_title_at(p.fame())
	rows.append({"text": "%s  (Fame %d)" % [p.fame_title(), p.fame()], "color": FAME_COLOR,
		"detail": "Next title at %d Fame." % next if next > 0 else "There are no higher titles. We checked. We're annoyed."})
	rows.append({"text": "Residuals earned, all time: R%d" % p.residuals_total, "detail": "Seasons filmed: %d." % p.seasons})
	for org: OrgDefinition in GameContent.org_list():
		var s := p.series_stats(org.id)
		rows.append({"text": "%s: %d played, %d won, best floor %d" % [org.display_name, int(s.played), int(s.victories), int(s.best_floor)],
			"color": org.accent, "detail": "Pays x%.2f Residuals.%s" % [org.residuals_mult,
				" Winning earns the %s." % org.victory_key_name if org.victory_key_name != "" else ""]})
	for r in p.retirees:
		var klass := GameContent.get_class_def(StringName(str(r.get("class", ""))))
		rows.append({"text": "%s, %s %s (%d star%s)" % [r.get("name", "?"), GameContent.race(StringName(str(r.get("race", "human")))).display_name,
			klass.display_name if klass else "Contestant", int(r.get("stars", 1)), "" if int(r.get("stars", 1)) == 1 else "s"],
			"color": Color(1.0, 0.9, 0.6), "detail": "Retired after a level %d win on %s. Now at the %s.%s" % [int(r.get("level", 1)),
				GameContent.org(StringName(str(r.get("org", "")))).display_name, MetaRules.facility_name(StringName(str(r.get("facility", "")))),
				" Signature item: %s." % (r.item as Dictionary).get("name", "") if not (r.get("item", {}) as Dictionary).is_empty() else ""]})
	if p.retirees.is_empty():
		rows.append({"text": "No retirees yet", "color": Color(0.6, 0.6, 0.68),
			"detail": "Win a season and choose Retire on the summary screen: your contestant becomes an NPC here and opens a facility (Fighters and Pyromancers: Training Guild; Hunters and the unclassed: Merch Store)."})
	return rows


# --- Training Guild ---------------------------------------------------------------------------------

func _open_training(_pc: PlayerCharacter) -> LotMenu:
	var coaches := Profile.active.retirees_at(&"training_guild")
	var coach := str(coaches[0].get("name", "A coach")) if not coaches.is_empty() else "A coach"
	return _menu("TRAINING GUILD  (tier %d)" % Profile.active.facility_tier(&"training_guild"),
		"%s: \"%s\"" % [coach, MetaRules.bark(&"training_guild", Profile.active.seasons)], TRAINING_COLOR, _training_rows)


func _training_rows() -> Array:
	var p := Profile.active
	var rows: Array = []
	for attr: StringName in Attributes.ALL:
		var level := p.drill_level(attr)
		rows.append({"text": "Drill %s: +%d  -  R%d" % [String(attr).capitalize(), level, MetaRules.drill_cost(level + 1)],
			"detail": "Every new contestant starts with +1 %s per drill level (now +%d; this tier allows +%d)." % [
				String(attr).capitalize(), level, p.facility_tier(&"training_guild")],
			"blocker": p.drill_blocker(attr),
			"action": func() -> String:
				return "Drilled. Your future selves will be marginally less soft." if p.buy_drill(attr) else "No."})
	for id: StringName in GameContent.generic_skills():
		var skill := GameContent.skill(id)
		var taught := p.starting_skill == String(id)
		rows.append({"text": "Teach %s%s" % [skill.display_name, "  (taught)" if taught else "  -  R%d" % MetaRules.STARTING_SKILL_COST],
			"color": Color(0.6, 1.0, 0.7) if taught else Color.WHITE,
			"detail": "%s\nNew contestants start with it learned. One at a time; teaching another replaces it." % skill.description,
			"blocker": p.starting_skill_blocker(id),
			"action": func() -> String:
				return "Curriculum updated: %s." % skill.display_name if p.buy_starting_skill(id) else "No."})
	return rows


# --- Merch Store ------------------------------------------------------------------------------------

func _open_merch(_pc: PlayerCharacter) -> LotMenu:
	var clerks := Profile.active.retirees_at(&"merch_store")
	var clerk := str(clerks[0].get("name", "A clerk")) if not clerks.is_empty() else "A clerk"
	return _menu("MERCH STORE  (tier %d)" % Profile.active.facility_tier(&"merch_store"),
		"%s: \"%s\"" % [clerk, MetaRules.bark(&"merch_store", Profile.active.seasons)], MERCH_COLOR, _merch_rows)


func _merch_rows() -> Array:
	var p := Profile.active
	var tier := p.facility_tier(&"merch_store")
	var rows: Array = []
	if not p.preorder.is_empty():
		rows.append({"text": "On order: %s" % p.preorder.get("name", ""), "color": Color(0.6, 1.0, 0.7),
			"detail": "Player 1 gets it at the start of the next season."})
	for i in p.retirees.size():
		var r: Dictionary = p.retirees[i]
		if (r.get("item", {}) as Dictionary).is_empty():
			continue
		var item := MetaRules.replica(Item.from_dict(r.item), tier)
		rows.append({"text": "%s (%s)  -  R%d" % [item.name, item.rarity_name(), MetaRules.replica_cost(item.rarity)],
			"color": item.color(), "detail": "%s's signature piece. %s\n%s" % [r.get("name", "?"), ", ".join(item.describe_lines()),
				"Tier %d copies are capped at %s." % [tier, Item.RARITY_NAMES[MetaRules.replica_rarity_cap(tier)]]],
			"blocker": p.preorder_blocker(i),
			"action": func() -> String:
				return "Pre-ordered. Ships in one season, or never, depending." if p.buy_preorder(i) else "No."})
	for id: StringName in MetaRules.LOADOUT:
		var entry: Dictionary = MetaRules.LOADOUT[id]
		rows.append({"text": "%s  (%d/%d)  -  R%d" % [entry.name, int(p.loadout.get(String(id), 0)), int(entry.max), int(entry.cost)],
			"detail": "Starting kit for player 1's next season only.", "blocker": p.loadout_blocker(id),
			"action": func() -> String:
				return "Added to your starting kit." if p.buy_loadout(id) else "No."})
	return rows


# --- Central thread ---------------------------------------------------------------------------------

func _open_prop_master(_pc: PlayerCharacter) -> LotMenu:
	return _menu("GRAVEMARK PROP MASTER", "The Prop Master: \"Don't tell the director. This is the only copy of the script. Well. One of nine.\"",
		PROP_COLOR, _prop_rows)


func _prop_rows() -> Array:
	var p := Profile.active
	var key := MetaRules.PROP_MASTER_KEY
	if p.has_key(key):
		return [{"text": "%s  (yours)" % MetaRules.PROP_MASTER_KEY_NAME, "color": Color(0.6, 1.0, 0.7),
			"detail": "Keep it away from the Network Door until you have the lanyard too. Or do. I'm a prop master, not a cop."}]
	return [{"text": "%s  -  R%d" % [MetaRules.PROP_MASTER_KEY_NAME, MetaRules.PROP_MASTER_COST], "color": PROP_COLOR,
		"detail": "One of the keys to the Network Door.",
		"blocker": "" if p.residuals >= MetaRules.PROP_MASTER_COST else "Needs R%d." % MetaRules.PROP_MASTER_COST,
		"action": func() -> String:
			if p.spend(MetaRules.PROP_MASTER_COST):
				p.grant_key(key)
				return "Script acquired. Do not read the ending."
			return "No."}]


static func key_name(key: StringName) -> String:
	for org: OrgDefinition in GameContent.org_list():
		if org.victory_key == key:
			return org.victory_key_name
	return MetaRules.PROP_MASTER_KEY_NAME if key == MetaRules.PROP_MASTER_KEY else String(key).capitalize()


static func key_hint(key: StringName) -> String:
	for org: OrgDefinition in GameContent.org_list():
		if org.victory_key == key:
			return "Win a %s season." % org.display_name
	return "Sold by the Gravemark Prop Master, who turns up once a Gravemark season reaches floor %d." % MetaRules.PROP_MASTER_FLOOR


func _open_network(_pc: PlayerCharacter) -> LotMenu:
	return _menu("THE NETWORK DOOR", "The System AI: \"Staff only. Staff of every show. You are not staff. But you could collect the badges.\"",
		NETWORK_COLOR, _network_rows)


func _network_rows() -> Array:
	var p := Profile.active
	var rows: Array = []
	for key in MetaRules.NETWORK_KEYS:
		rows.append({"text": "%s: %s" % [key_name(key), "held" if p.has_key(key) else "missing"],
			"color": Color(0.6, 1.0, 0.7) if p.has_key(key) else Color(0.6, 0.6, 0.68), "detail": key_hint(key)})
	if p.has_key(MetaRules.NETWORK_OPENED):
		rows.append({"text": "The door is open", "color": NETWORK_COLOR,
			"detail": "Behind it: the network's boardroom, a whiteboard of future shows and an empty chair with your name misspelled on it. (Season 2 content: M8.)"})
	else:
		rows.append({"text": "Open the Network Door", "color": NETWORK_COLOR,
			"detail": "Pays R%d and %d Fame. What's behind it is a future milestone's problem." % [MetaRules.NETWORK_REWARD, MetaRules.NETWORK_FAME],
			"blocker": "" if p.network_ready() else "You need every key.",
			"action": func() -> String:
				return "The door opens. Someone inside says \"oh no\". R%d paid for your discretion." % MetaRules.NETWORK_REWARD if p.open_network() else "No."})
	return rows
