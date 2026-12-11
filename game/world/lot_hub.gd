class_name LotHub
extends Node
## The Lot (M5, GAME_DESIGN §8): the studio's space deck between seasons. main.gd builds the deck from
## ROWS (no fog, no monsters, no run; the tiles are art/lot_art.py's space_lot set) and this node puts
## up the buildings: the Stage Door (pick a show, species, season and rerun, start or resume a season), the Studio
## Tour, Accounts Payable (unlocks), the Wall of Fame, the staffed facilities (the Merch Store and
## Craft Services: closed until a retiree is hired at their Help Wanted sign, Profile.hire), the
## Gravemark Prop Master (a construction plot until it opens), the Network Door (central thread) and the
## Tavern (the Holding Pen, CAMPAIGN.md C0: a hired barman serves one season-long dish a season).
## Retirees looking for work sit about the Tavern and wander out to the Plaza and back; crew drones fly
## about and the System AI makes announcements.
## A guide beacon hangs over the booth Profile.next_step_booth() names; a Lot HUD replaces the run's.

## True while the game scene should build The Lot instead of a floor (static: survives reloads).
static var pending := false
## --lot is read once, so starting a season from The Lot doesn't send you straight back.
static var arg_consumed := false

## The deck plan (rows, building cells, districts, furniture) is LotLayout.
const ROWS := LotLayout.ROWS
const DRONES := 3
## Buildings show their names to players within this many pixels.
const NAME_RANGE := 140.0
const FLOOR_COLORS := [Color("2c3240"), Color("303747"), Color("343c4c")]
const WALL_COLORS := [Color("7d8798"), Color("566072"), Color("3d4555")]
## Seconds between the System AI's deck announcements (the first comes sooner).
const PA_FIRST := 14.0
## Seconds between retirees leaving the Tavern for a stroll round the Plaza, and how long they stay out.
const OUTING_EVERY := Vector2(8.0, 15.0)
const OUTING_STAY := Vector2(14.0, 26.0)
const PA_EVERY := Vector2(38.0, 60.0)
const PA_LINES := [
	"Attention, deck personnel: the airlock is not a shortcut. It is, technically, an exit.",
	"Reminder: oxygen is provided as a courtesy and may be withdrawn for scheduling reasons.",
	"Lost property: one left boot, one will to live. Claim both at Accounts Payable. Fees apply.",
	"Artificial gravity will be adjusted at the top of the hour. Secure your drinks and your dignity.",
	"Today's starfield is a projection. The real one wanted residuals.",
	"Retirees are reminded that loitering is a privilege, not a pension.",
	"A maintenance drone was reported missing. It was not missing. It was avoiding you.",
	"Help Wanted signs are not decorative. Neither, regrettably, are you.",
	"Craft Services would like everyone to know the soup is 'mostly' synthetic.",
	"The Network Door is staff only. Every badge you collect makes that sentence less true.",
	"The Holding Pen reminds patrons that one dish per season is a rule, not a dare.",
]
## The System AI, as you step into the Tavern (one per visit, in turn).
const TAVERN_LINES := [
	"The Holding Pen. Real wood, real fire, real people with nowhere else to be. Wipe your feet.",
	"Welcome back to the Holding Pen. The fire is load-bearing. Do not ask what it burns.",
	"The Holding Pen: where careers come to sit down. Mind the floorboards; they remember everyone.",
	"You are in the Tavern. Everyone here was somebody once. Some of them still insist on it.",
]
const TOUR_COLOR := Color(0.55, 0.95, 1.0)
const STAGE_COLOR := Color(1.0, 0.85, 0.3)
const ACCOUNTS_COLOR := Color(0.55, 0.9, 1.0)
const FAME_COLOR := Color(0.8, 0.65, 1.0)
const MERCH_COLOR := Color(1.0, 0.55, 0.8)
const CRAFT_COLOR := Color(1.0, 0.7, 0.35)
const TAVERN_COLOR := Color(1.0, 0.62, 0.37)
const HELP_COLOR := Color(1.0, 0.82, 0.3)
const PROP_COLOR := Color(0.75, 0.6, 1.0)
const NETWORK_COLOR := Color(1.0, 0.45, 0.45)
const BUILD_COLOR := Color(0.7, 0.75, 0.6)

var game: Node
var map: ArenaMap
var world: Node2D
## Booth id (as Profile.next_step_booth names them) -> its LotKiosk, for the guide beacon.
var booths: Dictionary = {}
## Staffed facility id -> [its building, its Help Wanted sign] (they light up or close as staff change).
var facilities: Dictionary = {}
var beacon: Beacon
var minimap: Minimap
## One LotRetiree per Profile.retirees entry (same order).
var retirees: Array[LotRetiree] = []
var _pointer: Pointer
var _hud_title: Label
var _hud_stats: Label
var _hud_next: Label
var _confirm := ""
var _pa_left := PA_FIRST
var _pa_index := 0
var _outing_left := OUTING_EVERY.x
## Retiree index -> seconds left on their stroll round the Plaza (then they walk back to the Tavern).
var _away: Dictionary = {}
var _in_tavern := false
var _tavern_line := 0


## The deck's look, made in code (no floor generator runs here): the space_lot tiles.
static func biome() -> BiomeDefinition:
	var b := BiomeDefinition.new()
	b.id = &"the_lot"
	b.display_name = "The Lot"
	b.floor_colors = PackedColorArray(FLOOR_COLORS)
	b.wall_colors = PackedColorArray(WALL_COLORS)
	b.pit_colors = PackedColorArray([Color("05060d"), Color("1a2040")])
	b.tile_art = &"space_lot"
	return b


func setup(p_game: Node, p_map: ArenaMap, p_world: Node2D) -> LotHub:
	game = p_game
	map = p_map
	world = p_world
	return self


func _ready() -> void:
	add_to_group("lot_hub")
	add_child(Starfield.new())
	var profile := Profile.active
	var L := LotLayout
	_build_tavern()
	_building(&"studio_tour", L.TOUR, "Studio Tour", &"studio_tour", TOUR_COLOR, _open_tour)
	_building(&"stage_door", L.STAGE_DOOR, "Stage Door", &"stage_door", STAGE_COLOR, _open_stage)
	_building(&"wall_of_fame", L.FAME_WALL, "Wall of Fame", &"wall_of_fame", FAME_COLOR, _open_fame)
	# Staffed buildings: each with its Help Wanted sign beside it (booth id "help_<facility>").
	var colors := {&"accounts_payable": ACCOUNTS_COLOR, &"merch_store": MERCH_COLOR, &"craft_services": CRAFT_COLOR,
		&"tavern": TAVERN_COLOR}
	var openers := {&"accounts_payable": _open_accounts, &"merch_store": _open_merch, &"craft_services": _open_craft,
		&"tavern": _open_tavern}
	for facility in MetaRules.STAFFED:
		var cell := L.facility_cell(facility)
		# A closed facility's door is its Help Wanted menu (the menu itself checks; see _facility_menu).
		var help := func(_pc: PlayerCharacter) -> LotMenu: return _open_help(facility)
		var store := _building(facility, cell, MetaRules.facility_name(facility), facility, colors[facility], openers[facility])
		var sign := _building(StringName("help_" + facility), L.help_cell(facility), "Help Wanted: " + MetaRules.facility_name(facility),
			&"help_wanted", HELP_COLOR, help)
		facilities[facility] = [store, sign]
	if profile.prop_master_open():
		_building(&"prop_master", L.PROP_MASTER, "Prop Master", &"prop_master", PROP_COLOR, _open_prop_master)
	else:
		var plot := _building(&"prop_master", L.PROP_MASTER, "Construction Plot", &"construction", BUILD_COLOR, _open_construction)
		plot.idle_text = "CONSTRUCTION PLOT: UNDER CONSTRUCTION"
	_building(&"network_door", L.NETWORK, "Network Door", &"network_door", NETWORK_COLOR, _open_network,
		false)
	for d: Array in L.DECOR:
		world.add_child(LotProp.new().setup(_feet(d[1]), d[0]))
	for i in profile.retirees.size():
		var home := _retiree_home(i)
		var retiree := LotRetiree.new().setup(home[0], profile.retirees[i], i).wander(home[1])
		retiree.post = profile.post_of(i)
		retirees.append(retiree)
		world.add_child(retiree)
	for i in DRONES:
		world.add_child(Drone.new().setup(map, L.DRONE_AREA, i))
	_build_wayfinding()
	beacon = Beacon.new()
	world.add_child(beacon)
	_build_hud()
	_refresh_banner()
	if profile.seasons == 0 and profile.retirees.is_empty():
		get_tree().create_timer(1.0).timeout.connect(func() -> void:
			EventBus.announcer_line.emit("Welcome aboard The Lot, Station Deck 7. The Studio Tour explains things, if you read. The Stage Door, up the gold lane, starts a season. Follow the blinking arrow; everyone else does."))


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_pa_left -= delta
	if _pa_left <= 0.0:
		var rng := Rng.stream(&"lot_pa")
		_pa_left = rng.randf_range(PA_EVERY.x, PA_EVERY.y)
		_pa_index = (_pa_index + 1 + rng.randi_range(0, PA_LINES.size() - 2)) % PA_LINES.size()
		EventBus.announcer_line.emit("DECK PA: " + str(PA_LINES[_pa_index]))
	_tick_outings(delta)
	_tick_tavern_door()


## Stepping into the Tavern: the System AI says where you are (once per visit).
func _tick_tavern_door() -> void:
	var inside := false
	for player: Node2D in PlayerRegistry.get_players():
		if LotLayout.TAVERN_ROOM.has_point(map.world_to_cell(player.global_position)):
			inside = true
	if inside and not _in_tavern:
		EventBus.announcer_line.emit(str(TAVERN_LINES[_tavern_line % TAVERN_LINES.size()]))
		_tavern_line += 1
	_in_tavern = inside


## The Tavern is its own room: timber floorboards, a rug and warm lamplight laid over the deck plates
## (on the floor decal layer), wood wainscot and a hearth against its back walls.
func _build_tavern() -> void:
	var decals: Node = game.get("decals") if game else null
	(decals if decals else world).add_child(TavernFloor.new().setup(map))
	for w: Array in LotLayout.TAVERN_WALL:
		var art: StringName = w[0]
		var cell: Vector2i = w[1]
		# Half a cell back toward the wall the piece stands against: (x, y - 1/2) or (x - 1/2, y).
		var back := Vector2(8, -4) if String(art).begins_with("panel_ne") or art == &"fireplace" else Vector2(-8, -4)
		world.add_child(LotProp.new().setup(map.cell_to_world(cell) + back, art))
	# The door frame stands on the room side of the doorway, between its two cells.
	world.add_child(LotProp.new().setup(map.cell_to_world(LotLayout.TAVERN_DOOR[0]) + Vector2(0, 8), &"door_frame"))


## Comings and goings: now and then a retiree looking for work leaves the Tavern for a stroll round the
## Plaza, then walks back. At most half of them are out at once.
func _tick_outings(delta: float) -> void:
	var p := Profile.active
	for i: int in _away.keys():
		_away[i] = float(_away[i]) - delta
		if float(_away[i]) > 0.0:
			continue
		_away.erase(i)
		if i < retirees.size() and p.post_of(i) == &"":
			var home := _retiree_home(i)
			retirees[i].walk_to(map.find_path(retirees[i].position, home[0]), home[0], home[1])
	_outing_left -= delta
	if _outing_left > 0.0:
		return
	var rng := Rng.stream(&"lot_tavern")
	_outing_left = rng.randf_range(OUTING_EVERY.x, OUTING_EVERY.y)
	var idle := p.looking_for_work()
	var candidates: Array[int] = []
	for i in idle:
		if i < retirees.size() and not _away.has(i) and not retirees[i].is_commuting():
			candidates.append(i)
	if candidates.is_empty() or _away.size() >= maxi(1, idle.size() / 2):
		return
	var who := candidates[rng.randi_range(0, candidates.size() - 1)]
	var spot := map.cell_to_world(LotLayout.OUTINGS[rng.randi_range(0, LotLayout.OUTINGS.size() - 1)])
	retirees[who].walk_to(map.find_path(retirees[who].position, spot), spot, 18.0)
	_away[who] = rng.randf_range(OUTING_STAY.x, OUTING_STAY.y)


## Where a building on this cell stands: the bottom tip of the cell's diamond.
func _feet(cell: Vector2i) -> Vector2:
	return map.cell_to_world(cell) + Vector2(0, ArenaTiles.TILE_SIZE.y * 0.5 - 2.0)


## A booth: a painted building that opens a menu. id names it for the guide beacon (&"" = none).
func _building(id: StringName, cell: Vector2i, label: String, art: StringName, color: Color, open: Callable, dark := false) -> LotKiosk:
	var kiosk := LotKiosk.new().setup_building(_feet(cell), art, label, color, open, dark)
	# Buildings say their full name from across the deck (the painted signs are short: PAYABLE, PROPS).
	kiosk.idle_text = "" if art == &"studio_tour" else label.to_upper()
	kiosk.idle_range = NAME_RANGE
	world.add_child(kiosk)
	if id != &"":
		booths[id] = kiosk
	return kiosk


## How you find your way about the deck: lit floor lanes from the Plaza to every building, a signpost
## at each district's corridor mouth, and a minimap with every building on it (the map key enlarges it).
func _build_wayfinding() -> void:
	var lanes := Lanes.new()
	var decals: Node = game.get("decals") if game else null
	(decals if decals else world).add_child(lanes)
	for district: Dictionary in LotLayout.DISTRICTS:
		for lane: Array in district.lanes:
			lanes.add(map.cell_to_world(lane[0]), map.cell_to_world(lane[1]), district.color)
		world.add_child(Signpost.new().setup(_feet(district.sign), str(district.name), str(district.booths), district.color))
	var fog: FogOfWar = game.get("fog") if game else null
	if fog:
		minimap = Minimap.new()
		minimap.setup(map, fog, null)
		for id: StringName in booths:
			var kiosk: LotKiosk = booths[id]
			var text := MetaRules.facility_name(id) if facilities.has(id) else kiosk.label
			if String(id).begins_with("help_"):
				text = "Help Wanted"
			minimap.markers.append({"pos": kiosk.position, "color": kiosk.color, "label": text})
		add_child(minimap)


func header() -> String:
	var p := Profile.active
	var next := MetaRules.next_title_at(p.fame())
	return "Residuals R%d   Fame %d: %s%s   Seasons %d" % [p.residuals, p.fame(), p.fame_title(),
		" (next at %d)" % next if next > 0 else "", p.seasons]


## The Lot HUD (the run HUD's player panels are off here): who you are in the studio's eyes, top left,
## and the next step, top centre.
func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.05, 0.1, 0.82)
	style.border_color = Color(TOUR_COLOR, 0.6)
	style.set_border_width_all(1)
	style.set_content_margin_all(4)
	panel.add_theme_stylebox_override("panel", style)
	panel.position = Vector2(4, 4)
	layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -2)
	panel.add_child(box)
	_hud_title = _hud_label(9, TOUR_COLOR)
	_hud_title.text = "THE LOT  -  STATION DECK 7"
	box.add_child(_hud_title)
	_hud_stats = _hud_label(8, Color(0.9, 0.92, 1.0))
	box.add_child(_hud_stats)
	_hud_next = _hud_label(9, STAGE_COLOR)
	_hud_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_next.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layer.add_child(_hud_next)
	_hud_next.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_hud_next.offset_left = 150.0
	_hud_next.offset_right = -6.0
	_hud_next.offset_top = 5.0
	_pointer = Pointer.new()
	layer.add_child(_pointer)
	_pointer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var keys := _hud_label(7, Color(0.75, 0.8, 0.9))
	keys.text = "[%s] map" % Keybinds.short_label(&"map")
	box.add_child(keys)


func _hud_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", UiUtil.font_size(font_size))
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Where retiree i belongs: [world position, wander radius]. Staff stand at their facility (each at
## their own post, barely moving); everyone else hangs about the Tavern's tables, then the Backlot.
func _retiree_home(i: int) -> Array:
	var p := Profile.active
	var post := p.post_of(i)
	if post != &"":
		var staff := p.retirees_at(post)
		var k := maxi(0, staff.find(p.retirees[i]))
		return [map.cell_to_world(LotLayout.staff_cell(post, k)), 4.0]
	var n := maxi(0, p.looking_for_work().find(i))
	if n < LotLayout.LOUNGE.size():
		return [map.cell_to_world(LotLayout.LOUNGE[n]), 12.0]
	return [map.cell_to_world(LotLayout.overflow_cell(n - LotLayout.LOUNGE.size())), 10.0]


## After a hire: everyone whose home changed walks there (around the walls).
func _send_staff() -> void:
	var p := Profile.active
	# Retirees who joined while the Lot was up (scenario, dev tools) step off the shuttle on the Plaza.
	while retirees.size() < p.retirees.size():
		var arrival := map.cell_to_world(map.layout.spawn_cells[0])
		var retiree := LotRetiree.new().setup(arrival, p.retirees[retirees.size()], retirees.size())
		retirees.append(retiree)
		world.add_child(retiree)
	for i in mini(retirees.size(), p.retirees.size()):
		var retiree := retirees[i]
		var home := _retiree_home(i)
		var post := p.post_of(i)
		if post == retiree.post and ((home[0] as Vector2).distance_to(retiree.home) < 1.0 or _away.has(i)):
			continue
		_away.erase(i)
		retiree.post = post
		var path := map.find_path(retiree.position, home[0])
		retiree.walk_to(path, home[0], home[1])


## The HUD text and where the guide beacon hangs (after anything that can change the profile).
func _refresh_banner() -> void:
	var p := Profile.active
	for facility: StringName in facilities:
		var open := p.facility_tier(facility) > 0
		var temp := not open and MetaRules.TEMP_DESK.has(facility)
		var store: LotKiosk = facilities[facility][0]
		var sign: LotKiosk = facilities[facility][1]
		var state := "" if open else (" (temp desk)" if temp else " (closed: hire staff)")
		store.label = MetaRules.facility_name(facility) + state
		store.idle_text = MetaRules.facility_name(facility).to_upper() + ("" if open else (" (TEMP DESK)" if temp else " (CLOSED)"))
		store.set_dark(not open and not temp)
		var hiring := not p.looking_for_work().is_empty() and p.retirees_at(facility).size() < MetaRules.MAX_STAFF
		# The painted sign already says HELP WANTED, and it stands beside its facility.
		sign.idle_text = "HIRING" if hiring else ""
	_send_staff()
	if _hud_stats:
		var next := MetaRules.next_title_at(p.fame())
		_hud_stats.text = "R%d residuals\nFame %d: %s%s\nSeasons %d   Retirees %d" % [p.residuals, p.fame(), p.fame_title(),
			" (next %d)" % next if next > 0 else "", p.seasons, p.retirees.size()]
	var hint := p.next_step()
	if _hud_next:
		_hud_next.text = hint
		_hud_next.visible = hint != ""
	if beacon:
		beacon.target = booths.get(StringName(p.next_step_booth())) as Node2D
	if _pointer:
		_pointer.target = beacon.target if beacon else null


func _menu(id: String, title: String, blurb: String, color: Color, rows: Callable) -> LotMenu:
	_confirm = ""
	var menu := LotMenu.new().setup(title, blurb, color, rows, header)
	menu.changed.connect(_refresh_banner)
	game.add_child(menu)
	EventBus.tip_moment.emit("booth_" + id)
	return menu


## Opens a booth by name (scenario runner and screenshots): stage, tour, accounts, fame, merch, craft,
## tavern, help_accounts, help_merch, help_craft, help_tavern, prop (the Prop Master, or its construction
## plot) and network.
func open_booth(id: String) -> LotMenu:
	var openers := {"stage": _open_stage, "tour": _open_tour, "accounts": _open_accounts, "fame": _open_fame,
		"merch": _open_merch, "craft": _open_craft, "tavern": _open_tavern, "prop": _open_prop_master if Profile.active.prop_master_open() else _open_construction,
		"network": _open_network,
		"help_accounts": func(_pc: PlayerCharacter) -> LotMenu: return _open_help(&"accounts_payable"),
		"help_merch": func(_pc: PlayerCharacter) -> LotMenu: return _open_help(&"merch_store"),
		"help_craft": func(_pc: PlayerCharacter) -> LotMenu: return _open_help(&"craft_services"),
		"help_tavern": func(_pc: PlayerCharacter) -> LotMenu: return _open_help(&"tavern")}
	var opener: Callable = openers.get(id, Callable())
	return opener.call(null) if opener.is_valid() else null


# --- Studio Tour ------------------------------------------------------------------------------------

func _open_tour(_pc: PlayerCharacter) -> LotMenu:
	return _menu("studio_tour", "STUDIO TOUR", "The System AI: \"Welcome to orientation. It's mandatory, unpaid and, like you, brief.\"", TOUR_COLOR, _tour_rows)


## How the meta works, in four sections that follow a career (play, get paid, retire, staff the Lot),
## one topic a row with where it happens and where you stand on it.
func _tour_rows() -> Array:
	var p := Profile.active
	var classes := p.available_classes().map(func(k: ClassDefinition) -> String: return k.display_name)
	var casting := GameContent.org(&"velocorp").casting_call_floor
	var desk := p.facility_tier(&"accounts_payable")
	var staffed := PackedStringArray()
	for facility in MetaRules.STAFFED:
		staffed.append("%s %s" % [MetaRules.facility_name(facility), "tier %d" % p.facility_tier(facility) if p.facility_tier(facility) > 0
			else ("temp desk" if MetaRules.TEMP_DESK.has(facility) else "closed")])
	return [
		{"header": "1. START HERE", "color": TOUR_COLOR},
		{"text": "Getting around", "color": TOUR_COLOR, "detail": "You are on the Plaza. A corridor leads off each side to a district, signposted at its mouth, and a lit lane on the floor runs to every building: the Soundstages (Stage Door), the Front Office (Accounts Payable, Wall of Fame), the Commissary (Merch Store, Craft Services, and the Tavern through the doorway under its timber sign) and the Backlot (Prop Master, Network Door). The yellow arrow marks your next step; %s opens the map." % Keybinds.short_label(&"map")},
		{"text": "Seasons and shows", "color": STAGE_COLOR, "detail": "Where: the Stage Door (Soundstages).\nA season is one run: floors down to a boss, against the strike timer. Each show has its own rules, sets and pay rate. Pick the show, species and airing, then start or resume. You have filmed %d." % p.seasons},
		{"text": "Classes", "color": Color(1.0, 0.75, 0.5), "detail": "Where: the Casting Call, on floor %d of a season.\nEvery contestant starts unclassed. Basic classes are bought at Accounts Payable; advanced ones are earned by challenges. On your books: %s." % [casting, ", ".join(classes)]},
		{"header": "2. GETTING PAID", "color": ACCOUNTS_COLOR},
		{"text": "Residuals", "color": ACCOUNTS_COLOR, "detail": "Paid after every season, win or lose: floors, kills, achievements, levels, and a bonus for a win, times the show's pay rate. Spent at Accounts Payable. You hold R%d." % p.residuals},
		{"text": "Unlocks", "color": ACCOUNTS_COLOR, "detail": "Where: Accounts Payable (Front Office).\nSpecies, shows, classes and perks. Until someone staffs it, a temp kiosk sells only species and classes; staff open shows and perks, and more staff stars open the pricier lines. Accounts Payable is %s." % ("at tier %d" % desk if desk > 0 else "a temp desk")},
		{"text": "Fame", "color": FAME_COLOR, "detail": "Where: the Wall of Fame (Front Office).\nNot spent, just had: best floors, wins, retirements and achievements add up to a title. Some unlocks want Fame as well as Residuals. You are %s (%d)." % [p.fame_title(), p.fame()]},
		{"header": "3. RETIRING", "color": Color(1.0, 0.9, 0.6)},
		{"text": "Retirement", "color": Color(1.0, 0.9, 0.6), "detail": "Win a season, then choose Retire on the summary screen: your contestant moves onto the deck, looking exactly as they finished, and starts looking for work. %d retired so far." % p.retirees.size()},
		{"text": "Guild Halls", "color": GuildHall.ACCENT, "detail": "Where: in the dungeon, from the Casting Call on.\nEach retiree opens their class's Guild Hall: a safe side room where gold buys skill ranks. More retirement stars, a higher tier and more ranks per floor."},
		{"header": "4. STAFFING THE LOT", "color": HELP_COLOR},
		{"text": "Help Wanted", "color": HELP_COLOR, "detail": "Every store on the Lot runs on retirees: Accounts Payable first, then the Merch Store, Craft Services and the Tavern. Hire at the Help Wanted sign beside each one (up to %d staff; their stars set its tier). The new hire walks over and works there for good: once hired, a retiree keeps that job. Now: %s." % [MetaRules.MAX_STAFF, ", ".join(staffed)]},
		{"text": "Merch Store", "color": MERCH_COLOR, "detail": "Where: the Commissary.\nPre-order a replica of a retiree's signature item for your next season (the tier caps its rarity), and, at tier 2, prop flaming arrows."},
		{"text": "Craft Services", "color": CRAFT_COLOR, "detail": "Where: the Commissary.\nThe catering shuttle: health and mana potions for player 1's next starting kit."},
		{"text": "The Tavern", "color": TAVERN_COLOR, "detail": "Where: past the Commissary.\nThe Holding Pen, where retirees with no job sit about. Hire one as barman and it serves one dish a season, bought with Residuals: a buff for player 1's whole next season."},
		{"header": "5. THE BIG MYSTERY", "color": NETWORK_COLOR},
		{"text": "The Network Door", "color": NETWORK_COLOR, "detail": "Where: the far end of the Backlot.\nIt wants two keys: one for winning a Velocorp season, and a shooting script the Prop Master next to it sells once a Gravemark season gets far enough. Nobody knows what's behind it, which is the most honest thing about this studio."},
	]


# --- Stage Door -------------------------------------------------------------------------------------

func _open_stage(_pc: PlayerCharacter) -> LotMenu:
	return _menu("stage_door", "STAGE DOOR", "The System AI: \"Pick a show. Pick a body. Pick a season. Sign here, here and, regrettably, here.\"", STAGE_COLOR, _stage_rows)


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
	RunState.chosen_body = ContestantLook.body_or_default(RunState.chosen_body)
	rows.append({"text": "Body:  < %s >" % ContestantLook.BODY_LABELS[RunState.chosen_body], "color": Color(0.8, 0.85, 1.0),
		"detail": "How your contestant is drawn. Looks only; all gear fits either.",
		"action": func() -> String: return _step_body(1),
		"step": func(dir: int) -> String: return _step_body(dir)})
	var org_id := org.id
	var pick := TitleScreen.chosen_airing(org_id)
	var book := StoryBook.load_for(org_id, pick[0], pick[1])
	rows.append({"text": "Season:  < %d%s >" % [pick[0], ": " + book.title if not book.is_empty() else ""], "color": Color(1.0, 0.85, 0.5),
		"detail": TitleScreen.airing_detail(org_id),
		"action": func() -> String: return _step_season(org_id, 1),
		"step": func(dir: int) -> String: return _step_season(org_id, dir)})
	rows.append({"text": "Rerun:  < %s >" % ("Rerun %d" % pick[1] if pick[1] > 0 else "First airing"), "color": Color(1.0, 0.7, 0.4),
		"detail": TitleScreen.airing_detail(org_id),
		"action": func() -> String: return _step_rerun(org_id, 1),
		"step": func(dir: int) -> String: return _step_rerun(org_id, dir)})
	var replacing := RunState.has_save()
	rows.append({"text": "Start the season" if _confirm != "start" else "Start the season: sure? (replaces your save)",
		"color": STAGE_COLOR, "detail": "%d floors of %s. %s\nClasses on the books for the Casting Call: %s. Accounts Payable sells more." % [
			org.season_floors, org.display_name, _outfit_note(),
			", ".join(PackedStringArray(p.available_classes().map(func(c: ClassDefinition) -> String: return c.display_name)))],
		"action": func() -> String:
			if replacing and _confirm != "start":
				_confirm = "start"
				return "Press again to replace your saved season."
			_start()
			return ""})
	return rows


func _step_org(orgs: Array, dir: int) -> String:
	RunState.chosen_org = orgs[wrapi(orgs.find(RunState.chosen_org) + dir, 0, orgs.size())]
	RunState.chosen_season = -1
	RunState.chosen_rerun = -1
	return "" if orgs.size() > 1 else "Only one show is taking your calls. Accounts Payable sells introductions."


func _step_season(org_id: StringName, dir: int) -> String:
	if Profile.active.story_season(org_id) < 2:
		return "One season on the books. Win it and the next one opens, once the writers deliver it."
	TitleScreen.step_season(org_id, dir)
	return ""


func _step_rerun(org_id: StringName, dir: int) -> String:
	if Profile.active.rerun_cap(org_id, TitleScreen.chosen_airing(org_id)[0]) < 1:
		return "Nothing to rerun yet. Win this season and its reruns open, one per win."
	TitleScreen.step_rerun(org_id, dir)
	return ""


func _step_body(dir: int) -> String:
	var bodies := ContestantLook.BODY_TYPES
	RunState.chosen_body = bodies[wrapi(bodies.find(RunState.chosen_body) + dir, 0, bodies.size())]
	return ""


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
	if p.has_perk(&"writers_room"):
		bits.append("a level-up reroll and banish")
	if not p.preorder.is_empty():
		bits.append(str(p.preorder.get("name", "a pre-order")))
	for id: String in p.loadout:
		bits.append("%dx %s" % [int(p.loadout[id]), MetaRules.LOADOUT[StringName(id)].name])
	if p.tavern_order != "":
		bits.append("%s (%s)" % [MetaRules.TAVERN_MENU[StringName(p.tavern_order)].name, MetaRules.tavern_effect(StringName(p.tavern_order))])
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

## Staffed, a retiree serves you (tier = their stars); unstaffed, the temp kiosk sells the basics.
func _open_accounts(_pc: PlayerCharacter) -> LotMenu:
	var p := Profile.active
	if p.facility_tier(&"accounts_payable") > 0:
		return _facility_menu(&"accounts_payable", "ACCOUNTS PAYABLE", ACCOUNTS_COLOR, _accounts_rows)
	return _menu("accounts_payable", "ACCOUNTS PAYABLE  (temp desk)", "The temp kiosk: \"I SELL SPECIES AND CLASSES. FOR EVERYTHING ELSE, HIRE A HUMAN. OR A GOBLIN. I DON'T JUDGE. I CAN'T.\"",
		ACCOUNTS_COLOR, _accounts_rows)


func _accounts_rows() -> Array:
	var p := Profile.active
	var rows: Array = []
	for def: UnlockDefinition in GameContent.unlock_list():
		var bought := p.is_bought(def)
		var price := "  -  earned: %s" % MetaRules.challenge_text(def.challenge) if def.is_earned() \
			else "  -  R%d%s" % [def.cost, ", Fame %d" % def.fame if def.fame > 0 else ""]
		rows.append({"text": "%s%s" % [def.display_name, "  (yours)" if bought else price],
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
	return _menu("wall_of_fame", "WALL OF FAME", "The System AI: \"Fame: best floors, wins, retirements and achievements, weighed by a committee of one.\"",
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
			"color": Color(1.0, 0.9, 0.6), "detail": "Retired after a level %d win on %s. %s.%s" % [int(r.get("level", 1)),
				GameContent.org(StringName(str(r.get("org", "")))).display_name, _job_text(r),
				" Signature item: %s." % (r.item as Dictionary).get("name", "") if not (r.get("item", {}) as Dictionary).is_empty() else ""]})
	if p.retirees.is_empty():
		rows.append({"text": "No retirees yet", "color": Color(0.6, 0.6, 0.68),
			"detail": "Win a season and choose Retire on the summary screen: your contestant moves onto the deck, opens their class's Guild Hall in the dungeon (a safe room where gold buys skill ranks) and can be hired at a Help Wanted sign."})
	return rows


# --- Merch Store ------------------------------------------------------------------------------------

func _open_merch(_pc: PlayerCharacter) -> LotMenu:
	return _facility_menu(&"merch_store", "MERCH STORE", MERCH_COLOR, _merch_rows)


func _open_craft(_pc: PlayerCharacter) -> LotMenu:
	return _facility_menu(&"craft_services", "CRAFT SERVICES", CRAFT_COLOR, _craft_rows)


## A staffed facility's menu, greeted by its first staffer; closed, it's the Help Wanted sign instead.
func _facility_menu(facility: StringName, title: String, color: Color, rows: Callable) -> LotMenu:
	var p := Profile.active
	if p.facility_tier(facility) <= 0:
		return _open_help(facility)
	var staff := p.retirees_at(facility)
	var clerk := str(staff[0].get("name", "A clerk"))
	return _menu(String(facility), "%s  (tier %d)" % [title, p.facility_tier(facility)],
		"%s: \"%s\"" % [clerk, MetaRules.bark(facility, p.seasons)], color, rows)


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
	rows.append_array(_loadout_rows(&"merch_store"))
	return rows


func _craft_rows() -> Array:
	return _loadout_rows(&"craft_services")


# --- Tavern -----------------------------------------------------------------------------------------

func _open_tavern(_pc: PlayerCharacter) -> LotMenu:
	return _facility_menu(&"tavern", "THE HOLDING PEN", TAVERN_COLOR, _tavern_rows)


## The dish of the season (one order, eaten by player 1's next contestant) and who is drinking here.
func _tavern_rows() -> Array:
	var p := Profile.active
	var rows: Array = []
	if p.tavern_order != "":
		var ordered: Dictionary = MetaRules.TAVERN_MENU[StringName(p.tavern_order)]
		rows.append({"text": "On order: %s" % ordered.name, "color": Color(0.6, 1.0, 0.7),
			"detail": "Player 1's next contestant eats it before the season starts: %s, all season." % MetaRules.tavern_effect(StringName(p.tavern_order))})
	for id: StringName in MetaRules.TAVERN_MENU:
		var dish: Dictionary = MetaRules.TAVERN_MENU[id]
		rows.append({"text": "%s  -  R%d" % [dish.name, int(dish.cost)], "color": TAVERN_COLOR if p.tavern_order != String(id) else Color(0.6, 1.0, 0.7),
			"detail": "%s\n%s, for player 1's whole next season. One dish per season.%s" % [dish.text, MetaRules.tavern_effect(id),
				" Needs the %s at tier %d." % [MetaRules.facility_name(&"tavern"), int(dish.tier)] if int(dish.tier) > 1 else ""],
			"blocker": p.tavern_blocker(id),
			"action": func() -> String:
				return "Ordered. It will be waiting, congealing, at the start of your next season." if p.buy_tavern(id) else "No."})
	var idle := p.looking_for_work()
	var regulars := PackedStringArray()
	for n in idle.size():
		var r: Dictionary = p.retirees[idle[n]]
		regulars.append("%s: \"%s\"" % [r.get("name", "?"), MetaRules.bark(&"", p.seasons + n)])
	rows.append({"text": "The regulars: %d looking for work" % idle.size(), "color": Color(1.0, 0.9, 0.6),
		"detail": "\n".join(regulars) if not regulars.is_empty() else "Nobody. Everyone retired has a job. The barman finds this unsettling."})
	return rows


## A facility's starting-kit stock (MetaRules.LOADOUT entries it sells).
func _loadout_rows(facility: StringName) -> Array:
	var p := Profile.active
	var rows: Array = []
	for id: StringName in MetaRules.LOADOUT:
		var entry: Dictionary = MetaRules.LOADOUT[id]
		if StringName(entry.get("facility", &"")) != facility:
			continue
		rows.append({"text": "%s  (%d/%d)  -  R%d" % [entry.name, int(p.loadout.get(String(id), 0)), int(entry.max), int(entry.cost)],
			"detail": "Starting kit for player 1's next season only.%s" % (" Needs the %s at tier %d." % [MetaRules.facility_name(facility), int(entry.tier)] if int(entry.tier) > 1 else ""),
			"blocker": p.loadout_blocker(id),
			"action": func() -> String:
				return "Added to your starting kit." if p.buy_loadout(id) else "No."})
	return rows


# --- Help Wanted ------------------------------------------------------------------------------------

func _open_help(facility: StringName) -> LotMenu:
	var fname := MetaRules.facility_name(facility)
	return _menu("help_wanted", "HELP WANTED: %s" % fname.to_upper(),
		"The System AI: \"%s needs staff. Retirees work for exposure, stars and the warm feeling of not being in the dungeon.\"" % fname,
		HELP_COLOR, func() -> Array: return _help_rows(facility))


## Who works at a facility and who could. Hires are permanent: staff are listed, the unemployed can be hired.
func _help_rows(facility: StringName) -> Array:
	var p := Profile.active
	var fname := MetaRules.facility_name(facility)
	var staff := p.retirees_at(facility)
	var rows: Array = []
	var tier := p.facility_tier(facility)
	rows.append({"text": "%s: %d/%d staff, tier %d" % [fname, staff.size(), MetaRules.MAX_STAFF, tier], "color": HELP_COLOR,
		"detail": "%s\nIts tier is its staff's retirement stars (max %d)." % [MetaRules.FACILITIES[facility].blurb, MetaRules.MAX_TIER]
			if tier > 0 else "%s\n%s until someone is hired. Its tier will be its staff's retirement stars (max %d)." % [MetaRules.FACILITIES[facility].blurb,
				"A temp desk" if MetaRules.TEMP_DESK.has(facility) else "Closed", MetaRules.MAX_TIER]})
	for i in p.retirees.size():
		var r: Dictionary = p.retirees[i]
		var who := "%s (%s, %d star%s)" % [r.get("name", "?"), _class_name(r), int(r.get("stars", 1)), "" if int(r.get("stars", 1)) == 1 else "s"]
		var post := p.post_of(i)
		var retired_from := "Retired from %s at level %d." % [GameContent.org(StringName(str(r.get("org", "")))).display_name, int(r.get("level", 1))]
		if post == facility:
			rows.append({"text": "Staff: %s - works here" % who, "color": Color(0.85, 0.85, 0.92),
				"detail": "Works here, for good: once hired, a retiree keeps the job. %s" % retired_from})
		elif post == &"":
			rows.append({"text": "Hire %s - unemployed" % who, "color": Color(0.6, 1.0, 0.7),
				"detail": "Looking for work. %s Hiring is permanent: they will work here for the rest of their career." % retired_from,
				"blocker": p.hire_blocker(i, facility),
				"action": func() -> String:
					return "%s is now staffing %s and is walking over. Paperwork filed, enthusiasm not found." % [r.get("name", "?"), fname] if p.hire(i, facility) else "No."})
	if p.retirees.is_empty():
		rows.append({"text": "No applicants", "color": Color(0.6, 0.6, 0.68),
			"detail": "Only retired contestants apply. Win a season and choose Retire on the summary screen."})
	return rows


func _class_name(r: Dictionary) -> String:
	var klass := GameContent.get_class_def(StringName(str(r.get("class", ""))))
	return klass.display_name if klass else "Contestant"


## Where a retiree works, for the Wall of Fame.
func _job_text(r: Dictionary) -> String:
	var post := StringName(str(r.get("facility", "")))
	return "Now staffing the %s" % MetaRules.facility_name(post) if MetaRules.STAFFED.has(post) else "Looking for work on the deck"


# --- Construction plot ------------------------------------------------------------------------------

func _open_construction(_pc: PlayerCharacter) -> LotMenu:
	return _menu("construction", "CONSTRUCTION PLOT", "The System AI: \"Something is being built here. Slowly. By a union that bills by the decade.\"",
		BUILD_COLOR, _construction_rows)


func _construction_rows() -> Array:
	var p := Profile.active
	var org := GameContent.org(MetaRules.PROP_MASTER_ORG)
	return [{"text": "Coming soon: the %s Prop Master" % org.display_name, "color": PROP_COLOR,
		"detail": "Opens once a %s season reaches floor %d (your best: %d). They sell one of the keys to the Network Door." % [
			org.display_name, MetaRules.PROP_MASTER_FLOOR, int(p.series_stats(org.id).best_floor)],
		"blocker": "Reach floor %d in %s." % [MetaRules.PROP_MASTER_FLOOR, org.display_name]}]


# --- Central thread ---------------------------------------------------------------------------------

func _open_prop_master(_pc: PlayerCharacter) -> LotMenu:
	return _menu("prop_master", "GRAVEMARK PROP MASTER", "The Prop Master: \"Don't tell the director. This is the only copy of the script. Well. One of nine.\"",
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
	return _menu("network_door", "THE NETWORK DOOR", "The System AI: \"Staff only. Staff of every show. You are not staff. But you could collect the badges.\"",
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


# --- Deck life --------------------------------------------------------------------------------------

## Deep space behind the deck: twinkling stars, a nebula and a far planet, drifting a little with the
## camera (a screen-space layer under the world).
class Starfield extends CanvasLayer:
	const VIEW := Vector2(640, 360)
	const PARALLAX := 0.06
	var _stars: Array = []
	var _canvas: Node2D
	var _t := 0.0

	func _ready() -> void:
		layer = -1
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 170:
			_stars.append([Vector2(rng.randf() * VIEW.x, rng.randf() * VIEW.y), rng.randf_range(0.25, 1.0), rng.randf() * TAU,
				Color(0.75, 0.85, 1.0) if rng.randf() < 0.7 else Color(1.0, 0.85, 0.7)])
		_canvas = Node2D.new()
		_canvas.draw.connect(_draw_sky)
		add_child(_canvas)

	func _process(delta: float) -> void:
		_t += delta
		_canvas.queue_redraw()

	func _draw_sky() -> void:
		var cam := get_viewport().get_camera_2d()
		var shift := (cam.get_screen_center_position() if cam else Vector2.ZERO) * -PARALLAX
		_canvas.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.015, 0.02, 0.05))
		var neb := Vector2(fposmod(470.0 + shift.x * 0.5, VIEW.x + 200.0) - 100.0, 90.0 + shift.y * 0.5)
		for k in 5:
			_canvas.draw_circle(neb + Vector2(k * 18 - 36, sin(k * 1.3) * 14), 56.0 - k * 4.0, Color(0.35, 0.15, 0.5, 0.05))
		for star: Array in _stars:
			var p: Vector2 = star[0] + shift * float(star[1])
			p = Vector2(fposmod(p.x, VIEW.x), fposmod(p.y, VIEW.y))
			var a := float(star[1]) * (0.6 + 0.4 * sin(_t * 1.5 + float(star[2])))
			_canvas.draw_rect(Rect2(p.floor(), Vector2.ONE * (2.0 if star[1] > 0.93 else 1.0)), Color(star[3], a))
		var planet := Vector2(fposmod(110.0 + shift.x * 0.3, VIEW.x + 160.0) - 80.0, 290.0 + shift.y * 0.3)
		_canvas.draw_circle(planet, 30.0, Color(0.2, 0.35, 0.55))
		_canvas.draw_circle(planet + Vector2(-7, -7), 25.0, Color(0.3, 0.5, 0.7))
		_canvas.draw_arc(planet, 44.0, -0.35, PI + 0.35, 32, Color(0.75, 0.65, 0.5, 0.5), 2.0)


## The guide: an arrow bobbing over the booth where the next step happens (Profile.next_step_booth).
class Beacon extends Node2D:
	var target: Node2D
	var _t := 0.0

	func _ready() -> void:
		z_index = 7
		z_as_relative = false

	func _process(delta: float) -> void:
		_t += delta
		visible = target != null and is_instance_valid(target)
		if visible:
			position = target.global_position
			queue_redraw()

	func _draw() -> void:
		var kiosk := target as LotKiosk
		var top := LotProp.top_of(kiosk.art) + 22.0 if kiosk else 60.0
		var y := -top + sin(_t * 4.0) * 3.0
		var color := Color(1.0, 0.82, 0.3)
		draw_colored_polygon(PackedVector2Array([Vector2(-6, y - 6), Vector2(6, y - 6), Vector2(0, y + 2)]), Color.BLACK)
		draw_colored_polygon(PackedVector2Array([Vector2(-4.5, y - 5), Vector2(4.5, y - 5), Vector2(0, y)]), color)
		var ring := fmod(_t, 1.2) / 1.2
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 10.0 + ring * 16.0, 0.0, TAU, 28, Color(color, 0.7 * (1.0 - ring)), 1.5)


## A little crew drone: hovers from spot to spot over the deck (flying: ignores walls and furniture),
## its shadow on the floor, an eye light blinking.
class Drone extends Node2D:
	const SPEED := 22.0
	const HOVER := 18.0
	var _map: ArenaMap
	var _area: Rect2i
	var _rng := RandomNumberGenerator.new()
	var _target := Vector2.ZERO
	var _wait := 0.0
	var _t := 0.0
	var _facing := 1.0

	func setup(p_map: ArenaMap, area: Rect2i, index: int) -> Drone:
		_map = p_map
		_area = area
		_rng.seed = 91 + index * 7
		position = _pick()
		_target = _pick()
		_t = index * 1.1
		return self

	func _pick() -> Vector2:
		var cell := Vector2i(_rng.randi_range(_area.position.x, _area.end.x - 1), _rng.randi_range(_area.position.y, _area.end.y - 1))
		return _map.cell_to_world(cell)

	func _process(delta: float) -> void:
		_t += delta
		if _wait > 0.0:
			_wait -= delta
		else:
			var to := _target - position
			if to.length() <= SPEED * delta:
				position = _target
				_target = _pick()
				_wait = _rng.randf_range(0.5, 2.5)
			else:
				position += to.normalized() * SPEED * delta
				if absf(to.x) > 1.0:
					_facing = signf(to.x)
		queue_redraw()

	func _draw() -> void:
		var bob := sin(_t * 3.0) * 1.5
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, 5.0, Color(0, 0, 0, 0.25))
		draw_set_transform(Vector2.ZERO)
		var c := Vector2(0, -HOVER + bob)
		draw_rect(Rect2(c + Vector2(-6, -3), Vector2(12, 6)), Color("1c2230"))
		draw_rect(Rect2(c + Vector2(-5, -3), Vector2(10, 5)), Color("aab4c6"))
		draw_rect(Rect2(c + Vector2(-5, 1), Vector2(10, 1)), Color("6b7588"))
		draw_rect(Rect2(c + Vector2(-8, -5), Vector2(4, 1)), Color(0.8, 0.85, 0.95, 0.7))
		draw_rect(Rect2(c + Vector2(4, -5), Vector2(4, 1)), Color(0.8, 0.85, 0.95, 0.7))
		var eye := Color(0.48, 0.97, 1.0) if fmod(_t, 2.4) > 0.15 else Color(0.2, 0.3, 0.35)
		draw_rect(Rect2(c + Vector2(1 if _facing > 0 else -3, -1), Vector2(2, 2)), eye)
		draw_line(c + Vector2(0, 3), c + Vector2(0, 6), Color("6b7588"), 1.0)


## The Tavern's floor: painted floorboards (art/lot_art.py's tavern_floor.png) on every cell of the room
## and its doorway, a rug in the middle, and pools of warm light by the hearth and the bar.
class TavernFloor extends Node2D:
	const TILES := "res://assets/tiles/tavern_floor.png"
	var map: ArenaMap
	var _cells: Array[Vector2i] = []
	var _texture: Texture2D
	var _t := 0.0

	func setup(p_map: ArenaMap) -> TavernFloor:
		map = p_map
		var room := LotLayout.TAVERN_ROOM
		for x in range(room.position.x, room.end.x):
			for y in range(room.position.y, room.end.y):
				if map.layout.is_walkable(Vector2i(x, y)):
					_cells.append(Vector2i(x, y))
		_cells.append_array(LotLayout.TAVERN_DOOR)
		_texture = load(TILES) as Texture2D
		return self

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _corner(cell: Vector2i, corner: Vector2) -> Vector2:
		return map.cell_to_world(cell) + corner

	func _draw() -> void:
		if _texture:
			for cell in _cells:
				var v := posmod(cell.x * 7 + cell.y * 13, 4)
				draw_texture_rect_region(_texture, Rect2(map.cell_to_world(cell) - Vector2(16, 8), Vector2(32, 16)), Rect2(v * 32, 0, 32, 16))
		# The rug: a gold border, red field and a diamond in the middle.
		var r := LotLayout.TAVERN_RUG
		var top := _corner(r.position, Vector2(0, -8))
		var right := _corner(Vector2i(r.end.x - 1, r.position.y), Vector2(16, 0))
		var bottom := _corner(r.end - Vector2i.ONE, Vector2(0, 8))
		var left := _corner(Vector2i(r.position.x, r.end.y - 1), Vector2(-16, 0))
		var mid := (top + bottom) * 0.5
		var outer := PackedVector2Array([top, right, bottom, left])
		draw_colored_polygon(outer, Color("c9a24a"))
		var inner := PackedVector2Array()
		for p in outer:
			inner.append(mid + (p - mid) * 0.88)
		draw_colored_polygon(inner, Color("8f2f2f"))
		var core := PackedVector2Array()
		for p in outer:
			core.append(mid + (p - mid) * 0.38)
		draw_colored_polygon(core, Color("c9a24a"))
		var heart := PackedVector2Array()
		for p in outer:
			heart.append(mid + (p - mid) * 0.26)
		draw_colored_polygon(heart, Color("5c1d24"))
		# Warm light: the hearth flickers, the bar glows steadily.
		var flicker := 0.85 + 0.15 * sin(_t * 7.3) * sin(_t * 3.1 + 1.0)
		_pool(map.cell_to_world(Vector2i(52, 12)) + Vector2(8, -4), 70.0, Color(1.0, 0.55, 0.2, 0.16 * flicker))
		_pool(map.cell_to_world(LotLayout.TAVERN) + Vector2(0, 8), 80.0, Color(1.0, 0.75, 0.35, 0.10))
		_pool(map.cell_to_world(LotLayout.TAVERN_RUG.get_center()), 90.0, Color(1.0, 0.7, 0.4, 0.06))

	func _pool(at: Vector2, radius: float, color: Color) -> void:
		draw_set_transform(at, 0.0, Vector2(1.0, 0.5))
		for i in 4:
			draw_circle(Vector2.ZERO, radius * (1.0 - i * 0.22), Color(color, color.a * (0.5 + i * 0.25)))
		draw_set_transform(Vector2.ZERO)


## The floor lanes: rows of chevrons from the Plaza to each building, in the district's colour, with a
## pulse running along them toward the buildings (on the floor decal layer, under everything).
class Lanes extends Node2D:
	const STEP := 9.0
	## [from, to, colour] in world space.
	var _lanes: Array = []
	var _t := 0.0

	func add(from: Vector2, to: Vector2, color: Color) -> void:
		_lanes.append([from, to, color])

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		for lane: Array in _lanes:
			var a: Vector2 = lane[0]
			var b: Vector2 = lane[1]
			var color: Color = lane[2]
			var length := a.distance_to(b)
			if length < 1.0:
				continue
			var dir := (b - a) / length
			# Perpendicular on the floor plane: iso floors squash y by half.
			var side := Vector2(-dir.y * 2.0, dir.x * 0.5).normalized()
			var d := 0.0
			while d <= length:
				var p := a + dir * d
				var pulse := maxf(0.0, sin(d * 0.06 - _t * 4.0))
				var c := Color(color, 0.22 + 0.5 * pulse * pulse)
				draw_polyline(PackedVector2Array([p - dir * 2.5 + side * 3.0, p + dir * 1.5, p - dir * 2.5 - side * 3.0]), c, 1.5)
				d += STEP


## A district's signpost at its corridor mouth: a post with a lit board saying the district and what's
## in it. Y-sorted with actors; the board text stays readable above walls (drawn high on the post).
class Signpost extends Node2D:
	var title := ""
	var detail := ""
	var color := Color.WHITE

	func setup(p_position: Vector2, p_title: String, p_detail: String, p_color: Color) -> Signpost:
		position = p_position
		title = p_title
		detail = p_detail
		color = p_color
		return self

	func _ready() -> void:
		add_to_group("lot_signposts")

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		var dw := font.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
		var w := maxf(tw, dw) + 10.0
		var top := -52.0
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, 5.0, Color(0, 0, 0, 0.3))
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(-1.5, top + 20.0, 3.0, -top - 20.0), Color("566072"))
		draw_rect(Rect2(-0.5, top + 20.0, 1.0, -top - 20.0), Color("aab4c6"))
		var board := Rect2(-w * 0.5, top, w, 22.0)
		draw_rect(board, Color(0.04, 0.05, 0.1, 0.92))
		draw_rect(board, color, false, 1.0)
		draw_rect(Rect2(board.position, Vector2(w, 2.0)), color)
		draw_string_outline(font, Vector2(-tw * 0.5, top + 11.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 2, Color.BLACK)
		draw_string(font, Vector2(-tw * 0.5, top + 11.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, color)
		draw_string(font, Vector2(-dw * 0.5, top + 19.0), detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(0.85, 0.88, 0.95))


## When the guide beacon's building is off screen: an arrow at the screen edge pointing at it, with
## its name, so the next step is always one glance away on the bigger deck.
class Pointer extends Control:
	const MARGIN := 18.0
	const BOTTOM := 76.0
	var target: Node2D
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		if target == null or not is_instance_valid(target) or get_tree().paused:
			return
		var view := get_viewport_rect().size
		var at := target.get_global_transform_with_canvas().origin + Vector2(0, -30)
		# The bottom edge stays clear of the minimap in the corner.
		var inner := Rect2(Vector2(MARGIN, MARGIN), view - Vector2(MARGIN * 2.0, MARGIN + BOTTOM))
		if inner.has_point(at):
			return
		var center := inner.get_center()
		var dir := (at - center).normalized()
		# Where the ray from the centre leaves the inner rectangle.
		var tx := (inner.size.x * 0.5) / maxf(absf(dir.x), 0.001)
		var ty := (inner.size.y * 0.5) / maxf(absf(dir.y), 0.001)
		var p := center + dir * minf(tx, ty)
		var color := Color(1.0, 0.82, 0.3)
		var bob := dir * sin(_t * 5.0) * 2.0
		var side := Vector2(-dir.y, dir.x)
		var tip := p + dir * 7.0 + bob
		draw_colored_polygon(PackedVector2Array([tip + dir * 1.5, p - dir * 4.0 + side * 7.5 + bob, p - dir * 4.0 - side * 7.5 + bob]), Color.BLACK)
		draw_colored_polygon(PackedVector2Array([tip, p - dir * 3.0 + side * 6.0 + bob, p - dir * 3.0 - side * 6.0 + bob]), color)
		var kiosk := target as LotKiosk
		var text := kiosk.label if kiosk else ""
		if text == "":
			return
		var font := ThemeDB.fallback_font
		var size := UiUtil.font_size(8)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at_text := (p - dir * 16.0 - Vector2(w * 0.5, -3.0)).clamp(Vector2(2, 10), view - Vector2(w + 2.0, 4.0))
		draw_string_outline(font, at_text, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 3, Color.BLACK)
		draw_string(font, at_text, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
