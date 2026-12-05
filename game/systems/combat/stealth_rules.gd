class_name StealthRules
## The season's stealth economy, copied from the org when a floor starts (static, like LootDropper's
## multipliers). Gravemark pays for patience; Velocorp leaves everything at the defaults.
##  - alarm_radius: an enemy that spots a contestant raises the alarm; unaware enemies this close that
##    can see it come running (so loud play snowballs).
##  - ambush: melee ambushes are multiplied by melee_ambush, and every other attack (bows, spells,
##    grenades) gets at least ranged_ambush on an unaware target.
##  - unseen_bonus: extra XP and gold (fraction) for killing an enemy that never noticed anyone.
##  - critics_ambushes: land this many ambush hits on one floor and every contestant banks a
##    Critics' Choice box at the stairs (0: off).
##  - clean_exit_xp: share of the XP of every living, never-alerted enemy paid out at the stairs.

static var alarm_radius := 0.0
static var melee_ambush := 1.0
static var ranged_ambush := 1.0
static var unseen_bonus := 0.0
static var critics_ambushes := 0
static var clean_exit_xp := 0.0


static func configure(org: OrgDefinition) -> void:
	reset()
	if org == null:
		return
	alarm_radius = org.alarm_radius
	melee_ambush = org.melee_ambush
	ranged_ambush = org.ranged_ambush
	unseen_bonus = org.unseen_bonus
	critics_ambushes = org.critics_ambushes
	clean_exit_xp = org.clean_exit_xp


static func reset() -> void:
	alarm_radius = 0.0
	melee_ambush = 1.0
	ranged_ambush = 1.0
	unseen_bonus = 0.0
	critics_ambushes = 0
	clean_exit_xp = 0.0


## Ambush multiplier for an attack whose skill asks for `base` (melee: the 2.5x default).
static func ambush(base: float, melee: bool) -> float:
	return base * melee_ambush if melee else maxf(base, ranged_ambush)


## Reward multiplier for a kill (1 + unseen_bonus if the victim never noticed anyone).
static func kill_reward_mult(unseen: bool) -> float:
	return 1.0 + unseen_bonus if unseen else 1.0


static func earns_critics_choice(ambushes: int) -> bool:
	return critics_ambushes > 0 and ambushes >= critics_ambushes


## Clean Exit XP for the enemies left behind: [xp_value, level_gap] pairs of the unalerted ones.
static func clean_exit_reward(left_behind: Array) -> int:
	if clean_exit_xp <= 0.0:
		return 0
	var total := 0.0
	for pair: Array in left_behind:
		total += float(pair[0]) * EnemyLevel.xp_mult(int(pair[1]))
	return roundi(total * clean_exit_xp * LootDropper.xp_mult)
