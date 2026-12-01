extends TestCase


func _sequence(rng: RandomNumberGenerator, n: int) -> Array[int]:
	var out: Array[int] = []
	for i in n:
		out.append(rng.randi())
	return out


func test_same_seed_and_stream_reproduces_sequence() -> void:
	var a := RngStreams.new(1234)
	var b := RngStreams.new(1234)
	assert_eq(_sequence(a.get_stream(&"loot"), 5), _sequence(b.get_stream(&"loot"), 5))


func test_streams_are_independent() -> void:
	var a := RngStreams.new(1234)
	var b := RngStreams.new(1234)
	# Consuming combat randomness must not shift loot rolls.
	_sequence(a.get_stream(&"combat"), 100)
	assert_eq(_sequence(a.get_stream(&"loot"), 5), _sequence(b.get_stream(&"loot"), 5))


func test_different_streams_and_seeds_differ() -> void:
	var a := RngStreams.new(1234)
	assert_true(_sequence(a.get_stream(&"loot"), 5) != _sequence(a.get_stream(&"spawns"), 5))
	var b := RngStreams.new(4321)
	assert_true(_sequence(RngStreams.new(1234).get_stream(&"loot"), 5) != _sequence(b.get_stream(&"loot"), 5))
