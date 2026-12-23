extends Node
## In the real level: gives the entity's signals for the far-off crash, the slow one and the Crawler on the ceiling,
## and says what plays and how loud. Run headless, in real time:
## godot --headless --path . res://tests/monster_sounds_check.tscn

var _failed: int = 0
var _heard := AudioEffectCapture.new()
var _sounds: MonsterSounds
var _started: Array[String] = []


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(80.0).timeout.connect(func() -> void: get_tree().quit(1))
	var level: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	# The story is taken out before the level starts: its opening holds the player in bed.
	var route: Node = level.get_node_or_null("Route")
	if route != null:
		route.free()
	add_child(level)
	var entity: Entity = level.get_node("Entity")
	entity.process_mode = Node.PROCESS_MODE_DISABLED
	_sounds = entity.get_node("MonsterSounds")
	# Only the script of the entity rests; its sounds play.
	_sounds.process_mode = Node.PROCESS_MODE_ALWAYS
	var player: PlayerController = level.get_node("Player")
	player.global_position = Vector3(6, 0.1, 22)
	player.set_physics_process(false)
	_heard.buffer_length = 5.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"), _heard)
	await get_tree().create_timer(1.5).timeout
	var here: Vector3 = player.global_position
	var at := func(metres: float) -> Vector3: return here + Vector3(metres, 0.0, 0.0)

	await _hear("crash 12 m off", func() -> void: entity.room_crashed.emit(null, at.call(12.0)), 2.6, ["Crash"], -14.0, -1.0)
	await _hear("crash 40 m off", func() -> void: entity.room_crashed.emit(null, at.call(40.0)), 2.6, ["Crash"], -26.0, -6.0)
	await _hear("slow one comes, 12 m", func() -> void: entity.slow_one_came.emit(at.call(12.0)), 3.0, ["SlowVoice"], -30.0, -6.0)
	await _hear("its step at 12 m", func() -> void: entity.slow_one_stepped.emit(at.call(12.0)), 0.9, ["SlowStep1"], -32.0, -8.0)
	await _hear("its step at 3 m", func() -> void: entity.slow_one_stepped.emit(at.call(3.0)), 0.9, ["SlowStep2"], -16.0, -1.0)
	await _hear("third step, a breath", func() -> void: entity.slow_one_stepped.emit(at.call(3.0)), 1.5, ["SlowBreath", "SlowStep1"], -16.0, -1.0)
	await _hear("it is hit, 5 m", func() -> void: entity.slow_one_hit.emit(at.call(5.0), 4.0), 0.9, ["SlowHit"], -16.0, -1.0)
	await _hear("it dies, 5 m", func() -> void:
		entity.slow_one_hit.emit(at.call(5.0), 0.0)
		entity.slow_one_died.emit(at.call(5.0)), 4.4, ["SlowHit", "SlowVoice"], -16.0, -1.0)
	await _hear("its step at 1 m", func() -> void: entity.slow_one_stepped.emit(at.call(1.0)), 1.0, ["SlowStep2"], -14.0, -0.5)
	await _hear("it catches", entity.slow_one_caught.emit, 1.8, ["SlowVoice"], -14.0, -0.5)
	await _hear("Crawler climbs, 8 m", func() -> void: entity.climbed_ceiling.emit(at.call(8.0)), 1.4, ["Climb"], -26.0, -4.0)
	await _hear("scratches 3 m above", func() -> void: entity.ceiling_scratched.emit(here + Vector3.UP * 4.5), 0.8, ["Scratch"], -24.0, -4.0)
	await _hear("lands 2 m behind", func() -> void: entity.dropped_from_ceiling.emit(at.call(2.0)), 0.9, ["Land"], -12.0, -0.5)
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _hear(label: String, use: Callable, seconds: float, wanted: Array, least: float, most: float) -> void:
	for player: Node in _sounds.get_children():
		(player as AudioStreamPlayer3D).stop()
	await get_tree().create_timer(0.3).timeout
	_heard.clear_buffer()
	use.call()
	_started.clear()
	for player: Node in _sounds.get_children():
		if (player as AudioStreamPlayer3D).playing:
			_started.append(String(player.name))
	_started.sort()
	await get_tree().create_timer(seconds).timeout
	var best: float = 0.000001
	for frame: Vector2 in _heard.get_buffer(_heard.get_frames_available()):
		best = maxf(best, maxf(absf(frame.x), absf(frame.y)))
	var peak: float = linear_to_db(best)
	var good: bool = _started == wanted and peak > least and peak < most
	print("%s %-22s %6.1f dBFS peak  %s" % ["CHK " if good else "FAIL", label, peak, ", ".join(_started)])
	if not good:
		_failed += 1
