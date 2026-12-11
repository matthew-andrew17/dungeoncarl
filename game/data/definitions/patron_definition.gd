class_name PatronDefinition
extends Resource
## A patron (GAME_DESIGN §4): a sponsor in the audience a contestant signs with at the Green Room.
## They watch for tagged moments they like (favour up) or hate (favour down); favour tiers grant
## cumulative powers (ModifierText lines) and a loot box each time a new tier is reached. Each patron
## also offers a finisher contract (GAME_DESIGN §12, Dec 7): reach finisher_tier in a run and full hype
## plays their own finisher (finisher_kind: its moves, effects and animation are theirs). No contract, no
## finisher: contestants don't start with one (playtest 2026-12-07, evening).
## Their lines are their own voice (they care about their brand, not you).

## Moments a patron can react to (PatronWatcher emits them; validate() checks likes/dislikes).
const TAGS: Array[StringName] = [&"kill_physical", &"kill_fire", &"kill_frost", &"kill_blast", &"kill_poison",
	&"crit_kill", &"ambush", &"trap_kill", &"leader_kill", &"flee_kill", &"ghoul_kill", &"low_hp_kill",
	&"potion", &"green_room", &"finisher", &"bailout", &"secret", &"boss_kill", &"item_bought", &"sneak_kill", &"guild_training"]

@export var id: StringName = &""
@export var display_name: String = ""
## What they are famous for ("Celebrity Chef").
@export var title: String = ""
@export_multiline var description: String = ""
@export var color: Color = Color(1, 0.8, 0.4)
## Tag -> favour gained (likes) or lost (dislikes, positive numbers).
@export var likes: Dictionary = {}
@export var dislikes: Dictionary = {}
## Favour needed for tier 1, 2, 3...
@export var tier_thresholds: PackedInt32Array = PackedInt32Array([20, 50, 100])
## One ModifierText line per tier (cumulative: tier 2 has powers 1 and 2).
@export var tier_powers: PackedStringArray = PackedStringArray()
## Short plain-English text of each power (sponsor tab).
@export var tier_power_text: PackedStringArray = PackedStringArray()
@export var like_lines: PackedStringArray = PackedStringArray()
@export var dislike_lines: PackedStringArray = PackedStringArray()
@export var signed_line: String = ""

@export_group("Finisher contract")
## Finisher styles a sponsor can own (drawn and timed by the Finisher effect).
const FINISHER_KINDS: Array[StringName] = [&"flambe", &"viral", &"slam", &"arrow_rain", &"fireworks", &"confetti"]
## Their finisher (FINISHER_KINDS) and the name the show gives it.
@export var finisher_kind: StringName = &"confetti"
@export var finisher_name: String = ""
## Favour tier that unlocks their finisher for the rest of the run (0: on signing, playtest 2026-12-07:
## a signed contestant with full hype expects to perform). The move itself grows with the tier reached.
@export var finisher_tier: int = 0
## The billing in the letterbox: "%s PRESENTS".
@export var finisher_billing: String = ""
## The finisher's damage type under this contract (Damage.TYPE_CHART; empty = blast).
@export var finisher_damage_type: StringName = &""
## Status the finisher's hits apply (Actor.apply_status keys, e.g. burn_dps / burn_time).
@export var finisher_status: Dictionary = {}
## Seconds the finisher slows every enemy within its reach when it airs (they gawp; a stun until
## playtest 2026-12-10 froze the floor). Each sponsorship tier adds Finisher.TIER_STUN. 0..3.
@export var finisher_stun: float = 1.0
## Share of a full hype meter handed back after the finisher (0..0.5).
@export var finisher_refund: float = 0.0
## The contract in plain English (Sponsors tab).
@export var finisher_text: String = ""
## Their line when the contract unlocks.
@export var finisher_line: String = ""


## The damage type the finisher deals under this contract.
func finisher_type() -> StringName:
	return finisher_damage_type if finisher_damage_type != &"" else &"blast"


## Favour change for a moment (0 if they don't care).
func points_for(tag: StringName) -> int:
	return int(likes.get(tag, 0)) - int(dislikes.get(tag, 0))


func tier_for(favour: int) -> int:
	var t := 0
	for i in tier_thresholds.size():
		if favour >= tier_thresholds[i]:
			t = i + 1
	return t


## ModifierText lines active at a tier.
func powers_at(tier: int) -> PackedStringArray:
	return tier_powers.slice(0, clampi(tier, 0, tier_powers.size()))


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var who := String(id) if id != &"" else resource_path
	if id == &"" or display_name.strip_edges() == "" or description.strip_edges() == "":
		errors.append("%s: id, display_name and description are required" % who)
	for table: Dictionary in [likes, dislikes]:
		for tag: Variant in table:
			if not TAGS.has(StringName(str(tag))):
				errors.append("%s: unknown tag '%s' (known: %s)" % [who, tag, TAGS])
			elif int(table[tag]) <= 0:
				errors.append("%s: favour for '%s' must be positive (dislikes subtract)" % [who, tag])
	if likes.is_empty() or dislikes.is_empty():
		errors.append("%s: a patron needs at least one like and one dislike" % who)
	if tier_powers.size() != tier_thresholds.size() or tier_power_text.size() != tier_thresholds.size():
		errors.append("%s: one power and power text per tier threshold" % who)
	for i in tier_thresholds.size():
		if tier_thresholds[i] <= (tier_thresholds[i - 1] if i > 0 else 0):
			errors.append("%s: tier thresholds must rise" % who)
	for p in tier_powers:
		if ModifierText.parse(p) == null:
			errors.append("%s: power '%s' is not valid ModifierText" % [who, p])
	if like_lines.is_empty() or dislike_lines.is_empty() or signed_line.strip_edges() == "":
		errors.append("%s: like_lines, dislike_lines and signed_line are required (their voice)" % who)
	if finisher_tier < 0 or finisher_tier > tier_thresholds.size():
		errors.append("%s: finisher_tier %d must be 0 (on signing) or one of the tiers 1..%d" % [who, finisher_tier, tier_thresholds.size()])
	if not FINISHER_KINDS.has(finisher_kind) or finisher_name.strip_edges() == "":
		errors.append("%s: finisher_kind '%s' must be one of %s, with a finisher_name" % [who, finisher_kind, FINISHER_KINDS])
	if finisher_billing.strip_edges() == "" or finisher_text.strip_edges() == "" or finisher_line.strip_edges() == "":
		errors.append("%s: a finisher contract needs finisher_billing, finisher_text and finisher_line" % who)
	if finisher_damage_type != &"" and not EnemyDefinition.DAMAGE_TYPE_NAMES.has(finisher_damage_type):
		errors.append("%s: unknown finisher_damage_type '%s'" % [who, finisher_damage_type])
	if finisher_stun < 0.0 or finisher_stun > 3.0:
		errors.append("%s: finisher_stun must be within 0..3 seconds" % who)
	if finisher_refund < 0.0 or finisher_refund > 0.5:
		errors.append("%s: finisher_refund must be within 0..0.5" % who)
	for key: Variant in finisher_status:
		if not ["burn_dps", "burn_time", "slow", "slow_time", "root_time", "stun_time"].has(str(key)):
			errors.append("%s: unknown finisher_status key '%s'" % [who, key])
	return errors
