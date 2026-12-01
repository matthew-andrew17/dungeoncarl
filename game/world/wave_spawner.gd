class_name WaveSpawner
extends Node
## Escalating enemy waves with spawn telegraphs. Emits wave/arena events on the bus.

const WAVES := [
	{&"grunt": 3, &"spitter": 0},
	{&"grunt": 4, &"spitter": 1},
	{&"grunt": 5, &"spitter": 2},
	{&"grunt": 6, &"spitter": 3},
	{&"grunt": 8, &"spitter": 4},
]
const FIRST_WAVE_DELAY := 1.5
const BETWEEN_WAVES := 2.5
const MIN_SPAWN_DISTANCE := 110.0

var world: Node2D
var map: ArenaMap
var enemy_defs: Dictionary = {}
var wave_index: int = -1
var alive: int = 0

var _pending: int = 0
var _timer: float = 0.0
var _running: bool = false
var _done: bool = false


func start() -> void:
	_running = true
	_timer = FIRST_WAVE_DELAY


func total_waves() -> int:
	return WAVES.size()


func is_done() -> bool:
	return _done


func _physics_process(delta: float) -> void:
	if not _running or _done or _timer <= 0.0:
		return
	_timer -= delta
	if _timer <= 0.0:
		_start_wave(wave_index + 1)


func _start_wave(index: int) -> void:
	wave_index = index
	EventBus.wave_started.emit(index + 1, WAVES.size())
	var rng := Rng.stream(&"spawns")
	var avoid: Array[Vector2] = []
	for p in PlayerRegistry.get_players():
		avoid.append(p.global_position)
	var wave: Dictionary = WAVES[index]
	for kind: StringName in wave:
		var def: EnemyDefinition = enemy_defs[kind]
		for n in int(wave[kind]):
			var pos := map.random_walkable_position(rng, avoid, MIN_SPAWN_DISTANCE)
			_pending += 1
			var portal := SpawnPortal.new().setup(pos, def.color, rng.randf_range(0.6, 1.2))
			portal.finished.connect(_spawn_enemy.bind(kind, pos))
			world.add_child(portal)


func _spawn_enemy(kind: StringName, pos: Vector2) -> void:
	_pending -= 1
	var enemy: EnemyBase
	match kind:
		&"spitter":
			enemy = Spitter.new()
		_:
			enemy = Grunt.new()
	enemy.setup(enemy_defs[kind], world, map, pos)
	enemy.always_aggro = true
	world.add_child(enemy)
	enemy.health.died.connect(_on_enemy_died)
	alive += 1


func _on_enemy_died() -> void:
	alive -= 1
	if alive > 0 or _pending > 0:
		return
	EventBus.wave_cleared.emit(wave_index + 1, WAVES.size())
	if wave_index + 1 >= WAVES.size():
		_done = true
		EventBus.arena_cleared.emit()
	else:
		_timer = BETWEEN_WAVES
