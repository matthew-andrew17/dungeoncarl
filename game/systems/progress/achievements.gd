class_name Achievements
## Achievement data, written by the System AI (it awards them; it is not impressed). Tiered entries
## unlock when a counter reaches `at`. RUN counters reset each run (all players combined); CAREER
## counters accumulate forever in FieldNotes. One-off achievements (no counter) are listed in ONE_OFFS.
## Counters: kills, crates, chests, gold, deaths, floors, ambushes, grenade_kills, traps, dodges, species, secrets,
## leader_kills, panics, ghoul_kills, boxes, finishers, dark_floors.

const RUN := [
	{"id": "first_blood", "counter": "kills", "at": 1, "title": "First Blood",
		"text": "Reward: exposure."},
	{"id": "workplace_incident", "counter": "kills", "at": 25, "title": "Workplace Incident",
		"text": "25 kills this run. HR has been notified. HR is also an intern."},
	{"id": "mass_layoffs", "counter": "kills", "at": 75, "title": "Mass Layoffs",
		"text": "75 kills this run. The interns are unionising. The union is also unpaid."},
	{"id": "property_damage", "counter": "crates", "at": 10, "title": "Property Damage",
		"text": "Smashed 10 crates. The insurance adjuster is weeping."},
	{"id": "demolition_enthusiast", "counter": "crates", "at": 25, "title": "Demolition Enthusiast",
		"text": "25 crates. You know they're mostly empty, right? I put them there."},
	{"id": "finders_keepers", "counter": "chests", "at": 1, "title": "Finders Keepers",
		"text": "Looted a vault cache. Ownership disputes will be settled posthumously."},
	{"id": "professional_looter", "counter": "chests", "at": 3, "title": "Professional Looter",
		"text": "Three lockboxes. The manufacturer is reviewing its warranty."},
	{"id": "capitalist", "counter": "gold", "at": 50, "title": "Late-Stage Capitalist",
		"text": "Hoarded 50 gold. Taxes will be deducted posthumously."},
	{"id": "trickle_down", "counter": "gold", "at": 200, "title": "Trickle-Down Recipient",
		"text": "200 gold. None of it trickled anywhere. Textbook."},
	{"id": "frequent_flyer", "counter": "deaths", "at": 3, "title": "Frequent Flyer",
		"text": "Died 3 times. I'm told the viewers love a trainwreck. I'm told a lot of things."},
	{"id": "loyalty_programme", "counter": "deaths", "at": 10, "title": "Loyalty Programme",
		"text": "Ten deaths in one run. You qualify for a punch card. It is also deceased."},
	{"id": "stairs_found", "counter": "floors", "at": 1, "title": "Downwardly Mobile",
		"text": "Located a staircase and went down it. Most contestants manage this."},
	{"id": "spelunker", "counter": "floors", "at": 3, "title": "Spelunker",
		"text": "Three floors down. The air is worse. So is your posture."},
	{"id": "deep_diver", "counter": "floors", "at": 6, "title": "Deep Diver",
		"text": "Six floors. At this depth your contract becomes binding in several dimensions."},
	{"id": "ambush_predator", "counter": "ambushes", "at": 1, "title": "Ambush Predator",
		"text": "Hit something that never saw you coming. Cowardly. Effective. Approved."},
	{"id": "workplace_ninja", "counter": "ambushes", "at": 10, "title": "Workplace Ninja",
		"text": "Ten ambushes. Your stealth review is 'acceptable'. That is my highest rating."},
	{"id": "sponsored_content", "counter": "grenade_kills", "at": 5, "title": "Sponsored Content",
		"text": "Five grenade kills. The sponsor wants a testimonial. Try to sound sincere."},
	{"id": "slow_learner", "counter": "traps", "at": 3, "title": "Slow Learner",
		"text": "Triggered 3 traps. Each was labelled. I'm beginning to suspect literacy issues."},
	{"id": "cardio", "counter": "dodges", "at": 50, "title": "Cardio",
		"text": "50 dodge rolls. Your fitness tracker has filed a complaint."},
	{"id": "wall_whisperer", "counter": "secrets", "at": 1, "title": "Wall Whisperer",
		"text": "Found a hidden room by assaulting masonry. The masonry has retained counsel."},
	{"id": "urban_explorer", "counter": "secrets", "at": 3, "title": "Urban Explorer",
		"text": "Three hidden rooms this run. I'll have to start hiding them better. Or not at all. It's a budget thing."},
	{"id": "middle_management", "counter": "leader_kills", "at": 1, "title": "Flattened Hierarchy",
		"text": "Killed a pack leader. The pack has been told it's a great opportunity for growth."},
	{"id": "hostile_takeover", "counter": "leader_kills", "at": 5, "title": "Hostile Takeover",
		"text": "Five pack leaders this run. Nobody wants the promotion any more. Good."},
	{"id": "morale_officer", "counter": "panics", "at": 3, "title": "Morale Officer",
		"text": "Sent 3 monsters running. Morale is not my department, but I'm logging it as a win."},
	{"id": "exit_interview", "counter": "ghoul_kills", "at": 5, "title": "Exit Interview",
		"text": "Put down 5 rehired ghouls. Re-redundancy is still redundancy."},
	{"id": "unboxing_video", "counter": "boxes", "at": 1, "title": "Unboxing Video",
		"text": "Opened a loot box on camera. The algorithm thanks you for your engagement."},
	{"id": "gambling_problem", "counter": "boxes", "at": 5, "title": "Recurrent Spending",
		"text": "Five loot boxes. This is not gambling, legally. I checked. I wrote the law."},
	{"id": "season_finale", "counter": "finishers", "at": 1, "title": "Season Finale Energy",
		"text": "Used a finisher. The editors will slow-mo that. Twice."},
	{"id": "lights_out", "counter": "dark_floors", "at": 1, "title": "Afraid of the Dark",
		"text": "Cleared a dark floor. The lighting budget went on the logo. Respect it."},
]

const CAREER := [
	{"id": "repeat_offender", "counter": "kills", "at": 100, "title": "Repeat Offender",
		"text": "100 career kills. Your file now needs a second folder."},
	{"id": "pest_control", "counter": "kills", "at": 500, "title": "Pest Control",
		"text": "500 career kills. The dungeon ecosystem has noticed. It does not like you."},
	{"id": "extinction_event", "counter": "kills", "at": 2000, "title": "Extinction Event",
		"text": "2,000 career kills. Several species have applied for endangered status."},
	{"id": "commuter", "counter": "floors", "at": 10, "title": "Commuter",
		"text": "Descended 10 floors across all attempts. The stairs recognise your footsteps."},
	{"id": "frequent_descender", "counter": "floors", "at": 50, "title": "Frequent Descender",
		"text": "50 floors. Most contestants never see 50 floors. Most contestants are smarter."},
	{"id": "revolving_door", "counter": "deaths", "at": 25, "title": "Revolving Door",
		"text": "25 career deaths. Respawn now greets you by name. Unenthusiastically."},
	{"id": "field_researcher", "counter": "species", "at": 2, "title": "Field Researcher",
		"text": "Catalogued 2 species. Your notebook is now less empty than your head."},
	{"id": "career_ambusher", "counter": "ambushes", "at": 50, "title": "Professional Coward",
		"text": "50 career ambushes. You've never once fought fair. The paperwork is immaculate."},
	{"id": "load_bearing", "counter": "secrets", "at": 10, "title": "Load-Bearing Suspicion",
		"text": "10 career hidden rooms. You now hit every wall you pass. Your therapist has questions."},
	{"id": "box_collector", "counter": "boxes", "at": 25, "title": "Box Collector",
		"text": "25 career loot boxes. The cardboard alone could house the interns."},
	{"id": "regular_finisher", "counter": "finishers", "at": 10, "title": "Signature Move",
		"text": "Ten career finishers. Merchandise has been approved. You will not see royalties."},
	{"id": "union_buster", "counter": "leader_kills", "at": 25, "title": "Union Buster",
		"text": "25 career pack leaders. Monster management now has a hazard-pay clause named after you."},
]

## One-offs that can't be earned while their system is shelved (Features) aren't listed.
static func listed_one_offs() -> Array:
	return ONE_OFFS.keys().filter(func(id: String) -> bool: return id != "brand_deal" or Features.SPONSORS)


const ONE_OFFS := {
	"combo_meal": ["Combo Meal", "Three kills, one breath. Noted. Not praised. Noted."],
	"overkill": ["Gratuitous", "Crit-killed something. Its pay remains unchanged at zero."],
	"untouchable": ["Untouchable", "Cleared a wave without a scratch. Boring. Do it again."],
	"trial_complete": ["Trial Complete", "Survived the trial arena. The show calls it a pilot. I call it the bare minimum."],
	"let_go": ["Restructured", "Defeated The Regional Manager. Middle management will regenerate by Tuesday."],
	"renewed": ["Renewed", "Finished a whole season. The paperwork for this outcome had to be invented."],
	"viral": ["Gone Viral", "Hype hit VIRAL. You are trending. So is a cat. The cat is winning."],
	"ratings_bonanza": ["Ratings Bonanza", "Five or more kills in one finisher. The editors have no notes. Disturbing."],
	"legendary_unboxing": ["Legendary Pull", "Opened a Legendary box. The odds were printed. In very small type."],
	"brand_deal": ["Brand Deal", "Signed a sponsor. You are now legally a billboard."],
	"brand_ambassador": ["Brand Ambassador", "Reached a sponsor's third tier. They'd like you to smile more. On camera."],
	"no_lights_no_problem": ["No Lights, No Problem", "Won a Gravemark season. In the dark. With the cameras on night vision."],
}


## Whether an unlocked achievement (by its shown title) earns a Bronze loot box: one-offs and career
## milestones do; the many run tiers only give XP (24 boxes in three floors was a gold fountain).
static func earns_box(title: String) -> bool:
	if title.ends_with("(career)"):
		return true
	for entry: Array in ONE_OFFS.values():
		if String(entry[0]) == title:
			return true
	return false


## Returns a list of data problems (ids unique, counters known, tiers ascending per counter).
static func validate(defs: Array) -> PackedStringArray:
	const COUNTERS := ["kills", "crates", "chests", "gold", "deaths", "floors", "ambushes", "grenade_kills",
		"traps", "dodges", "species", "secrets", "leader_kills", "panics", "ghoul_kills", "boxes", "finishers",
		"dark_floors"]
	var errors := PackedStringArray()
	var ids := {}
	var last_at := {}
	for def: Dictionary in defs:
		var id := str(def.get("id", ""))
		if id == "" or ids.has(id) or ONE_OFFS.has(id):
			errors.append("duplicate or missing id '%s'" % id)
		ids[id] = true
		var counter := str(def.get("counter", ""))
		if not COUNTERS.has(counter):
			errors.append("%s: unknown counter '%s'" % [id, counter])
		var at := int(def.get("at", 0))
		if at < 1 or at <= int(last_at.get(counter, 0)):
			errors.append("%s: 'at' %d must be >= 1 and above the previous tier of '%s'" % [id, at, counter])
		last_at[counter] = at
		if str(def.get("title", "")) == "" or str(def.get("text", "")) == "":
			errors.append("%s: title and text are required" % id)
	return errors
