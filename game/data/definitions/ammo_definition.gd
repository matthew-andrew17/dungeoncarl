class_name AmmoDefinition
extends Resource
## Special ammunition for weapons whose basic attack has `tag` (bows): each shot spends one round and
## adds its effects to the arrow. Plain arrows are free and endless; this is the limited good stuff.
## Bought in bundles at the Green Room, found in chests. Text is the System AI's.

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
## Basic attacks with this skill tag can fire it.
@export var tag: StringName = &"bow"
@export var damage_mult: float = 1.0
## Extra enemies the arrow passes through.
@export var pierce: int = 0
## Status added to the hit (burn_dps/burn_time, slow/slow_time), merged over the shot's own.
@export var status: Dictionary = {}
## > 0: the arrow bursts on impact instead (like a fireball), with this much noise.
@export var explode_radius: float = 0.0
@export var explosion_noise: float = 0.0
## Rounds per purchase or find.
@export var bundle: int = 10
## Shop price per bundle at depth 1, plus per_depth per floor below that.
@export var price: int = 20
@export var per_depth: int = 3
@export var color: Color = Color.WHITE
## How the shot looks in flight (see SkillProjectile): "", fire, glue, steel or confetti.
@export var trail: StringName = &""

const TRAILS: Array[StringName] = [&"", &"fire", &"glue", &"steel", &"confetti"]


func short_effect() -> String:
	var parts := PackedStringArray()
	if not is_equal_approx(damage_mult, 1.0):
		parts.append("x%.2f damage" % damage_mult)
	if pierce > 0:
		parts.append("pierces %d more" % pierce)
	if status.has("burn_dps"):
		parts.append("burns %d/s for %.0fs" % [int(status.burn_dps), float(status.get("burn_time", 0.0))])
	if status.has("slow"):
		parts.append("slows %d%% for %.1fs" % [roundi(float(status.slow) * 100.0), float(status.get("slow_time", 0.0))])
	if explode_radius > 0.0:
		parts.append("bursts (radius %d, loud)" % int(explode_radius) if explosion_noise > 0.0 else "bursts (radius %d)" % int(explode_radius))
	return ", ".join(parts)


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var who := String(id) if id != &"" else resource_path
	if id == &"" or display_name.strip_edges() == "" or description.strip_edges() == "":
		errors.append("%s: id, display_name and description are required" % who)
	if damage_mult <= 0.0 or pierce < 0 or explode_radius < 0.0 or explosion_noise < 0.0:
		errors.append("%s: damage_mult must be > 0; pierce, explode_radius and noise >= 0" % who)
	if bundle < 1 or price < 1 or per_depth < 0:
		errors.append("%s: bundle and price must be >= 1, per_depth >= 0" % who)
	for key: Variant in status:
		if not ["burn_dps", "burn_time", "slow", "slow_time"].has(str(key)):
			errors.append("%s: unknown status key '%s'" % [who, key])
	if not TRAILS.has(trail):
		errors.append("%s: unknown trail '%s'" % [who, trail])
	if short_effect() == "":
		errors.append("%s: does nothing special; plain arrows are free" % who)
	return errors
