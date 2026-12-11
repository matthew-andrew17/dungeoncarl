class_name LootDropper
extends Node
## Rolls drops when enemies die (listens to the event bus; enemies know nothing about loot).
## The season's org scales gold (loot_mult) and XP (xp_mult) through the static multipliers.
## Items: enemies drop one now and then (item_drop_chance), bosses drop two Rare-or-better; chests
## and crates call drop_items too. Rarity improves with depth and the org's loot_mult.

const HEALTH_ORB_AMOUNT := 20
## XP orbs are split into chunks of at most this much, so a big kill showers gems.
const XP_ORB_MAX := 5

static var gold_mult := 1.0
static var xp_mult := 1.0
## The org's extra rarity shift (Gravemark: better loot).
static var rarity_bonus := 0.0
## The org's item_drop_mult.
static var item_mult := 1.0
## Current floor (item level and rarity shift).
static var depth := 1
const BOSS_ITEMS := 2
## Special ammo only drops while some contestant's basic attack can use it.
const AMMO_DROP_CHANCE := 0.06
const CHEST_AMMO_CHANCE := 0.35

var world: Node2D


static func scaled_gold(amount: int) -> int:
	return roundi(amount * gold_mult)


func _ready() -> void:
	EventBus.entity_died.connect(_on_entity_died)


func _on_entity_died(entity: Node, _killer: Node) -> void:
	var enemy := entity as EnemyBase
	if enemy == null or enemy.definition == null or world == null:
		return
	var rng := Rng.stream(&"loot")
	var def := enemy.definition
	var pos := enemy.global_position
	var reward := StealthRules.kill_reward_mult(enemy.killed_unseen)
	if enemy.killed_unseen and RunState.current:
		RunState.current.add_stat("unseen_kills")
	if reward > 1.0:
		world.add_child.call_deferred(FloatingText.new().setup(pos + Vector2(0, -24), "UNSEEN +%d%%" % roundi((reward - 1.0) * 100.0), Color(0.7, 0.6, 1.0), 7, 0.9))
	Pickup.spawn_gold(world, scaled_gold(roundi(rng.randi_range(def.gold_min, def.gold_max) * reward)), pos, rng)
	if rng.randf() < def.health_orb_chance:
		world.add_child.call_deferred(Pickup.new().setup(Pickup.HEALTH, HEALTH_ORB_AMOUNT, pos, rng))
	var xp := roundi(def.xp_value * xp_mult * EnemyLevel.xp_mult(enemy.level_gap) * reward)
	while xp > 0:
		var chunk := mini(XP_ORB_MAX, xp)
		world.add_child.call_deferred(Pickup.new().setup(Pickup.XP, chunk, pos, rng))
		xp -= chunk
	if enemy.is_ghoul:
		return
	if def.behavior == &"boss":
		drop_items(world, pos, rng, BOSS_ITEMS, Item.Rarity.RARE)
	elif rng.randf() < def.item_drop_chance * item_mult:
		drop_items(world, pos, rng, 1)
	maybe_drop_ammo(world, pos, AMMO_DROP_CHANCE, 0.5)


## Drops a bundle (share of a full one) of random special ammo with probability chance, if anyone can
## use it. Its own RNG stream so ammo never shifts the rest of the loot.
static func maybe_drop_ammo(p_world: Node2D, pos: Vector2, chance: float, share: float = 1.0) -> void:
	var anyone := false
	for p in PlayerRegistry.get_players():
		anyone = anyone or (p as PlayerCharacter).uses_ammo()
	var rng := Rng.stream(&"ammo")
	if not anyone or p_world == null or rng.randf() >= chance:
		return
	var list := GameContent.ammo_list()
	if list.is_empty():
		return
	var def: AmmoDefinition = list[rng.randi() % list.size()]
	var rounds := maxi(1, roundi(def.bundle * share))
	p_world.add_child.call_deferred(Pickup.new().setup_ammo(def.id, rounds, pos, rng))


## Rolls `count` items at a spot. Smart loot leans toward the weapon families of the classes in play.
static func drop_items(p_world: Node2D, pos: Vector2, rng: RandomNumberGenerator, count: int, min_rarity: int = 0) -> void:
	var families: Array = []
	var classes: Array = []
	for p in PlayerRegistry.get_players():
		for f in (p as PlayerCharacter).build.class_def().weapon_families:
			if not families.has(f):
				families.append(f)
		var k: StringName = (p as PlayerCharacter).build.klass
		if not classes.has(k):
			classes.append(k)
	var bonus := maxf(0.0, gold_mult - 1.0) + rarity_bonus
	for i in count:
		var item := LootRoller.roll(rng, depth, GameContent.item_bases().values(), GameContent.affixes().values(),
			families, bonus, min_rarity, classes)
		if item:
			p_world.add_child.call_deferred(Pickup.new().setup_item(item, pos, rng))