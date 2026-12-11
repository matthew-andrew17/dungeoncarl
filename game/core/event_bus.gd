extends Node
## Global gameplay event hub. Gameplay systems emit; UI, audience, feedback and meta systems listen.
## Keeps gameplay code decoupled from presentation (and later from network replication).

@warning_ignore_start("unused_signal")
signal damage_dealt(target: Node, result: DamageResult, source: Node)
signal entity_died(entity: Node, killer: Node)
signal player_spawned(player: Node)
signal player_died(player: Node)
signal player_respawned(player: Node)
signal player_dodged(player: Node)
signal pickup_collected(player: Node, kind: StringName, amount: int)
signal wave_started(index: int, total: int)
signal wave_cleared(index: int, total: int)
signal arena_cleared()
signal achievement_unlocked(title: String, description: String)
signal announcer_line(text: String)
## Low-value System AI chatter (alerts, traps, bestiary): the HUD drops it when its notice stack is busy.
signal announcer_aside(text: String)
## A sound enemies can hear: idle packs within radius (and in line of sight) wake up.
signal noise_emitted(position: Vector2, radius: float, source: Node)
signal enemy_alerted(enemy: Node, target: Node)
## An enemy became fully visible to the players for the first time (bestiary).
signal enemy_seen(enemy: Node)
signal floor_started(depth: int, biome_name: String, floor_seed: int)
signal stairs_used(depth: int)
signal prop_broken(kind: StringName, position: Vector2)
signal trap_triggered(trap: Node)
# --- Run loop (M2) ---
signal xp_gained(player: Node, amount: int)
signal player_leveled(player: Node, level: int)
signal potion_used(player: Node)
## A dead contestant spent a Sponsor Bailout to respawn.
signal bailout_used(player: Node)
signal floor_cleared(depth: int)
## Strike timer warning (seconds left); 0 means overtime has started.
signal strike_warning(seconds_left: int)
signal green_room_entered(player: Node)
## A contestant bought a skill rank from a Guild Hall coach.
signal guild_rank_bought(player: Node, skill: StringName)
signal item_bought(player: Node, item_id: String)
## The run was autosaved ("stairs" or "green_room").
signal run_saved(reason: String)
signal boss_phase_changed(boss: Node, phase: int)
## The boss arena's gates shut behind the contestants (BossArena) / opened again when the boss fell.
signal boss_arena_sealed(boss: Node)
signal boss_arena_opened(boss: Node)
signal run_ended(victory: bool)
## A cracked wall was smashed open (key = its checkpoint id).
signal secret_found(key: String, position: Vector2)
signal skill_cast(player: Node, skill_id: StringName)
## The contestant pressed Level Up (or a pick was banked); the picker UI listens.
signal level_up_requested(player: Node)
## Build changed (offer chosen, class picked, item equipped): HUD and sheets refresh.
signal build_changed(player: Node)
signal item_found(player: Node, item: Item, result: String)
# --- The Show (M4) ---
## A show-runner speaking on air (ON AIR banner) and a patron's message (sponsor toast).
signal showrunner_line(text: String)
## A season storyline beat (StoryBook): held on the ON AIR banner for `seconds`, over ordinary barks.
signal story_line(text: String, story_title: String, seconds: float)
## A season storyline beat played as dialogue (StoryDialogue): lines [{speaker, text}], a heading (the
## episode) and the floor's goal (both may be empty). main.gd opens the dialogue box.
signal story_dialogue(lines: Array, heading: String, goal: String)
## The season premiere splash was dismissed (the floor starts playing).
signal premiere_closed()
## A contestant picked up the floor's story prop (StoryProp).
signal story_found(player: Node, org_id: StringName, depth: int)
signal patron_line(patron_name: String, text: String, color: Color)
## A contestant's hype crossed into a new tier (HypeMeter.TIERS index).
signal hype_tier_changed(player: Node, tier: int)
signal finisher_used(player: Node, kills: int)
signal loot_box_awarded(player: Node, tier: int, reason: String)
## contents: LootBox.open result ({gold, potions, mana_potions, ammo, items: Array[Item]}).
signal loot_box_opened(player: Node, tier: int, contents: Dictionary)
signal patron_signed(player: Node, patron_id: StringName)
## A patron's finisher contract unlocked for a contestant (their finisher is now live this run).
signal finisher_contract_signed(player: Node, patron_id: StringName)
## Favour changed by delta (positive: they liked it) for a tag; tier is the new favour tier.
signal patron_favour_changed(player: Node, patron_id: StringName, delta: int, tier: int)
## A pack broke and this enemy ran; a pack leader buffed its mates (first time only).
signal enemy_feared(enemy: Node)
## An Inhuman Resources rep rehired a corpse (the ghoul) from a corpse of the given damage type.
signal ghoul_raised(ghoul: Node, from_damage_type: StringName)
signal ally_summoned(owner: Node, ally: Node)
# --- Orientation (onboarding tips) ---
## A moment a tip may explain (Orientation.EVENTS), for moments no other event covers (the Casting
## Call opening, a Lot booth approached); TipTracker turns the rest of the bus into moments itself.
signal tip_moment(event: String)
## TipTracker picked a tip to show (an Orientation tip dictionary); TipCard draws it.
signal tip_shown(tip: Dictionary)
@warning_ignore_restore("unused_signal")
