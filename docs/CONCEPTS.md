# Concepts: Season 2 for both shows, and a third show-runner

Status: **concepts** (rewritten 2026-12-09). Nothing here is in the game yet. These replace the first
draft ("Synergy Check", "The Production" and FAMEWORK), which turned every season back into a story
about the show or about someone buying the dungeon. [STORY_GUIDE.md](STORY_GUIDE.md) wins over
everything below.

## The rules these follow
- **Real stories, played straight.** Each season is a normal, silly take on its TV format: a heist-ish
  action caper, a gothic murder mystery, a procedural. Nobody in a story is a performer, nothing is a
  scene, a take or a production. Chad and Viktor host; the characters just live it.
- **No more meta.** Velocorp S1 (*Hostile Takeover*) stays the only season about the show. There is no
  "the dungeon is being acquired" through-line; each show continues **its own** story.
- **Same story, next chapter.** Each Season 2 starts from its Season 1 finale and its loose ends.
- **Silly beats self-aware.** The jokes come from the situation (a curse that lives in the gravy, a
  facilities manager who sold the furniture to himself), not from winking at the camera.
- **Genre and story both pick the sets.** Velocorp is action (open, bright, readable, loot-forward);
  Gravemark is horror (dark, closed, the light is the mechanic). Each new set is also a place that
  season's story needs to go, in an order the story explains.
- **The game's rules hold:** fights are fun and accessible, not easy (rule 9). Each roster mixes attack
  types and tempos (a quick jab, a heavy telegraphed slam, a lob, a zone), and nothing hits from outside
  your vision. Enemies reuse existing behaviours (`grunt`, `spitter`, `generator`, `boss`, pack
  leaders and morale) unless a row says **new code**.
- **Enemies come from the set** (playtest note, 2026-12-09). Each roster is what would actually live,
  grow, nest or be built in that place: spiders in the high racks, a lamprey in the sink, silverfish in
  the Archive, gargoyles on Ashgate's roofs. Ask: "would this be here if the cameras left?" The joke is
  in the name, the costume and the System AI's description, not in making everything an employee.
- **All of fantasy, not a workforce.** Draw from the whole fantasy bestiary, with Dungeon Crawl Stone
  Soup as the reference for range: beasts and vermin, giant insects and spiders, oozes and jellies,
  mimics, golems and animated objects, plants, wisps and spirits, undead beyond the shambling corpse,
  small folk (kobolds, imps, spriggans, gnolls, hobgoblins, ogres). At most **two people-shaped enemies
  per set**, usually the pack leader and anyone the story needs; human enemies are for places where
  people would be (Ashgate's evacuation, the Warden's men).
- **Vary the attack.** Every set uses at least five different `attack_style`s (the Sewers fix), one per
  creature, and the attack suits the creature: things that hide pounce, swarms jab twice, golems slam,
  spinning things spin.

---

## 1. Velocorp Season 2: "Asset Recovery"

**Logline (`blurb`).** Velocorp bought every chair in the dungeon. Facilities is selling them.

**Format.** An action caper: a repo job across a warehouse district, played straight.

**Where Season 1 left off.** Velocorp beat the board and "bought the dungeon", and the System AI
pointed out that the dungeon was never Management's to sell. What Velocorp actually bought was Dungeon
Management itself: the furniture, and the poison pill of 400 temps on lifetime contracts. Chad: "Season
two: we own the chairs."

**Premise.** Velocorp now owns everything Dungeon Management owned: every desk, every chair, every
stapler, and 400 temps on lifetime contracts. But nobody told Facilities about the sale, and Gordon,
the Facilities Manager, has been packing the whole head office into crates and sending it down the
freight lifts to a liquidation sale in the Showroom, the flat-pack warehouse where the dungeon's monsters
furnish their lairs. Chad sends you down through the Loading Docks to get Velocorp's chairs back before
the last pallet is sold.

**Cast**
| Name | `role` | `line` | Portrait |
|---|---|---|---|
| Chad | Velocorp's Executive Producer | Bought every chair in the dungeon last season and hasn't sat in one yet. Wants them back before Friday's asset count. | `corporate_bro` (existing) |
| Gordon from Facilities | Dungeon Management: Facilities | Kept head office running for thirty years and nobody told him it was sold. Has labelled every crate GORDON. Considers the furniture his. | new sprite `facilities_manager`: hi-vis vest over a short-sleeved shirt and tie, lanyard, label maker |
| Temp #212 | One of the 400 lifetime temps | Hired by the VP of Synergy's poison pill; Velocorp now employs him forever. Knows the Docks because someone told him to stand there in 2019 and nobody said stop. | new look `temp`: visitor badge, borrowed hoodie, cheerful |
| The System AI | Runs the dungeon | Owns the building. Did not sell it. Is charging storage. | `system_ai` (existing) |
| You | Asset Recovery | Velocorp's entire asset-recovery department. Has been issued a clipboard and a crowbar. | `contestant` |

**Sets** (5 floors: 3 + 2). The route goes **down**: head office (Cubicle Farm) → its freight level →
the Showroom at the bottom of the freight line.
- **The Loading Docks** (new; floors 1-3). Head office's freight level: pallet aisles, conveyor lines,
  crate stacks, the freight scale and lifts. `open_plan`; concrete grey, safety yellow, crate brown,
  sodium-orange lamps. Elevation 0, below the Cubicle Farm. *Story:* every crate of head office passes
  through here, and Gordon's inventory and manifest are here. *Genre:* the widest, brightest, most
  readable set yet: long sightlines down the aisles and crate stacks for cover. The existing board
  ([loading_docks_board.png](art/season2/loading_docks_board.png)) still fits.
- **The Showroom** (new; floors 4-5). The dungeon's flat-pack furniture warehouse: a one-way route of
  model rooms (a lair kitchen, a lair bedroom, a dungeon office), arrows painted on the floor, a canteen,
  and the self-serve warehouse with towering racks at the end. `dungeon` layout with model-room prefabs
  and `floor_decor` arrows; bright fluorescent white, birch, blue and yellow (an invented brand, no real
  one). Elevation -1. *Story:* the liquidation sale is here and Gordon waits in the self-serve
  warehouse. *Genre:* every model room is a bright arena, and display stock is loot (Velocorp's +loot).

**Enemies**
| Set | Enemy | Kind | Attack (`attack_style`) | Creature | What it is |
|---|---|---|---|---|---|
| Docks | **Crate Mimic** | grunt | pounce | construct | A shipping crate that sat in the dark long enough to grow teeth. Waits in the stacks, then leaps onto a marked spot |
| Docks | **Pallet Golem** | grunt | slam | construct | Stacked pallets held together by banding straps and spite; stamps a ring around itself |
| Docks | **Kobold Dockhands** | grunt | double | flesh | The Docks' unofficial night shift: small, quick, in gangs of four, two jabs each |
| Docks | **Rack Spider** | spitter | puddle | flesh | Nests in the top racks and spits shrink-wrap webbing that leaves a sticky pool. *Small new code:* the pool slows you |
| Docks | **Hobgoblin Foreman** | supervisor | cleave | flesh | Whistle, clipboard, a wide swing. His kobolds break and run when he falls (existing morale) |
| Docks | **The Packing Station** | hr_rep | generator, lob | construct | Packs the fallen into crates that burst open as Crate Mimics |
| Showroom | **Flat-Pack Golem** | grunt | spin | construct | Assembled from the wrong instructions; its loose shelf-arms whirl after you |
| Showroom | **Rug Lurker** | grunt | pounce | flesh | Lies flat in the model rooms pretending to be a rug. Not a very convincing rug |
| Showroom | **Display Moths** | spitter | fan | flesh | Huge moths drawn to the display lamps; beat out a fan of choking dust |
| Showroom | **Meatball Jelly** | spitter | lob | ooze | Lives in the canteen's hot counter and lobs pieces of itself; the drop shadow is the telegraph |
| Showroom | **Assembly Imp** | supervisor | lunge | flesh | Holds the instructions. The golems it leads stand around confused once it's gone |
| Showroom | **The Returns Desk** | hr_rep | generator, burst | construct | Rebuilds fallen Flat-Pack Golems, slightly wrong each time, spraying spare screws in a ring |
| Showroom | **GORDON ON THE REACH TRUCK** | boss | charge, barrage | flesh | Gordon drives the warehouse's biggest forklift with the boardroom table on its forks: telegraphed charges down the aisles, racks dropping flat-pack crates (they summon Golems) |

**Chapters**
| # | Title | `set` | `objective` | Prop (`kind`): text gist | Beat (`found` → `cliffhanger`) |
|---|---|---|---|---|---|
| 1 | The Empty Office | Docks | Take the freight lift down to the Loading Docks and find out where head office's furniture went. | **Facilities Work Order #0001** (memo): "Nobody has informed Facilities of any sale. Facilities will therefore remove all Facilities property for safekeeping. All property is Facilities property. — G." | "All property is Facilities property"? Who is G? → Temp #212 says G is Gordon, and Gordon has a label maker. |
| 2 | Inventory | Docks | Search the crate aisles and find Gordon's inventory. | **Facilities Inventory, page 1 of 340** (ledger): "Chair, swivel, executive (VP of Synergy's, still warm)… Beanbag (unauthorised)." Last column: *Sale Price*. | He's inventoried my chairs! …We have a beanbag? → Gordon isn't keeping the furniture. He's selling it. |
| 3 | The Last Pallet | Docks | Reach the freight scale and find the shipping manifest before the last pallet goes down. | **Shipping Manifest** (ledger): "Destination: THE SHOWROOM. Contents: everything. Signed for by: Facilities." | He's selling my chairs to monsters! → The last pallet went down to the Showroom. The sale opens tomorrow. |
| 4 | Follow the Arrows | Showroom | Follow the arrows through the Showroom's model rooms and find the sale price list. | **Liquidation Sale Price List** (memo): "Executive chair, one owner: 4 gold. Boardroom table, seats 12: 9 gold. Everything must go." | FOUR GOLD? That chair cost me the dungeon! The furniture! Same thing! → One thing isn't on the list: the Big Chair. Gordon is sitting in it, in the self-serve warehouse. |
| 5 | Self-Serve | Showroom | Get through the self-serve warehouse to Gordon and take back the Big Chair. | **Gordon's Receipt** (ledger): "Sold: everything. Buyer: Facilities. Price: 1 gold." He sold it all to himself. | One gold?! That's a great deal. Take it off him anyway. (boss) |

**Sample exchange, floor 1 (`dialogue`)**
- Chad: Great news, champ! Velocorp owns every chair in this dungeon! Bad news: somebody packed them into crates and sent them down the freight lift.
- Temp #212: Hi! I'm a temp. Lifetime contract. I've been standing on this dock since 2019. The crates went that way.
- Chad: A temp! Velocorp's temp! Champ, follow the crates. Temp, follow the champ.
- The System AI: Note: the freight lift is rated for furniture. It is not rated for him.

**`finale_dialogue`**
- Chad: The chairs are BACK! Every chair in this dungeon is Velocorp's again! Everybody, be seated!
- Gordon from Facilities: You can't sit in those. They haven't been signed back in.
- The System AI: The chairs have been recovered. The 400 temps will carry them back upstairs. Their contracts are lifetime. They have time.
- Temp #212: Where do you want the beanbag?

**Why it fits.** It's the next chapter of Velocorp's own story (what did "we bought the furniture" really
buy?) without making it about the show again. Chad's whole goal is concrete (get the chairs back), the
villain wants something understandable (the inventory he's tended for thirty years, and the money), and
the route explains itself: follow the crates down. The satire is asset-stripping and corporate
liquidation, not workers: the temps are the system's victims and Temp #212 is on your side.

---

## 2. Gravemark Season 2: "The Reading of the Will"

**Logline.** Lady Hollowmere is dead at last. Her will is worse.

**Format.** A gothic country-house murder mystery: the will reading, the storm, the relatives
vanishing one by one. Played straight, by candlelight.

**Where Season 1 left off.** The contestant refused the deed and laid Lady Hollowmere to rest by force,
which by the old clause should have ended the curse with her; Edmund, the heir who hid for twenty years
as the house's intern and winder of the Curator, walked out of the gate a free man; the gravy boat
remains unwashed.

**Premise.** Lady Hollowmere was laid to rest without an heir, and she didn't stay there: her ghost
haunts the estate, furious about being dead (the curse, it turns out, was never in the signature). Her
will leaves the house, its debts and the curse to whichever relative is holding the
family gravy boat at dawn, so the relatives have gathered for the reading at midnight, and they are
vanishing one by one. The will names you executor, as "the only person who has ever refused to sign
anything", so it's your job to get through the night, find out who is taking the relatives, and see the
will carried out.

**Cast**
| Name | `role` | `line` | Portrait |
|---|---|---|---|
| Viktor Gravemark | Gravemark's Showrunner | Narrates by candlelight. Finds a will reading as moving as a funeral, and a funeral as moving as a gravy boat. | `auteur` (existing) |
| Lady Hollowmere | The Late Matriarch | Dead at last, and furious about it. Haunts her own will. Means to make sure the house goes to nobody she likes, which is everybody. | `lady_hollowmere` sprite with a ghost tint (new variant) |
| Mr. Thrushwood | The Family Solicitor | Has handled Hollowmere affairs for forty years and billed for every minute. Reads the will at midnight. Charges extra for screaming. | new look `solicitor`: black coat, pince-nez, pocket watch |
| Cousin Percival | The Heir Apparent | A distant cousin who wants the house so he can knock it down and build flats. Brought a surveyor. The surveyor is missing. | new look `cousin`: tweed, hunting cap, measuring tape |
| Edmund Hollowmere | The Heir Who Walked Out | Lady Hollowmere's son, who hid as the house's intern for twenty years and left a free man. Back for the reading because the solicitor billed him for the invitation. Still clocks in out of habit. Knows where everything is kept, including the gravy boat. | `missing_poster` (existing) |
| You | The Executor | Named in the will for never signing anything. Must see it carried out by dawn. Still shouldn't sign anything. | `contestant` |

**Sets** (6 floors: 2 + 2 + 2). The route goes **in and down**: across the grounds at nightfall, into the
house for the reading, then below stairs to the kitchens, where the gravy boat always ends up.
- **The Grounds** (new; floors 1-2). The Hollowmere estate at night, genuinely open ground rather than
  a walled maze: forty acres of lawn running past the screen edge, a black lake, the gravel drive, the
  woods' edge, a ruined chapel, the lit house a long walk off, garden lamps and statues. Lady
  Hollowmere's small knot garden of clipped yew sits in the open by the lake, her empty grave at its
  centre. The new `wilds` layout (see [CAMPAIGN.md](CAMPAIGN.md) §4: tree lines and water as edges,
  trees and statues as cover, long grass as soft cover); deep green, wet slate, lantern amber;
  Gravemark darkness with a lantern `lamp_style`. Elevation 0. *Story:* the gates lock behind the
  executor at nightfall and the house is across the grounds; her grave is on the way. *Genre:* open
  ground at night is its own dread: you can see a long way, and so can everything in the dark.
- **Hollowmere Manor** (existing; floors 3-4). The house again, now with dust sheets, twelve places laid
  for dinner and relatives in every room. Reusing the set suits the story: the reading happens where
  Season 1 began. The house's own things wake up for the reading: an **Animated Armour** (grunt, slam,
  construct) from the hall and a **Dust-Sheet Phantom** (spitter, fan, undead) in the shrouded rooms join
  the Season 1 roster and its Pipe Rats.
- **The Kitchens** (new; floors 5-6). The old kitchens and sculleries beneath the house: black-and-white
  tile, copper pans, the cold range, the dumbwaiter shaft and the great stone sink, ankle-deep in
  two-hundred-year-old dishwater. `dungeon` layout; greasy brown, copper, tallow-candle yellow.
  Elevation -1. *Story:* every missing relative was last seen holding the gravy boat, and the gravy boat
  always goes below stairs. *Genre:* the darkest, wettest set: things move in the water.

**Enemies**
| Set | Enemy | Kind | Attack (`attack_style`) | Creature | What it is |
|---|---|---|---|---|---|
| Grounds | **Topiary Hound** | grunt | lunge | construct | A yew hedge clipped into a hound; rustles before it lunges. *Optional new code:* freezes while lit, like a statue game |
| Grounds | **Lake Toad** | grunt | pounce | flesh | Waist-high, from the black lake; you hear it gulp before it jumps |
| Grounds | **The Scarecrow** | spitter | lob | construct | Throws rotten windfall apples from the orchard; the windup creaks |
| Grounds | **Marsh Wisp** | spitter | bolt | undead | A cold light over the lake that leads walkers into the water and throws a bolt of it when they won't come. On a dark set you see it before anything else |
| Grounds | **The Groundskeeper** | supervisor | cleave | undead | Unpaid since 1806 and still trimming; shears, and a pack of hounds he clipped himself |
| Grounds | **The Chapel Bell** | hr_rep | generator, burst | construct | In the ruined chapel: its toll sends out a ring of slow notes, and the dead it calls get up as Bone Hounds |
| Kitchens | **Giant Cockroach** | grunt | double | flesh | Two hundred years of crumbs made them this size |
| Kitchens | **Sink Lamprey** | grunt | lunge | flesh | Lives in the great stone sink's dishwater and lunges out of it |
| Kitchens | **Copper-Pan Poltergeist** | spitter | fan | undead | Throws three saucepans at once, telegraphed by the rattle |
| Kitchens | **Range Salamander** | spitter | puddle | flesh | Moved into the cold range when the fire went out, and has kept it warm since; spits burning grease |
| Kitchens | **The Ogre Cook** | supervisor | cleave | flesh | The house's last cook, who was an ogre; nobody in the family ever mentioned it. Cleaver, apron, standards |
| Kitchens | **The Dumbwaiter** | hr_rep | generator, lob | construct | Sends up the cellar's dead one tray at a time |
| Kitchens | **THE GRAVY** | boss | slam, barrage | ooze | Two hundred and twenty years of unwashed gravy, risen out of the great sink, wearing Cousin Percival's hat. Telegraphed slaps and pools; splits off gravy blobs (its summoned grunts); the missing relatives are stuck inside it |

**Chapters**
| # | Title | `set` | `objective` | Prop (`kind`): text gist | Beat (`found` → `cliffhanger`) |
|---|---|---|---|---|---|
| 1 | The Gates | Grounds | Cross the estate grounds from the locked gates toward the house, and find the solicitor's summons. | **Summons to the Reading of the Will** (letter), Thrushwood: "You are named executor. Attendance compulsory. Billing commences at the gate." | Executor. She chose the one person who never signed. That isn't trust; it's revenge. → The grounds have a groundskeeper. He hasn't been paid since 1806, and he still trims the hedges. Into shapes. |
| 2 | The Empty Grave | Grounds | Find the knot garden by the lake and Lady Hollowmere's grave at its centre. | **A Note Pinned to the Headstone** (letter): "Back in five minutes. — E.H." | The grave is empty. Of course it is; she was never going to stay in it. → The lights are on in the house, and someone is laying twelve places for dinner. |
| 3 | The Reading | Manor | Join the relatives in the manor's dining room and find the will before midnight. | **The Last Will and Testament of Elspeth Hollowmere** (deed): "To whoever holds the gravy boat at dawn: the house, its debts, its ghosts and my curse. I hope it hurts." | Twelve relatives, one gravy boat. Somebody has just picked it up. → The candles went out at midnight. When they came back, Percival's surveyor was gone. So was the gravy boat. |
| 4 | Eleven Relatives | Manor | Search the upstairs rooms for the missing relatives and find the solicitor's bill. | **Thrushwood & Thrushwood: Invoice** (ledger): "Reading of will: 1 hour. Disappearances, attendance at (x4): 4 hours. Screaming, listening to: ½ hour." | He's billing for each disappearance. He doesn't care who's taking them; he's just pleased. → Edmund has clocked in. Every missing relative, he says, was holding the gravy boat, and it always goes below stairs. |
| 5 | Below Stairs | Kitchens | Go down to the old kitchens and find the scullery's instructions for the gravy boat. | **Scullery Instructions, 1806** (memo): "Do NOT wash the gravy boat. Do not look at it. If it moves it is not hungry, only restless. Top it up on Sundays." | It isn't the gravy boat. It's the gravy. → Something in the great sink is breathing, and it's wearing Cousin Percival's hat. |
| 6 | The Washing Up | Kitchens | Reach the great sink, free the missing relatives and wash the gravy boat before dawn. | **The Scullery Maid's Resignation, 1806** (letter): "I will not wash it. Nobody can wash it. It would not let me." | Everyone who claimed the house went into the gravy. Do the washing up, and do it properly. (boss) |

**Sample exchange, floor 1 (`dialogue`)**
- Viktor Gravemark: Night on the estate. The gates locked behind us. The house is lit, a long walk off. Walk softly.
- Mr. Thrushwood: Executor! Splendid. The reading is at midnight, in the house. I bill from the gate, so do hurry.
- Lady Hollowmere: I am DEAD, and still nobody wipes their feet. Get off my gravel.
- The System AI: Forty acres of lawn, one lake, one grave. Only one of those is empty.

**`finale_dialogue`**
- Viktor Gravemark: Dawn. The gravy boat is clean, the relatives are sticky but alive, and the curse has gone down the drain.
- Lady Hollowmere: Washed. By a stranger. By HAND. …Very well. I shall rest. Do not touch my silver.
- Edmund Hollowmere: That's me off the clock, then. Properly, this time.
- The System AI: The house now belongs to the holder of the gravy boat. Its debts fall due at nine. Congratulations, executor.

**Why it fits.** It picks up every Season 1 thread: she was laid to rest without a signature, so there's
a will; Edmund walked out free, so he comes back for the reading and still clocks in; the gravy boat
nobody washed turns out to hold the curse, which is why laying her to rest didn't end it.
The format is a straight country-house mystery with three plausible suspects (the solicitor bills by
the hour, the cousin wants fewer claimants, the ghost wants spite), and the answer is silly but fair:
the gravy. The sets walk the estate in the order the night happens: grounds, house, kitchens.

---

## 3. The third show-runner: The Bureau of Spectacle

FAMEWORK is dropped: a network that buys everything was a show about TV, and GAME_DESIGN §3 already
plans the **Bureau of Spectacle** for the bureaucracy satire. The Bureau's target is **public-access
and government TV**: forms, hearings and procedural "content". Its rule is contracts: floors come
with side objectives that pay big ("fill out Form 7B: kill 20 goblins without healing").

**Show-runner: Assistant Commissioner Prudence Vellum.** The Bureau's host, and Chad's opposite: she
reads everything aloud, including the small print, says "for the record", and is quietly thrilled by any
irregularity. She narrates the procedural; she isn't part of the case.

**Feel (org fields).** Mid-speed floors, mid loot, slightly higher shop prices. The quest is **Form 7B**:
each floor gives a checklist of 2-3 contract objectives (the existing show-quest pipeline:
`ShowObjectives`), paid in gold and Residuals when you reach the stairs. No darkness, few elites; the
twist is that hazards matter (see the Condemned Wing).

### Season 1: "The Annual Inspection"

**Logline.** The dungeon's safety inspector went in last week. His paperwork stopped.

**Format.** A procedural: a missing-inspector case told through the paper trail he left.

**Premise.** Every year the Office of Dungeon Safety's Senior Inspector, Harold Bligh, walks the dungeon
with Form 7B and signs each floor off. In thirty-one years he has never missed a filing, but last week
his forms stopped arriving halfway through the Archive, the dungeon's records vault. The Office has
deputised you as Acting Inspector: finish his inspection, follow his paperwork and find out what he
found.

**Cast**
| Name | `role` | `line` | Portrait |
|---|---|---|---|
| Prudence Vellum | The Bureau's Assistant Commissioner | Reads every form aloud, small print included. Has never been excited by anything except an irregularity, and this case is full of them. | new look `commissioner`: grey suit, lanyard, half-moon glasses, a stamp in each hand |
| Harold Bligh | The Missing Inspector | Senior Inspector, Office of Dungeon Safety. Thirty-one years, never missed a filing. Last seen going into the Archive with a clipboard and a packed lunch. | new look `inspector`: hard hat, hi-vis tabard, clipboard |
| The Clerk of Records | Keeper of the Archive | Has kept the dungeon's records for three hundred years. Has never lost a form and never let a floor fail inspection. The two are related. | new sprite `clerk_of_records` (the boss): ink-stained, sleeve garters, a stamp the size of a door |
| The System AI | Runs the dungeon | Has passed every safety inspection for three centuries and is offended by the suggestion that this means anything. | `system_ai` |
| You | Acting Inspector | Deputised this morning. Issued Harold's spare clipboard and the authority to fail things. | `contestant` |

**Sets** (5 floors: 3 + 2). The route goes **down** through the stacks to the Clerk's desk, then through
the door behind it.
- **The Archive** (new; floors 1-3). The records vault: filing-cabinet walls, card-index corridors,
  paper drifts for pits, green-shaded reading lamps. `dungeon` layout; oak brown, ledger green, brass.
  Elevation -1. *Story:* Harold's trail of forms runs through it, down to the Clerk's desk.
- **The Condemned Wing** (new; floors 4-5). A floor started in 1712 and never signed off, which appears on
  no map: scaffolding, caution tape, half-built walls, open foundations. Every hazard the Clerk ever
  filed under "Pending" is physically here. `open_plan` (half-built partitions); raw plaster,
  hazard yellow, work-lamp white. Elevation -2. *Story:* Harold has been filed here. *Feel:* hazard
  zones (live wiring, falling scaffold, wet floors) telegraphed like enemy attacks (rule 9), reusing the
  `FallingRig` / `SkillZone` pieces.

**Enemies**
| Set | Enemy | Kind | Attack (`attack_style`) | Creature | What it is |
|---|---|---|---|---|---|
| Archive | **Silverfish Swarm** | grunt | double | flesh | They eat paper, and the Archive is all paper. Dog-sized |
| Archive | **Paper Golem** | grunt | slam | construct | Folded out of three centuries of forms nobody read |
| Archive | **Bookend Gargoyle** | grunt | pounce | construct | Perches on top of the stacks and drops on whoever is reading |
| Archive | **Inkblot Ooze** | spitter | puddle | ooze | A spilled inkwell that never dried; leaves pools of ink. *Small new code:* the pool slows you (the Rack Spider's hook) |
| Archive | **The Red-Tape Mummy** | supervisor | cleave | undead | A clerk filed in 1790 and wrapped in red tape ever since; the silverfish follow it |
| Archive | **The Shredder** | hr_rep | generator, burst | construct | Turns the fallen into paper-cut swarms and sprays confetti in a ring |
| Condemned | **Wet Floor Sign** | grunt | lunge | construct | The yellow sign, walking. It skids at you. It was right about the floor |
| Condemned | **Cement Golem** | grunt | slam | construct | Poured in 1712 and never set |
| Condemned | **Dust Devil** | grunt | spin | construct | Three hundred years of plaster dust in a whirlwind |
| Condemned | **Loose Nail Gun** | spitter | fan | construct | Pending since 1712 and fully loaded |
| Condemned | **Live-Wire Serpent** | spitter | bolt | construct | A coil of live cable that rears and arcs a spark down a telegraphed line |
| Condemned | **The 1712 Foreman** | supervisor | double | undead | The ghost of the original foreman: "two more weeks", for three hundred years |
| Condemned | **The Scaffold** | hr_rep | generator, lob | construct | Drops pending hazards into the room (summons Wet Floor Signs) |
| Condemned | **THE CLERK OF RECORDS** | boss | slam, line | undead | Swings the Great Stamp: telegraphed circular slams that leave APPROVED marks on the floor (slowing zones); summons Paper Golems from the files |

**Chapters**
| # | Title | `set` | `objective` | Prop (`kind`): text gist | Beat (`found` → `cliffhanger`) |
|---|---|---|---|---|---|
| 1 | Form 7B | Archive | Enter the Archive with Harold's spare clipboard and find his last filed report. | **Form 7B: Floor B-1** (report), H. Bligh: every box ticked. "Fire exits: present. Fire: also present. PASS." | For the record: he passed a floor that was on fire. → His next form was filed too, but not by Harold. The handwriting is three hundred years old. |
| 2 | Pre-Approved | Archive | Search the Archive stacks for the forms filed after Harold's. | **Form 7B, next year** (report): already stamped PASSED, for floors nobody has inspected. So is the year after. So is 2340. | Every inspection is passed before anyone looks. → Every form is signed by the Clerk of Records. Harold's last note: "Going to ask the Clerk." |
| 3 | The Clerk's Desk | Archive | Reach the Clerk of Records' desk at the bottom of the Archive and find Harold's file. | **Personnel File: H. Bligh** (report): "Status: PENDING. Filed: Condemned Wing, Shelf 9." | Harold Bligh has been filed under Pending. → No map shows a Condemned Wing. There's a door behind the Clerk's desk anyway. |
| 4 | Not On Any Map | Condemned | Go through the door behind the Clerk's desk and find the wing's building permit. | **Building Permit, 1712** (deed): "Status: Pending." | Started in 1712, never signed off, and every hazard the Clerk ever shelved is in here. → Harold is on Shelf 9, at the far end. The Clerk has gone to file him permanently. |
| 5 | Shelf 9 | Condemned | Cross the Condemned Wing to Shelf 9, free Harold and fail the Clerk of Records. | **Harold's Clipboard** (report): "Form 7B, Condemned Wing: FAIL (every box). Countersign here: ____" | He finished the inspection. It only needs a countersignature: yours. (boss) |

**Sample exchange, floor 1 (`dialogue`)**
- Prudence Vellum: For the record: Acting Inspector, you are deputised, insured and liable. Harold's forms stopped on this level. Please initial here.
- The System AI: Inspector Bligh is not missing. He is late. I have filed a lateness report.
- Prudence Vellum: A lateness report. On Harold. In thirty-one years he has never been late. I have goosebumps.

**`found_dialogue`, floor 1**
- Prudence Vellum: His last report. "Fire exits: present. Fire: also present. PASS." He passed a burning floor.
- The System AI: The fire was within tolerance. I set the tolerance.

**`finale_dialogue`**
- Prudence Vellum: For the record: the Clerk of Records has been closed, and the Condemned Wing has failed inspection, three hundred years late.
- Harold Bligh: Did you countersign? In ink? Good. I'd like to go home now. My lunch has gone off.
- The System AI: The dungeon has failed its safety inspection. It will remain open. Only the paperwork has changed, which is the only thing that ever does.

**Why it fits.** It is a straight procedural with a missing person, a paper trail and a twist (the
inspections were passed in advance), and it satirises a system (rubber-stamp bureaucracy), not people.
The Bureau's contracts rule rides on Form 7B, so the mechanic and the story are the same object.
Nobody buys anything, and nothing is about television.

---

## Visual concepts

Everything is in [docs/art/20261209_seasoncontent/](art/20261209_seasoncontent/README.md), rendered by
`py art\season_content_visuals.py`: a painted in-game mockup of every set (the four Season 1 sets, the six
new ones and the open outdoor sets), enemy rosters per show, a storyboard per season (cast portraits and a
panel per floor) plus the campaign's *Last Call*, an overview contact sheet, and the posters and arc strips
from [art/season_content_boards.py](../art/season_content_boards.py). Start with
[overview.png](art/20261209_seasoncontent/overview.png).

| Show | Poster | Season arcs |
|---|---|---|
| Velocorp Productions (action) | [velocorp_poster.png](art/20261209_seasoncontent/velocorp_poster.png) | [velocorp_arcs.png](art/20261209_seasoncontent/velocorp_arcs.png) |
| Gravemark Pictures (horror) | [gravemark_poster.png](art/20261209_seasoncontent/gravemark_poster.png) | [gravemark_arcs.png](art/20261209_seasoncontent/gravemark_arcs.png) |
| The Bureau of Spectacle (procedural) | [bureau_poster.png](art/20261209_seasoncontent/bureau_poster.png) | [bureau_arcs.png](art/20261209_seasoncontent/bureau_arcs.png) |

| Piece | File |
|---|---|
| New enemy rosters (all three shows) | [art/season2/enemy_concepts.png](art/season2/enemy_concepts.png) |
| Loading Docks board and mockup (still current) | [loading_docks_board.png](art/season2/loading_docks_board.png), [loading_docks_mockup.png](art/season2/loading_docks_mockup.png) |

| Every season at a glance | [overview.png](art/20261209_seasoncontent/overview.png) |
| The six new sets / the open outdoor sets | [sets_overview.png](art/20261209_seasoncontent/sets_overview.png), [outdoor_sets.png](art/20261209_seasoncontent/outdoor_sets.png) |
| Storyboards | [story_velocorp_s2.png](art/20261209_seasoncontent/story_velocorp_s2.png), [story_gravemark_s2.png](art/20261209_seasoncontent/story_gravemark_s2.png), [story_bureau_s1.png](art/20261209_seasoncontent/story_bureau_s1.png), [story_campaign_last_call.png](art/20261209_seasoncontent/story_campaign_last_call.png) |
| Enemy rosters | [enemies_velocorp.png](art/20261209_seasoncontent/enemies_velocorp.png), [enemies_gravemark.png](art/20261209_seasoncontent/enemies_gravemark.png), [enemies_bureau.png](art/20261209_seasoncontent/enemies_bureau.png), [enemies_campaign.png](art/20261209_seasoncontent/enemies_campaign.png) |

Tile boards for the Showroom, Grounds, Kitchens, Archive and Condemned Wing come when each biome is
built (the `concept_season2.py` painters).

## Open questions for Matt
1. **Two new sets per season, or one?** The concepts give Velocorp S2 two new sets (Docks, Showroom) and
   Gravemark S2 two (Grounds, Kitchens) plus the returning Manor. If scope is tight, build one first
   (Docks; Grounds, which needs the `wilds` layout) and borrow an existing set for the rest.
2. **The Bureau or Hungering Deep?** The Bureau reuses the contracts idea; Hungering Deep (a nature
   documentary narrator whispering about you as wildlife) would be the other straight-format choice.
3. **The Topiary Hound "freezes while lit"** would be the first enemy that reads the LightMap. Worth the
   new code, or a plain grunt?
4. Season gating stays as is: Season 2 opens after one win on that show.

---

## Implementation plan (once signed off)

Build one season at a time, smallest piece first (see [MODEL_GUIDE.md](MODEL_GUIDE.md)).

1. **Story data.** Append season 2 to `game/data/stories/velocorp.json` and `gravemark.json` (`biomes`
   lists the season's sets), each chapter with `set`, `objective`, `intro`, `found`, `cliffhanger`,
   `prop`, `dialogue` and `found_dialogue`, plus `host` and `finale_dialogue`. New portrait looks
   (`temp`, `solicitor`, `cousin`, `commissioner`, `inspector`) go in `StoryBook.PORTRAIT_LOOKS` and
   `CastPortrait`; ghost tints are a `CastPortrait` option. `test_story.gd` validates it.
2. **Biomes.** `loading_docks.tres`, `showroom.tres`, `grounds.tres` (`wilds` layout), `kitchens.tres` (and for the
   Bureau `archive.tres`, `condemned_wing.tres`), each with prefabs, enemies (incl. a `grunt`), packs,
   a boss, palette, layout style, elevation and System AI `blurb`. Tile art in `art/biome_art.py`.
3. **Enemies.** One `.tres` per enemy above, costumes in `art/enemy_art.py`. New code only where a row
   says so: a slowing pool for `puddle` shots (Rack Spider, Inkblot Ooze) and the optional
   freeze-when-lit. Beasts, insects, oozes and wisps mostly belong in the existing `wildlife` bestiary
   family; animated objects and golems may need a new one (e.g. `fixtures`) in
   `EnemyDefinition.FAMILIES`.

### Backlog: the Season 1 sets already built
The same rules applied to the four built sets. Their rosters are mostly people (the Velocorp S1 office
satire and the Hollowmere household), which suited the first seasons but plays samey. Add, don't replace:
| Set | Add | Kind / attack | Why it lives there |
|---|---|---|---|
| Sewers | (done in the Steam Deck pass) Pipe Rat, Fatberg, Drain Unblocker | pounce, burst, spin | Rats and fatbergs are what sewers have |
| Sewers | **Sewer Gator** | grunt, lunge | The legend is true; the System AI has its pay stub |
| Cubicle Farm | **Copier Mimic**, **Toner Ooze**, **Cable Serpent** | grunt pounce, spitter puddle, spitter bolt | Office equipment with opinions, under the desks and in the ceiling tiles |
| Hollowmere Manor | **Animated Armour**, **Dust-Sheet Phantom** | grunt slam, spitter fan | A haunted house's furniture (see Season 2) |
| The Ossuary | **Crypt Bats**, **Bone Golem** | grunt double, grunt slam | Bats roost in crypts; the bones are right there
4. **The Bureau.** `game/data/orgs/bureau.tres`, `game/data/barks/bureau.json` (Vellum's voice),
   `game/data/stories/bureau.json`, the Form 7B contract quest through `ShowObjectives`, a smoke suite
   in `tools/dev.gd`.
