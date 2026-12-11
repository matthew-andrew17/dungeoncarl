# Item content plan

Playtest 3 asked for "an item content plan, with visuals". This page covers what is built, where the item
roster grows next, how the items should look, and the order to build it in. It extends
[GAME_DESIGN.md](GAME_DESIGN.md) §4 (loot) and follows the voice rules in [STORY_GUIDE.md](STORY_GUIDE.md):
the **System AI** names and describes items. Show-runner flavour is only for sponsor and Celebrity items.

![Concept sheet: new weapon families, the rarity ladder, a Celebrity unique and a story set](art/item_plan/item_plan_mockup.png)

## 1. As built (2026-12-10)

![The inventory as built: paper doll, bag, rarity colours](art/item_plan/inventory_as_built.png)

| Part | Today |
|---|---|
| Slots | 7: weapon, head, body, hands, feet, ring, amulet (`Item.SLOTS`) |
| Bases | 29 `ItemBaseDefinition`s: 10 weapons (sword, blunt, staff, bow), 15 armour pieces (4 slots), 4 jewellery |
| Affixes | 19 prefixes/suffixes with tiers (`AffixDefinition`), including the three resistances: *Flame-Retardant*, *of Hazmat*, *of Grounding* |
| Rarity | Common / Uncommon / Rare / Epic / Legendary with 0 / 1 / 2 / 3 / 5 affixes. Depth shifts the weights; Epic is unlocked fully at depth 4 and Legendary at depth 6 (`LootRoller`) |
| Smart loot | 40% of rolls lean toward the class's weapon families and toward bases whose `class_affinity` matches |
| Sources | enemy drops, loot boxes (tiered, ShowTracker rewards), vaults behind cracked walls, the Green Room's seeded gear stock |
| Looks | the weapon in hand, the inventory icon and the paper doll all come from `WeaponArt`; armour is tinted onto the contestant rig; card emblems come from `CardArt` |

**Gaps playtesters hit:** too few drops in a long season (Hollowmere is now fixed); every Legendary feels
like a bigger Rare; no item changes *how* you play; armour has no identity beyond numbers; the four
planned base classes (Mage, Bard, Rogue, Monk; see [CLASS_CONCEPTS.md](CLASS_CONCEPTS.md)) have no weapons.

## 2. Goals

1. **Every season finds a build-changer.** At least one item per run should change what you do, not just how
   hard you hit: a Celebrity unique, a set bonus or a signature proc.
2. **Items tell the story.** Each set (biome) has gear that belongs there: Sewers hazmat, Manor heirlooms,
   Crypt grave goods. Story sets can drop set items.
3. **Readable at a glance.** Rarity colour, silhouette and paper-doll look should tell you what an item is
   before you open the tooltip.
4. **Fun and accessible, not easy.** Power growth stays within the BalanceSim bands, and set and unique
   powers are tuned against `dev.gd -- balance`. No item makes a player immune to a mechanic; at most it
   halves it.

## 3. Roster growth

### 3.1 Weapon families (one per new base class)
| Family | Class | Bases (System AI names) | Basic attack |
|---|---|---|---|
| `dagger` (blade) | Rogue | Letter Opener, Box Cutter (d1), Butterfly Knife (d3), Stiletto Heel (d5) | fast `melee_combo`, narrow arc, backstab bonus via class |
| `lute` (blunt) | Bard | Ukulele, Kazoo Lute (d2), Keytar (d4) | short swing that drops a small `hype` note |
| `wand` / `tome` (staff) | Mage | Laser Pointer, Glow Stick (d2), Instruction Manual (tome, d3), Terms of Service (tome, d5) | `projectile`; tomes trade speed for pierce |
| `fists` (blunt) | Monk | Hand Wraps, Boxing Gloves (d2), Brass Knuckles (d4), Foam Finger (d1, joke base) | 3-hit `melee_combo`, tiny arc |

Each new family needs a look in `WeaponArt` (held, icon, paper doll), an entry in
`PlayerCharacter.WEAPON_LOOKS`, plus `SWING_ARCS` and `WEAPON_LENGTHS`.

### 3.2 Armour identity
Armour bases fall into three **weights**, so a slot choice is a real trade-off:

| Weight | Implicit | Cost | Examples (new in *italics*) |
|---|---|---|---|
| Light | +move speed or +dodge cooldown rate | low armour | Socks With Sandals, Sequin Jacket, *Track Suit*, *Running Spikes* |
| Medium | +armour, one resist | none | Hi-Vis Vest, Bike Helmet, *Hazmat Hood*, *Butler's Gloves* |
| Heavy | lots of armour, +stagger resist | −move speed | Hard Hat, Steel Toes, *Riot Shield Vest*, *Suit of Actual Armour* (d5) |

Set-flavoured armour bases come first, one per biome: Sewers *Wader Boots*, Office *Ergonomic Lumbar Belt*,
Manor *Butler's Gloves*, Crypt *Mourning Veil*. They can roll normally anywhere, but drop twice as often on
their own set.

### 3.3 Affixes (19 → ~35)
- **Resist-flavoured trade-offs:** *Asbestos-Lined* (fire resist, −vitality), *Lead-Lined* (arcane resist, −move speed).
- **Mechanic affixes**, rolled only from Rare upward:
  - *of Ricochet*: projectiles bounce once.
  - *of Encores*: finisher refunds hype.
  - *of the Understudy*: 10% chance an ally echoes your skill.
  - *Ambushing*: unseen bonus +.
  - *of Overtime II*: a stacking strike-timer bonus.
- **Class-leaning affixes**, weighted by smart loot:
  - *of Feedback* (Bard).
  - *of the Shadows* (Rogue).
  - *of Pyrotechnics* (Mage).
  - *of the Open Palm* (Monk).

Rules: every stat must satisfy `ModifierText.is_known_stat`, and some code must read each new stat (AGENTS
"New stat"). A mechanic affix is a flag stat read in exactly one place.

## 4. New tiers of item

### 4.1 Celebrity uniques (rarity 5, pink)
These are named items with a **fixed signature power** plus two random affixes. Each one can drop once per
season and is tracked in the Armory once it has been seen. They are the show-runner's props, so the
tooltip line may mention the show. The first wave has about 12:

| Item | Slot | Signature |
|---|---|---|
| The Host's Spare Microphone | weapon (blunt/lute) | every 4th hit screeches: short cone, 0.4 s stun |
| Gravemark's Director's Chair | weapon (blunt) | heavy swing; a kill resets your dodge |
| Velocorp Employee of the Month Plaque | amulet | +damage per floor cleared without a bailout |
| The Heir's Brass Key | ring | secret walls show on the minimap; vaults roll one rarity higher |
| Catering's Cursed Ladle | weapon (staff) | fire bolts leave a soup pool (burn + slow) |
| Wardrobe Department's Last Sequin | body | dodging sheds a decoy that draws aggro for 1.5 s |
| Stunt Double's Kneepads | feet | the first hit each room is ignored |
| The Critic's Monocle | head | ambush hits mark the target: +20% damage from all players |
| Season 1 Finale Confetti Cannon | weapon (bow) | arrows become confetti; kills pop for small AoE |
| Union Rep's Clipboard | amulet | the strike timer pays out gold as well as XP |
| Boom Operator's Pole | weapon (staff) | longest reach in the game; hits behind you |
| Lady Hollowmere's Funeral Gloves | hands | crypt undead take +25% damage; you take +10% from flesh |

The data model is a new `UniqueDefinition` (`data/items/uniques/<id>.tres`) with these fields:
- `base`: an existing base.
- `signature_id`: one code hook per unique, in `ItemPowers`.
- `signature_text`.
- `fixed_mods`.
- `min_depth`.
- `orgs`: optional; a sponsor's items appear only on its show.
- `description`.

`LootRoller.roll` upgrades a Legendary into an available unique at a small chance. Loot box tier 3 has a
higher chance.

### 4.2 Story sets (green set frame)
A set has 3–4 pieces from one biome's base pool. Bonuses are listed at 2 and 4 pieces. The wearer's
paper doll swaps to the set's outfit colours when 2+ pieces are worn.

| Set | Biome | (2) | (4) |
|---|---|---|---|
| Hazmat Suite | Sewers | +20% acid resist; slime pools don't slow | dodge leaves a 2 s acid trail |
| Middle Management | Office | cooldowns −10% | allies (summons) inherit 30% of your crit |
| The Hollowmere Heirlooms | Manor | +1 loot box per floor | ambush hits drop gold |
| Grave Goods | Crypt | +25% arcane resist | killed undead don't rise again; Generators take double damage |

Set pieces drop only on their own biome, at about one piece per floor once the set's first floor is
reached. The data model is `SetDefinition` (`data/items/sets/<id>.tres`: `pieces`, `bonus_2`, `bonus_4`,
`biome`, `text`). `CharacterBuild` counts the pieces worn and applies the bonus modifiers. Mechanic bonuses
use `ItemPowers` like uniques do.

### 4.3 Story items (no slot)
Chapter props can grant a **keepsake**: a passive, season-long trinket shown on the Character sheet. One
example is Edmund's timesheet, which gives +5% XP on Hollowmere floors. Keepsakes go in an optional
chapter `keepsake` field; they are never sold and are lost at season end. Keepsakes make finding the story
prop feel rewarding without adding loot clutter.

## 5. Visuals

Following the playtest decision to **pre-render, not draw on the fly**, item art moves from per-frame code
drawing to sheets, the same way enemies and pools moved:

| Asset | Pipeline | Notes |
|---|---|---|
| Inventory / tooltip icons | new `art/item_art.py` → `game/assets/items/icons.png` + `item_art_meta.gd` (16×16 per base, drawn at 2×) | `WeaponArt` icon code becomes the fallback; the Armory and shop reuse the sheet |
| Held weapons | `WeaponArt.draw_held` stays (it animates with the swing), but new families get baked swing smears in `fx_art.py` | |
| Paper doll / rig armour | armour weight decides the silhouette (light: no change; medium: shoulder pads; heavy: bulkier sprite layer) in `make_slice.py` | each set gets a palette row in `palette_keys` |
| Ground drops | rarity-coloured beam + bob; Celebrity drops add a spotlight cone and a short drum-roll sting | beam brightness respects the darkness of Gravemark sets |
| Uniques | one bespoke 24×24 icon each, framed pink; a 2-frame shimmer | |
| Set frame | green bracket corners in the tooltip, plus a piece checklist (see the concept sheet) | built in `InventoryPanel` with `TermBox` |

Tooltip layout, top to bottom: rarity and slot line → name (Bebas) → base stats → implicit → affixes (rarity
colour) → signature or set block (gold) → description (System AI, grey) → appraisal (quoted, signed). The
concept sheet above shows the target.

## 6. Pacing targets

Per floor, for a solo player with average play:

| Depth | Items seen | Of which Rare+ | Unique chance per season | Set pieces |
|---|---|---|---|---|
| 1–2 | 3–5 | ~1 | — | 0–1 |
| 3–4 | 4–6 | 1–2 | ~35% | ~1 per floor |
| 5–6 | 5–7 | 2–3 | ~60% (cumulative) | ~1 per floor |

The `season` smoke suite should assert a floor on items seen. `dev.gd -- bench` reports items per floor
alongside damage and time.

## 7. Phases

| Phase | Content | Code | Done when |
|---|---|---|---|
| **I1 – Icons and weights** | icon sheet for the 29 bases; armour weights on existing bases; 4 biome armour bases | `art/item_art.py`, `ItemBaseDefinition.weight` + validator | inventory/shop use the sheet; screenshots checked |
| **I2 – Affix pass** | ~16 new affixes, including mechanic and class-leaning ones | flags read in one place each; `ItemPowers` scaffold | `test_data_validation`, balance table within bands |
| **I3 – Celebrity uniques** | first 6 uniques, then the other 6 | `UniqueDefinition`, roller upgrade path, Armory "seen" list, ground spotlight | unit tests for the roll path and each signature hook; a smoke run |
| **I4 – Story sets** | the 4 sets above | `SetDefinition`, piece counting in `CharacterBuild`, tooltip set block, doll palette | tests for counting and bonuses; screenshot of a 2-piece doll |
| **I5 – New families** | dagger, lute, wand/tome, fists bases | `WeaponArt` looks, basic attacks | lands with the matching base class from CLASS_CONCEPTS |
| **I6 – Keepsakes** | one per story season | chapter `keepsake`, Character sheet row | `test_story` validates the field |

Each phase follows AGENTS.md: data first, a validator for every new field, `dev.gd -- ci` green, and
screenshots for visual changes.
