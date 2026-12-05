class_name UnlockDefinition
extends Resource
## One entry in the unlock pool (GAME_DESIGN §8 "Other unlocks"), bought with Residuals at Accounts
## Payable in The Lot. Content gated by an unlock (a species, a show) is locked on fresh profiles;
## everything nothing gates is always available. Profile.is_available / has_perk read these.

const KINDS: Array[StringName] = [&"race", &"org", &"perk"]

@export var id: StringName = &""
@export var display_name: String = ""
## System AI voice: what you're paying for.
@export_multiline var description: String = ""
## race: target is a race id. org: a show-runner id. perk: a perk id Profile checks (signing_bonus,
## green_room_discount, union_rep).
@export var kind: StringName = &"race"
@export var target: StringName = &""
@export var cost: int = 50
## Fame needed before it's for sale.
@export var fame: int = 0
## Accounts Payable order.
@export var order: int = 0


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var who := String(id) if id != &"" else resource_path
	if id == &"" or display_name.strip_edges() == "" or description.strip_edges() == "":
		errors.append("%s: id, display_name and description are required" % who)
	if not KINDS.has(kind):
		errors.append("%s: kind '%s' is not one of %s" % [who, kind, KINDS])
	if target == &"":
		errors.append("%s: target is required" % who)
	if cost < 0 or fame < 0:
		errors.append("%s: cost and fame can't be negative" % who)
	return errors
