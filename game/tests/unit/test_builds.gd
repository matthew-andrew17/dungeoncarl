extends TestCase
## M3 builds: attributes, mana, modifier strings, skill ranks, class picks, level-up offers, items
## and the paper balance of the class kits.


func _stats() -> StatBlock:
	return StatBlock.new(BalanceSim.CHARACTER.to_stats())


func _rng(seed_value: int = 1) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func test_modifier_text_parses_and_describes() -> void:
	var flat := ModifierText.parse("armor +5")
	assert_eq([flat.stat, flat.kind], [StatBlock.ARMOR, Modifier.Kind.FLAT])
	assert_almost(flat.value, 5.0)
	var inc := ModifierText.parse("damage +12%")
	assert_eq(inc.kind, Modifier.Kind.INCREASED)
	assert_almost(inc.value, 0.12)
	var more := ModifierText.parse("move_speed x-20%")
	assert_eq(more.kind, Modifier.Kind.MORE)
	assert_almost(more.value, -0.2)
	for bad: String in ["luck +3", "armor", "armor +x", "armor x5", "armor +5 +6"]:
		assert_true(ModifierText.parse(bad) == null, "rejects '%s'" % bad)
	assert_eq(ModifierText.describe_text("crit_chance +0.03"), "+3% crit chance")
	assert_eq(ModifierText.describe_text("might +2"), "+2 Might")
	assert_eq(ModifierText.describe_text("move_speed x-20%"), "20% less move speed")


func test_attributes_derive_from_points_above_baseline() -> void:
	var stats := _stats()
	Attributes.refresh(stats)
	var hp := stats.get_value(StatBlock.MAX_HEALTH)
	var mana := stats.get_value(StatBlock.MAX_MANA)
	var regen := stats.get_value(StatBlock.MANA_REGEN)
	stats.add_modifier(Modifier.new(StatBlock.VITALITY, Modifier.Kind.FLAT, 5.0, &"test"))
	stats.add_modifier(Modifier.new(StatBlock.INTELLECT, Modifier.Kind.FLAT, 4.0, &"test"))
	stats.add_modifier(Modifier.new(StatBlock.AGILITY, Modifier.Kind.FLAT, 10.0, &"test"))
	stats.add_modifier(Modifier.new(StatBlock.CHARISMA, Modifier.Kind.FLAT, 50.0, &"test"))
	Attributes.refresh(stats)
	assert_almost(stats.get_value(StatBlock.MAX_HEALTH), hp + 5.0 * Attributes.VITALITY_HEALTH)
	assert_almost(stats.get_value(StatBlock.MAX_MANA), mana + 4.0 * Attributes.INTELLECT_MANA)
	assert_almost(stats.get_value(StatBlock.MANA_REGEN), regen + 4.0 * Attributes.INTELLECT_REGEN, 0.001, "Intellect speeds mana regen")
	assert_almost(stats.get_value(StatBlock.ATTACK_SPEED), 1.0 + 10.0 * Attributes.AGILITY_ATTACK_SPEED)
	assert_almost(Attributes.price_multiplier(stats), 1.0 - Attributes.MAX_DISCOUNT, 0.001, "discount is capped")
	# Refreshing twice doesn't stack.
	Attributes.refresh(stats)
	assert_almost(stats.get_value(StatBlock.MAX_HEALTH), hp + 5.0 * Attributes.VITALITY_HEALTH)
	assert_almost(Attributes.scaling(stats, StatBlock.INTELLECT), 1.0 + 4.0 * Attributes.SKILL_SCALING)
	assert_almost(Attributes.scaling(stats, &""), 1.0)


func test_resource_pool_spends_regens_and_keeps_ratio() -> void:
	var pool := ResourcePool.new(40.0, 2.0)
	assert_true(pool.spend(30.0))
	assert_false(pool.spend(20.0), "can't overspend")
	assert_almost(pool.current, 10.0)
	pool.tick(2.5)
	assert_almost(pool.current, 15.0)
	pool.tick(100.0)
	assert_almost(pool.current, 40.0, 0.001, "regen stops at the cap")
	pool.spend(20.0)
	pool.set_max(80.0)
	assert_almost(pool.current, 40.0, 0.001, "a bigger pool keeps the fill ratio")


func test_skill_params_apply_breakpoints_in_order() -> void:
	var grenade := GameContent.skill(&"grenade")
	assert_false(grenade.params_at(2).has("cluster"))
	assert_eq(int(grenade.params_at(3).cluster), 3)
	assert_almost(float(grenade.params_at(4).radius), float(grenade.params.radius), 0.001, "rank 4 keeps the base radius")
	assert_almost(float(grenade.params_at(5).radius), 46.0)
	assert_almost(float(grenade.params_at(1).damage), grenade.damage)
	assert_almost(float(grenade.params_at(3).damage), grenade.damage * (1.0 + 2.0 * grenade.rank_damage))
	assert_false(grenade.params.has("cluster"), "params_at doesn't mutate the resource")


func test_class_pick_swaps_the_kit_and_keeps_ranks() -> void:
	var build := CharacterBuild.create(&"human")
	assert_eq(build.basic_attack(), &"folding_chair")
	assert_eq(build.slots, [&"", &"", &"", &""] as Array[StringName], "melee only: the grenade must be found")
	assert_eq(build.equipped(&"weapon").base, &"folding_chair", "the chair is a real item")
	build.rank_up(&"folding_chair")
	assert_true(build.set_class(&"fighter"))
	assert_false(build.set_class(&"contestant"), "the unclassed kit can't be picked")
	assert_eq(build.basic_attack(), &"longsword", "the Fighter's signature sword attack")
	assert_eq(build.rank(&"longsword"), 2, "weapon training carries over to every weapon attack")
	assert_eq(build.dodge_skill(), &"shoulder_check")
	assert_eq(build.slots[0], &"cleave")
	assert_eq(build.equipped(&"weapon").base, &"rusty_longsword", "the class weapon is worn")
	assert_eq(build.bag.size(), 1, "the chair goes into the bag")
	assert_true(build.learnable_skills().has(&"grenade"), "the grenade is a findable generic skill")
	assert_true(build.learnable_skills().has(&"dramatic_entrance"))
	assert_false(build.learnable_skills().has(&"war_cry"), "tree: War Cry needs Dramatic Entrance first")
	assert_true(build.learn(&"dramatic_entrance"))
	assert_true(build.learnable_skills().has(&"war_cry"))
	assert_false(build.learnable_skills().has(&"fireball"), "other classes' skills aren't offered")


func test_each_species_starts_with_its_own_weapon() -> void:
	assert_eq(CharacterBuild.create(&"goblin").equipped(&"weapon").base, &"hobby_bow")
	assert_eq(CharacterBuild.create(&"goblin").basic_attack(), &"bow_shot", "an unclassed goblin shoots")
	assert_eq(CharacterBuild.create(&"hill_dwarf").equipped(&"weapon").base, &"claw_hammer")
	var build := CharacterBuild.create(&"goblin")
	assert_true(build.set_class(&"pyromancer"))
	assert_eq(build.equipped(&"weapon").base, &"mop_staff", "the class weapon still replaces it")
	assert_eq(build.bag[0].base, &"hobby_bow", "the species weapon goes into the bag")


func test_the_weapon_picks_the_attack_and_the_class_its_signature() -> void:
	var fighter := CharacterBuild.create()
	fighter.set_class(&"fighter")
	_wield(fighter, &"hobby_bow")
	assert_eq(fighter.basic_attack(), &"bow_shot", "a Fighter with a bow shoots arrows")
	assert_false(GameContent.skill(&"bow_shot").params.has("charge_time"), "only the Hunter draws and charges")
	_wield(fighter, &"claw_hammer")
	assert_eq(fighter.basic_attack(), &"bludgeon", "no signature for blunt: the hammer's own attack")
	fighter.unequip(&"weapon")
	assert_eq(fighter.basic_attack(), GameContent.UNARMED, "no weapon: fists")
	var hunter := CharacterBuild.create()
	hunter.set_class(&"hunter")
	assert_eq(hunter.basic_attack(), &"shortbow")
	_wield(hunter, &"compound_bow")
	assert_eq(hunter.basic_attack(), &"shortbow", "any bow gets the Hunter's draw shot")
	_wield(hunter, &"mop_staff")
	assert_eq(hunter.basic_attack(), &"staff_zap")
	var pyro := CharacterBuild.create()
	pyro.set_class(&"pyromancer")
	assert_eq(pyro.basic_attack(), &"fire_bolt")
	assert_true(GameContent.skill(&"fire_bolt").mana_cost > 0.0, "the Fire Bolt signature costs mana")
	assert_eq(pyro.plain_attack(), &"staff_zap", "out of mana, the staff's own zap")
	for c: StringName in [&"contestant", &"fighter", &"hunter", &"pyromancer"]:
		var k := GameContent.classes()[c] as ClassDefinition
		assert_true(GameContent.skill(k.dodge_skill).is_movement(), "%s dodge" % c)


func test_each_level_banks_a_pick_and_attribute_points() -> void:
	var build := CharacterBuild.create()
	build.set_class(&"pyromancer")
	build.on_level(3)
	assert_eq([build.picks, build.stat_points], [2, 2 * CharacterBuild.STAT_POINTS_PER_LEVEL])
	assert_true(build.has_level_up())
	var before := int(build.trained.get(StatBlock.INTELLECT, 0))
	assert_true(build.spend_stat(StatBlock.INTELLECT))
	assert_false(build.spend_stat(&"luck"))
	assert_eq(int(build.trained.get(StatBlock.INTELLECT, 0)), before + 1)
	assert_false(LevelUpOffers.candidates(build).any(func(c: Dictionary) -> bool: return c.type == "attribute"),
		"attributes come from points, not cards")
	assert_true(LevelUpOffers.candidates(build).any(func(c: Dictionary) -> bool: return c.id == &"blink"),
		"the class dodge ranks up through cards")
	assert_true(build.rank_up(&"blink"))
	assert_eq([build.dodge_rank, build.rank(&"blink"), build.rank(&"dodge_roll")], [2, 2, 0])
	var copy := CharacterBuild.from_dict(JSON.parse_string(JSON.stringify(build.to_dict())))
	assert_eq([copy.stat_points, copy.dodge_rank], [build.stat_points, 2])
	var old := build.to_dict()
	old.erase("basic_rank")
	old.skills["fire_bolt"] = 3
	assert_eq(CharacterBuild.from_dict(old).basic_rank, 3, "old saves move basic-attack ranks into weapon training")


func test_build_stats_grow_with_level_and_class() -> void:
	var build := CharacterBuild.create(&"hill_dwarf")
	build.set_class(&"fighter")
	var low := _stats()
	build.apply_to(low, 1)
	var high := _stats()
	build.apply_to(high, 10)
	assert_true(high.get_value(StatBlock.MIGHT) > low.get_value(StatBlock.MIGHT), "Might grows with level")
	assert_almost(low.get_value(StatBlock.MIGHT), 12.0 + 3.0, 0.001, "dwarf 12 + fighter 3")
	assert_true(low.get_value(StatBlock.ARMOR) >= 7.0, "dwarf and fighter armor")
	# Reapplying replaces rather than stacks.
	build.apply_to(low, 1)
	assert_almost(low.get_value(StatBlock.MIGHT), 15.0)


func test_the_next_class_tree_skill_is_always_dealt() -> void:
	# Playtest 2026-12-07: runs ended before the top of a class tree ever showed up.
	var build := CharacterBuild.create(&"human")
	build.set_class(&"pyromancer")
	for seed_value in 20:
		var ids := LevelUpOffers.deal(build, _rng(seed_value)).map(func(c: Dictionary) -> String: return "%s:%s" % [c.type, c.id])
		assert_true(ids.has("skill:flame_nova"), "flame_nova is on the table (seed %d): %s" % [seed_value, ids])
	build.learn(&"flame_nova")
	var later := LevelUpOffers.deal(build, _rng(1)).map(func(c: Dictionary) -> String: return "%s:%s" % [c.type, c.id])
	assert_true(later.has("skill:fire_wall"), "then fire_wall: %s" % [later])


func test_level_up_offers_are_varied_and_apply() -> void:
	var build := CharacterBuild.create(&"human")
	build.set_class(&"pyromancer")
	assert_eq(LevelUpOffers.card_count(build), LevelUpOffers.SKILL_CARDS + 1 + LevelUpOffers.UPGRADE_CARDS,
		"four skill cards (humans see an extra one) and four general upgrades")
	for seed_value in 20:
		var cards := LevelUpOffers.deal(build, _rng(seed_value))
		assert_eq(cards.size(), LevelUpOffers.card_count(build))
		var rows := cards.map(func(c: Dictionary) -> String: return LevelUpOffers.row_of(c))
		assert_eq(rows.count(LevelUpOffers.ROW_SKILLS), LevelUpOffers.skill_card_count(build), "a full skills row")
		assert_eq(rows.count(LevelUpOffers.ROW_UPGRADES), LevelUpOffers.UPGRADE_CARDS, "a full upgrades row")
		assert_eq(rows.slice(0, LevelUpOffers.skill_card_count(build)).count(LevelUpOffers.ROW_SKILLS), LevelUpOffers.skill_card_count(build),
			"skills come first, then the upgrades")
		var per_type := {}
		var seen := {}
		for c: Dictionary in cards:
			per_type[c.type] = int(per_type.get(c.type, 0)) + 1
			var key: String = "%s:%s" % [c.type, c.id]
			assert_false(seen.has(key), "no duplicate cards")
			seen[key] = true
			assert_false(c.has("weight"))
		for t: String in per_type:
			assert_true(t == "perk" or int(per_type[t]) <= LevelUpOffers.MAX_PER_TYPE, "at most %d %s cards" % [LevelUpOffers.MAX_PER_TYPE, t])
		assert_true(cards.any(func(c: Dictionary) -> bool: return c.type == "rank" and StringName(c.id) == build.basic_attack()),
			"weapon training is always on offer after the class pick")
	build.basic_rank = GameContent.skill(build.basic_attack()).max_rank
	assert_false(LevelUpOffers.deal(build, _rng(3)).any(func(c: Dictionary) -> bool: return StringName(c.id) == build.basic_attack()),
		"no training card once it is maxed")
	build.basic_rank = 1
	assert_eq(build.on_level(3), 2, "two levels bank two picks")
	var offer := build.open_offer(_rng(5))
	assert_eq(build.open_offer(_rng(99)), offer, "reopening shows the same cards")
	assert_true(build.choose(0))
	assert_eq(build.picks, 1)
	assert_true(build.offer.is_empty())
	assert_true(LevelUpOffers.apply(build, {"type": "skill", "id": "flame_nova"}))
	assert_eq(build.slots.find(&"flame_nova") >= 0, true)
	assert_false(LevelUpOffers.apply(build, {"type": "skill", "id": "flame_nova"}), "can't learn twice")
	assert_false(LevelUpOffers.apply(build, {"type": "attribute", "id": "luck"}))



func test_full_slots_learn_into_the_skill_book_and_slots_can_be_edited() -> void:
	var build := CharacterBuild.create()
	build.set_class(&"fighter")
	for s: StringName in [&"grenade", &"war_cry", &"dramatic_entrance"]:
		build.learn(s)
	assert_eq(build.free_slot(), -1)
	assert_true(LevelUpOffers.candidates(build).any(func(c: Dictionary) -> bool: return c.type == "skill"),
		"full slots still offer new skills")
	var extra: StringName = build.learnable_skills()[0]
	assert_true(build.learn(extra))
	assert_false(build.slots.has(extra), "learned into the book")
	assert_eq(build.unslotted_skills(), [extra])
	var first := build.slots[0]
	assert_true(build.swap_slots(0, 3))
	assert_eq(build.slots[3], first)
	assert_true(build.unslot(3))
	assert_true(build.unslotted_skills().has(first))
	assert_true(build.slot_skill(extra, 3))
	var displaced := build.slots[0]
	assert_true(build.slot_skill(extra, 0), "moving a slotted skill swaps")
	assert_eq([build.slots[0], build.slots[3]], [extra, displaced])
	assert_false(build.slot_skill(build.basic_attack()), "the basic attack never goes in a slot")
	assert_false(build.slots.has(first))
	var copy := CharacterBuild.from_dict(JSON.parse_string(JSON.stringify(build.to_dict())))
	assert_eq(copy.slots, build.slots, "an un-slotted starting skill stays un-slotted after a reload")


func test_special_ammo_is_spent_cycled_and_saved() -> void:
	var build := CharacterBuild.create()
	assert_true(build.use_ammo() == null, "plain arrows by default")
	build.add_ammo(&"flaming_arrows", 2)
	build.add_ammo(&"bodkin_points", 1)
	build.add_ammo(&"no_such_ammo", 5)
	assert_false(build.ammo.has(&"no_such_ammo"))
	assert_eq(build.cycle_ammo(), &"bodkin_points", "cycles in id order")
	assert_eq(build.cycle_ammo(), &"flaming_arrows")
	assert_eq(build.cycle_ammo(), &"", "then back to plain")
	assert_true(build.select_ammo(&"flaming_arrows"))
	var copy := CharacterBuild.from_dict(JSON.parse_string(JSON.stringify(build.to_dict())))
	assert_eq([copy.ammo_selected, copy.ammo_count(&"flaming_arrows")], [&"flaming_arrows", 2], "quiver survives a save")
	assert_eq(build.use_ammo().id, &"flaming_arrows")
	assert_eq(build.use_ammo().id, &"flaming_arrows")
	assert_eq(build.ammo_selected, &"", "the last round unloads itself")
	assert_true(build.use_ammo() == null)
	assert_false(build.select_ammo(&"flaming_arrows"), "can't load an empty type")


func test_weapon_text_names_its_attack() -> void:
	var bases := GameContent.item_bases()
	var bow := LootRoller.make_basic(bases[&"hobby_bow"], 1)
	assert_true(bow.flavor_text().contains("Attack: Bow Shot (ranged shot)"), bow.flavor_text())
	var hunter: ClassDefinition = GameContent.classes()[&"hunter"]
	assert_true(bow.attack_text(hunter).contains("Shortbow (ranged shot, hold to draw) (Hunter signature)"), bow.attack_text(hunter))
	assert_true(LootRoller.make_basic(bases[&"sledgehammer"], 1).attack_text().contains("melee combo"))
	assert_eq(LootRoller.make_basic(bases[&"hard_hat"], 1).attack_text(), "", "armour has no attack")


func test_weapon_attack_speed_comes_from_the_base_and_saves() -> void:
	var bases := GameContent.item_bases()
	var slow := LootRoller.make_basic(bases[&"sledgehammer"], 1)
	var fast := LootRoller.make_basic(bases[&"bootleg_katana"], 1)
	assert_true(slow.attack_speed < 1.0)
	assert_true(fast.attack_speed > 1.0)
	assert_true(slow.speed_text().contains("Sluggish"), slow.speed_text())
	assert_eq(LootRoller.make_basic(bases[&"hard_hat"], 1).speed_text(), "", "armour has no speed")
	assert_eq(Item.from_dict(JSON.parse_string(JSON.stringify(fast.to_dict()))).attack_speed, fast.attack_speed)
	var old := fast.to_dict()
	old.erase("speed")
	assert_eq(Item.from_dict(old).attack_speed, fast.attack_speed, "old saves fall back to the base speed")
	assert_false(fast.appraisal().is_empty())
	assert_eq(fast.appraisal(), Item.from_dict(fast.to_dict()).appraisal(), "the same item gets the same quip")


func test_item_text_puts_the_quote_on_its_own_line_with_an_author() -> void:
	var bow := LootRoller.make_basic(GameContent.item_bases()[&"hobby_bow"], 1)
	var lines := bow.flavor_text().split("\n")
	assert_eq(lines.size(), 3, bow.flavor_text())
	assert_true(lines[1].begins_with("\"") and lines[1].ends_with("\""), "the quote gets a line")
	assert_true(lines[2].begins_with("- The System AI"), "and an author")
	assert_eq(Item.from_dict(bow.to_dict()).appraisal_author(), bow.appraisal_author(), "the same author after a reload")


func test_a_fresh_hunter_can_learn_the_bear_trap() -> void:
	var build := CharacterBuild.create(&"human")
	assert_true(build.set_class(&"hunter"))
	assert_true(build.learnable_skills().has(&"bear_trap"), "only needs Volley, which the Hunter starts with")


func test_build_round_trips_through_a_dictionary() -> void:
	var build := CharacterBuild.create(&"goblin")
	build.set_class(&"hunter")
	build.train(StatBlock.AGILITY, 2)
	build.add_perk(&"cardio")
	build.on_level(2)
	build.open_offer(_rng(3))
	var item := LootRoller.roll(_rng(4), 3, GameContent.item_bases().values(), GameContent.affixes().values())
	build.take(item)
	var copy := CharacterBuild.from_dict(JSON.parse_string(JSON.stringify(build.to_dict())))
	assert_eq(copy.to_dict(), build.to_dict(), "JSON round trip")
	var a := _stats()
	var b := _stats()
	build.apply_to(a, 4)
	copy.apply_to(b, 4)
	for stat: StringName in [StatBlock.AGILITY, StatBlock.MOVE_SPEED, StatBlock.GOLD_FIND, StatBlock.CRIT_CHANCE]:
		assert_almost(b.get_value(stat), a.get_value(stat), 0.0001, String(stat))
	assert_eq(CharacterBuild.from_dict({}).basic_attack(), &"folding_chair", "missing build = fresh contestant")


func test_items_equip_swap_and_sell() -> void:
	var build := CharacterBuild.create()
	var bases := GameContent.item_bases()
	var one := Item.new()
	one.slot = &"head"
	one.mods = PackedStringArray(["armor +4"])
	var two := Item.new()
	two.slot = &"head"
	two.mods = PackedStringArray(["armor +9"])
	assert_eq(build.take(one), "equipped")
	assert_eq(build.take(two), "bagged")
	assert_true(build.equip_from_bag(0))
	assert_eq(build.equipped(&"head"), two)
	assert_eq(build.bag, [one] as Array[Item], "the old item swaps into the bag")
	var stats := _stats()
	build.apply_to(stats, 1)
	assert_almost(stats.get_value(StatBlock.ARMOR), 9.0)
	assert_eq(build.sell_from_bag(0), one.sell_value())
	assert_true(build.bag.is_empty())
	assert_true(bases.size() > 0)


func test_item_comparison_lists_stat_changes() -> void:
	var worn := Item.new()
	worn.mods = PackedStringArray(["armor +4", "damage +5%"])
	var offered := Item.new()
	offered.mods = PackedStringArray(["armor +9", "agility +2", "damage +5%"])
	var lines := PackedStringArray()
	for m in offered.compare_to(worn):
		lines.append(ModifierText.describe(m))
	assert_eq(lines, PackedStringArray(["+5 armor", "+2 Agility"]), "equal stats drop out")
	lines.clear()
	for m in worn.compare_to(offered):
		lines.append(ModifierText.describe(m))
	assert_eq(lines, PackedStringArray(["-5 armor", "-2 Agility"]), "losses show too")
	assert_eq(offered.compare_to(null).size(), 3, "versus an empty slot: everything is a gain")


func test_kit_only_bases_never_drop() -> void:
	var bases: Array = GameContent.item_bases().values()
	var rng := _rng(5)
	for i in 300:
		assert_true(LootRoller.pick_base(rng, 9, bases, [&"blunt"]).drops, "rolled a kit-only base")


func test_loot_rolls_named_items_with_rarity_affixes() -> void:
	var bases: Array = GameContent.item_bases().values()
	var affixes: Array = GameContent.affixes().values()
	var rng := _rng(7)
	var counts := [0, 0, 0, 0, 0]
	for i in 400:
		var item := LootRoller.roll(rng, 3, bases, affixes)
		counts[item.rarity] += 1
		var base := GameContent.item_bases()[item.base] as ItemBaseDefinition
		assert_eq(item.mods.size(), base.implicits.size() + Item.AFFIX_COUNT[item.rarity], item.name)
		assert_true(item.name.contains(base.display_name), item.name)
		assert_eq(ModifierText.invalid(item.mods), PackedStringArray(), item.name)
	assert_true(counts[0] > counts[2] and counts[2] > counts[4], "rarer is rarer: %s" % [counts])
	var guaranteed := LootRoller.roll(rng, 1, bases, affixes, [], 0.0, Item.Rarity.RARE)
	assert_true(guaranteed.rarity >= Item.Rarity.RARE, "min rarity is honoured")
	var deep := 0
	var shallow := 0
	for i in 300:
		deep += LootRoller.roll_rarity(rng, 8)
		shallow += LootRoller.roll_rarity(rng, 1)
	assert_true(deep > shallow, "deeper floors roll better")


func test_smart_loot_leans_toward_class_families() -> void:
	var bases: Array = GameContent.item_bases().values()
	var rng := _rng(11)
	var bows := 0
	for i in 500:
		if LootRoller.pick_base(rng, 1, bases, [&"bow"]).family == &"bow":
			bows += 1
	# One bow base among ~16: ~6% by chance, ~40% with smart loot.
	assert_true(bows > 150, "bows: %d/500" % bows)


func test_class_affinity_items_roll_more_for_their_class() -> void:
	# Every class's kit items (class_affinity) should show up far more often when that class is the
	# one rolling: staff items for the pyromancer, sword/blunt for the fighter.
	var bases: Array = GameContent.item_bases().values()
	var rng := _rng(23)
	var staff_kit := bases.filter(func(b: ItemBaseDefinition) -> bool: return b.class_affinity.has(&"pyromancer"))
	assert_true(not staff_kit.is_empty(), "some bases are tagged with a class affinity")
	var hits := 0
	for i in 500:
		var b := LootRoller.pick_base(rng, 9, bases, [], [&"pyromancer"])
		if b.class_affinity.has(&"pyromancer"):
			hits += 1
	# 6 of 29 bases are pyromancer kit: ~21% by chance, ~52% with the affinity lean.
	assert_true(hits > 150, "pyromancer kit hits: %d/500" % hits)


func test_class_kits_are_balanced_on_paper() -> void:
	var org := load("res://data/orgs/velocorp.tres") as OrgDefinition
	var intern := load("res://data/enemies/unpaid_intern.tres") as EnemyDefinition
	for level in [1, 5, 9]:
		var dps := []
		var total := 0.0
		for c: ClassDefinition in GameContent.selectable_classes():
			var v := BalanceSim.kit_dps(c.id, level)
			dps.append(v)
			total += v
		var mean := total / dps.size()
		for v: float in dps:
			assert_true(absf(v - mean) / mean <= 0.35, "level %d kit DPS %s within 35%% of the mean" % [level, dps])
		var unclassed := BalanceSim.kit_dps(GameContent.UNCLASSED, level)
		assert_true(unclassed <= mean * 1.05, "picking a class is an upgrade (level %d: %.1f vs %.1f)" % [level, unclassed, mean])
	for depth in range(1, 6):
		for id: StringName in [&"contestant", &"fighter", &"pyromancer", &"hunter"]:
			var ttk := BalanceSim.time_to_kill(id, intern, depth, org)
			# Floors 2+ carry the post-tutorial health step on purpose.
			var cap := 3.5 if depth < 2 else 3.5 * (1.0 + org.post_tutorial_health) * 1.1
			assert_true(ttk > 0.3 and ttk < cap, "%s kills an intern at depth %d in %.2fs" % [id, depth, ttk])


func _wield(build: CharacterBuild, base: StringName) -> void:
	build.bag.append(LootRoller.make_basic(GameContent.item_bases()[base], 1))
	build.equip_from_bag(build.bag.size() - 1)

func test_skill_tree_lays_out_every_class_and_its_unlock_chains() -> void:
	var by_id := {}
	for group: Dictionary in SkillTree.groups(2):
		by_id[group.id] = group
	assert_true(by_id.has(&"general") and by_id.has(GameContent.UNCLASSED))
	for c: ClassDefinition in GameContent.selectable_classes():
		var roles: Array = by_id[c.id].rows.map(func(r: Dictionary) -> StringName: return r.role)
		assert_true(roles.has(SkillTree.WEAPON) and roles.has(SkillTree.DODGE) and roles.has(SkillTree.START), String(c.id))
	var depth := func(group: StringName, skill: StringName) -> int:
		for r: Dictionary in by_id[group].rows:
			if r.id == skill:
				return int(r.depth)
		return -1
	assert_eq([depth.call(&"fighter", &"cleave"), depth.call(&"fighter", &"dramatic_entrance"), depth.call(&"fighter", &"war_cry")],
		[0, 1, 2], "each skill sits under the one it needs")
	assert_eq(depth.call(&"hunter", &"bear_trap"), 1)
	assert_eq(depth.call(&"general", &"grenade"), 0)


func test_skill_tree_layout_puts_the_kit_on_top_and_children_under_parents() -> void:
	var rows: Array = [
		{"id": &"sig", "depth": 0, "role": SkillTree.WEAPON}, {"id": &"roll", "depth": 0, "role": SkillTree.DODGE},
		{"id": &"a", "depth": 0, "role": SkillTree.START}, {"id": &"b", "depth": 1, "role": SkillTree.TREE},
		{"id": &"c", "depth": 1, "role": SkillTree.TREE}, {"id": &"d", "depth": 2, "role": SkillTree.TREE},
		{"id": &"e", "depth": 0, "role": SkillTree.TREE}]
	var out := SkillTree.layout(rows)
	var at := {}
	for n: Dictionary in out.nodes:
		at[n.row.id] = n
	assert_eq([out.cols, out.tiers], [3, 4], "three leaves wide (b... d, e), kit + three tiers deep")
	assert_eq([at[&"sig"].tier, at[&"roll"].tier, at[&"a"].tier, at[&"b"].tier, at[&"d"].tier], [0, 0, 1, 2, 3])
	assert_eq([at[&"b"].parent, at[&"d"].parent, at[&"e"].parent], [&"a", &"c", &""])
	assert_almost(at[&"a"].col, (at[&"b"].col + at[&"c"].col) * 0.5, 0.001, "a parent sits over its children")
	assert_almost(at[&"c"].col, at[&"d"].col, 0.001, "an only child sits straight under")
	assert_almost((at[&"sig"].col + at[&"roll"].col) * 0.5, 1.0, 0.001, "the kit band is centred")
	var general := SkillTree.layout([{"id": &"x", "depth": 0, "role": SkillTree.GENERAL}, {"id": &"y", "depth": 0, "role": SkillTree.GENERAL}])
	assert_eq([general.cols, general.tiers, general.nodes[0].tier], [2, 1, 0], "no kit: skills start on tier 0")


func test_contestant_look_follows_species_and_gear() -> void:
	var bases := GameContent.item_bases()
	var dwarf := CharacterBuild.create(&"hill_dwarf")
	var look := ContestantLook.for_build(dwarf, Color.RED, bases)
	var race := GameContent.race(&"hill_dwarf")
	assert_eq(look.skin, race.skin_color)
	assert_eq(look.hair_paint(), race.hair_color, "bare head: the species' hair")
	assert_true(look.beard and look.width > 1.0, "dwarves are bearded and broad")
	assert_eq(look.accent, Color.RED, "unclassed: the collar matches the jacket")
	assert_eq(look.shirt, ContestantLook.DEFAULT_SHIRT)
	assert_eq(look.jacket, Color.RED, "no armour: the jacket is the player colour")
	assert_eq(ContestantLook.for_build(CharacterBuild.create(&"goblin"), Color.RED, bases).ears, &"pointed")
	dwarf.set_class(&"fighter")
	for id: StringName in [&"hard_hat", &"hi_vis_vest", &"oven_mitts", &"steel_toes", &"coach_whistle"]:
		dwarf.take(LootRoller.make_basic(bases[id], 1))
	look = ContestantLook.for_build(dwarf, Color.RED, bases)
	assert_eq(look.accent, GameContent.get_class_def(&"fighter").accent)
	assert_eq(look.hair_paint(), bases[&"hard_hat"].color, "a hat covers the hair")
	assert_eq(look.head_shape, &"brim")
	assert_eq(look.jacket, bases[&"hi_vis_vest"].color, "body armour is the outer layer")
	assert_eq(look.outfit, Color.RED, "the player colour is kept")
	assert_eq(look.body_shape, &"stripes")
	assert_eq([look.hands, look.hands_shape], [bases[&"oven_mitts"].color, &"mitts"])
	assert_eq([look.shoes, look.feet_shape], [bases[&"steel_toes"].color, &"boots"])
	assert_eq(look.amulet, bases[&"coach_whistle"].color)
	assert_eq(look.ring.a, 0.0, "no ring worn")
	for shape_base: StringName in ContestantLook.SHAPES:
		assert_true(bases.has(shape_base), "shape for a real base: %s" % shape_base)

func test_retirees_look_like_they_finished() -> void:
	var bases := GameContent.item_bases()
	var look := ContestantLook.for_retiree({"race": "goblin", "class": "hunter", "wear": {"head": "hard_hat", "feet": "foam_clogs"}}, bases)
	assert_eq(look.skin, GameContent.race(&"goblin").skin_color)
	assert_eq(look.accent, GameContent.get_class_def(&"hunter").accent)
	assert_eq(look.hair_paint(), bases[&"hard_hat"].color)
	assert_eq(look.shoes, bases[&"foam_clogs"].color)
	assert_eq(look.shirt, ContestantLook.DEFAULT_SHIRT, "nothing else worn: not even the class weapon's kit")
	var old := ContestantLook.for_retiree({"race": "hill_dwarf", "class": "fighter",
		"item": LootRoller.make_basic(bases[&"hi_vis_vest"], 2).to_dict()}, bases)
	assert_eq(old.jacket, bases[&"hi_vis_vest"].color, "older retirees wear their signature item")
	assert_true(old.beard)
	assert_eq(ContestantLook.for_retiree({}, bases).skin, GameContent.race(&"human").skin_color, "an empty record still draws")

func test_body_type_is_saved_and_drawn() -> void:
	var build := CharacterBuild.create(&"goblin")
	assert_eq(ContestantLook.for_build(build, Color.RED).sheet(), &"contestant", "male by default")
	build.body_type = &"female"
	var back := CharacterBuild.from_dict(build.to_dict())
	assert_eq(back.body_type, &"female", "the body survives a save")
	assert_eq(ContestantLook.for_build(back, Color.RED).sheet(), &"contestant_f")
	var old := build.to_dict()
	old.erase("body_type")
	assert_eq(CharacterBuild.from_dict(old).body_type, &"male", "older saves draw the male rig")
	assert_eq(ContestantLook.body_or_default("robot"), &"male")
	assert_eq(ContestantLook.for_retiree({"race": "human", "body_type": "female"}).sheet(), &"contestant_f",
		"retirees keep their body")

func test_hydration_break_cooldown_shrinks_with_rank() -> void:
	# Playtest 2026-12-07: it was too strong on 18 s; now a long cooldown that ranks bring down.
	var def := GameContent.skill(&"hydration_break")
	assert_true(def.cooldown_at(1) >= 45.0, "a long cooldown at rank 1")
	for r in range(2, def.max_rank + 1):
		assert_true(def.cooldown_at(r) < def.cooldown_at(r - 1), "rank %d is quicker than rank %d" % [r, r - 1])
	assert_true(def.summary(def.max_rank).contains("%.1fs" % def.cooldown_at(def.max_rank)), "the summary shows the ranked cooldown")


func test_dashes_and_dodges_travel_further_with_rank() -> void:
	# Steam Deck playtest: ranking a dash changed everything but how far it went.
	var dash := GameContent.skill(&"dramatic_entrance")
	assert_true(float(dash.params_at(3).distance) > float(dash.params_at(1).distance), "a ranked dash goes further")
	var roll := GameContent.skill(&"dodge_roll")
	var r1 := roll.params_at(1)
	var r2 := roll.params_at(2)
	assert_true(float(r2.speed) * float(r2.duration) > float(r1.speed) * float(r1.duration), "a ranked roll covers more ground")
	var blink := GameContent.skill(&"blink")
	assert_true(float(blink.params_at(2).blink) > float(blink.params_at(1).blink), "a ranked blink goes further")
	assert_eq(GameContent.skill(&"cleave").distance_factor(4), 1.0, "only movement skills scale distance")


func test_cleave_is_a_bleeding_spin() -> void:
	# Steam Deck playtest: Cleave read as a normal swing. It spins all the way round and bleeds.
	var p := GameContent.skill(&"cleave").params_at(1)
	assert_true(float(p.reach) <= 0.0, "no reach: the hit is centred on you, all around")
	assert_true(float(p.bleed_dps) > 0.0 and float(p.bleed_time) > 0.0, "it leaves a bleed")


func test_only_self_heals_work_in_safe_rooms() -> void:
	assert_true(GameContent.skill(&"hydration_break").safe_room_ok(), "Hydration Break works in the Green Room")
	assert_false(GameContent.skill(&"grenade").safe_room_ok(), "grenades don't")
	for def: SkillDefinition in GameContent.skills().values():
		if def.safe_room_ok():
			assert_true(def.damage <= 0.0, "%s is allowed in safe rooms but deals damage" % def.id)


func test_banish_and_reroll_level_up_cards() -> void:
	var build := CharacterBuild.create()
	build.set_class(&"pyromancer")
	build.on_level(4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var hand := build.open_offer(rng).duplicate(true)
	assert_eq(hand.size(), LevelUpOffers.card_count(build))
	var gone := LevelUpOffers.card_key(hand[1])
	assert_eq([build.banishes_left, build.rerolls_left], [0, 0], "no free rerolls or banishes: they're bought")
	assert_false(build.banish(1, rng), "nothing to banish with")
	assert_false(build.reroll_offer(rng), "nothing to reroll with")
	build.banishes_left = 2
	build.rerolls_left = 2
	assert_true(build.banish(1, rng))
	assert_eq(build.banishes_left, 1)
	assert_true(build.banished.has(gone))
	assert_eq(build.offer.size(), hand.size(), "a banished card is replaced")
	assert_eq(LevelUpOffers.row_of(build.offer[1]), LevelUpOffers.row_of(hand[1]), "by a card from the same row")
	var keys := build.offer.map(func(c: Dictionary) -> String: return LevelUpOffers.card_key(c))
	assert_false(keys.has(gone), "the banished card leaves the table")
	assert_eq(keys.size(), keys.reduce(func(acc: Array, k: String) -> Array: return acc if acc.has(k) else acc + [k], []).size(), "no card is dealt twice")
	# Never again, however often the hand is rerolled.
	for i in 40:
		for c: Dictionary in LevelUpOffers.deal(build, rng):
			assert_true(LevelUpOffers.card_key(c) != gone, "a banished card never comes back")
	assert_true(build.reroll_offer(rng))
	assert_eq(build.rerolls_left, 1)
	build.rerolls_left = 0
	assert_false(build.reroll_offer(rng), "no rerolls left")
	var copy := CharacterBuild.from_dict(JSON.parse_string(JSON.stringify(build.to_dict())))
	assert_eq([copy.banished, copy.banishes_left, copy.rerolls_left], [build.banished, 1, 0], "banishes and rerolls are saved")
