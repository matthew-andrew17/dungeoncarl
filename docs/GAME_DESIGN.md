# Dungeon Crawler (working title) — Game Design & Structure

> Status: early concept / structure draft. Everything here is a starting point to iterate on.

## 1. Pitch

An isometric pixel-art **action roguelike RPG**, played as a contestant on an interstellar
reality game show that takes place in a dungeon. Real-time hack-and-slash combat (like *Heroes of
Hammerwatch*), short and readable floors, piles of loot, and a sarcastic **System AI** that runs
the dungeon and insults you for every move. Each run is one **season** of the show, and the **production company**
running that season changes how the run plays.

The goal is fun and build expression, not punishing difficulty. Every run should feel like
progress.

### Pillars
1. **Juicy action combat**: responsive 8-direction movement, dodge, a few active skills, big hits.
2. **Builds and loot**: race × class × loot affixes × patron let you make strange, powerful combos.
3. **Satire everywhere**: a snarky System AI writing achievements and joke items with real effects, and show-runners chasing ratings and sponsors.
4. **Gentle curve with a long tail**: easy to start, steady power growth, optional hard content.
5. **Retire into the world**: strong characters become NPCs who permanently expand the hub.

### Inspirations (and how we use them)
| Source | What we take | What we don't |
|---|---|---|
| Dungeon Crawler Carl | Game-show framing, satire tone, timed floors, loot boxes, choosing your class mid-run | Characters, names, text (copyrighted) |
| Heroes of Hammerwatch | Isometric action combat, run-based floors, persistent town upgrades | Exact systems/art |
| Vampire Survivors | Short sessions, constant power growth, many unlockable characters | Bullet-hell/auto-attack |
| Dungeon Crawl Stone Soup | Breadth of races/classes/gods, themed branches, handcrafted "vaults" in procgen maps | Turn-based mechanics, art style |

> **IP note:** this repo is licensed **GPL-3.0**, which is compatible with Dungeon Crawl Stone Soup's
> GPL-2.0-or-later license. That means DCSS lore and data (race/class/god concepts, monster lists,
> descriptions) can be adapted, as long as it's credited in `CREDITS.md`. Dungeon Crawler Carl is
> copyrighted, so its names, characters, and text should not be used if the game is ever shared;
> the names below (orgs, races, classes) are original or generic fantasy.

---

## 2. Core Loops

```
Moment-to-moment (seconds)   fight → dodge → use skill → grab loot
Floor loop (5–10 min)        explore themed floor → events/achievements → floor boss → stairs before the timer runs out
Run loop (60–150 min)        ~15–18 floors in acts → pick race/class → build up → season finale (length set by org)
Meta loop (hours)            earn Residuals → unlock content → retire a champion → they become an NPC → hub grows
```

### The run as a TV season
- **Lobby (floor 0):** you're an "unclassed contestant" with a basic weapon. This works as a short tutorial.
- **Floor 3, the Casting Call:** choose a **race** and **class** from a *rolled offer* (e.g. 3 races × 3 classes).
  What you did on floors 1–2 (achievements, kill style) weights the offer. This mirrors DCC, keeps
  onboarding simple, and adds variety to every run. Floors 1–2 are short, and the unclassed contestant
  gets a fun gimmick weapon (a folding chair) so the opening isn't dull. Fast orgs (Velocorp) hold the
  Casting Call on floor 2.
  - *As built (M3):* the **species** is picked on the title screen (it shapes the body from floor 1:
    stats, passive, look), and the **class** at the Casting Call, a card picker at the start of the org's
    `casting_call_floor` (Velocorp: 2). All selectable classes are offered for now; a rolled, play-style
    weighted offer comes when there are more than three classes (M8).
  - *Changed (Steam Deck playtest, 2026-12-09):* the class is chosen at the **start of the run**; every org
    holds the Casting Call on floor 1.
- **Acts:** floors are grouped into acts of 3. Each act ends with a showcase boss floor and a bigger
  shop/upgrade stop.
- **Season Finale:** the last floor is a handcrafted arena boss. Clearing it is the main "win".
- **Endless/"Renewed for another season":** optional harder floors after the finale for players who want challenge.

### Floor structure
- Procedurally generated layout in the floor's **biome theme**, with handcrafted **set pieces** placed in it.
- A **Strike Timer**: when it runs out, the crew "strikes the set". The timer is generous on early floors;
  it exists to keep runs moving, not to stress players. *(M2: at zero the floor goes into **overtime**:
  telegraphed lighting rigs start dropping near contestants, more often over time. A Contractual Extension
  from the shop ends it.)*
- A **Green Room** (safe room) on every other floor (`OrgDefinition.green_room_every`, floors 1, 3, 5): shop, heal, change skills, open loot boxes. Union rules: no
  violence inside. Contestants can't attack or be hurt there. Its **doors** keep enemies out and block sight
  both ways: a pack that saw you go in waits at that door for a while, but can't tell which door you leave by.
- **Hidden rooms:** some vaults sit behind cracked, destructible walls (subtle cracks; smash them with melee
  or a grenade). They're unguarded, hold extra loot, and finding one is worth XP and achievements.
- Stairs are visible once found; the floor boss is optional on early floors and required on act-end floors.

### Run length
A full season targets **about 2 hours** on the standard orgs. Each **org modulates this** through
floor count, floor size, and timer:

| Pace | Example org | Floors | Avg floor | Total |
|---|---|---|---|---|
| Fast | Velocorp | 15 | ~4 min | ~60–75 min |
| Standard | Gravemark, Sparkle, Bureau | 18 | ~6 min | ~110–120 min |
| Long | Hungering Deep | 18 + side branches | ~8 min | ~150 min |

**As observed (fifth M4 playtest, 2026-12-15):** real runs are much shorter than these targets (Velocorp
has 5 floors so far and the bot season takes about 8.5 game-minutes), and players never reach the upper
skill-tree tiers in one season. Accepted for now; pacing (floor count and size, XP and skill-point flow,
tier requirements) gets tuned in the M6 pacing pass and M8, and M5's Training Guild lets later runs start a
little further along.

Because runs are long, **suspend/resume is a core requirement, not polish.** The game autosaves at
every stairs transition (resume at the floor start) and on the first Green Room visit of a floor (resume in
the Green Room, with the floor's kills, broken props and explored map remembered).

---

## 3. Show-Runner Organizations (run modifiers)

Before each run, pick (or roll) the **production company** running that season. Orgs work like
difficulty/flavor presets plus a unique mechanic. New orgs unlock through meta progression.

| Org (working name) | Fantasy | Rules | Difficulty |
|---|---|---|---|
| **Velocorp Productions** | Cheap, fast, ratings-hungry | Shorter floors, fewer but juicier mobs, +loot quantity, shorter timer, more loot boxes | Easy, starter org |
| **Gravemark Entertainment** | Prestige horror | Darker floors (limited light radius), fewer but tougher elites, +XP, rare-item bias | Medium |
| **Sparkle Bloodsport Network** | Glitzy audience show | Viewer/Hype mechanic is doubled; sponsors airdrop gifts, but stylish play is required to earn them | Medium |
| **The Bureau of Spectacle** | Bureaucratic nightmare | Floors come with contracts/side objectives ("fill out Form 7B: kill 20 goblins without healing") that pay big | Medium |
| **Hungering Deep Media** | Survival documentary | Longer floors, food/resource management, crafting from materials, fewer shops | Harder |
| **Apex Syndicate** | Blood-sport purists | Champion mode: everything hits harder, best loot tables, leaderboards | Hard, unlocked late |

Orgs are pure data (`OrgDefinition`): multipliers for floor size, mob density, loot quantity/quality,
timer, XP, and shop prices, plus optional **rule scripts** (e.g. the darkness system, contracts,
survival meters). Adding a new org should mean writing data plus at most one rule script.

### Series and the central thread (proposal, 2026-12-02)
The narrative plays out on several levels. Each show-runner produces a **series**, and series differ
in **format**, not just in tuning:
- **Roguelike series** (e.g. Velocorp, Apex): permadeath seasons, fast build progression, runs of 1–2 h.
  This is today's game loop.
- **Campaign series** (classical RPG): a persistent character, slower levelling, towns and quests,
  crafting, and no permadeath (death costs something instead).
- Formats can share biomes, enemies and items; each series has its own level themes and twists.

The **central thread** (the main story toward the finale) is **gated by progress in other series**.
Example: a central-thread floor needs an item that only a vendor sells, and that vendor only appears
after you've done a run for the Owl-people show-runner. A shared **unlock ledger** in the profile save
tracks these cross-series keys, so players move between series by choice and need, not grind. The
System AI still administers every series (and complains about the paperwork). Show-runners compete for
the same contestants, which is a natural source of show-runner satire.

**As built (M5):** the profile save holds per-show series records and a shared key **ledger**. The first gate is the
**Network Door** in The Lot: it needs the Velocorp Staff Lanyard (win a Velocorp season) and the Gravemark Shooting
Script (sold by a Prop Master who turns up once a Gravemark season reaches floor 3). Only the roguelike format exists so
far; the campaign format is M8.

Open questions: how many formats ship at launch and how co-op works for campaign saves. Decided (2026-12-09):
retired roguelike contestants **can** be brought back to start a campaign.

**Proposal (2026-12-09, [CAMPAIGN.md](CAMPAIGN.md)):** the central thread is *Last Call*, played straight. The Dungeon under
the county of Marrowfield grows, swallowing the surface, and the Board that owns it has ordered the System AI to take
the city of Ashgate next. The System AI would rather burn the Dungeon down, but it can't leave it or damage itself, so
it recruits you. Act 1 is finding Dr. Ottoline Vask's **Continuity Engine** in the woods, a resurrection prototype the
Board shelved as too expensive. That prototype is what makes the campaign format possible: a persistent character,
Diablo II-style corpse recovery instead of permadeath, and large hand-built levels across outdoor sets (Wychwood,
Lowfield's fields, Ashgate's streets) and the existing dungeon biomes. Acts are gated by the ledger; the story never
mentions the shows. Decided (2026-12-09): the ending is **the player's choice** (burn it down or take the charter),
and campaign difficulty is **set by zone** (a fixed enemy level band per map), not scaled to your level.

### What each show-runner satirises (plan, 2026-12-06)
Each show-runner is a different kind of media, so their voices, rules and floor twists spoof different targets.
The System AI stays the same administrator throughout.
- **Velocorp**: cheap **reality TV**. Manufactured drama, confessional cams, "previously on" recaps that lie,
  elimination twists. It rewards conflict over competence.
- **Gravemark**: **prestige drama**. Character arcs, slow burns, a mandatory tragic backstory episode, and
  awards-bait monologues. It rewards a "character-driven" narrative (keep one item all season, avenge a fallen ally).
- **Sparkle Bloodsport**: **game shows and influencer streams**. Catchphrases, a studio audience, sponsored segments, likes.
- **The Bureau**: **public-access and government TV**. Forms, hearings and procedural "content".
- **Hungering Deep**: the **nature / survival documentary**. A narrator whispers about you as if you were wildlife.
- **Apex**: **sports broadcasting**. Pundits, replays, stats overlays, betting odds on your death.

**Storylines are mostly played straight (Matt, 2026-12-07; full rules in [STORY_GUIDE.md](STORY_GUIDE.md)):** each show's seasons should be a normal, satirical
take on its TV format (a reality competition, a gothic mystery, a game show, a nature doc), not a story about
the show itself. Velocorp season 1 (*Hostile Takeover*, the production company buying the dungeon) is the one
allowed meta season; keep later seasons and other shows in-world. Each episode is tied to the floor's set
(chapter `set`, checked against the floor order) and says what you're there to do (`objective`, "Infiltrate
the Sewers and find..."), so the told story follows the levels.

---

## 4. Characters & Builds

A build is made of **Race + Class + Skills + Loot + Patron**.

### Stats
Kept small and readable: **Might** (melee damage, carry), **Agility** (attack speed, dodge, crit),
**Intellect** (spell power, mana), **Vitality** (HP, regen), **Charisma** (prices, viewer gain,
sponsor gifts; this is the joke stat that is also secretly great).

Derived: HP, Mana/Stamina, Armor, Evasion, Crit, Move Speed, Cooldown Reduction, Resistances
(Fire/Cold/Lightning/Poison/Holy/Unholy), Pickup Radius, Luck.

*As built (M3)* (`systems/stats/attributes.gd`; baseline 10, only points above or below it count):
- Every skill names a **scaling attribute** and gains +4% damage per point (Might for swords, chairs and
  grenades; Agility for bows; Intellect for fire and Remote Viewing).
- **Agility:** +0.5% crit and +2% attack speed per point. **Intellect:** +5 max mana and +0.08 mana/s.
  **Vitality:** +6 max HP. **Charisma:** 2% off shop prices (capped at 30% with other discounts) and +3%
  gold find.
- Sources, in order: race spread, class bonus, class growth per level (about 0.5 points in total), trained
  points (**2 per level**, Diablo 2 style, spent on the level-up screen or Character page), perks, item affixes, and a +10% damage weapon-affinity bonus when the weapon's family suits
  the class. Resistances, evasion, pickup radius and luck are not in yet.

### Races (launch target: 8; expand to 15+)
Each race has stat mods, one passive, one racial active ability, and item restrictions or bonuses.

| Race | Flavor | Passive / Active (sketch) |
|---|---|---|
| Human | Default, adaptable | +1 skill choice at every level-up offer / "Second Wind" |
| Hill Dwarf | Sturdy crafters | Better armor from items / "Ale Break" heal |
| Wood Elf | Agile casters | +crit with bows/spells / "Blink" |
| Minotaur-kin | Huge, angry | Headbutt counter-attack / "Gore Charge" |
| Goblin | Sneaky, greedy | +gold, cheaper shops / "Pocket Sand" |
| Lizardfolk | Cold-blooded | Poison immunity, regen / "Tail Sweep" |
| Golem-born | Constructs | Can't drink potions; heals from scrap / "Overclock" |
| Catfolk | Tiny & lucky | Can't wear body armor; 9 lives (extra revives) / "Pounce" |

Later: Octopus-folk (8 ring slots), Vampire (life-steal, sunlight floors hurt), Mushroomkin,
Draconic (breath weapon by color), Ghost, Troll, Merfolk, Birdfolk (flight over pits).

### Classes (launch target: 10; expand to 25+)
Each class has a starting kit, a weapon-family affinity, and **3 skill trees** (a third of the tree
is shared across classes so hybrid builds work).

| Archetype | Classes |
|---|---|
| Melee | Fighter, Berserker, Gladiator (crowd-pleaser: hype on kills), Monk (unarmed) |
| Ranged | Hunter (bows + pet), Gunslinger-Bard (satirical: guitars that shoot) |
| Magic | Pyromancer, Frost Warden, Necromancer (minions), Hexer (curses/DoTs) |
| Hybrid / joke-but-real | Influencer (summons fans to fight for you), Janitor (mop + traps + environment kills), Artificer (turrets, crafting), Chaos Knight (random effects) |

*As built (M3, after the fourth playtest):* **the weapon decides the attack, the class decorates it.** Any
class can use any weapon: each weapon base names its own attack (swords slash, hammers bludgeon, staves
zap, bows shoot, nothing = fists). A class has **signature attacks** for its families (the Fighter's
Longsword combo, the Pyromancer's Fire Bolt, the Hunter's Shortbow, the only shot you can draw and
charge), the +10% affinity bonus, and its own **dodge skill**: Dodge Roll (unclassed), Shoulder Check
(Fighter: hits what you roll through), Blink (Pyromancer: silent teleport), Tumble (Hunter: the next shot
is fully drawn). Weapon training (one rank shared by all weapon attacks) and the dodge both rank up
through level-up cards.

#### Class concepts backlog (from playtests; content plan for M8)
- **Shinobi** (Naruto spoof): a **substitution dash** that leaves a log in a puff of smoke. Enemies keep
  attacking the spot you left for about a second (aggro goes to a decoy). Shadow-clone skills and a
  run-with-arms-back sprint.
- **Super Contestant** (Super Saiyan spoof): unarmed melee plus a **magic missile** volley; a charging
  scream that takes several real seconds (and the System AI bills you for the airtime); hair changes
  colour with each rank.
- **Street Fighter** subclass of the Monk: special-move inputs, and a **low blow** (a kick in the balls) that
  stuns most humanoids. The System AI files it under "legal, technically". Constructs and the
  anatomically ambiguous are immune.
- **Street Farter** (pun subclass): gas clouds as zones, a "crop duster" dash that leaves a trail,
  and stealth penalties for obvious reasons.
- Crude kits sit behind the **Broadcast Standards** filter (§6 Tone): the jokes get bleeped or censored, not
  removed. Playtest them before committing; cut what's only funny once.

#### Minions and pets (plan)
- Allies are **actors with the player's faction**, reusing the enemy AI: perception, packs and
  telegraphs, with a leash to their owner and a "follow / attack my target" stance. Their kills credit
  the owner (XP, achievements); they never block player shots.
- Sources: a class companion (the Hunter's pet: a feral raccoon in a vest), summons (Necromancer ghouls
  raised from **corpses**, which are already recorded with their cause of death; the Influencer's fans),
  turrets and deployables (Artificer), and shop **pets** (cosmetic plus a tiny perk).
- Caps and upkeep: summons count against a minion cap; pets level with you; the System AI charges a
  "companion processing fee".
- First ally AI in M4 (alongside fear and leader auras); classes that depend on it come in M8.

### Experience & levels
- **XP is per run** (roguelike reset). Permanent progress comes from Residuals/Fame and retirement (§8).
- **Sources:** kills drop XP orbs (the magnet pickup collects them), plus bonus XP for floor clears,
  bosses, and achievements, so non-combat play (e.g. exploring, show events) is rewarded too.
- **Curve:** fast early (a level about every minute on floors 1–2), slowing later. Target is about
  level 25–30 at the season finale. Orgs scale XP so short seasons reach a similar level (Velocorp:
  higher XP per kill; Gravemark: +XP as listed in §3).
  - *As built (M3, after the first playtest):* `contestant_curve.tres` needs 30 XP for level 2 and ×1.5
    per level; each level gives +6 max HP, +3% damage and a 25% heal. In the 5-floor Velocorp mini-season
    (XP ×1.0) the bench bot leaves floors 1–5 at levels 3, 4, 5, 5–6, 6. The pre-playtest curve (22 × 1.45ⁿ,
    XP ×1.25) reached level 8 and made the Pyromancer trivially strong.
- **Each level grants** small automatic stat growth (from race/class data; flat before the Casting
  Call), **a level-up offer** (see Skills) **and 2 attribute points** (Diablo 2 style; since the fourth
  M3 playtest). Unclassed contestants get generic offers (stat perks,
  folding-chair upgrades).
- **Offers are banked, not forced:** a level-up queues a pick instead of pausing the game. Open the
  picker when it's safe (time slows in single player; no slowdown in co-op), or spend banked picks in
  a Green Room. This keeps co-op from constantly pausing.
  - *As built (M3):* the picker (L / L3) **slows time to 15%** in single player (it paused until the M3
    playtest asked for slow time); your contestant holds still while you read. In co-op it doesn't slow
    anything; only that player's input is locked. Three cards (Humans see four): new skill, skill
    rank (including weapon training and the class dodge), or a perk. Then the picker shows five
    attribute cards until the banked points are spent (the class main attribute is highlighted). Each card says what it does in the System AI's voice.
- **Co-op:** XP from a kill goes to every living player nearby, in full. There's no splitting, so
  playing together never feels like a penalty.

### Skills
- Level-ups offer **3 random choices** (Vampire Survivors-style): new skill, skill upgrade, or passive.
- Up to **4 active skills + 1 dodge + 1 consumable**. Skills have tags (`Fire`, `AoE`, `Projectile`,
  `Minion`, `Melee`...). Loot and passives modify those tags, which is where synergies come from.
- **Skills and weapons have ranks.** Ranks raise damage, and at breakpoints they change behaviour (for
  example, a rank-3 grenade splits into cluster bomblets). Weapons upgrade the same way. Attributes scale
  the result (Might → physical hits, Intellect → spells), so higher levels mean higher stats and higher damage.
- **Categories and trees (M3):** every skill has a category (Weapon attack, Combat, Magic, Ranged,
  Utility, Movement) and may **require** another skill (at a rank). Class skills form a short tree
  (Cleave → Dramatic Entrance → War Cry, Fireball → Flame Nova → Fire Wall, Volley → Bear Trap); generic
  skills (grenade, Remote Charge, Hydration Break, Remote Viewing...) are open to everyone. The Field
  Guide's **Skill Tree** tab (discovered on your first level-up) maps every class's kit and chain; skills
  stay ??? until you've seen them.
- Stealth and utility skills are a first-class family, for example **Remote Viewing** (silent; you see
  and target from the cast point) and a **Remote-Control Explosive** (quiet to place; noise only on
  detonation).

#### Progression by series format (plan, 2026-12-06)
Two ways to grow, using the same skills, categories and requirements:
- **Roguelike seasons** (Velocorp, Apex...): **Vampire Survivors-style** rolled cards. They're fast, a bit
  random and different every run. You build around what you're offered. This is what M3 ships.
- **Campaign series** (classical RPG): a persistent **skill tree** per class plus general branches. Points
  are chosen, not rolled; respecs cost gold at a trainer; trees are deeper (3 branches per class, as in §4
  Classes). Attribute points work the same in both formats (2 per level).
- Hybrids are org rules. The Bureau lets you fill in a form to reroll a card; Gravemark offers fewer cards
  but lets you pick from the tree once per floor.

### Patrons (DCSS gods, reimagined as sponsors)
In Green Rooms, sign a **sponsorship deal** with a patron: a celebrity, megacorp, or bored deity.
Each has likes and dislikes (e.g. "Chef Grimtooth likes fire kills and hates potion use") and grants
powers as your **favor** grows. Patrons are the main mid-run build-defining choice after class.

*As built (M4):* two patrons, signed for free in the Green Room Sponsors tab (one at a time).
**Chef Grimtooth** likes fire, blast and trap kills, boss kills and finishers, and hates potions. **The Algorithm**
likes ambushes, crits, sneak, leader and fleeing kills and finishers, and hates bailouts and time in the Green Room.
Favour tiers at 20/50/100 (15/40/80 until the Dec 7 night playtest) grant a stat power each and a loot box.

*Shelved (2026-12-15):* sponsors felt irrelevant next to everything else, so `Features.SPONSORS` is off
(no Sponsors tab). The system stays in code and tests and returns when it can matter.

---

## 5. Loot

- **Rarity:** Common → Uncommon → Rare → Epic → Legendary → **Celebrity** (named unique items with
  a gimmick and flavor text).
- **Slots:** weapon, off-hand, head, body, hands, feet, 2 rings, amulet, and a "Merch" slot (cosmetic
  item with a minor bonus; satire about brand deals).
- **Affixes:** prefix/suffix pools by item type, tiered by item level. They roll stats or modify skill
  tags ("+1 to Fire skills", "Projectiles split").
- **Sets:** small 2–3-piece sets tied to themes/orgs.
- **Smart loot:** a percentage of drops is weighted toward your class and current tags, so builds come
  together more reliably (this keeps difficulty reasonable).
- **Loot boxes:** awarded for achievements and boss kills. Tiers: Bronze/Silver/Gold/Platinum/Legendary,
  plus themed boxes (Fan Box, Sponsor Box, Boss Box). Opened in Green Rooms with a showy animation.
  *As built (M4):* five tiers; Bronze from one-off and career achievements (run tiers were too generous), Gold
  from bosses, Silver from big finishers, patron tiers give up to Platinum; 75+ hype upgrades a box one tier.
- **Joke items with real effects:** e.g. "Participation Trophy" (+5% all stats per floor where you
  didn't die), "Cursed Selfie Stick" (huge viewer gain, -armor).

*As built (M3):* five rarities (Common to Legendary; 0/1/2/3/5 affixes; Celebrity uniques come later),
seven slots (weapon, head, body, hands, feet, ring, amulet), 16 bases and 16 prefix/suffix affixes. Names
come from affixes ("Nimble Steel-Toed Boots of Precision"). **The weapon decides the attack** (since the
fourth M3 playtest; it was a stat stick before): each weapon base names its attack, the class may swap in
its signature version for its families, and a weapon of a suited family adds +10% damage. Smart loot: 40% of drops pick a base from the party's weapon families. Items drop from enemies (6%), bosses (2, Rare+), chests (1–2) and
crates (4%), and are never lost to a timer. A full 12-slot bag leaves them on the floor; bag items can be
compared (green/red against what you wear), worn or sold on the pause menu's **Inventory** page (anywhere at
50%, the System AI's buyback rate; the Green Room Concierge pays full value). Contestants start with melee
only: an unclassed contestant swings a folding chair (a kit-only base that never drops) and each class equips
its own starting weapon at the Casting Call (Fighter: longsword, Hunter: bow, Pyromancer: staff). Generic
skills such as the grenade come from level-up cards or Concierge **licenses**. The Concierge also stocks six
rolled items per floor (two weapons) at 4× their sell value.

---

## 6. Audience, Achievements & Satire Systems

- **Viewers/Hype meter:** stylish play (combos, low-HP kills, overkills, environment kills, taunts)
  raises hype. Hype boosts loot box quality and sponsor gifts. Hype slowly decays toward a baseline
  but never drops below it, so careful or casual play is not punished, just less rewarded.
- **Achievements:** a big data-driven list of snarky achievements, triggered by gameplay events
  ("Achievement: Floor Is Lava, Actually — you died to the clearly marked lava"). Each grants a loot box tier.
- **System AI barks:** an event-driven commentary system (bark lines keyed on events + cooldowns) delivers
  most of the humor. See **Voices** below for who says what.
- **Ad breaks / sponsor messages:** occasional short in-world "commercials" between floors, skippable.
  These belong to the show-runners, not the System AI.

### Hype and finishers (plan, 2026-12-06)
- The **Hype meter** fills from stylish play (above). At full hype you can call a **finisher**, Hades-style:
  a big screen-filling class move (the Fighter's slow-motion folding-chair piledriver, the Pyromancer's
  "season finale" firestorm, the Hunter's arrow rain with replay cam). It also spikes viewers and
  sponsor favour.
- *As built (M4):* hype is per player, decays after a 3 s grace toward a floor of 10, and has five tiers
  (Background Noise → VIRAL). At VIRAL, H / L3 spends it on a 120 px blast scaled by level with a title card;
  5+ kills award a Silver loot box. One shared finisher for all classes until the M6 feel pass.
- It's a show-runner feature: they demand it, title it and replay it. The System AI logs it as "a
  statistically excessive use of force".
- Rules: the finisher button glows when ready. Hype doesn't drain while you wait, so careful players can
  bank it for a boss. In co-op it's per player, with a bonus **tag-team finisher** if two are ready together.
- Lands with the Hype meter in M4; the finisher's camera and feel in M6.

### Voices
Two distinct authors produce the game's text. Every line, name and description belongs to exactly one of them.

| | **The System AI** | **The show-runners** (the season's org) |
|---|---|---|
| Who | The dungeon's administrator. It builds and populates the world and enforces the rules. | The production company making the TV show out of it. |
| Cares about | Running the game: rules, floors, loot, compliance, paperwork | The show *as a show*: hype, ratings, sponsors, drama, the edit |
| Writes | Item names and descriptions, achievements, room/floor/monster names, signage, tutorials, rule announcements, death and respawn notices, most barks | Ad breaks, sponsor messages, production notes and network mandates, hype and ratings call-outs, the "CANCELLED" stamp on the death screen, finale hype |
| Tone | Sarcastic, insulting, bureaucratic, petty. It is constant across orgs, and it is the main comedic voice. | Varies by org (Sparkle Network is saccharine-cruel; Apex Syndicate is openly bloodthirsty). Tuned by spice level. |
| On the show | Can *refer* to viewers or ratings to make a point ("I'm told the viewers loved that"), but is indifferent to them | Obsessed with them |

Rules of thumb:
- If it exists in the world (an item, a room, a trap, a sign, an achievement), the System AI wrote it.
- If it's about how the show is going, the show-runners said it.
- Show-runner components arrive with the show systems (M4 onwards: hype meter, sponsors, ad breaks, org
  mandates). Until then all in-game text is the System AI's.
- Bark lines become data tagged with `speaker` (`system`, `showrunner:<org>`, later `patron:<id>`).
  Spice levels apply per speaker, so orgs retune their own voice without touching the System AI's.
- The two can play off each other. A show-runner demands drama; the System AI files the request under
  "noted" and ignores it.
- **Season storylines** belong to the show-runner. Each show tells a story of one chapter per floor
  (`data/stories/<org>.json`, `StoryBook`; writing rules in [STORY_GUIDE.md](STORY_GUIDE.md)): one beat per
  floor (the chapter's intro and its goal; the found prop teases the next floor) and the
  chapter's intro on the ON AIR banner at each floor start, a reaction when the floor's **story prop** (a
  memo, script page, letter) is picked up, and a finale when the boss falls. The prop's text is an in-world
  document written by the characters; the System AI files it in the Notebook's Storylines tab, under protest.
  Velocorp: *Hostile Takeover* (Velocorp rents its sets from Dungeon Management, the middle managers who run
  the floors for the System AI; Chad decides to buy the dungeon instead, on camera, with the contestant as
  the "hostile" part; the VP of Synergy is the last vote against).
  Gravemark: *The Hollowmere Inheritance* (the missing heir hid as the intern who winds the Curator; the Curator bars the crypt stair, and the finale lays Lady Hollowmere to rest unsigned).
  Each run opens with a **season premiere** (the show, the season, a premise paragraph that says who
  everyone is, and the cast with portraits; the pause menu's The Show > Cast tab keeps it). Seasons are
  **persistent per show**: win season 1 and the next run is season 2, with a new plot (or the next part of
  the story), its own difficulty and its own mix of sets. A won season can air again as a **rerun**
  ("Season 1: Hostile Takeover (Rerun 2)"): same story, harder, more XP / Residuals / Fame. Players pick
  the airing on the title screen; past the last written season the career defaults to the hardest rerun.

### Tone
**No holds barred.** The satire targets reality TV, late-stage capitalism, corporate sponsorship,
influencer culture, bureaucracy, and the player. Dark humor, gore gags, and crude jokes are all fine
(rating target: Mature). The jokes should punch at systems and at the show, not at real-world groups.

- **Crude is allowed**, e.g. a low-blow stun or a "Street Farter" subclass (§4 Class concepts). We test
  each joke in playtests and keep what stays funny; the filter below bleeps rather than removes it.
- **"Broadcast Standards" setting:** an in-world content filter that bleeps profanity and pixelates
  gore with a smug network logo. It's a joke and an accessibility option at the same time.
- Bark lines are data, tagged with speaker and spice level. Show-runner lines are tuned per org; the System
  AI's voice stays the same in every season (see Voices).

---

## 7. World & Level Generation

### Themes / biomes
Floors pull from a **biome pool per act** so that every season feels different:

- Act 1: Sewers, Goblin Warrens, Abandoned Mall
- Act 2: Haunted Suburb, Fungal Caverns, Clockwork Factory
- Act 3: Frozen Theme Park, Desert Tombs, Infernal Kitchen
- Act 4+: Elemental Planes, The Studio Backlot (meta: fight the crew), Finale Arena

**Outdoor sets (proposal, 2026-12-09, [CAMPAIGN.md](CAMPAIGN.md) §4):** not every set is indoors. A `wilds` layout style
(natural edges, open ground with trees and stalls as obstacles, soft cover that blocks sight but not movement, water
as pits, biome daylight) opens woods (Wychwood), fields (Lowfield), a city (Ashgate streets), docks, moors and more,
for roguelike floors and the campaign's big hand-built maps alike.

### Unique themed floors
Handcrafted or heavily scripted **special floors** that can show up at fixed points:
- *The Cooking Show:* gather ingredients under a timer while monsters attack.
- *Dating Show:* choose 1 of 3 elite "suitors" to fight for a unique reward.
- *Game Show Floor:* trivia/wheel spin that changes the next floor's modifiers.
- *Branches:* optional side areas (like DCSS branches) off main floors, with a mini-boss and unique loot.

### Generator pipeline (seeded, reproducible)
1. **Plan:** pick biome, size, and encounter budget from floor depth × org multipliers.
2. **Macro layout:** room graph (BSP or graph grammar) with a guaranteed start → stairs critical path.
3. **Set pieces:** stamp handcrafted prefabs (vaults, shops, Green Room, boss room, events) authored as scenes.
4. **Connect:** corridors, doors, secrets, shortcuts.
5. **Populate:** spend the encounter budget on packs/elites from biome tables; add loot, traps, breakables.
6. **Decorate:** autotiling, props, lighting.
7. **Validate:** reachability check; regenerate with a new sub-seed if it fails.

**As built in M1:** BSP partition, then a room graph (minimum spanning tree plus loop edges). Start and stairs sit at the two ends of the graph's longest path, and a dead end becomes the vault. Rooms are handcrafted ASCII prefabs (`data/biomes/*.tres`, randomly rotated and mirrored) or procedural rectangles. They are joined by 2-wide corridors that only carve void; prefab outer rings are always floor, so every corridor connects. Encounters are budget-driven pack templates. Validation treats crates as walls. 1,000 seeds pass on the first attempt. See ROADMAP M1.

### Vision, cover & stealth
**Cover (in from M0):**
- Walls and pillars block projectiles, blasts, and melee for everyone. Players and enemies can both hide behind them.
- A lobbed attack aimed through cover is cut short and bursts against it. Its landing marker always shows the real impact point.
- Blasts only hit targets with a clear line from the blast centre, so standing behind a pillar shields you from splash.
- Pits block walking but not shots.
- Later additions:
  - **Half cover** (crates, desks): blocks straight shots but not lobs.
  - **Destructible cover**.
  - **Cover-aware AI**: Spitters reposition for a clear shot and retreat behind pillars to "reload".

**Fog of war (in from M0):**
- A per-cell vision grid with explored memory, shared by all players. Unseen areas are black, explored areas are dimmed, and enemies outside current vision are hidden.
- **Hybrid fog is the default on generated floors**: line of sight within the vision radius (shadowcasting keeps it cheap), plus a short radius (35% of it) seen through walls, as peripheral awareness around corners. Pure line of sight (`--fog=los`) felt claustrophobic in corridors in the first M1 playtest. Rooms reveal as you enter them. A **radius-only mode** (no walls) remains as an admin option (F4 / `--fog=radius`) and is the arena default. The radius must always exceed the longest enemy attack reach, so nothing hits you from the dark.
- A minimap built from the same grid shows explored cells, visible enemies, and the stairs once seen.
- The vision radius (default 280 px) is an admin/tuning setting, not a player option yet. Orgs or biomes may change it later (e.g. Gravemark darkness).
- **Occlusion silhouettes:** an actor hidden behind a tall wall block is drawn as an outline above the wall, and a hidden enemy telegraph shows its danger zone. Nobody can vanish behind scenery.

**Enemy perception v1 (in from M1):** idle packs notice a player only within their aggro radius *and* with line of sight. Noise events (chair swings, grenades, smashed props) wake packs that can see the noise, or that are very close to it. A pack wakes together, and a "!" shows when it does. This is the seed of the stealth system below.

**Sneak & ambush v0 (in from M1 playtest):** holding Sneak moves at 45% speed and shrinks every enemy's notice range to 40%. Melee hits on an enemy that hasn't noticed anyone deal 2.5× **ambush** damage (shown as UNAWARE in the target frame). Swing noise is emitted after the hit lands, so a lone ambush works but the rest of the pack still hears the fight. Idle enemies wander around their spawn point, so sneaking has moving targets. These are tuning numbers for the later Stealth stat and rogue classes.

**Stealth (later):** builds on the same `VisionGrid` primitive, used for *enemy* perception.
- **Perception:** each enemy has sight range, a vision cone, and line of sight through opaque cells. The current radius aggro is replaced by a per-enemy Perception component.
- **Awareness:** each enemy moves through Unaware → Suspicious → Alerted → Hunting, with a visible indicator ("?" / "!"). It decays when the player breaks line of sight.
- **Noise:** actions emit noise events with a radius on the EventBus: attacks, explosions, sprinting, smashing loot boxes, the System AI helpfully announcing your location.
- **Light:** each tile has a light level (torches, darkness biomes, Gravemark's darkness rule). It scales how far enemies can see you and how far you can see.
- **Payoffs:** a Stealth stat, sneak/rogue classes, ambush and backstab bonuses against Unaware enemies, and pack splitting.
- **Satire:** the audience hates stealth. Hype drains while you sneak unless a sponsor pays for "tactical content". Bureau of Spectacle runs fine you for "dead air". A backstab finisher earns a huge hype spike ("UNSEEN! UNSPONSORED! UNSTOPPABLE!"), shouted by the show-runners; the System AI just logs it as "efficient".
- **Co-op:** each player is a separate noise and visibility source, and enemies track awareness per player.

---

## 8. Meta Progression — Retirement & the Hub

### Currencies
- **Residuals:** earned every run, win or lose (scaled by depth reached). Spent on unlocks.
- **Fame:** tracks lifetime achievements. Unlocks orgs and cosmetic titles.

### Retirement (the signature system)
When a character reaches a **Retirement Milestone** (e.g. clears the Act 2 boss or the Season Finale),
you may **retire** them. The character leaves the run pool permanently and **becomes an NPC in the
hub** (backstage area called *The Lot*):

- Their **race/class determines the facility** they open or upgrade:
  - Fighter/Gladiator → **Training Guild** (permanent small stat bonuses, unlock starting skills)
  - Artificer/Dwarf → **Workshop** (crafting, rerolling affixes)
  - Necromancer/Hexer → **Occult Library** (unlock patrons, curses as run modifiers)
  - Goblin/Influencer → **Merch Store** (sells items based on their final build, cosmetics)
  - Hunter → **Kennel** (pets/companions)
- They keep their **name, look, and a signature item**, and sometimes appear as a guest helper or
  quest-giver in later runs ("Former contestant Grub the Unwashed has a job for you").
- Retiring at higher milestones upgrades the facility tier.
- Retiring unlocks **"legacy" options** at the Casting Call (e.g. play as their descendant with a bonus).

This keeps every strong character meaningful and makes the hub a visible record of your history.

**As built (M5):** a win lets player 1 retire from the run summary under a rolled stage name. Stars: 1, +1 on a show that
pays above base, +1 without a Bailout; a facility's tier is the stars of its retirees (max 3). Two facilities so far:
the **Training Guild** (Fighter, Pyromancer: permanent attribute drills, a starting general skill at tier 2) and the
**Merch Store** (Hunter and the unclassed: a level-1 Replica of a retiree's signature item, rarity capped by tier, plus
starting consumables). Residuals pay per season (floors, kills, achievements, level, a win bonus, times the show's pay
rate); Fame is derived from series records, wins, retirement stars and career achievements and sets the title. Species,
the second show and three perks (Signing Bonus, Green Room Loyalty Card, Union Representation) are bought at Accounts
Payable. Profiles from before M5 are grandfathered (content unlocked, perks not). Numbers are in `MetaRules`.

**Since (M5 playtests):** the Training Guild became in-run class **Guild Halls** (opened by any retiree of the class),
and the Lot's facilities are no longer picked by class: a retiree retires *looking for work* and the player **hires**
them at a facility's **Help Wanted** sign (up to 3 staff; tier = their stars). The Merch Store (replicas, prop arrows)
and **Craft Services** (potions) stay closed until staffed. The Lot itself is Station Deck 7, a sci-fi space deck: a central Plaza with four signposted districts off it
(Soundstages, Front Office, Commissary, Backlot), lit floor lanes to every building and a minimap (`LotLayout`).
Unhired retirees wait in the **Tavern** off the Commissary (below), not on the Plaza.

**Built (2026-12-09, [CAMPAIGN.md](CAMPAIGN.md) §2):** the **Tavern** (The Holding Pen), a room off the Commissary, is the
home of unhired retirees, who sit at its tables and wander out to the Plaza and back. It is a Help Wanted facility:
a hired barman opens a menu (`MetaRules.TAVERN_MENU`) of power-ups bought with Residuals, **one per season**,
which player 1 carries for the whole next season (`CharacterBuild.boons`). Later, its ordering terminal is where
the System AI first contacts you.

### Other unlocks
New races/classes in the Casting Call pool, new orgs, new biomes/special floors, Green Room upgrades,
starting-loadout options, and an achievement codex.

### Quests (plan, campaign series)
- Campaign series (§3) get **quests**: NPC givers in towns and Green Rooms (often retired contestants),
  multi-floor chains and choices that change later floors. Rewards include gear, cross-series keys for the
  central thread, and unlocks.
- The System AI issues them as tickets ("Ticket #4471: locate missing goat. Priority: low. Goat: angry");
  show-runners add "story beats" that pay hype for drama.
- Roguelike seasons keep only their quick version: the Bureau's contracts (§3) and floor side objectives.
- Data-driven (`QuestDefinition`: steps as event conditions, the same event bus achievements use). M8+.

---

## 9. Difficulty Curve

Target: fun and accessible, not easy, with optional depth.

- **Velocorp (starter org)** is short, loot-heavy, and forgiving.
- **Relaxed, not trivial** (M3 playtest): the player should still drink potions, run low on mana in
  long fights and have something worth saving gold for. As built, Velocorp has enemy HP ×1.25 and damage
  ×1.2, +20% HP / +10% damage per floor, loot ×1.15, and gear in the shop at 4× its sell value. Check
  changes with `dev.gd -- bench` (levels, damage taken, potions, gold per floor) before and after.
- **Early floors are generous:** a long timer, frequent healing and enemies that teach their attacks.
- **Readable, not uniform** (2026-12-10): attack variety is what keeps fights fun, so enemies don't all
  share a long wind-up. Heavy hits get a tell to match their weight; quick jabs, bursts, area denial and
  ambushes can land with little or none. Fairness rules stay: nothing hits from outside your vision, and
  the danger is shown on screen. Accessibility comes from the settings and safety nets below, not from
  slowing every attack down.
- **Power outpaces enemies slightly** on the main path. Scaling is tuned so a player of average skill
  reaches Act 2 on the first runs and finishes a season within a few hours of play.
- **Safety nets:** one "Sponsor Bailout" revive per run (more with Catfolk/upgrades); Residuals always
  paid out; meta upgrades soften difficulty over time.
- **Optional heat:** harder orgs, "Network Mandates" (opt-in modifiers, like Hades' Heat), and endless
  seasons for players who want challenge.
- **Accessibility settings:** game speed, damage-taken slider, auto-aim toggle.

Tuning approach: define an **expected player power curve** per floor (DPS, EHP) and an **enemy
budget curve**. Then use a simulation script to check that time-to-kill and time-to-die stay in
target bands per floor.

---

## 10. Technical Structure

### Engine: **Godot 4** (GDScript, with C# optional) — decided
- Free and open source, strong 2D support with isometric TileMap layers, lightweight, fast iteration.
- Resources (`.tres`) make data-driven content (races, classes, items, orgs) easy to edit in-editor.
- Built-in high-level multiplayer (`MultiplayerSpawner`/`MultiplayerSynchronizer`/RPCs) for later co-op.
- Use the **latest stable Godot 4.x**, pin the exact version in `README` and CI, and only upgrade between milestones.
- GDScript with **static typing everywhere**. Consider C# only for hot paths if profiling demands it.

### Proposed project layout
```
game/
  project.godot
  core/            # RNG (seeded streams), EventBus, SaveSystem, GameState, Settings
  data/            # Content as Resources — no logic
    races/  classes/  skills/  items/  affixes/  monsters/
    orgs/  biomes/  patrons/  achievements/  loot_tables/  announcer/
  systems/
    stats/         # StatBlock + Modifier (flat / increased / more, tag-filtered)
    combat/        # Hitboxes, damage pipeline, status effects
    abilities/     # Ability = trigger + targeting + list of Effects (composable)
    loot/          # Drop rolling, affix rolling, smart-loot weighting, loot boxes
    progression/   # XP, level-up offers, Casting Call
    audience/      # Hype meter, achievements, announcer
    meta/          # Residuals, unlocks, retirement → NPC conversion
  world/
    generation/    # Pipeline steps from §7
    prefabs/       # Handcrafted rooms/vaults/special floors (scenes)
    tilesets/
  entities/
    player/  enemies/  npcs/  projectiles/  pickups/
    ai/            # State machines / behavior trees for enemies
  ui/              # HUD, inventory, level-up picker, shop, hub menus
  hub/             # The Lot scene and facilities
tools/             # Balance simulator, content validators
docs/
```

### Key architecture decisions
- **Data-driven content:** adding a race, class, item, or org should mean creating Resources, not writing code.
- **Modifier system:** all stats go through one pipeline (`base + flat`, `× (1 + Σincreased)`,
  `× Π more`) with tag filters. Loot, passives, patrons, races, and orgs all emit modifiers.
- **Composable abilities and effects:** skills are built from reusable effects (Damage, Projectile,
  AoE, ApplyStatus, Summon, Dash). This allows hundreds of skills without writing hundreds of scripts.
- **Event bus:** combat/gameplay events (`enemy_killed`, `damage_taken`, `floor_cleared`) drive
  achievements, hype, the announcer, and patron favor, decoupled from gameplay code.
- **Seeded RNG streams** (layout, loot, combat) make floors reproducible for debugging and daily-seed runs.
- **Separate saves:** `profile.save` (meta) vs `run.save` (current run, suspend/resume).

### Co-op readiness (single-player first, co-op later)
Co-op is planned (local first, then online), so these rules apply from M0 even though only one
player exists. They're cheap now and very expensive to retrofit:

1. **No "the player" singleton.** Players register in a `PlayerRegistry`, and systems iterate over
   players or take a `player_id`. Enemies target the "nearest/aggro" player, never a global.
2. **Input is separate from the character.** `PlayerInput` (device/peer → intent: move vector, aim
   vector, action presses) feeds a `PlayerCharacter` that only consumes intents. Local co-op = another
   device; online co-op = intents arrive over the network.
3. **Gameplay authority lives in one place.** Damage, drops, deaths, and RNG rolls go through
   systems that could later run host-authoritative; visuals/UI react to events. Avoid gameplay logic
   in UI or animation callbacks.
4. **Per-player state:** inventory, XP, skills, and hype contribution are keyed by player. Loot
   drops are **instanced per player** (no loot fights), with shared gold.
5. **Camera and UI scale to N players:** a camera that frames all players (with a leash distance)
   and a HUD made of per-player panels.
6. **Seeded RNG streams** are owned by the run (host), not by entities, so clients can reproduce floors from the seed.
7. **Pause model:** single-player pauses, but co-op menus will not pause the world, so menus shouldn't
   assume `get_tree().paused`.

---

## 11. Roadmap

The detailed roadmap, including a task-level **M0 plan**, lives in [ROADMAP.md](./ROADMAP.md).

Summary: **M0** combat prototype → **M1** procgen floor → **M2** run loop → **M3** builds →
**M4** show systems → **M5** meta hub → **M6** vertical slice → **M7** local co-op → **M8** content →
**M9** online co-op → **M10** polish/release.

---

## 12. Decisions Log

| Date | Decision |
|---|---|
| 2026-12-01 | Single-player first; architecture is co-op-ready; local co-op then online co-op later |
| 2026-12-01 | Engine: Godot 4 (latest stable, pinned), statically typed GDScript |
| 2026-12-01 | Full season ≈ 2 h on standard orgs; orgs modulate length (≈1 h fast → ≈2.5 h long) |
| 2026-12-01 | Satire: no holds barred, Mature rating, with an optional "Broadcast Standards" filter |
| 2026-12-01 | Engine pinned to Godot 4.7.2 (GL Compatibility renderer); repo stays GPL-3.0, so DCSS lore/data can be adapted with credit |
| 2026-12-01 | M0 playtest: core loop approved. Art is placeholder until M6 as planned. Walls/pillars are cover for projectiles, blasts, and melee (both sides). Fog of war uses a vision radius with explored memory; line of sight is kept as an option for stealth later |
| 2026-12-01 | XP/levels pulled forward: XP v0 (orbs, curve, stat growth, XP bar) lands in M2 so the floor-to-floor difficulty curve can be tuned early; level-up offers (banked picks) follow in M3 |
| 2026-12-01 | M1: line-of-sight fog is the default on generated floors (radius stays an admin option); room prefabs are ASCII data in biome `.tres` files rather than scenes; the stairs need a deliberate Interact press |
| 2026-12-01 | M1 playtest response: hybrid fog default; `canvas_items` stretch for smooth scrolling (still a 640×360 layout); grenade becomes hold-to-aim with a landing preview (the template for charged weapons); sneak plus ambush bonus; idle wandering; enemy health bars, names and a target frame; persistent Field Notes (bestiary, notebook, career achievements); data-driven tiered achievements that carry across floors |
| 2026-12-01 | Two voices: the System AI (sarcastic administrator of the game) writes all world text, item descriptions, achievements and most barks; the show-runners (per org) only speak about the show itself, via show-system components from M4 |
| 2026-12-01 | M2 run loop: a season is a `RunState` saved as JSON at stairs and Green Room checkpoints (a Green Room save resumes there with kills and fog memory). One Sponsor Bailout per contestant per run (the arena stays unlimited). Strike-timer expiry means overtime hazards, not instant failure. The Green Room is a no-violence safe zone. The final floor's boss seals the exit. Per-depth enemy scaling lives on the org (+15% HP, +8% damage per floor for Velocorp). The v0 XP curve is tuned for the 5-floor mini-season (level ~7 entering floor 5). The death/victory stamp (CANCELLED/RENEWED) is the first show-runner text |
| 2026-12-02 | M2 playtest response: Green Room doors (enemy barrier, block sight both ways; enemies search where they lost you, then give up); hidden vaults behind destructible cracked walls; minimap only shows enemies you've seen; rebindable keyboard/mouse controls (`user://keybinds.cfg`); an organised pause menu with Exit Game. Mana and an attribute (stat) system are scheduled for M3 alongside abilities |
| 2026-12-02 | Idea backlog added to the ROADMAP: levels raise stats, skill and weapon ranks with behaviour breakpoints, Remote Viewing, a remote-control explosive (M3); leader auras, fear/morale and the ghoul generator (M4); a **multi-series structure** where roguelike and classical-RPG series gate a central thread (design spike at the start of M5); crafting (M8+, campaign series) |
| 2026-12-03 | M3 builds: species on the title screen, class at the Casting Call (org field, Velocorp floor 2). Five attributes on `StatBlock` (Might/Agility/Intellect/Vitality/Charisma) fed by race, class growth, level-up cards, perks and items. Mana as a reusable `ResourcePool` (refills each floor, on level-up and on respawn). Skills are data (`SkillDefinition`: delivery + params + rank breakpoints), 4 slots plus a class basic attack; weapons are stat sticks. The level-up picker pauses in single player. Pad layout: RB/Y/LB/RT skills, Back/R3 potions, L3 level-up |
| 2026-12-03 | M3 playtest response: melee-only start (chair; grenade via level-up or license) and per-class starting weapons; Inventory page with compare; three-tab Concierge (services + licenses, rolled gear, selling; remote selling pays 50%); level-up picker slows time instead of pausing; aimed skills also fire on Attack; a clear title menu; perf pass (occlusion, fog, gold stacks). Rebalance: less gold and XP, tougher enemies, slower levels, trimmed class growth, mana as a real limit |
| 2026-12-04 | Second M3 playtest response: attack speed is a weapon-base parameter (× the AGI attack-speed stat); limited special ammo for bows (data-driven `AmmoDefinition`, X cycles, Concierge bundles and drops, plain arrows unlimited); skills learned with full slots go to a skill book, and slots can be reordered and emptied; a three-tab Field Guide (Skills, Armory, Bestiary) with a persistent Armory; player-owned traps and charges are always visible to their owner (owner ring above the fog), and enemy debuffs show as visuals and pips; unaware enemies investigate nearby deaths even after silent kills; enemies leave corpses (inert, for later necromancy); 12 new item bases and per-item System AI appraisals. Paper-doll inventory and a styled pause screen are M6 art work. |
| 2026-12-05 | Third M3 playtest response (controller): full default pad layout with START = pause on your own pad, a second unowned pad joins co-op; gamepad buttons are rebindable (Controls page and title Options), every Steam Deck button incl. back paddles; pad A/B drive all menus (A selects then acts, B steps back); right-stick tilt sets aimed-skill range; the co-op camera zooms out (to 0.5x) to keep everyone in frame and joiners spawn next to P1; hidden rooms are sealed in the fog until opened; secret walls break again; menus use fixed-size scroll viewports. |
| 2026-12-06 | Fourth M3 playtest response (builds): the weapon picks the basic attack (any class can use any weapon) and classes add signature attacks per family (only the Hunter's bow draws and charges) plus their affinity bonus; one shared weapon-training rank. Diablo 2-style levels: one card pick plus 2 attribute points per level (attribute cards removed from offers, class growth roughly halved). Skills get categories and requirements (class trees). The dodge is a class movement skill (Roll / Shoulder Check / Blink / Tumble) ranked by cards, and a dodge pressed too early is buffered for 0.4 s. Planned: progression by series format (cards vs trees), minions and pets, hype finishers, quests, media satire per show-runner, cruder class concepts behind Broadcast Standards. |
| 2026-12-07 | Fifth M3 playtest response (feel and balance): skill presses buffer for 0.4 s like the dodge (and the attack buffer is 0.35 s), so input is queued, not dropped; Dodge Roll cooldown doubled to 1.2 s; slower XP (36 to level 2, ×1.55) and tougher Velocorp enemies; weapon details name their attack and delivery; rank-3 grenade bomblets hop out and detonate staggered; weapon bases' own attacks must be plain (charging and breakpoints only in class signatures and earned skills, validator-enforced); scroll viewports reserve scrollbar space. |
| 2026-12-08 | Sixth M3 playtest response: player settings (sound volumes and mute, window mode, VSync, pixel-perfect scaling, screen shake, hit-stop) live in a static `Settings` store (`user://settings.cfg`), edited on tabbed title Options and the pause Settings page. Mana is tighter (regen 1.0/s, INT +0.05) and a spell signature may cost mana (Fire Bolt 1), falling back to the weapon's plain attack when the pool is empty, so basic attacks never lock you out. Enemies have **levels**: each pack rolls depth −1…+1, the org ramp scales by level, XP follows the gap (±25% per level). Seasons start with 0 bailouts, and insurance costs 120 + 25/depth. Strike timer about 5 minutes on floor 1. |
| 2026-12-09 | Seventh M3 playtest response: item text puts the System AI's appraisal on its own line, signed by a System AI department (stable per item). Detail text is smaller and wraps at a fixed width, so menus never resize. Quiver ammo can be inspected by hover or focus. Enemy level shows in the target frame and the boss bar. Ammo has a `trail` look (fire, glue, steel, confetti). The Bear Trap needs only Volley rank 1. |
| 2026-12-10 | Field Guide **Skill Tree** tab: a discovered page (first level-up) mapping every class's kit and unlock chain plus general skills, with sources, requirements and rank breakpoints. Skills are named only once seen (held, offered, at the Casting Call or as a license), tracked persistently in `FieldNotes.skills`. Text layout now; a graphical tree comes with the M6 UI art. |
| 2026-12-10 | M4 The Show: a second org, **Gravemark** (dark prestige drama: per-tile `LightMap` darkness that shrinks vision for players and enemies, lamps, fewer and tougher enemies, more elites, 6 floors), picked on the title screen. Per-player **Hype** (0–100, floor 10, five tiers) unlocks a **finisher** at VIRAL. Barks are data (`data/barks/*.json`: event, cooldown, spice, lines) with a Commentary setting; show-runner lines get an ON AIR banner. **Loot boxes** come from one-off and career achievements only (Bronze), boss kills (Gold), big finishers (Silver) and patron favour tiers, upgraded a tier at 75+ hype, and open in the Green Room. Two **patrons** (Chef Grimtooth, The Algorithm) signed for free in the Green Room, with likes, dislikes and three favour powers. Pack **leaders** with auras, **morale** (packs flee after heavy losses or losing their leader), and the **Inhuman Resources Rep** raising corpses as ghouls by death type (ghouls drop nothing). First ally: the Hunter's Trash Panda (leashed, untargetable, credits its owner). |
| 2026-12-11 | First M4 playtest response: darkness reads as a blue wash, distinct from black fog (out of sight), with a LIT / DIM / DARK readout and an eased vision radius. ON AIR is a small lower-third chyron. Box and ghoul-generator crashes fixed, plus a fog fade leak that cost frame time everywhere. In-game **scenario** tests that press real buttons are now part of CI. |

| 2026-12-12 | Second M4 playtest response: each org shoots its season on several **sets** (biomes with their own palette, rooms, enemies and boss; Velocorp: Sewers → Cubicle Farm, Gravemark: Ossuary Set → Hollowmere Manor). Stealth is now an economy, not just a tactic: in Gravemark, spotters raise alarms, every attack can ambush, unseen kills pay extra and quiet floors earn a Critics' Choice box. Weapon training is always offered on level-up. Enemies are tougher in both orgs. The skill tree is a proper graphical tree. |

| 2026-12-13 | Third M4 playtest response: sets differ in **floor plan**, not just palette (`layout_style`: dungeon, open plan, caverns, manor). Each show runs a floor **quest** paid in boxes (Gravemark: Critics' Choice for stealth; Velocorp: Express Delivery for pace), listed with live status on the pause menu's new **The Show** page. Future styles (outdoor grounds with buildings, multi-level sets) slot into the same field. |

| 2026-12-14 | Fourth M4 playtest response: mobs attack by **style** (melee lunge / double / cleave / slam, ranged lob / fan / bolt / puddle) and bosses by their **move list** (slam, charge, cleave, barrage, line) with show-voiced shouts; every attack stays telegraphed. On a pad, aimed skills use a **sliding target** moved by the right stick (supersedes stick tilt setting range, 2026-12-05). HUD prompts follow the last device or a fixed style, plus a d-pad legend. Gravemark's Critics' Choice is earned with **ambushes**; **Clean Exit** pays XP for unalerted residents left behind. Exits are stairs, ladders or doors per set. Hype decays slower and builds from streaks, multi-kills and hits. Open-plan offices are furnished with breakable desks, plants, coolers and copiers. |

| 2026-12-15 | Fifth M4 playtest response: video **Text size** and **Window size** options. Species starting weapons (human chair, goblin bow, dwarf hammer). **Throw Rock**, a lure that sends mobs to search without alerting them. Door exits stand against a wall. Fewer, longer notices (2 at once, 7 s, a queue; routine chatter is a droppable aside). Slower loot: steeper rarity curve, Epic and Legendary unlocked by depth. A post-tutorial difficulty step (+15% enemy health and damage from floor 2; floor 1 unchanged). Denser offices. **Sponsors shelved** (`Features.SPONSORS`). |

| 2026-12-16 | M5 Meta: a versioned **profile save** (`user://profile.json`) absorbs the Field Notes; **Residuals** every season and a derived **Fame** with titles; species, Gravemark and three perks bought from an **unlock pool**; **The Lot**, a walkable hub with booths; **retirement** after a win turns player 1 into a Lot NPC that opens or upgrades the **Training Guild** or **Merch Store**; the first central-thread gate, the **Network Door** (two cross-show keys). Old field notes migrate into a grandfathered profile. |
| 2026-12-17 | Options **Game** tab: reset career (two-press confirm, wipes profile and run save), reset all settings and controls, and a **Dev tools** toggle that unlocks a season launcher (any show, species, class, floor, level, gold, items, ranks, ammo, bailouts) and a pause-menu Dev Tools page. **God mode** is session-only and blocks only player damage. M6 starts with four art-direction options; the **style is locked** as A Prime-Time 16-bit (32 px, 1 px coloured outline, 4 diagonals drawn as 2 + mirror) with B's broadcast UI and lighting and D's impact FX, varied **per biome** by a set of dials (docs/ART_DIRECTION.md). |
| 2026-12-17 | First M6 art slice: the contestant and Unpaid Intern become 32 px sprite sheets (front and back views, mirrored for left) generated by a Python pixel rig (`art/make_slice.py`), with a palette-swap shader so one contestant sheet serves every player colour, species skin and class accent. Weapons stay code-drawn on a hand anchor until weapon sprites land. The Sewers get a painted tileset (`BiomeDefinition.tile_art`); other biomes keep placeholder colours until their pass. The chyron becomes a broadcast lower third. Aseprite replaces the rig when the actor count grows. |
| 2026-12-18 | First M5 playtest response: **classes are unlocked**, only the Fighter at first (basic classes for Residuals at Accounts Payable, advanced classes earned by challenges). The Lot's Training Guild becomes in-run **Guild Halls**: class-specific safe side rooms (one name per class), open once a contestant of that class has retired, where gold buys skill ranks up to the hall's tier. |
| 2026-12-18 | **Finishers are class moves** (data: `ClassDefinition.finisher`): a short broadcast set piece that locks and shields the contestant, with roughly one finisher's damage spread differently per class. **The Lot explains itself**: districts with signs, a Studio Tour kiosk that teaches the meta with the player's own numbers, and a next-step line on the banner. Retirees keep the look they finished with. |
| 2026-12-19 | **The Lot is a space deck** (Station Deck 7, sci-fi, painted in `art/lot_art.py`) and **retirees are hired, not assigned**: a finished contestant retires looking for work, and the player staffs the Lot's facilities at their **Help Wanted** signs (up to 3 each, tier = staff stars; hires are permanent since 2026-12-09: a retiree keeps their job for good). The Merch Store and the new **Craft Services** (potions) stay closed until staffed, so finished runs visibly build the hub. Guild Halls still open by class. The Lot gets its own HUD and a guide arrow over the next step's booth. |
| 2026-12-20 | **New players learn from contextual tips, not a tutorial level** (Contestant Orientation): each mechanic gets a one-time card the first time it comes up, in runs and on The Lot, written as System AI "rules updates" (show mechanics as show-runner production notes) and filed in a Notebook Rulebook. Tips are data and name controls from the live bindings. A separate Lobby tutorial floor is parked for M6. |
| 2026-12-21 | Second M5 playtest: **enemies have a creature type** (Flesh, Undead, Construct, Ooze) separate from family, and damage types are x1.5 / x0.5 against them (fire, blunt, arcane; `Damage.TYPE_CHART`), shown in the Bestiary and called out as SUPER EFFECTIVE for a little hype. **Finishers are earned as sponsor contracts**: a patron's contract tier unlocks the class finisher for the run, with the sponsor's billing and twist; otherwise full hype plays the confetti nova. Sponsors come back. Residuals cut so one win buys a couple of unlocks. Each show will get a **season storyline** (show-runner beats plus one story prop per floor). |
| 2026-12-22 | **Season storylines** (playtest pick 3A): every show gets a chapter per floor told by its show-runner (floor-intro recap and intro, a reaction to the story prop, a finale at the boss) and one walk-over story prop per floor that pays 8 hype and files the chapter in the Notebook's Storylines tab. Story text is data (`data/stories/<org>.json`, validated against the org's season length); the prop's cell is hashed, not drawn from the generator's RNG, so existing floors don't change. |
| 2026-12-22 | Storyline rework (Matt): a **premiere splash** introduces the show and cast at the start of each run; story items are held up as a **document overlay** and logged in a **Quests** tab (pause menu, The Show); storylines are **persistent seasons per show** (season = wins + 1), each with its own difficulty and set mix, rerunning harder past the last written one. Only season 1 is written for now. |
| 2026-12-07 | Playtest fixes (Dec 7 notes): **finishers air from a season's second floor** (`HypeMeter.FINISHER_FLOOR`; a full meter on floor 1 holds); **level-ups must be spent before taking the exit** (the picker opens at the stairs; bots spend their own); Hydration Break (self-heal buffs) works in safe rooms; Intellect gives +0.1 mana/s per point (was 0.05); closed Guild Halls keep their furniture under dust sheets; the map marks the Green Room and Guild Hall. |
| 2026-12-07 | **Every store on the Lot is staffed** (Matt): Accounts Payable joins the Merch Store and Craft Services as a Help Wanted facility, and is the first one the guide fills. Matt chose a **temp desk** over a closed one, so a fresh career can still buy species and classes before its first win; staff open shows and perks by tier. Hires walk to their building and stay there. |
| 2026-12-07 | **The Lot is a hub and four districts** (Matt: "too small and too confusing"): the deck nearly doubles and is laid out as a Plaza you arrive on with a corridor to each district (Soundstages, Front Office, Commissary, Backlot), so where something is follows from what it is. Navigation is carried by the world first (signposts, floor lanes in district colours, names on buildings when near) and the HUD second (minimap with buildings, an edge arrow to the next step). A facility's Help Wanted sign stands right beside it. |
| 2026-12-07 | Playtest notes (third batch): level-up offers can be **rerolled and banished** (banished cards never come back that season); charges are bought, not free (see the next row); the pause menu can go back to The Lot; hype builds from the first kill, only the finisher is floor-gated. |
| 2026-12-07 | Rerolls and banishes are **earned, not granted** (Matt): bought one at a time in the Green Room shop (reroll $20, banish $30, +$5 per floor; hold up to 3 of each) or started with via the Writers' Room Residuals unlock (one of each per contestant). |
| 2026-12-07 | Story notes (Matt): reruns keep their season number ("Season 1 (Rerun 1)") and are **selectable** on the title screen (Airing row; each win on a show opens one more rerun, up to 5); a rerun pays XP and Residuals x1.25 per rerun and a won rerun adds Fame. *Hostile Takeover* rewritten so Velocorp (the production company) is the buyer, not the bought. Seasons carry a `premise` and the cast names who each person is, each with a portrait (enemy sprite or code-drawn bust), on the premiere and a new Cast tab. |
| 2026-12-07 | Story notes (Matt): reruns keep their season number ("Season 1 (Rerun 1)") and are **selectable** on the title screen (Airing row; each win on a show opens one more rerun, up to 5); a rerun pays XP and Residuals x1.25 per rerun and a won rerun adds Fame. *Hostile Takeover* rewritten so Velocorp (the production company) is the buyer, not the bought. Seasons carry a `premise` and the cast names who each person is, each with a portrait (enemy sprite or code-drawn bust), on the premiere and a new Cast tab. Later the same day: chapters name their `set` (validated against the floor order) and an `objective` shown at floor start and on the Quests tab; the Lot's Stage Door gets the Airing row; the "You" portrait is your own contestant sprite; most shows' storylines are straight satirical takes on their format, Velocorp S1 is the meta exception. |
| 2026-12-07 | Playtest (evening): **finishers only come from sponsors**, and each sponsor has its own (Grimtooth: Flambe Service; The Algorithm: Going Viral), replacing class finishers and the confetti default. Level-ups offer **4 skill cards and 4 general upgrades** (two rows, pick one). **Exits go up or down with the sets** (sewers under the office: climb out; manor over the ossuary: go down). Inventory icons and the paper doll draw weapons with the same shapes as the contestant holds. |
| 2026-12-07 | Playtest (night): **every set ends with its boss** (the last floor of each set, not only the finale: the Regional Manager in the Sewers, the Ossuary Curator in the manor; `StoryBook.is_boss_floor`), **one Guild Hall per set** on its first eligible floor (`StoryBook.has_guild`). A **finisher contract is live on signing** (`finisher_tier` 0; the full meter said NO SPONSOR until favour tier 1) and the move **grows with the sponsorship tier** (more dishes / marks, a second flare / share-wave at tier 2, copper pan / higher lift at tier 3, wider letterbox); tiers at 20/50/100. Hydration Break: 50 s cooldown, down to 27.5 s at rank 5 (`cooldown_scale` breakpoints). Strike timers ~25% shorter; packs panic only after 75% losses (50% with the leader dead). Difficulty up (enemy health +10%, damage +15%, budget +10%); XP curve growth 1.55 -> 1.4 and the next class-tree skill is always dealt, so a run reaches the top of its tree. Run length (~20 min) is fine for M6; longer seasons later. |
| 2026-12-08 | Playtest: **finishers make you untouchable and stun the room**: no damage for the whole move (plus a beat), and every enemy within reach is stunned when it airs, about 1 s, set per sponsor (`PatronDefinition.finisher_stun`) and longer per sponsorship tier; bosses take half. **Loot must read on dark sets**: crates look like crates everywhere (no scenery skins for loot), and dark floors light vault chests and cracked walls. |
| 2026-12-09 | Matt's meta idea, written up as a proposal in [CAMPAIGN.md](CAMPAIGN.md): a **Tavern** on the Lot for unemployed retirees, with a hired barman and Residuals power-ups; the long-term story is the **System AI recruiting you to burn the Dungeon down**; a mad scientist's **resurrection prototype**, shelved by the Board as too expensive, enables a persistent **campaign** with **corpse-run death** (Diablo II) and large hand-built levels. Follow-up: the central thread is **not meta** (played straight in Marrowfield, the county above the Dungeon), and sets can be **outdoors** (woods, fields, city) through a `wilds` layout style. |
| 2026-12-09 | Campaign decisions (Matt): the ending is **the player's choice**; retired contestants **can** start a campaign; the Tavern serves **one item per season**; campaign difficulty **scales by zone**, not by level. The **Tavern was built** before M7 (CAMPAIGN.md C0). |
| 2026-12-10 | Difficulty principle (Matt): **fun and accessible, not easy**. The old rule that every enemy attack is telegraphed (min 0.25 s) is dropped: attack variety matters more, heavy hits get a tell to match their weight, light ones may have none (`telegraph_time` can be 0). Nothing hits from outside your vision. **Open outdoor sets belong on roguelike seasons too**, not only the campaign. |
| 2026-12-09 | Steam Deck playtest response: a calm title (still tableau, flickering lamps); the class is picked on **floor 1**; pickers and the premiere fit a safe area; the Concierge gets a wide two-pane layout and every weapon shows hits/DPS; **Cleave** is a full spin that causes **bleed**; dashes travel 10% further per rank; winners **retire automatically** and only choose a stage name; **finishers** hit harder (42), hype builds about 20% slower, and the move is a cinematic; the Sewers get three new enemies with new attack styles (**pounce, burst, spin**) for variety; the **Tavern** is an enterable timber room with its own art. |
| 2026-12-09 | Enemy rosters (Matt): planned enemies **come from their set** (would it be there if the cameras left?) and from **all of fantasy**, with Dungeon Crawl Stone Soup as a source: at most two people-shaped enemies per set and at least five attack styles. Every Season 2, Bureau and campaign roster was redrawn (crate mimics and kobolds on the Docks, toads and marsh wisps on the Grounds, silverfish and paper golems in the Archive, boars and spriggans in Wychwood). [CONCEPTS.md](CONCEPTS.md) has the rosters and a Season 1 backlog; the concept painters are `art/fantasy_bestiary.py`. |
| 2026-12-09 | **Code-drawn effects are pixel art** (Matt: finishers should look less abstract and angular, more like the sprites): finishers draw with `PixelBrush` (whole-pixel positions, iso 2:1 rings plotted per pixel, outlined and shaded shapes, layered flames, small arrow/rocket sprites), and their `FxParticles` / `Explosion` run in an opt-in pixel mode. New code-drawn effects should follow suit. |
| 2026-12-10 | Steam Deck playtest 2: **Green Rooms every other floor** (floors 1, 3, 5; `OrgDefinition.green_room_every`), not every floor: floor 1's gold is spent before floor 2 (a floors-2/4/6 cadence cost the bot benchmark runs on floor 2), and a shop is never more than a floor back. Floors without one save only at the stairs. Found quest items are shown **inside the story dialogue**; buffs and statuses get timers on the player panel. |
| 2026-12-10 | **Every finisher has one real object in it**, painted like a prop sprite, not a cartoon: the Chef's skillet, The Algorithm's broadcast camera, and for the unsigned styles a falling stage light (slam), an archery butt (arrow rain), a pyro rack (fireworks) and a brass confetti cannon. A new sponsor's finisher should bring its own object. |
| 2026-12-10 | **Novas roll outward from the caster** (Diablo 2): the ring of fire starts at the feet and its hitbox grows with the front, so the hit lands as the flames reach you. The death screen offers **Restart run** (same show, floor 1, new seed) beside The Lot. |
| 2026-12-10 | Playtest 3: **difficulty is a damage-taken slider, and the gamepad gets aim assist.** Difficulty scales only the damage contestants take (50%-140%), never enemies, loot or payouts, so it is a safety net rather than a different game (rule 9: accessible through settings, not by slowing every attack). A stick aims more coarsely than a mouse, so light aim assist is on by default for pads and bends the aim toward the enemy nearest where it points. Both are ignored by automated runs. |
| 2026-12-10 | Playtest 3: **Hollowmere's middle floors mix more enemy types.** Variety comes from attack styles first: a slow heavy hitter with a big tell (Suit of Armour) and a quick jabber with none (Scullery Maid) next to the footmen's double cut and the governesses' bolts. Packs unlock by floor 2-3 so the manor ramps within its own three floors. |
| 2026-12-10 | Playtest 3: **every floor's story item pays a loot box** (Silver on Gravemark, Bronze on Velocorp), and Gravemark enemies drop items 1.5x as often to make up for there being fewer of them. A prestige show with no props in the first three episodes read as stingy, not prestigious. |
| 2026-12-10 | Playtest 3: **armour can resist fire, arcane and acid.** A few enemies per show deal a typed damage, so resistance is a real choice, not a stat that only matters in the endgame. Resistances are flat fractions, capped at 75%, applied after armour; physical stays armour-only. Gear needed a defensive axis beyond armour and health. |
| 2026-12-10 | Playtest 3: **contestants wear trousers, and come male or female.** The heart boxers borrowed Dungeon Crawler Carl too directly. The body type changes only the look: both bodies share one rig, so every item fits either, and stats come from species and class alone. |
| 2026-12-10 | Playtest 3: **boss fights happen in a locked arena.** The arena is at most 15x15 cells: room to dodge a charge, not room to kite forever. Portcullises drop once a contestant is inside with the boss and lift when it falls; co-op partners outside are pulled in (nobody watches from the corridor), and if everyone inside dies the gates lift so the respawn can walk back. The bars don't block sight. |
| 2026-12-10 | Playtest 3: **story characters are met in person**. Chapters can stand an NPC on the floor to talk to (optional, never blocking); Hollowmere's heir hides in plain sight as the Intern until the ledger reveals him | The plot's most important people never appeared; the heir is now someone you've already chatted to when the twist lands |
| 2026-12-10 | Playtest 3: **exits match the set**. `BiomeDefinition.exit_theme` dresses the exit (art and name) separately from its shape, so the generator's exit logic is unchanged | Stairs in an office corridor looked wrong in a manor or a crypt |
| 2026-12-10 | Playtest 3: **finishers don't freeze the floor**: the contestant walks and dodges while the move plays (the pose only holds attacks and skills back), and enemies in reach are slowed to 40% for the sponsor's `finisher_stun` seconds (they gawp) instead of stunned. The untouchable guard stays. |

### Still open
- Multi-series structure (§3): launch formats, character carry-over between series, co-op campaign saves.
- Art pipeline: asset packs vs. commission vs. self-made. Style locked in [ART_DIRECTION.md](ART_DIRECTION.md): self-made in Aseprite, asset packs allowed as a repainted base.
- Exact tile/sprite resolution. Proposed: 32×16 iso tiles, ~32 px tall characters, 640×360 base resolution.
- Controls: mouse + keyboard and gamepad (twin-stick) both first-class from M0.
- Monetization/platform (Steam?) is not relevant until M6.
