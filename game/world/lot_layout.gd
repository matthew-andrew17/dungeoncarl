class_name LotLayout
extends RefCounted
## The Lot's deck plan (M5, redesigned after the 2026-12-07 playtest: "too small and too confusing").
## Pure data, so the unit tests can check it: the deck is a hub and four districts. You arrive on the
## Plaza (the Studio Tour and the retirees' lounge round the starfield skylight); a short corridor leads
## off each side to a district room, signposted at the Plaza and joined to every building by a lit floor
## lane in the district's colour:
##   north  Soundstages   the Stage Door (pick a show, start or resume a season)
##   west   Front Office  Accounts Payable (with its Help Wanted sign), the Wall of Fame
##   east   Commissary    the Merch Store and Craft Services, each with its own Help Wanted sign beside it,
##                         and through a doorway in its far wall the Tavern (The Holding Pen: CAMPAIGN.md
##                         C0), a timber-floored room with its own bar, hearth and booths, where retirees
##                         looking for work sit about between outings to the Plaza
##   south  Backlot       the Prop Master (a construction plot until it opens) and the Network Door
## Cells are (x, y): x runs down-right on screen, y down-left, so north is up-right.

const ROWS := [
	"          ################                              ",
	"          #..............#                              ",
	"          #..............#                              ",
	"          #..............#                              ",
	"          #..............#                              ",
	"          #..............#                              ",
	"          #..............#                              ",
	"          #..............#                              ",
	"          #####......#####                              ",
	"              #......#                                  ",
	"######### #####......##### #############################",
	"#.......# #..............# #..............#............#",
	"#.......# #..............# #..............#............#",
	"#.......# #..............# #..............#............#",
	"#.......###..............###..............#............#",
	"#.........................................#............#",
	"#................~~.......................#............#",
	"#...............~~~~...................................#",
	"#...............~~~~...................................#",
	"#................~~.......................#............#",
	"#.........................................#............#",
	"#.......###..............###..............#............#",
	"#.......# #.......P......# #..............#............#",
	"#.......# #..............# #..............#............#",
	"#.......# #..............# #..............#............#",
	"######### #####......##### #############################",
	"              #......#                                  ",
	"          #####......#####                              ",
	"          #..............#                              ",
	"          #..............#                              ",
	"          #..............#                              ",
	"          #..............#                              ",
	"          #..............#                              ",
	"          #..............#                              ",
	"          #..............#                              ",
	"          #..............#                              ",
	"          ################                              ",
]
## Building feet (cells). Each building stands against its room's back bulkhead, facing the Plaza.
const TOUR := Vector2i(14, 22)
const STAGE_DOOR := Vector2i(18, 2)
const ACCOUNTS := Vector2i(2, 14)
const FAME_WALL := Vector2i(2, 21)
const MERCH := Vector2i(29, 12)
const CRAFT := Vector2i(36, 12)
## The Tavern's bar, against the back bulkhead of the room past the Commissary.
const TAVERN := Vector2i(49, 12)
## Each staffed facility's Help Wanted sign stands right beside it, in the same bay (the Tavern's
## stands just inside its door, clear of the long bar).
const HELP_OFFSET := Vector2i(2, 0)
const TAVERN_HELP := Vector2i(45, 16)
const PROP_MASTER := Vector2i(12, 29)
const NETWORK := Vector2i(12, 33)
## Rooms (cells), for the district checks and the drone patrol.
const PLAZA := Rect2i(11, 11, 14, 14)
const TAVERN_ROOM := Rect2i(43, 11, 12, 14)
## The Tavern's doorway: two cells in the Commissary's far wall (its sign hangs outside).
const TAVERN_DOOR: Array[Vector2i] = [Vector2i(42, 17), Vector2i(42, 18)]
## The Tavern's rug, in the middle of the room.
const TAVERN_RUG := Rect2i(47, 16, 4, 4)
## Wood wainscot against the Tavern's back walls (art, cell, wall side): "ne" stands against the row
## behind the cell (y - 1), "nw" against the column (x - 1), so no bulkhead shows from inside. The
## fireplace hangs on the same wall line.
const TAVERN_WALL := [
	[&"panel_nw_0", Vector2i(43, 11)], [&"panel_ne_3", Vector2i(43, 11)], [&"panel_ne_1", Vector2i(44, 11)],
	[&"panel_ne_2", Vector2i(45, 11)], [&"panel_ne_0", Vector2i(46, 11)], [&"panel_ne_3", Vector2i(47, 11)],
	[&"panel_ne_1", Vector2i(48, 11)], [&"panel_ne_0", Vector2i(49, 11)], [&"panel_ne_1", Vector2i(50, 11)],
	[&"fireplace", Vector2i(52, 11)], [&"panel_ne_2", Vector2i(53, 11)], [&"panel_ne_0", Vector2i(54, 11)],
	[&"panel_nw_1", Vector2i(43, 12)], [&"panel_nw_2", Vector2i(43, 13)], [&"panel_nw_3", Vector2i(43, 14)],
	[&"panel_nw_0", Vector2i(43, 15)], [&"panel_nw_3", Vector2i(43, 16)], [&"panel_nw_3", Vector2i(43, 19)],
	[&"panel_nw_0", Vector2i(43, 20)], [&"panel_nw_2", Vector2i(43, 21)], [&"panel_nw_1", Vector2i(43, 22)],
	[&"panel_nw_0", Vector2i(43, 23)], [&"panel_nw_3", Vector2i(43, 24)],
]
## Where retirees looking for work hang about: by the Tavern's tables (off the lanes); later ones
## overflow onto the Backlot.
const LOUNGE: Array[Vector2i] = [Vector2i(46, 15), Vector2i(52, 16), Vector2i(46, 22), Vector2i(51, 23),
	Vector2i(52, 21), Vector2i(44, 19)]
## Where they wander off to between drinks: round the Plaza's skylight (off the lanes).
const OUTINGS: Array[Vector2i] = [Vector2i(15, 15), Vector2i(21, 15), Vector2i(15, 21), Vector2i(21, 21),
	Vector2i(13, 13), Vector2i(23, 23)]
## Where staff stand, relative to their facility's feet (one per staffer, MetaRules.MAX_STAFF).
const STAFF_POSTS: Array[Vector2i] = [Vector2i(0, 2), Vector2i(1, 3), Vector2i(-1, 2)]
## Retirees past the lounge stand in rows on the Backlot, right of its lane (3 a row, 3 rows).
const OVERFLOW_START := Vector2i(19, 29)
## Districts: name, the booths it holds (signpost text), accent, signpost cell (in its corridor,
## beside the lane) and its floor lanes (polylines of cells, Plaza to each building's front step).
const DISTRICTS := [
	{"name": "SOUNDSTAGES", "booths": "Stage Door: go on air", "color": Color(1.0, 0.85, 0.3), "sign": Vector2i(17, 10),
		"lanes": [[Vector2i(18, 15), Vector2i(18, 4)]]},
	{"name": "FRONT OFFICE", "booths": "Accounts Payable, Wall of Fame", "color": Color(0.55, 0.9, 1.0), "sign": Vector2i(10, 17),
		"lanes": [[Vector2i(15, 18), Vector2i(5, 18)], [Vector2i(5, 18), Vector2i(4, 16)], [Vector2i(5, 18), Vector2i(4, 22)]]},
	{"name": "COMMISSARY", "booths": "Merch Store, Craft Services, the Tavern", "color": Color(1.0, 0.6, 0.6), "sign": Vector2i(26, 17),
		"lanes": [[Vector2i(20, 18), Vector2i(33, 18)], [Vector2i(33, 18), Vector2i(30, 14)], [Vector2i(33, 18), Vector2i(37, 14)],
			[Vector2i(33, 18), Vector2i(46, 18)], [Vector2i(46, 18), Vector2i(50, 14)]]},
	{"name": "BACKLOT", "booths": "Prop Master, Network Door", "color": Color(0.8, 0.6, 1.0), "sign": Vector2i(17, 26),
		"lanes": [[Vector2i(18, 20), Vector2i(18, 34)], [Vector2i(18, 31), Vector2i(14, 31)], [Vector2i(18, 34), Vector2i(14, 35)]]},
]
## Deck furniture: art id, cell (kept off the lanes, the lounge and the buildings' steps).
const DECOR := [
	# Plaza
	[&"bench", Vector2i(16, 13)], [&"bench", Vector2i(21, 22)], [&"planter", Vector2i(12, 12)], [&"planter", Vector2i(24, 12)],
	[&"planter", Vector2i(24, 24)], [&"planter", Vector2i(12, 24)], [&"lamp_pylon", Vector2i(14, 16)], [&"lamp_pylon", Vector2i(22, 20)],
	# Soundstages
	[&"lamp_pylon", Vector2i(15, 3)], [&"lamp_pylon", Vector2i(22, 3)], [&"camera", Vector2i(13, 6)], [&"camera", Vector2i(23, 6)],
	[&"crate", Vector2i(11, 1)], [&"crate", Vector2i(12, 1)], [&"crate", Vector2i(11, 2)], [&"planter", Vector2i(24, 1)],
	# Front Office
	[&"planter", Vector2i(6, 11)], [&"bench", Vector2i(6, 16)], [&"bench", Vector2i(6, 20)], [&"lamp_pylon", Vector2i(1, 18)],
	[&"crate", Vector2i(1, 24)], [&"crate", Vector2i(2, 24)],
	# Commissary
	[&"planter", Vector2i(34, 12)], [&"lamp_pylon", Vector2i(29, 16)], [&"lamp_pylon", Vector2i(40, 17)], [&"bench", Vector2i(31, 21)],
	[&"bench", Vector2i(37, 21)], [&"crate", Vector2i(41, 24)], [&"crate", Vector2i(40, 24)], [&"camera", Vector2i(28, 23)],
	# Tavern
	[&"tavern_sign", Vector2i(39, 14)], [&"booth", Vector2i(44, 13)], [&"booth", Vector2i(44, 22)],
	[&"bar_table", Vector2i(47, 14)], [&"bar_table", Vector2i(53, 15)], [&"bar_table", Vector2i(49, 22)],
	[&"bar_table", Vector2i(53, 20)], [&"barrels", Vector2i(54, 13)], [&"keg", Vector2i(54, 12)],
	[&"keg", Vector2i(54, 24)], [&"jukebox", Vector2i(46, 24)],
	# Backlot
	[&"lamp_pylon", Vector2i(24, 31)], [&"lamp_pylon", Vector2i(22, 34)], [&"crate", Vector2i(24, 35)], [&"crate", Vector2i(23, 35)],
	[&"camera", Vector2i(24, 28)], [&"planter", Vector2i(11, 35)],
]
## The cells drones fly over (the Plaza, mostly).
const DRONE_AREA := Rect2i(12, 12, 12, 12)


## Every cell a lane passes through (lanes are straight lines between cell centres).
static func lane_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for district: Dictionary in DISTRICTS:
		for lane: Array in district.lanes:
			var a: Vector2i = lane[0]
			var b: Vector2i = lane[1]
			var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
			for i in steps + 1:
				var c := Vector2i(Vector2(a).lerp(Vector2(b), float(i) / maxf(steps, 1)).round())
				if not out.has(c):
					out.append(c)
	return out


## Every building's feet, with its id (the help signs follow their facility).
static func buildings() -> Dictionary:
	return {&"studio_tour": TOUR, &"stage_door": STAGE_DOOR, &"accounts_payable": ACCOUNTS, &"wall_of_fame": FAME_WALL,
		&"help_accounts": ACCOUNTS + HELP_OFFSET,
		&"merch_store": MERCH, &"help_merch": MERCH + HELP_OFFSET, &"craft_services": CRAFT, &"help_craft": CRAFT + HELP_OFFSET,
		&"tavern": TAVERN, &"help_tavern": help_cell(&"tavern"), &"prop_master": PROP_MASTER, &"network_door": NETWORK}


## Where a staffed facility's Help Wanted sign stands.
static func help_cell(facility: StringName) -> Vector2i:
	return TAVERN_HELP if facility == &"tavern" else facility_cell(facility) + HELP_OFFSET


## A staffed facility's feet (MetaRules.STAFFED ids).
static func facility_cell(facility: StringName) -> Vector2i:
	match facility:
		&"accounts_payable": return ACCOUNTS
		&"merch_store": return MERCH
		&"craft_services": return CRAFT
		&"tavern": return TAVERN
	return PLAZA.get_center()


## Where the kth staffer of a facility stands: in front of the counter, clear of its front step (the
## cell you talk to it from) and of its Help Wanted sign's.
static func staff_cell(facility: StringName, k: int) -> Vector2i:
	return facility_cell(facility) + STAFF_POSTS[posmod(k, STAFF_POSTS.size())]


## The cell where the nth overflow retiree (past the lounge) stands.
static func overflow_cell(n: int) -> Vector2i:
	return OVERFLOW_START + Vector2i((n % 3) * 2, mini(n / 3, 2) * 2)
