# Concepts: base classes and subclass promotions

Status: **concepts** (2026-12-09). Nothing here is in the game yet. Follows
[CONCEPTS.md](CONCEPTS.md) (the Season 2 content run); this is the class-side of the same pass.

## The ask

Start a run with a **base class**; earn a **subclass promotion** later in the dungeon. Subclasses are
all *earned upgrades* — never picked off the shelf. The base kit (basic weapon attack, dodge,
starting skill and the first tree tier) is the floor; the subclass adds higher-order skills, bonuses
**and downsides** (the promo paperwork is binding).

## How it would work

1. **Casting Call** picks a base class exactly as today (order-sorted, role_text, accent).
2. **Promotion**: on a cleared floor past the mid-point of the season (the strike timer, the boss
   floor's lead-in, or a promo prop on a special floor), the show offers a promotion — a
   `CardPicker` in the Broadcast style: three subclass cards, one of them the class's own signature
   line, plus a "stay base" row. The promo is permanent and save-safe (it is just a class swap plus
   a `promoted_from` field on the build).
3. **What a subclass is, in data**: a `ClassDefinition` with `promotes_from = &"base_id"`,
   `selectable = false` (it never appears at the Casting Call), an accent that tints the base's, and
   its own kit fields. The subclass's `skill_pool` may *extend* the base pool; `starting_skill`
   upgrades are granted on promo; attribute growth shifts toward the subclass's fantasy; `modifiers`
   carry the bonus **and** the downside ("mana_regen +0.5, max_health -10%").
4. **Validator**: a subclass must name a real base; its weapon families must be a superset of the
   base's (a promotion never takes weapons away); total growth stays 0.3..2; its signature attacks
   must use its families. `test_data_validation` grows a case per subclass.
5. **UI**: the Casting Call shows base classes; after a promo the Character sheet's class row shows
   the promotion line ("Pyromancer, promoted from Mage"); the skill tree grows the subclass branch
   under the base's row (the `SkillTree.layout` already groups by class — a subclass groups under
   its base, indented).
6. **Retirement**: the retiree's stars count the promo (a promoted retiree is 1 star richer); the
   Guild Hall they open is the subclass's.

## The bases: three existing, three new

Existing bases stay: **Fighter**, **Hunter**, and **Pyromancer**, which is re-concepted as the
**Mage** base (its fire kit becomes the Pyromancer subclass — see the open questions below about
saving). New bases: **Bard**, **Rogue**, **Monk**. Attribute totals per level stay in the 0.3..2
band the validator enforces; the numbers are starting points for `dev.gd -- balance`.

| Base | Role | Weapon family | Starting skill | Dodge | Attributes (bonus / growth) | Signature line |
|---|---|---|---|---|---|---|
| **Mage** *(Pyromancer re-concepted as the base)* | Ranged caster, mana | staff | fire_bolt | blink | intellect 4 / 0.35 | Fire Bolt |
| **Bard** *(new)* | Support, crowd, hype | lute (blunt) | war_cry | tumble | charisma 4 / 0.35 | Power Chord |
| **Rogue** *(new)* | Stealth, crits, mobility | dagger (blade) | throw_rock | dodge_roll | agility 4 / 0.35 | Sickening Steel |
| **Monk** *(new)* | Unarmed brawler, status | fists (blunt) | bludgeon | shoulder_check | might 2 / 0.3, vitality 2 / 0.3 | Open Hand |
| Fighter, Hunter *(unchanged)* | | | | | | |

Parked (on the books, not in the three): **Paladin** (frontline auras; overlaps Fighter+Mage and
would want a sixth Casting Call slot at M8), **Warlock** (mana-for-health; wants a life-tax stat).

## Subclasses (3 per base, all earned)

### Mage base (`mage`, ex-Pyromancer)
| Subclass | Fantasy | New skills (pool) | Bonus | Downside |
|---|---|---|---|---|
| **Pyromancer** | burn everything | fire_wall rank-up branch, *Ignite* (zone on burning targets) | mana_regen +0.25 | max_health -10% ("fireproof except you") |
| **Geomancer** | control the floor | *Stone Spikes* (trap line), * quake* (root nova) | armor +4, slow immune | move_speed -8% ("rooted academics") |
| **Necromancer** | corpses are resources | *raise_ghoul* (ally from corpses), *cost_of_death* (mana leech) | mana pool +20, kills refund mana | allies cap -1, charisma growth 0 ("the dead don't talk") |

### Fighter base
| Subclass | Fantasy | New skills | Bonus | Downside |
|---|---|---|---|---|
| **Berserker** | hurt you, hurt me | *bloodletting* (damage aura), *last_stand* (below 30% HP: +50% damage) | damage +15%, lifesteal on kills | healing received -50%, armor -2 |
| **Gladiator** | the crowd loves it | *spotlight* (taunt + hype bonus on kill), *finale* (finisher upgrade) | hype gain +25%, finisher damage +25% | shop prices +10% ("the crowd expects gifts") |
| **Duelist** | one blade, one chance | *riposte* (parry window after dodge), *nimble_step* (dash-strike) | crit chance +10%, attack speed +15% | max_health -15% ("glass cannon paperwork") |

### Hunter base
| Subclass | Fantasy | New skills | Bonus | Downside |
|---|---|---|---|---|
| **Sniper** | one shot, one roar | *headshot* (charge-shot pierce branch), *mark* (execute below 20%) | charge damage +40%, vision radius +20% | move_speed -5%, no ammo drops ("self-reliance") |
| **Beastmaster** | the Trash Panda, promoted | *panda_army* (summon a second ally), *handle_in* (ally taunt) | ally damage +30%, ally leash +50% | own damage -10% ("you stopped aiming") |
| **Poaker** *(name TBD — venom theme)* | status everything | *venom_vials* (lob), *toxic_quiver* (ammo status) | poison/burn duration +50%, slow immunity | shop ammo prices +15% |

### Bard base
| Subclass | Fantasy | New skills | Bonus | Downside |
|---|---|---|---|---|
| **Warcaller** | hype as a weapon | *battle_hymn* (party damage aura zone), *encore* (cooldown reset on finisher) | party damage +10%, cooldowns -10% | self damage -10% |
| **Dissident** | the banned song | *dissonance* (fear nova), *blackout* (silence zone: enemies can't bark/summon) | fear application +50%, unseen_bonus +10% | hype gain -25% ("the network doesn't air dissent") |
| **Lorekeeper** | knowledge is loot | *field_notes* (reveals a room on the minimap), *identify* (see affixes before buying) | loot quality +10%, shop knowledge (rarity reveal) | charisma growth 0 after promo (the books close) |

### Rogue base
| Subclass | Fantasy | New skills | Bonus | Downside |
|---|---|---|---|---|
| **Shadow** | unseen bonus, personified | *shadow_step* (blink-dodge with ambush bonus), *vanish* (drop aggro) | ambush damage +50%, stealth duration +50% | light sensitivity: -20% vision in the dark ("the office is lit, you're not") |
| **Cutpurse** | gold is the real loot | *pickpocket* (gold on hit), *midas_touch* (gold burst nova) | gold_find +30% | XP gain -15% ("you were never here") |
| ** Acrobat** *(name TBD)* | movement as a build | *wall_run*, *roll_through* (pass through enemies) | move_speed +15%, dodge cooldown -30% | armor -3 ("cloth armour is a statement") |

## Visual concepts

A concept board per base class (accent ramp, kit row, promotion-flow diagram, three subclass cards
with bonus/downside), rendered by [art/concept_classes.py](../art/concept_classes.py)
(`py art\concept_classes.py`) into `docs/art/classes/`. Where an enemy costume already fits the
fantasy the board reuses it recoloured (Berserker off the Middle Manager rig, Gladiator off the
Period Footman, Duelist off the Seasonal Temp, etc.); the rest are flat tint blocks until the
implementation pass paints real costumes.

![Overview](art/classes/overview.png)

| Base | Board |
|---|---|
| Mage | [mage_board.png](art/classes/mage_board.png) |
| Fighter | [fighter_board.png](art/classes/fighter_board.png) |
| Hunter | [hunter_board.png](art/classes/hunter_board.png) |
| Bard | [bard_board.png](art/classes/bard_board.png) |
| Rogue | [rogue_board.png](art/classes/rogue_board.png) |
| Monk | [monk_board.png](art/classes/monk_board.png) |

## Open questions for Matt

1. **Promotion trigger**: floor-count (e.g. floor 3 of 5), a promo prop on special floors, or
   show-runner-gated (Gravemark promotes on style, Velocorp on KPIs)? Concept assumes floor 3.
2. **Can a player refuse?** Concept says yes (stay base); the downside cards make refusing a real choice.
3. **Co-op**: each player promotes independently (already co-op-ready: the build is per-player).
4. **Mage rename**: Pyromancer becomes the Mage base with Pyromancer as its fire subclass — confirm
   the rename doesn't confuse existing saves (the class id would change; saves store the id).