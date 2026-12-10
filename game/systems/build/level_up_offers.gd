class_name LevelUpOffers
extends RefCounted
## Level-up cards (pure; unit tested). Each banked level deals two rows of cards and you pick one
## card (playtest 2026-12-07: four of each, not two and two):
## - Skills (SKILL_CARDS, plus the species' extra card): a new skill (class tree or generic), a rank on
##   one you know (including weapon training and your dodge). Weapon training (the basic attack's
##   shared rank) is always dealt until it maxes out, and so is the next open skill of your class tree.
## - General upgrades (UPGRADE_CARDS): perks.
## Attribute points come separately every level (CharacterBuild.STAT_POINTS_PER_LEVEL), Diablo 2
## style. Cards are plain dictionaries ({type, id, amount}) so the open offer can be saved;
## "attribute" cards from older saves still apply.

const SKILL_CARDS := 4
const UPGRADE_CARDS := 4
const ATTRIBUTE_POINTS := 2
## At most this many skills (or ranks) in the skills row, so it mixes new skills and ranks when it
## can. The upgrades row is all perks.
const MAX_PER_TYPE := 3
const ROW_SKILLS := "skills"
const ROW_UPGRADES := "upgrades"
const ROW_TITLES := {ROW_SKILLS: "SKILLS AND WEAPON TRAINING", ROW_UPGRADES: "GENERAL UPGRADES"}
## Rerolls (a fresh hand) and banishes (a card never offered again this season, replaced) aren't free:
## they're bought at the Concierge (ShopCatalog "reroll" / "banish") or come with the Writers' Room
## unlock. A contestant holds at most this many of each.
const MAX_REROLLS := 3
const MAX_BANISHES := 3
const WEIGHTS := {"class_skill": 4.0, "generic_skill": 2.0, "rank": 3.0, "basic_rank": 2.0,
	"dodge_rank": 1.0, "perk": 1.5}


## Cards in a full hand: both rows.
static func card_count(build: CharacterBuild) -> int:
	return skill_card_count(build) + UPGRADE_CARDS


## Cards in the skills row (the species' extra card lands here).
static func skill_card_count(build: CharacterBuild) -> int:
	return SKILL_CARDS + build.race_def().extra_offer_cards


## Which row a card belongs to.
static func row_of(card: Dictionary) -> String:
	return ROW_UPGRADES if str(card.get("type", "")) in ["perk", "attribute"] else ROW_SKILLS


## "type:id": what a banish remembers (a banished rank card stops that skill's rank cards).
static func card_key(card: Dictionary) -> String:
	return "%s:%s" % [str(card.get("type", "")), str(card.get("id", ""))]


## Everything that could be offered, less banished cards.
static func candidates(build: CharacterBuild) -> Array[Dictionary]:
	return _all_candidates(build).filter(func(c: Dictionary) -> bool: return not build.banished.has(card_key(c)))


static func _all_candidates(build: CharacterBuild) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pool := build.class_def().skill_pool
	for s in build.learnable_skills():
		out.append({"type": "skill", "id": String(s),
			"weight": WEIGHTS.class_skill if pool.has(s) else WEIGHTS.generic_skill})
	var rankable: Array[StringName] = [build.basic_attack(), build.dodge_skill()]
	rankable.append_array(build.skills.keys())
	for s in rankable:
		var def := GameContent.skill(s)
		if def and build.rank(s) < def.max_rank:
			var w: float = WEIGHTS.basic_rank if def.basic else (WEIGHTS.dodge_rank if def.is_movement() else WEIGHTS.rank)
			out.append({"type": "rank", "id": String(s), "weight": w})
	for p in Perks.ALL:
		if build.perk_count(StringName(p.id)) < int(p.max):
			out.append({"type": "perk", "id": String(p.id), "weight": WEIGHTS.perk})
	return out


## A full hand: the skills row, then the general upgrades row.
static func deal(build: CharacterBuild, rng: RandomNumberGenerator) -> Array:
	var hand := roll(build, rng, skill_card_count(build), [], ROW_SKILLS)
	hand.append_array(roll(build, rng, UPGRADE_CARDS, [], ROW_UPGRADES))
	return hand


## count cards from one row ("" = any). Weapon training is always one of the skills while it can
## still rank up, so a class pick (whose tree and skill cards crowd the pool) never starves your
## weapon progression.
static func _cap(type: String) -> int:
	return UPGRADE_CARDS if type == "perk" else MAX_PER_TYPE


static func roll(build: CharacterBuild, rng: RandomNumberGenerator, count: int, keep: Array = [], row: String = "") -> Array:
	# keep: cards already on the table (a banish's replacement): never dealt twice, and they count
	# toward MAX_PER_TYPE.
	var taken: Array[String] = []
	var per_type := {}
	for c: Dictionary in keep:
		taken.append(card_key(c))
		if row == "" or row_of(c) == row:
			per_type[str(c.type)] = int(per_type.get(str(c.type), 0)) + 1
	var pool := candidates(build).filter(func(c: Dictionary) -> bool:
		return not taken.has(card_key(c)) and int(per_type.get(str(c.type), 0)) < _cap(str(c.type)) \
			and (row == "" or row_of(c) == row))
	var picked: Array = []
	for i in pool.size():
		if keep.is_empty() and pool[i].type == "rank" and StringName(pool[i].id) == build.basic_attack() and count > 0:
			var training: Dictionary = pool[i].duplicate()
			training.erase("weight")
			picked.append(training)
			per_type["rank"] = 1
			pool.remove_at(i)
			break
	if keep.is_empty() and picked.size() < count:
		# The next skill of your class tree is always dealt when one is open (playtest 2026-12-07: runs
		# ended before anyone saw the top of a tree).
		var tree := build.class_def().skill_pool
		for i in pool.size():
			if pool[i].type == "skill" and tree.has(StringName(pool[i].id)):
				var next: Dictionary = pool[i].duplicate()
				next.erase("weight")
				picked.append(next)
				per_type["skill"] = int(per_type.get("skill", 0)) + 1
				pool.remove_at(i)
				break
	while picked.size() < count and not pool.is_empty():
		var total := 0.0
		for c in pool:
			total += float(c.weight)
		var r := rng.randf() * total
		var index := pool.size() - 1
		for i in pool.size():
			r -= float(pool[i].weight)
			if r < 0.0:
				index = i
				break
		var card: Dictionary = pool[index]
		pool.remove_at(index)
		var t: String = card.type
		per_type[t] = int(per_type.get(t, 0)) + 1
		var clean := card.duplicate()
		clean.erase("weight")
		picked.append(clean)
		if int(per_type[t]) >= _cap(t):
			pool = pool.filter(func(c: Dictionary) -> bool: return c.type != t)
	return picked


static func apply(build: CharacterBuild, card: Dictionary) -> bool:
	var id := StringName(str(card.get("id", "")))
	match str(card.get("type", "")):
		"skill":
			return build.learn(id)
		"rank":
			return build.rank_up(id)
		"attribute":
			if not Attributes.ALL.has(id):
				return false
			build.train(id, int(card.get("amount", ATTRIBUTE_POINTS)))
			return true
		"perk":
			return build.add_perk(id)
	return false


## {title, text, color} for showing a card.
static func describe(build: CharacterBuild, card: Dictionary) -> Dictionary:
	var id := StringName(str(card.get("id", "")))
	match str(card.get("type", "")):
		"skill":
			var def := GameContent.skill(id)
			if def:
				var kind := def.category_name() + (" (class)" if build.class_def().skill_pool.has(id) else "")
				return {"title": "NEW: %s" % def.display_name, "text": "%s. %s\n%s" % [kind, def.description, def.summary(1)],
					"color": def.color, "icon": String(def.delivery)}
		"rank":
			var def := GameContent.skill(id)
			if def:
				var next := build.rank(id) + 1
				var bp: String = def.breakpoint_text.get(next, "")
				var gain := "+%d%% damage. " % roundi(def.rank_damage * 100.0) if def.rank_damage > 0.0 else ""
				var further := "+%d%% distance. " % roundi(SkillDefinition.RANK_DISTANCE * 100.0) if def.distance_factor(next) > 1.0 else ""
				var line := further + ("Rank %d: %s" % [next, bp] if bp != "" else gain + def.next_breakpoint(next))
				var title := "%s -> rank %d" % [def.display_name, next]
				if def.basic:
					title = "Weapon training -> rank %d" % next
					line = "Every weapon attack. Now: %s. %s" % [def.display_name, line]
				return {"title": title, "text": "%s\n%s" % [line.strip_edges(), def.summary(next)], "color": def.color,
					"icon": String(def.delivery)}
		"attribute":
			var label: String = ModifierText.LABELS.get(id, String(id))
			return {"title": "+%d %s" % [int(card.get("amount", ATTRIBUTE_POINTS)), label],
				"text": Attributes.BLURBS.get(id, ""), "color": Color(0.75, 0.85, 1.0), "icon": "rune"}
		"perk":
			var p := Perks.find(id)
			if not p.is_empty():
				return {"title": "%s (%d/%d)" % [p.name, build.perk_count(id) + 1, int(p.max)], "text": p.text,
					"color": Color(1.0, 0.85, 0.45), "icon": "buff"}
	return {"title": "???", "text": "This card was printed wrong. Contact nobody.", "color": Color.GRAY, "icon": ""}
