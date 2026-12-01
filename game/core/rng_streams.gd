class_name RngStreams
extends RefCounted
## Independent, named RNG streams derived from one run seed.
## Separate streams keep e.g. loot rolls from shifting when combat consumes more randomness.

var run_seed: int
var _streams: Dictionary = {}


func _init(p_seed: int = 0) -> void:
	run_seed = p_seed


func get_stream(stream_name: StringName) -> RandomNumberGenerator:
	if not _streams.has(stream_name):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%d:%s" % [run_seed, stream_name])
		_streams[stream_name] = rng
	return _streams[stream_name]
