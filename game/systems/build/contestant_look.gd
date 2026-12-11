class_name ContestantLook
extends RefCounted
## How a contestant looks, derived from their build: species (skin, hair, height, width, ears,
## beard), the player colour on the jacket, the class accent on the collar, and what they wear.
## Worn gear recolours the sprite's hair (a hat or helmet), jacket and tee (body armour) and
## sneakers (feet), and draws the shapes the palette can't (hats, a vest's bands, a box, gloves,
## boots, a pendant): see ActorSprite.set_look. The player rebuilds it on refresh_build, so the
## in-run sprite changes the moment gear does. Pure: the player, the inventory's paper doll and the Lot's retirees all
## build one from a CharacterBuild.

## The sprite's own hair, tee and sneakers (art/make_slice.py PLAYER_PAL) when nothing covers them.
const DEFAULT_SHIRT := Color("d9d4c7")
const DEFAULT_SHOES := Color("d23a3a")
## Extra shapes by item base (anything else gets its slot's default shape). Head: brim, cone, dome
## (default: a cap). Body: stripes, box, sparkle (default: shoulder plates). Hands: mitts, long
## (rubber gloves up the forearm), fingerless (default: gloves). Feet: boots, clogs, socks (default:
## plain shoes).
const SHAPES := {
	&"hard_hat": &"brim", &"tinfoil_hat": &"cone", &"bike_helmet": &"dome",
	&"hi_vis_vest": &"stripes", &"cardboard_armor": &"box", &"sequin_jacket": &"sparkle",
	&"oven_mitts": &"mitts", &"dish_gloves": &"long", &"fingerless_gloves": &"fingerless",
	&"steel_toes": &"boots", &"foam_clogs": &"clogs", &"socks_sandals": &"socks",
}

## Body types and the rig that draws each (art/make_slice.py: same anchors, so all gear fits both).
const BODY_TYPES: Array[StringName] = [&"male", &"female"]
const BODY_SHEETS := {&"male": &"contestant", &"female": &"contestant_f"}
const BODY_LABELS := {&"male": "Male", &"female": "Female"}

var body_type: StringName = &"male"
var skin := Color("e8c39e")
var outfit := Color.WHITE
## The colour the sprite's jacket takes: the player colour, or worn body armour over it (the P1/P2
## tag and the occlusion silhouette keep co-op players apart).
var jacket := Color.WHITE
var accent := Color.WHITE
var hair := Color("7a4a2a")
var height := 1.0
var width := 1.0
var ears: StringName = &""
var beard := false
## The colour a worn head piece paints over the hair (alpha 0: bare head).
var head := Color(0, 0, 0, 0)
var head_shape: StringName = &""
var shirt := DEFAULT_SHIRT
var body_shape: StringName = &""
var body := Color(0, 0, 0, 0)
var hands := Color(0, 0, 0, 0)
var hands_shape: StringName = &""
var shoes := DEFAULT_SHOES
var feet_shape: StringName = &""
var amulet := Color(0, 0, 0, 0)
var ring := Color(0, 0, 0, 0)


## outfit is the player colour (the jacket); bases (id -> ItemBaseDefinition) gives the worn items'
## colours, falling back to their rarity colour when a base is unknown.
static func for_build(build: CharacterBuild, p_outfit: Color, bases: Dictionary = {}) -> ContestantLook:
	var look := ContestantLook.new()
	look.outfit = p_outfit
	look.jacket = p_outfit
	look.body_type = build.body_type
	look.accent = build.class_def().accent if build.has_class() else p_outfit
	var race := build.race_def()
	if race:
		look.skin = race.skin_color
		look.hair = race.hair_color
		look.height = race.height
		look.width = race.width
		look.ears = race.ears
		look.beard = race.beard
	var item := build.equipped(&"head")
	if item:
		look.head = item_color(item, bases)
		look.head_shape = SHAPES.get(item.base, &"")
	item = build.equipped(&"body")
	if item:
		look.body = item_color(item, bases)
		look.body_shape = SHAPES.get(item.base, &"")
		# Armour is the outer layer: it takes the jacket, and the tee under it a darker shade.
		look.jacket = look.body
		look.shirt = look.body.darkened(0.3)
	item = build.equipped(&"hands")
	if item:
		look.hands = item_color(item, bases)
		look.hands_shape = SHAPES.get(item.base, &"")
	item = build.equipped(&"feet")
	if item:
		look.shoes = item_color(item, bases)
		look.feet_shape = SHAPES.get(item.base, &"")
	item = build.equipped(&"amulet")
	if item:
		look.amulet = item_color(item, bases)
	item = build.equipped(&"ring")
	if item:
		look.ring = item_color(item, bases)
	return look


## A retiree as they finished (Profile.retire stores "wear": slot -> item base id and "color"); older
## retirees without it wear their signature item over the class colours.
static func for_retiree(data: Dictionary, bases: Dictionary = {}) -> ContestantLook:
	var build := CharacterBuild.create(StringName(str(data.get("race", "human"))))
	build.body_type = body_or_default(data.get("body_type", ""))
	var klass := StringName(str(data.get("class", "")))
	if klass != &"" and GameContent.get_class_def(klass):
		build.set_class(klass)
	for slot: StringName in Item.SLOTS:
		build.equipment.erase(slot)
	var wear: Dictionary = data.get("wear", {})
	var item_data: Variant = data.get("item", {})
	if wear.is_empty() and item_data is Dictionary and not (item_data as Dictionary).is_empty():
		var signature := Item.from_dict(item_data)
		if signature:
			wear = {String(signature.slot): String(signature.base)}
	for slot: String in wear:
		var base := bases.get(StringName(str(wear[slot]))) as ItemBaseDefinition
		if base and Item.SLOTS.has(StringName(slot)):
			build.equipment[StringName(slot)] = LootRoller.make_basic(base, 1)
	var outfit := Color.html(str(data.color)) if data.has("color") and Color.html_is_valid(str(data.color)) \
		else (build.class_def().accent.darkened(0.25) if build.has_class() else Color("5a6b8c"))
	return for_build(build, outfit, bases)


static func item_color(item: Item, bases: Dictionary) -> Color:
	var base := bases.get(item.base) as ItemBaseDefinition
	return base.color if base else item.color()


## A stored body type, or male for anything unknown (older saves have none).
static func body_or_default(value: Variant) -> StringName:
	var id := StringName(str(value))
	return id if BODY_TYPES.has(id) else &"male"


## The sprite sheet that draws this look.
func sheet() -> StringName:
	return BODY_SHEETS.get(body_type, &"contestant")


## The colour the sprite's hair pixels take: the head piece, else the species' hair.
func hair_paint() -> Color:
	return head if head.a > 0.0 else hair
