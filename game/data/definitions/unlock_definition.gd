class_name UnlockDefinition
extends Resource
## One entry in the unlock pool (GAME_DESIGN §8 "Other unlocks"), bought with Residuals at Accounts
## Payable in The Lot. Content gated by an unlock (a species, a show) is locked on fresh profiles;
## everything nothing gates is always available. Profile.is_available / has_perk read these.

const KINDS: Array[StringName] = [&"race", &"org", &"perk", &"class"]

@export var id: StringName = &""
@export var display_name: String = ""
## System AI voice: what you're paying for.
@export_multiline var description: String = ""
## race: target is a race id. org: a show-runner id. class: a class id (the Casting Call only offers
## unlocked classes; the Fighter is never gated). perk: a perk id Profile checks (signing_bonus,
## green_room_discount, union_rep, writers_room).
@export var kind: StringName = &"race"
@export var target: StringName = &""
@export var cost: int = 50
## Fame needed before it's for sale.
@export var fame: int = 0
## The Accounts Payable tier (its staff's stars) that sells it: 0 = the unstaffed temp kiosk.
@export_range(0, 3) var staff_tier: int = 0
## Accounts Payable order.
@export var order: int = 0
## Earned, not bought (advanced classes): a MetaRules.CHALLENGES id. The unlock is granted the moment
## the career meets it (Profile.claim_challenges); cost is ignored.
@export var challenge: StringName = &""


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var who := String(id) if id != &"" else resource_path
	if id == &"" or display_name.strip_edges() == "" or description.strip_edges() == "":
		errors.append("%s: id, display_name and description are required" % who)
	if not KINDS.has(kind):
		errors.append("%s: kind '%s' is not one of %s" % [who, kind, KINDS])
	if target == &"":
		errors.append("%s: target is required" % who)
	if staff_tier < 0 or staff_tier > MetaRules.MAX_TIER:
		errors.append("%s: staff_tier must be 0..%d" % [who, MetaRules.MAX_TIER])
	if cost < 0 or fame < 0:
		errors.append("%s: cost and fame can't be negative" % who)
	if challenge != &"" and not MetaRules.CHALLENGES.has(challenge):
		errors.append("%s: challenge '%s' is not one of %s" % [who, challenge, MetaRules.CHALLENGES.keys()])
	return errors


func is_earned() -> bool:
	return challenge != &""
