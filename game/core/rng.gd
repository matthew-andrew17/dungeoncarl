extends Node
## Run-owned seeded RNG streams (layout, loot, spawns, combat, ai).
## Owned by the run (host), never by entities, so floors are reproducible from the seed.

var streams := RngStreams.new()


func seed_run(run_seed: int) -> void:
	streams = RngStreams.new(run_seed)


func get_seed() -> int:
	return streams.run_seed


func stream(stream_name: StringName) -> RandomNumberGenerator:
	return streams.get_stream(stream_name)
