extends Node3D
## One attic creature on a bare floor: hidden, coming out behind the player, stopped by the light, hit and killed.
## Says what sounds when, and how loud. Run headless, in real time:
## godot --headless --path . res://tests/attic_thing_sounds_check.tscn

var _failed: int = 0
var _heard := AudioEffectCapture.new()
var _player: PlayerController
var _thing: AtticThing
var _sounds: AtticThingSounds
var _started: Dictionary[String, int] = {}
var _was: Dictionary[String, float] = {}


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(60.0).timeout.connect(func() -> void: get_tree().quit(1))
	Progress.clear()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60.0, 1.0, 60.0)
	shape.shape = box
	ground.add_child(shape)
	add_child(ground)
	ground.position.y = -0.5
	_player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	(_player.get_node("Death") as Node).set("listen_to_enemies", false)
	add_child(_player)
	_player.set_physics_process(false)
	var flashlight: Flashlight = _player.find_children("*", "Flashlight", true, false)[0]
	flashlight.is_on = false
	_thing = (load("res://scenes/enemies/attic_thing.tscn") as PackedScene).instantiate()
	_thing.wake_distance = 0.0
	_thing.restart_when_caught = false
	# Behind the player, who looks toward -Z.
	_thing.position = Vector3(0.0, 0.0, 11.0)
	add_child(_thing)
	_sounds = _thing.get_node("AtticThingSounds")
	_heard.buffer_length = 4.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"), _heard)
	await _wait(1.0)
	_heard.clear_buffer()
	await _wait(1.0)
	_say(_peak() < -100.0, "hidden, it is silent")

	_thing.come_out()
	await _wait(1.9)
	_say(_started.has("Sheet") and _count("Joints") == 2, "coming out: the sheet, and two cracks (%d) %.1f dBFS peak at 11 m" % [_count("Joints"), _peak()])
	_started.clear()
	await _wait(3.0)
	var steps: int = _count("Shuffle")
	_say(steps >= 4 and steps <= 6, "%d dragged steps in 3 s, %.1f dBFS peak, breath %s" % [steps, _peak(), _breathes()])
	_say(_breathes(), "it breathes as it comes")

	# The light on it: turn round.
	_started.clear()
	_player.rotation.y = PI
	flashlight.is_on = true
	await _wait(0.65)
	_say(_started.has("Rattle") and not _breathes() and _count("Shuffle") <= 1, "in the light it stops, holds its breath and rattles: %s" % _started)
	_heard.clear_buffer()
	_started.clear()
	await _wait(1.3)
	_say(_started.has("Shuffle") and _breathes(), "then it comes on (%.1f dBFS)" % _peak())

	# Back to a few steps away, or it would have the player by now.
	_thing.global_position = Vector3(0.0, 0.0, 6.0)
	await _wait(0.3)
	_heard.clear_buffer()
	_started.clear()
	for i: int in 4:
		_thing.take_shot(_thing.global_position, Vector3.FORWARD)
		await _wait(0.4)
	_say(_count("Cry") == 1 and _count("Joints") == 3, "four quick bullets: one cry (%d), three cracks (%d), %.1f dBFS" % [_count("Cry"), _count("Joints"), _peak()])
	_say(not _started.has("Rattle"), "no rattle when it is shot")
	_started.clear()
	_thing.take_blow(_thing.global_position, 0.5)
	await _wait(0.35)
	_say(not _started.has("Shuffle"), "knocked back is no step")
	for i: int in _thing.health:
		_thing.take_shot(_thing.global_position, Vector3.FORWARD)
	_heard.clear_buffer()
	await _wait(1.0)
	_say(_started.has("Death") and not _breathes(), "it dies with a long rattle (%.1f dBFS)" % _peak())
	await _wait(4.0)
	_heard.clear_buffer()
	await _wait(0.5)
	_say(_thing.state == AtticThing.State.DEAD and _peak() < -90.0, "and then it is silent")
	Progress.clear()
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


## Counts what starts: a player that plays from nearer its beginning than before has started again.
func _physics_process(_delta: float) -> void:
	if _sounds == null:
		return
	for node: Node in _sounds.get_children():
		var player: AudioStreamPlayer3D = node as AudioStreamPlayer3D
		var at: float = player.get_playback_position() if player.playing else -1.0
		if player.playing and (not _was.has(player.name) or _was[player.name] < 0.0 or at < _was[player.name]) and player.name != &"Breath":
			_started[String(player.name)] = _count(player.name) + 1
		_was[String(player.name)] = at


func _count(kind: String) -> int:
	return _started.get(kind, 0)


func _breathes() -> bool:
	return (_sounds.get_node("Breath") as AudioStreamPlayer3D).playing


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _peak() -> float:
	var best: float = 0.0
	for frame: Vector2 in _heard.get_buffer(_heard.get_frames_available()):
		best = maxf(best, maxf(absf(frame.x), absf(frame.y)))
	return linear_to_db(maxf(best, 0.000001))


func _say(good: bool, what: String) -> void:
	print("%s %s" % ["CHK " if good else "FAIL", what])
	if not good:
		_failed += 1
