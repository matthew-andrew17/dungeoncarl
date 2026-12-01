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
@warning_ignore_restore("unused_signal")
