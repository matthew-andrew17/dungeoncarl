class_name ShowObjectives
## The season's goals and the show-runner's floor quests, as rows for the pause menu's Show page
## (pure logic). Each org can run its own quest, rewarded with a loot box at the stairs:
##  - Critics' Choice (StealthRules.critics_ambushes, Gravemark): enough ambush hits on the floor.
##  - Clean Exit (StealthRules.clean_exit_xp, Gravemark): XP for every resident left none the wiser.
##  - Express Delivery (express_fraction, Velocorp): enough of the strike timer left.
## Row: {title, text, status, state}; state is INFO / ON_TRACK / BLOWN / DONE (drives the colour).

const INFO := &"info"
const ON_TRACK := &"on_track"
const BLOWN := &"blown"
const DONE := &"done"

## Share of the strike timer that must be left at the stairs for Express Delivery (0: off).
static var express_fraction := 0.0


static func configure(org: OrgDefinition) -> void:
	express_fraction = org.express_fraction if org else 0.0


static func earns_express(left: float, duration: float) -> bool:
	return express_fraction > 0.0 and duration > 0.0 and left >= duration * express_fraction


static func rows(org: OrgDefinition, run: RunState, ambushes: int, clock_left: float, clock_duration: float, clean_xp: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if org == null or run == null:
		return out
	var final := run.is_final_floor()
	var boss: EnemyDefinition = (org.biomes.back() as BiomeDefinition).boss if not org.biomes.is_empty() else null
	out.append(_row("The Season", "Survive %d floors%s." % [run.season_floors,
		(". Each set ends with its boss at the exit; %s guards the last one" % boss.display_name) if boss else ""],
		"Floor %d / %d" % [run.depth, run.season_floors], DONE if run.outcome == "victory" else INFO))
	var overtime := clock_left <= 0.0
	out.append(_row("Strike Timer", "Leave each floor before the crew strikes the set. After that, lighting rigs fall where you stand.",
		"OVERTIME" if overtime else "%s left" % StrikeClock.format(clock_left), BLOWN if overtime else ON_TRACK))
	if org.story_box >= 0:
		var found := run.story_found.has(run.depth)
		out.append(_row("The Story Lead", "Find this floor's story item: every contestant gets a %s box." % LootBox.SHORT[org.story_box],
			"Found" if found else "Still out there", DONE if found else ON_TRACK))
	if express_fraction > 0.0:
		var need := clock_duration * express_fraction
		var status := "No award on the finale" if final else ("%s to make the cut" % StrikeClock.format(clock_left - need) if clock_left >= need else "Missed this floor")
		out.append(_row("Express Delivery", "Reach the stairs with at least %d%% of the strike timer left (%s): every contestant gets a Bronze box. Earned this season: %d." % [
			roundi(express_fraction * 100.0), StrikeClock.format(need), int(run.stats.get("express_boxes", 0))],
			status, INFO if final else (ON_TRACK if clock_left >= need else BLOWN)))
	if StealthRules.critics_ambushes > 0:
		var need := StealthRules.critics_ambushes
		var ok := StealthRules.earns_critics_choice(ambushes)
		out.append(_row("Critics' Choice", "Land %d ambush hits on one floor (hit something that hasn't noticed anyone: sneak up, or shoot first): every contestant gets a Silver box at the stairs. Earned this season: %d." % [
			need, int(run.stats.get("critics_boxes", 0))],
			"No award on the finale" if final else ("Ambushes %d / %d%s" % [mini(ambushes, need), need, " - in the can" if ok else ""]),
			INFO if final else (DONE if ok else ON_TRACK)))
	if StealthRules.clean_exit_xp > 0.0:
		out.append(_row("Clean Exit", "Take the stairs and every living resident that never noticed anyone pays %d%% of its XP. Walking past a pack is a choice, not a failure." % roundi(StealthRules.clean_exit_xp * 100.0),
			"+%d XP if you left now" % clean_xp, INFO if clean_xp <= 0 else ON_TRACK))
	if StealthRules.unseen_bonus > 0.0:
		out.append(_row("Unseen Kills", "Killing something that never noticed anyone pays +%d%% XP and gold." % roundi(StealthRules.unseen_bonus * 100.0),
			"%d this season" % int(run.stats.get("unseen_kills", 0)), INFO))
	if StealthRules.melee_ambush > 1.0 or StealthRules.ranged_ambush > 1.0:
		out.append(_row("Ambushes", "Unaware targets take x%s melee damage and at least x%s from everything else." % [
			_num(StealthRules.ambush(PlayerCharacter.AMBUSH_MULTIPLIER, true)),
			_num(StealthRules.ranged_ambush)], "", INFO))
	if StealthRules.alarm_radius > 0.0:
		out.append(_row("Alarms", "Anything that spots you shouts; unaware neighbours that can see it come running. They don't pass it on.", "", INFO))
	return out


static func _row(title: String, text: String, status: String, state: StringName) -> Dictionary:
	return {"title": title, "text": text, "status": status, "state": state}


static func _num(v: float) -> String:
	return str(snappedf(v, 0.1)).trim_suffix(".0")
