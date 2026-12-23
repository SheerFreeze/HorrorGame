extends Node
## In the real level: takes the bat and swings it at nothing, at a wall and at something that can be hurt,
## and measures what is heard. Run headless, in real time:
## godot --headless --path . res://tests/bat_sounds_check.tscn

class Target extends StaticBody3D:
	func take_blow(_point: Vector3, _strength: float) -> void:
		pass

var _failed: int = 0
var _heard := AudioEffectCapture.new()
var _player: PlayerController
var _sounds: BatSounds


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(60.0).timeout.connect(func() -> void: get_tree().quit(1))
	Progress.clear()
	Inventory.clear()
	var level: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	# The story is taken out before the level starts: its opening holds the player in bed.
	var route: Node = level.get_node_or_null("Route")
	if route != null:
		route.free()
	level.get_node("Entity").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(level)
	_player = level.get_node("Player")
	_sounds = _player.bat.get_node("BatSounds")
	_heard.buffer_length = 3.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"), _heard)
	_player.global_position = Vector3(28, 0.1, -12)
	_player.rotation.y = 0.0
	await get_tree().create_timer(2.0).timeout

	Inventory.pick_up(load("res://resources/items/bat.tres") as Item)
	var pickup: PickupSounds = get_tree().root.find_children("*", "PickupSounds", true, false)[0]
	_say((pickup.get_node("Bat") as AudioStreamPlayer).playing and not (pickup.get_node("Gun") as AudioStreamPlayer).playing, "taking the bat is not the sound of the gun")
	await get_tree().create_timer(1.5).timeout

	var miss: Array = await _swing()
	_say(miss[1] == "none", "in the open nothing is hit: %s" % miss[1])
	_say(miss[0] > -70.0, "drawing it back is heard, softly (%.1f dBFS)" % miss[0])
	if _sounds.get_node("Swing").get("stream") == null:
		print("      the swing has no recording yet: silent")
	else:
		_say(miss[2] > miss[0] + 6.0, "the swing is heard over the grip (%.1f dBFS)" % miss[2])

	var target := Target.new()
	target.collision_layer = 8
	var body: Array = await _swing(target)
	_say(body[1] == "Body", "a body sounds like a body: %s, %.1f dBFS" % [body[1], body[2]])
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var knock: Array = await _swing(wall)
	_say(knock[1] == "Knock", "a wall sounds like wood: %s, %.1f dBFS" % [knock[1], knock[2]])
	_say(body[2] > -16.0 and knock[2] > -16.0, "both hits are loud")
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


## One swing. Returns the peak of the wind-up, which hit sounded, and the peak from the swing on.
func _swing(into: StaticBody3D = null) -> Array:
	if into != null:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.0, 2.4, 0.3)
		shape.shape = box
		into.add_child(shape)
		add_child(into)
		into.global_position = _player.global_position + Vector3(0.0, 1.2, -1.1)
		await get_tree().create_timer(0.1).timeout
	_heard.clear_buffer()
	_player.bat.swing()
	await _player.bat.swung
	var before: float = _peak()
	var hit: String = "none"
	var until: int = Time.get_ticks_msec() + 700
	while Time.get_ticks_msec() < until:
		for kind: String in ["Body", "Knock"]:
			if (_sounds.get_node(kind) as AudioStreamPlayer3D).playing:
				hit = kind
		await get_tree().process_frame
	var after: float = _peak()
	if into != null:
		into.queue_free()
	await get_tree().create_timer(1.2).timeout
	return [before, hit, after]


func _peak() -> float:
	var best: float = 0.0
	for frame: Vector2 in _heard.get_buffer(_heard.get_frames_available()):
		best = maxf(best, maxf(absf(frame.x), absf(frame.y)))
	return linear_to_db(maxf(best, 0.000001))


func _say(good: bool, what: String) -> void:
	print("%s %s" % ["CHK " if good else "FAIL", what])
	if not good:
		_failed += 1
