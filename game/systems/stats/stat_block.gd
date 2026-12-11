class_name StatBlock
extends RefCounted
## Base stats plus modifiers. Final = (base + Σflat) × (1 + Σincreased) × Π(1 + more).

signal changed

const MAX_HEALTH := &"max_health"
const MOVE_SPEED := &"move_speed"
const ARMOR := &"armor"
## Multiplier applied to outgoing damage (base 1.0).
const DAMAGE := &"damage"
const CRIT_CHANCE := &"crit_chance"
const CRIT_MULTIPLIER := &"crit_multiplier"
## Attributes (GAME_DESIGN §4). Base 10 each; Attributes.refresh turns them into the derived stats.
const MIGHT := &"might"
const AGILITY := &"agility"
const INTELLECT := &"intellect"
const VITALITY := &"vitality"
const CHARISMA := &"charisma"
const MAX_MANA := &"max_mana"
## Mana per second.
const MANA_REGEN := &"mana_regen"
## Multiplier on attack and cast speed (base 1.0).
const ATTACK_SPEED := &"attack_speed"
## Multiplier on gold picked up (base 1.0).
const GOLD_FIND := &"gold_find"
## Fraction knocked off shop prices (see Attributes.price_multiplier).
const SHOP_DISCOUNT := &"shop_discount"
## Multiplier on how fast skill cooldowns recover (base 1.0).
const COOLDOWN_RATE := &"cooldown_rate"
## Resistances: the fraction of that damage type shrugged off (Damage.RESIST_STATS, capped at Damage.RESIST_CAP).
const RESIST_FIRE := &"resist_fire"
const RESIST_ARCANE := &"resist_arcane"
const RESIST_ACID := &"resist_acid"

var _base: Dictionary = {}
var _modifiers: Array[Modifier] = []


func _init(base: Dictionary = {}) -> void:
	for key: Variant in base:
		_base[StringName(key)] = float(base[key])


func set_base(stat: StringName, value: float) -> void:
	_base[stat] = value
	changed.emit()


func get_base(stat: StringName) -> float:
	return _base.get(stat, 0.0)


func add_modifier(modifier: Modifier) -> void:
	_modifiers.append(modifier)
	changed.emit()


## Removes all modifiers from a source (e.g. an unequipped item). Returns how many were removed.
## Swaps every modifier from a source for a new set, emitting `changed` once.
func replace_source(source: StringName, modifiers: Array[Modifier]) -> void:
	_modifiers = _modifiers.filter(func(m: Modifier) -> bool: return m.source != source)
	for m in modifiers:
		m.source = source
		_modifiers.append(m)
	changed.emit()


## Sum of FLAT modifiers on a stat from one source (character sheet breakdowns).
func flat_from(stat: StringName, source: StringName) -> float:
	var total := 0.0
	for m in _modifiers:
		if m.stat == stat and m.source == source and m.kind == Modifier.Kind.FLAT:
			total += m.value
	return total


func remove_modifiers_from(source: StringName) -> int:
	var before := _modifiers.size()
	_modifiers = _modifiers.filter(func(m: Modifier) -> bool: return m.source != source)
	var removed := before - _modifiers.size()
	if removed > 0:
		changed.emit()
	return removed


func get_value(stat: StringName) -> float:
	var flat := 0.0
	var increased := 0.0
	var more := 1.0
	for m in _modifiers:
		if m.stat != stat:
			continue
		match m.kind:
			Modifier.Kind.FLAT:
				flat += m.value
			Modifier.Kind.INCREASED:
				increased += m.value
			Modifier.Kind.MORE:
				more *= 1.0 + m.value
	return (get_base(stat) + flat) * maxf(0.0, 1.0 + increased) * more
