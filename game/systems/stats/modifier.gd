class_name Modifier
extends RefCounted
## One stat modifier. Loot, passives, races, patrons and orgs all emit these.

enum Kind { FLAT, INCREASED, MORE }

var stat: StringName
var kind: Kind
var value: float
var source: StringName


func _init(p_stat: StringName = &"", p_kind: Kind = Kind.FLAT, p_value: float = 0.0, p_source: StringName = &"") -> void:
	stat = p_stat
	kind = p_kind
	value = p_value
	source = p_source
