class_name EnemyDefinition
extends Resource
## Data for one enemy type. Behavior lives in the enemy script; numbers live here.

@export var id: StringName = &""
@export var display_name: String = ""
## Bestiary / target-frame blurb, written in the System AI's voice.
@export_multiline var description: String = ""
## Which AI script drives this enemy ("grunt" melee lunger, "spitter" ranged lobber). See EnemyFactory.
@export var behavior: StringName = &"grunt"

## Behaviours EnemyFactory can build. Kept here (not in the factory) so pure-logic validators and
## tests can check data without loading scene scripts.
const KNOWN_BEHAVIORS: Array[StringName] = [&"grunt", &"spitter", &"boss", &"generator"]

## Bestiary taxonomy: id -> [title, System AI blurb]. Every enemy belongs to one family.
const FAMILIES := {
	&"workforce": ["The Workforce", "Entry-level talent. Plentiful, underpaid, and lunging at you for the same reason they do anything: someone told them to."],
	&"management": ["Management", "The people who give the Workforce its orders, and occasionally its notice. Slower to act, harder to remove."],
	&"wildlife": ["Local Wildlife", "Fauna that came with the set. Not on payroll, not unionised, not happy."],
	&"rehired": ["The Rehired", "Former contestants and staff, brought back on worse terms. A corpse is just a contract that hasn't been renewed yet."],
	&"cast": ["The Cast", "Extras, character actors and the deeply committed. They hit their marks. The marks are you."],
	&"crew": ["The Crew", "Below-the-line talent who keep the production running: lighting, rewrites, set dressing, raising the dead."],
	&"household": ["The Household", "Hollowmere Manor's family and staff, all in period costume, all in mourning, all in your way."],
}
## How a non-boss attacks. Grunts: lunge (dash in), double (two lunges), cleave (wide arc in front),
## slam (ring around itself), pounce (leaps onto a marked landing spot), spin (a travelling whirl),
## flurry (three quick, re-aimed jabs).
## Spitters and generators: lob (arcing glob), fan (three straight shots), bolt (one fast straight
## shot), puddle (a lob that leaves a lingering pool), burst (a ring of slow shots in every direction).
const MELEE_STYLES: Array[StringName] = [&"lunge", &"double", &"cleave", &"slam", &"pounce", &"spin", &"flurry"]
const RANGED_STYLES: Array[StringName] = [&"lob", &"fan", &"bolt", &"puddle", &"burst"]
## Boss moves: slam (ring), charge (lane), cleave (arc), barrage (a scatter of lobs), line (a marching
## row of blasts towards you).
const BOSS_MOVES: Array[StringName] = [&"slam", &"charge", &"cleave", &"barrage", &"line"]
## Creature types (Damage.TYPE_CHART keys) and their bestiary names.
const CREATURE_TYPES := {&"flesh": "Flesh", &"undead": "Undead", &"construct": "Construct", &"ooze": "Ooze"}
const DAMAGE_TYPE_NAMES := {&"physical": "physical", &"fire": "fire", &"blast": "blast", &"arcane": "arcane", &"blunt": "blunt",
	&"acid": "acid"}
const STYLE_TEXT := {
	&"lunge": "Lunges after a wind-up.", &"double": "Lunges twice in a row; the second one is the one that gets you.",
	&"cleave": "Swings a wide arc in front of itself. Get behind it.", &"slam": "Slams the ground; the ring around it hurts.",
	&"lob": "Lobs arcing shots; the landing spot is marked.", &"fan": "Fires a fan of three straight shots. Stand between them, or close.",
	&"bolt": "Fires one fast, straight shot. Sidestep when it stops to aim.", &"puddle": "Lobs a glob that leaves a lingering pool. Don't stand in it.",
	&"pounce": "Leaps onto the marked circle. Be somewhere else when it lands.",
	&"spin": "Spins up, then whirls after you for a second. Back off; it gets dizzy.",
	&"burst": "Bursts a ring of slow shots in every direction. Slip through a gap.",
	&"flurry": "Jabs three times, re-aiming each time. Don't stand there and count.",
	&"charge": "charges down a lane", &"barrage": "rains marked shots around you", &"line": "sends a marching line of blasts at you",
}

## Bestiary family (see FAMILIES).
@export var family: StringName = &"workforce"
## What it's made of, for super effective hits (Damage.TYPE_CHART; see CREATURE_TYPES).
@export var creature_type: StringName = &"flesh"
## Attack pattern (see MELEE_STYLES / RANGED_STYLES); bosses use boss_moves instead.
@export var attack_style: StringName = &""
## The moves a boss picks from (see BOSS_MOVES).
@export var boss_moves: Array[StringName] = []
@export var color: Color = Color.WHITE
@export var body_radius: float = 6.0
## Animated sprite sheet (SpriteMeta.SHEETS); empty = drawn in code by its script.
@export var sprite: StringName = &""

@export_group("Stats")
@export var max_health: float = 30.0
@export var move_speed: float = 60.0
@export var armor: float = 0.0

@export_group("Attack")
@export var damage: float = 10.0
## What its attacks deal (DAMAGE_TYPE_NAMES): fire, arcane and acid are what armour resistances stop.
@export var damage_type: StringName = &"physical"
@export var knockback: float = 100.0
@export var aggro_radius: float = 120.0
@export var attack_range: float = 30.0
@export var telegraph_time: float = 0.5
@export var attack_time: float = 0.2
@export var recover_time: float = 0.6
@export var attack_cooldown: float = 0.5
## Wind-up of its first strike shortly after it notices someone (an ambush); -1 = telegraph_time.
@export var opener_telegraph: float = -1.0
## Lies hidden in the floor until it notices someone, then climbs out (grunts only).
@export var buried: bool = false

@export_group("Drops")
@export var gold_min: int = 1
@export var gold_max: int = 2
@export_range(0.0, 1.0) var health_orb_chance: float = 0.1
## Chance to drop an item (bosses always drop LootDropper.BOSS_ITEMS).
@export_range(0.0, 1.0) var item_drop_chance: float = 0.045
## XP dropped as orbs on death (before the org's xp_mult).
@export var xp_value: int = 3

@export_group("Encounters")
## Points this enemy costs from a floor's encounter budget.
@export var budget_cost: int = 1


## The attack pattern in effect (defaults: grunts lunge, spitters lob).
func style() -> StringName:
	if attack_style != &"":
		return attack_style
	return &"lunge" if behavior == &"grunt" else &"lob"


## The bestiary's type line, e.g. "Undead. Weak to fire, blunt. Resists arcane."
func type_text() -> String:
	var ct := creature_type
	var text: String = "%s." % CREATURE_TYPES.get(ct, ct)
	var weak := Damage.types_against(ct, true)
	var strong := Damage.types_against(ct, false)
	if not weak.is_empty():
		text += " Weak to %s." % ", ".join(_names(weak))
	if not strong.is_empty():
		text += " Resists %s." % ", ".join(_names(strong))
	return text


static func _names(types: Array[StringName]) -> PackedStringArray:
	var out := PackedStringArray()
	for t in types:
		out.append(String(DAMAGE_TYPE_NAMES.get(t, t)))
	return out


## One line for the bestiary on how this thing fights.
func attack_text() -> String:
	if behavior == &"boss":
		var parts := PackedStringArray()
		for m in boss_moves:
			parts.append(String(STYLE_TEXT.get(m, m)) if m != &"slam" and m != &"cleave" else ("slams the floor" if m == &"slam" else "sweeps a wide arc"))
		return "Boss: %s; at half health, calls for backup. Every move is telegraphed." % ", ".join(parts)
	var text: String = STYLE_TEXT.get(style(), "")
	if behavior == &"generator":
		text += " Raises corpses as ghouls."
	if buried:
		text += " Lies buried until you're close enough to regret it."
	if opener_telegraph >= 0.0 and opener_telegraph < telegraph_time:
		text += " The first strike comes fast."
	if damage_type != &"physical":
		text += " Deals %s damage." % DAMAGE_TYPE_NAMES.get(damage_type, damage_type)
	return text


func to_stats() -> Dictionary:
	return {
		StatBlock.MAX_HEALTH: max_health,
		StatBlock.MOVE_SPEED: move_speed,
		StatBlock.ARMOR: armor,
	}


## Returns a list of data problems; empty means valid. Encodes the design rule that an enemy can always
## notice what it can hit. Wind-ups vary by attack (rule 9): a quick jab may have none.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var who := String(id) if id != &"" else resource_path
	if id == &"":
		errors.append("%s: missing id" % who)
	if display_name.strip_edges() == "" or description.strip_edges() == "":
		errors.append("%s: display_name and description are required (bestiary)" % who)
	if sprite != &"" and not SpriteMeta.SHEETS.has(sprite):
		errors.append("%s: unknown sprite sheet %s" % [who, sprite])
	if not KNOWN_BEHAVIORS.has(behavior):
		errors.append("%s: unknown behavior '%s' (known: %s)" % [who, behavior, KNOWN_BEHAVIORS])
	for field: String in ["max_health", "move_speed", "body_radius", "attack_range", "attack_time", "recover_time"]:
		if float(get(field)) <= 0.0:
			errors.append("%s: %s must be > 0" % [who, field])
	if telegraph_time < 0.0:
		errors.append("%s: telegraph_time can't be negative" % who)
	if opener_telegraph < -1.0 or (opener_telegraph >= 0.0 and behavior == &"boss"):
		errors.append("%s: opener_telegraph must be -1 (off) or >= 0, and bosses don't ambush" % who)
	if not DAMAGE_TYPE_NAMES.has(damage_type):
		errors.append("%s: unknown damage_type '%s'" % [who, damage_type])
	if buried and behavior != &"grunt":
		errors.append("%s: only grunts can be buried" % who)
	if damage < 0.0 or armor < 0.0 or attack_cooldown < 0.0:
		errors.append("%s: damage, armor and attack_cooldown can't be negative" % who)
	if aggro_radius < attack_range:
		errors.append("%s: aggro_radius %.0f is below attack_range %.0f" % [who, aggro_radius, attack_range])
	if gold_min < 0 or gold_min > gold_max:
		errors.append("%s: gold range %d..%d is invalid" % [who, gold_min, gold_max])
	if not FAMILIES.has(family):
		errors.append("%s: unknown family '%s'" % [who, family])
	if not CREATURE_TYPES.has(creature_type):
		errors.append("%s: unknown creature_type '%s'" % [who, creature_type])
	if behavior == &"boss":
		if boss_moves.is_empty():
			errors.append("%s: a boss needs boss_moves" % who)
		for m in boss_moves:
			if not BOSS_MOVES.has(m):
				errors.append("%s: unknown boss move '%s'" % [who, m])
	elif attack_style != &"":
		var styles := MELEE_STYLES if behavior == &"grunt" else RANGED_STYLES
		if not styles.has(attack_style):
			errors.append("%s: attack_style '%s' doesn't fit behavior %s (allowed: %s)" % [who, attack_style, behavior, styles])
	if budget_cost < 1:
		errors.append("%s: budget_cost must be at least 1" % who)
	if xp_value < 0:
		errors.append("%s: xp_value can't be negative" % who)
	return errors
