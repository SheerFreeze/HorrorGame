extends Node
## Plays the arrival twice, once through and once skipped, and measures what is heard of it.
## Run headless, in real time: godot --headless --path . res://tests/arrival_sounds_check.tscn

var _failed: int = 0
var _heard: Dictionary[StringName, float] = {}
var _effects := AudioEffectCapture.new()
var _ambience := AudioEffectCapture.new()


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(75.0).timeout.connect(func() -> void: get_tree().quit(1))
	_effects.buffer_length = 2.0
	_ambience.buffer_length = 2.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"), _effects)
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Ambience"), _ambience)
	Arrival.always = true
	var level: Node = await _begin()
	var arrival: Arrival = level.get_node("Route/Arrival")
	var sounds: ArrivalSounds = arrival.get_node("ArrivalSounds")
	var rain: RainSound = level.find_children("*", "Node3D", true, false).filter(func(node: Node) -> bool: return node is RainSound)[0]
	# The arrival has begun already, so the rain is held down: what it was is kept by the sounds.
	var rain_db: float = sounds._rain_db
	var began: Dictionary[StringName, int] = {}
	arrival.scene_began.connect(func(scene_name: StringName) -> void: began[scene_name] = Time.get_ticks_msec())
	for player: AudioStreamPlayer in sounds._players():
		_heard[player.name] = -99.0
	var state: Dictionary = {"over": false}
	arrival.finished.connect(func(_skipped: bool) -> void: state.over = true)
	var seen: Dictionary[String, bool] = {}
	while not state.over:
		await get_tree().create_timer(0.25).timeout
		var loud: float = _level(_effects)
		_level(_ambience)
		for player: AudioStreamPlayer in sounds._players():
			if player.playing and player.get_playback_position() > 0.1:
				_heard[player.name] = maxf(_heard[player.name], loud if player.bus == &"Effects" else -98.0)
		if (sounds.get_node("CarRain") as AudioStreamPlayer).playing and not seen.has("held"):
			seen["held"] = true
			_say(rain.volume_db < rain_db - 10.0, "in the car the rain outside is held down (%.1f dB)" % (rain.volume_db - rain_db))
		if began.has(&"Keys") and not seen.has("indoors") and Time.get_ticks_msec() - began[&"Keys"] > 1000:
			seen["indoors"] = true
			_say(not (sounds.get_node("CarRain") as AudioStreamPlayer).playing and not (sounds.get_node("Drive") as AudioStreamPlayer).playing, "indoors nothing of the car is left")
			_say(is_equal_approx(rain.volume_db, rain_db), "and the rain is back as it was")
	for player_name: StringName in _heard:
		_say(_heard[player_name] > -60.0 or player_name == &"CarRain", "%-10s was heard (%.1f dBFS RMS on its bus at the loudest)" % [player_name, _heard[player_name]])
	_say(seen.has("held") and seen.has("indoors"), "both the car and the house were reached")
	_say(sounds._players().all(func(player: AudioStreamPlayer) -> bool: return not player.playing), "nothing plays on after it")

	# Again, skipped on the road.
	level.queue_free()
	await get_tree().create_timer(0.3).timeout
	level = await _begin()
	arrival = level.get_node("Route/Arrival")
	sounds = arrival.get_node("ArrivalSounds")
	rain = level.find_children("*", "Node3D", true, false).filter(func(node: Node) -> bool: return node is RainSound)[0]
	await get_tree().create_timer(3.0).timeout
	_say((sounds.get_node("Drive") as AudioStreamPlayer).playing, "the second time it plays again")
	arrival.skip()
	while arrival.is_playing:
		await get_tree().process_frame
	await get_tree().process_frame
	_say(sounds._players().all(func(player: AudioStreamPlayer) -> bool: return not player.playing), "skipped: every sound has stopped at once")
	_say(is_equal_approx(rain.volume_db, rain_db), "skipped: the rain is back as it was")
	await get_tree().create_timer(4.5).timeout
	_say(sounds._players().all(func(player: AudioStreamPlayer) -> bool: return not player.playing), "and nothing that was still to come plays later")
	Arrival.always = false
	Progress.clear()
	Inventory.clear()
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _begin() -> Node:
	Progress.clear()
	Inventory.clear()
	var level: Node = (load("res://scenes/test/route_test.tscn") as PackedScene).instantiate()
	level.find_children("*", "Entity", true, false)[0].process_mode = Node.PROCESS_MODE_DISABLED
	add_child(level)
	var arrival: Arrival = level.get_node("Route/Arrival")
	while not arrival.is_playing:
		await get_tree().process_frame
	return level


func _say(good: bool, what: String) -> void:
	print("%s %s" % ["CHK " if good else "FAIL", what])
	if not good:
		_failed += 1


func _level(capture: AudioEffectCapture) -> float:
	var frames: PackedVector2Array = capture.get_buffer(capture.get_frames_available())
	var energy: float = 0.0
	for frame: Vector2 in frames:
		energy += (frame.x * frame.x + frame.y * frame.y) * 0.5
	return maxf(linear_to_db(sqrt(energy / maxi(frames.size(), 1))), -99.0)
