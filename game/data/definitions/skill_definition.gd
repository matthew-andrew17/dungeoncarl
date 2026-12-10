class_name SkillDefinition
extends Resource
## One skill or basic attack (GAME_DESIGN §4 "Skills"). Numbers live in `params`; ranks scale damage
## and breakpoints change behaviour at set ranks (e.g. Fireball leaves burning ground from rank 3).
## `delivery` picks the runtime that performs it (SkillCaster). Text is the System AI's.

## delivery -> params it needs.
const DELIVERIES := {
	&"melee_combo": ["combo"],
	&"strike": ["reach", "radius", "windup", "active", "recovery", "knockback"],
	&"projectile": ["speed", "range", "radius", "interval"],
	&"lob": ["flight", "radius", "min_range", "max_range"],
	&"nova": ["radius"],
	&"dash": ["distance", "radius"],
	&"buff": ["duration"],
	&"zone": ["radius", "duration", "tick", "max_range"],
	&"trap": ["radius", "root_time", "lifetime", "max_range"],
	&"remote_view": ["vision_radius", "duration", "max_range"],
	&"remote_charge": ["radius", "max_range"],
	&"dodge": ["speed", "duration", "iframes"],
	&"summon": ["duration", "speed", "bite_radius", "interval"],
}
## What kind of skill it is (Field Guide grouping, cards). "attack" = a weapon's basic attack,
## "movement" = the dodge button (one per class, ranked like a skill, never slotted).
const CATEGORIES := [&"attack", &"combat", &"magic", &"ranged", &"utility", &"movement"]
const CATEGORY_NAMES := {&"attack": "Weapon attack", &"combat": "Combat", &"magic": "Magic",
	&"ranged": "Ranged", &"utility": "Utility", &"movement": "Movement"}
## Deliveries that are held to aim at a spot and released to cast.
const AIMED := [&"lob", &"zone", &"trap", &"remote_view", &"remote_charge"]
const COMBO_STEP_KEYS := ["damage", "knockback", "windup", "active", "recovery", "lunge", "reach", "radius"]
const MAX_RANK := 5

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var tags: PackedStringArray = []
@export var delivery: StringName = &"projectile"
## Attribute whose points scale the damage (Attributes.scaling). Empty = none.
@export var scaling: StringName = &""
## A basic attack (the attack button) rather than a slotted skill.
@export var basic: bool = false
## Open to every class (otherwise only via a class pool or kit).
@export var generic: bool = false
@export var category: StringName = &"combat"

@export_group("Tree")
## Class skill trees: offered only once this skill is known at requires_rank or better.
@export var requires: StringName = &""
@export var requires_rank: int = 1

@export_group("Cost")
@export var mana_cost: float = 0.0
@export var cooldown: float = 0.0
## Perception radius of the noise this makes (0 = silent). Explosions make their own.
@export var noise: float = 0.0

@export_group("Numbers")
@export var max_rank: int = MAX_RANK
## Damage at rank 1 (before stats). melee_combo steps carry their own damage instead.
@export var damage: float = 0.0
## Extra damage per rank above 1 (0.15 = +15% per rank, additive).
@export var rank_damage: float = 0.15
@export var params: Dictionary = {}
## rank -> param overrides from that rank up.
@export var breakpoints: Dictionary = {}
## rank -> player-facing text for each breakpoint.
@export var breakpoint_text: Dictionary = {}

@export_group("Look")
@export var color: Color = Color.WHITE


func is_aimed() -> bool:
	return AIMED.has(delivery)


## Can go off inside a safe room (Green Room, Guild Hall), where violence is against union rules: a
## self-heal buff (Hydration Break). Playtest 2026-12-07.
func safe_room_ok() -> bool:
	return delivery == &"buff" and tags.has("heal")


func is_movement() -> bool:
	return category == &"movement"


func category_name() -> String:
	return CATEGORY_NAMES.get(category, String(category))


## "Requires Fireball rank 2" (or "").
func requirement_text() -> String:
	if requires == &"":
		return ""
	var req := GameContent.skill(requires)
	var req_name := req.display_name if req else String(requires)
	return "Requires %s" % req_name + (" rank %d" % requires_rank if requires_rank > 1 else "")


func damage_factor(rank: int) -> float:
	return 1.0 + rank_damage * (clampi(rank, 1, max_rank) - 1)


## Dashes and dodges travel further with every rank (a dash's "distance", a blink's "blink", a
## roll's "duration" at its speed).
const RANK_DISTANCE := 0.1


func distance_factor(rank: int) -> float:
	if delivery != &"dash" and delivery != &"dodge":
		return 1.0
	return 1.0 + RANK_DISTANCE * (clampi(rank, 1, max_rank) - 1)


## Params at a rank: base params, then every breakpoint at or below the rank in order. "damage"
## is the rank-scaled damage.
func params_at(rank: int) -> Dictionary:
	var out := params.duplicate(true)
	var ranks: Array = breakpoints.keys()
	ranks.sort()
	for r: Variant in ranks:
		if int(r) <= rank:
			var over: Dictionary = breakpoints[r]
			for key: Variant in over:
				out[key] = over[key]
	out["damage"] = damage * damage_factor(rank)
	var reach := distance_factor(rank)
	if reach != 1.0:
		for key: String in ["distance", "blink"]:
			if float(out.get(key, 0.0)) > 0.0:
				out[key] = float(out[key]) * reach
		if delivery == &"dodge" and float(out.get("blink", 0.0)) <= 0.0 and out.has("duration"):
			out["duration"] = float(out.duration) * reach
	return out


## Base cooldown at a rank: params "cooldown_scale" (a rank breakpoint can shorten it; Hydration
## Break). Dodges read their own cooldown_scale in PlayerCharacter.dodge_cooldown_total.
func cooldown_at(rank: int) -> float:
	if delivery == &"dodge":
		return cooldown
	return cooldown * float(params_at(rank).get("cooldown_scale", 1.0))


## Player-facing summary for offers and the character sheet.
func summary(rank: int) -> String:
	var bits := PackedStringArray()
	if mana_cost > 0.0:
		bits.append("%d mana" % roundi(mana_cost))
	if cooldown > 0.0:
		bits.append("%.1fs cooldown" % cooldown_at(rank))
	if damage > 0.0:
		bits.append("%d dmg" % roundi(damage * damage_factor(rank)))
	if scaling != &"":
		bits.append("scales with %s" % ModifierText.LABELS.get(scaling, scaling))
	return ", ".join(bits)


## Next breakpoint text above a rank ("" if none).
func next_breakpoint(rank: int) -> String:
	var ranks: Array = breakpoint_text.keys()
	ranks.sort()
	for r: Variant in ranks:
		if int(r) > rank:
			return "Rank %d: %s" % [int(r), breakpoint_text[r]]
	return ""


## The damage type a hit with params p deals: params.damage_type, else blunt for "blunt"-tagged
## skills (hammers, chairs, fists, rocks), else physical. Damage.TYPE_CHART reads it.
func damage_type_in(p: Dictionary) -> StringName:
	if p.has("damage_type"):
		return StringName(str(p.damage_type))
	return &"blunt" if tags.has("blunt") else &"physical"

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var who := String(id) if id != &"" else resource_path
	if id == &"" or display_name.strip_edges() == "" or description.strip_edges() == "":
		errors.append("%s: id, display_name and description are required" % who)
	if not DELIVERIES.has(delivery):
		errors.append("%s: unknown delivery '%s' (known: %s)" % [who, delivery, DELIVERIES.keys()])
	else:
		for key: String in DELIVERIES[delivery]:
			if not params.has(key):
				errors.append("%s: %s delivery needs param '%s'" % [who, delivery, key])
	if scaling != &"" and not Attributes.ALL.has(scaling):
		errors.append("%s: scaling '%s' is not an attribute" % [who, scaling])
	if basic and cooldown > 0.0:
		errors.append("%s: basic attacks have no cooldown" % who)
	if basic and mana_cost > 0.0 and (delivery != &"projectile" or tags.has("bow")):
		errors.append("%s: only a non-bow projectile basic attack (a spell signature) may cost mana" % who)
	if not basic and mana_cost <= 0.0 and cooldown <= 0.0:
		errors.append("%s: skills need a mana_cost or a cooldown" % who)
	if basic and generic:
		errors.append("%s: a basic attack can't also be generic" % who)
	if not CATEGORIES.has(category):
		errors.append("%s: unknown category '%s' (known: %s)" % [who, category, CATEGORIES])
	elif basic != (category == &"attack"):
		errors.append("%s: basic attacks (and only they) use the 'attack' category" % who)
	elif (category == &"movement") != (delivery == &"dodge"):
		errors.append("%s: the 'movement' category is for dodge deliveries" % who)
	if requires_rank < 1 or requires_rank > MAX_RANK:
		errors.append("%s: requires_rank must be 1..%d" % [who, MAX_RANK])
	if mana_cost < 0.0 or cooldown < 0.0 or damage < 0.0 or noise < 0.0 or rank_damage < 0.0:
		errors.append("%s: costs, damage, noise and rank_damage can't be negative" % who)
	if max_rank < 1 or max_rank > MAX_RANK:
		errors.append("%s: max_rank must be 1..%d" % [who, MAX_RANK])
	for r: Variant in breakpoints:
		if typeof(r) != TYPE_INT or int(r) < 2 or int(r) > max_rank:
			errors.append("%s: breakpoint rank %s must be an int in 2..max_rank" % [who, r])
		elif not breakpoint_text.has(r):
			errors.append("%s: breakpoint %d has no breakpoint_text" % [who, int(r)])
		elif typeof(breakpoints[r]) != TYPE_DICTIONARY:
			errors.append("%s: breakpoint %d must be a dictionary" % [who, int(r)])
	for r in range(1, max_rank + 1):
		var scale := float(params_at(r).get("cooldown_scale", 1.0))
		if scale <= 0.0 or scale > 1.0:
			errors.append("%s: cooldown_scale at rank %d must be within (0, 1]" % [who, r])
	if delivery == &"melee_combo" and params.has("combo"):
		var combo: Array = params.combo
		if combo.is_empty():
			errors.append("%s: combo needs at least one step" % who)
		for i in combo.size():
			for key: String in COMBO_STEP_KEYS:
				if not (combo[i] as Dictionary).has(key):
					errors.append("%s: combo step %d needs '%s'" % [who, i, key])
	return errors
