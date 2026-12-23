extends Node
## In the real level: gives the entity's signals for the steps that follow the player, and measures them
## against the player's own steps. Run headless, in real time:
## godot --headless --path . res://tests/follower_sounds_check.tscn

const WOOD: FootstepSurface = preload("res://resources/audio/footsteps/wood.tres")
const STONE: FootstepSurface = preload("res://resources/audio/footsteps/stone.tres")

var _failed: int = 0
var _steps_heard := AudioEffectCapture.new()
var _effects_heard := AudioEffectCapture.new()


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
	var sounds: FollowerSounds = entity.get_node("FollowerSounds")
	# Only the script of the entity rests; its sounds play.
	sounds.process_mode = Node.PROCESS_MODE_ALWAYS
	var player: PlayerController = level.get_node("Player")
	var own: Footsteps = player.get_node("Footsteps")
	player.global_position = Vector3(6, 0.1, 22)
	for capture: AudioEffectCapture in [_steps_heard, _effects_heard]:
		capture.buffer_length = 2.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Footsteps"), _steps_heard)
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"), _effects_heard)
	await get_tree().create_timer(1.5).timeout

	var ears: Vector3 = get_viewport().get_camera_3d().global_position
	var behind: Vector3 = get_viewport().get_camera_3d().global_basis.z
	behind.y = 0.0
	behind = behind.normalized()
	var place := func(metres: float) -> Vector3:
		return Vector3(ears.x, player.global_position.y, ears.z) + behind * metres
	var walk: float = await _loudness(func() -> void: own._play(0.0))
	var first: float = await _loudness(func() -> void: entity.follower_stepped.emit(place.call(5.0), 0.45, WOOD))
	var late: float = await _loudness(func() -> void: entity.follower_stepped.emit(place.call(2.0), 0.6, WOOD))
	print("      own walk %.1f, first visit at 5 m %.1f, nearest at 2 m %.1f dBFS peak" % [walk, first, late])
	_say(walk > -50.0, "the player's own step is heard")
	_say(first - walk < -2.0 and first - walk > -12.0, "the first time it is %.1f dB under it" % (walk - first))
	_say(late > first and late - walk < 2.5, "nearer is louder, but not louder than the player's own (%+.1f dB)" % (late - walk))
	_say(await _loudness(func() -> void: entity.follower_stepped.emit(place.call(5.0), 0.45, null)) > -50.0, "ground that is not known still sounds")

	entity.follower_stepped.emit(place.call(5.0), 0.45, STONE)
	_say(_stream_of(sounds) == STONE.follower_steps and STONE.follower_steps != STONE.steps, "on stone it has its own steps for stone")
	entity.follower_stepped.emit(place.call(5.0), 0.9, WOOD)
	_say(_stream_of(sounds) == WOOD.follower_run, "running it has its running steps")
	entity.follower_stepped.emit(place.call(5.0), 0.45, STONE)
	entity.follower_creaked.emit(place.call(5.0))
	_say(not (sounds.get_node("Creak") as AudioStreamPlayer3D).playing, "no board creaks on stone")
	entity.follower_stepped.emit(place.call(5.0), 0.45, WOOD)
	await get_tree().create_timer(1.5).timeout
	_effects_heard.clear_buffer()
	entity.follower_creaked.emit(place.call(5.0))
	await get_tree().create_timer(1.2).timeout
	var creak: float = _peak(_effects_heard)
	_say(creak > -45.0 and creak < -3.0, "a board creaks on wood (peak %.1f dBFS)" % creak)
	await get_tree().create_timer(3.0).timeout

	_steps_heard.clear_buffer()
	_effects_heard.clear_buffer()
	entity.follower_gone.emit(place.call(5.0))
	await get_tree().create_timer(1.0).timeout
	_say(not _anything_plays(sounds) and _peak(_steps_heard) < -70.0, "its going makes no sound")
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


## The middle peak of nine steps: the takes and their random volume differ.
func _loudness(make: Callable) -> float:
	var peaks: Array[float] = []
	for i: int in 9:
		_steps_heard.clear_buffer()
		make.call()
		await get_tree().create_timer(0.6).timeout
		peaks.append(_peak(_steps_heard))
	peaks.sort()
	return peaks[4]


func _peak(capture: AudioEffectCapture) -> float:
	var peak: float = 0.0
	for frame: Vector2 in capture.get_buffer(capture.get_frames_available()):
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	return maxf(linear_to_db(peak), -99.0)


func _stream_of(sounds: FollowerSounds) -> AudioStream:
	return sounds._steps[(sounds._next_player + 2) % 3].stream


func _anything_plays(sounds: FollowerSounds) -> bool:
	return sounds.get_children().any(func(child: Node) -> bool: return (child as AudioStreamPlayer3D).playing)


func _say(good: bool, what: String) -> void:
	print("%s %s" % ["CHK " if good else "FAIL", what])
	if not good:
		_failed += 1
