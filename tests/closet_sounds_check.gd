extends Node3D
## Sets off the sounds of the closet latch and of the things pushed aside, and measures them.
## Run headless: godot --headless --path . res://tests/closet_sounds_check.tscn

var _failed: int = 0
var _capture := AudioEffectCapture.new()


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(50.0).timeout.connect(func() -> void: get_tree().quit(1))
	_capture.buffer_length = 3.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"), _capture)
	var latch: Node3D = (load("res://scenes/progression/latch_pick.tscn") as PackedScene).instantiate()
	add_child(latch)
	var game: LatchGameScreen = latch.get_node("Game")
	await _hear("nothing", func() -> void: pass, 0.3, false)
	await _hear("taking the hanger", game.picked_up.emit, 0.4, true)
	await _hear("the wire slips back", game.slipped.emit, 0.6, true)
	await _hear("the hook takes the latch", game.latch_caught.emit, 0.6, true)
	await _hear("the latch falls back", game.latch_dropped.emit, 0.6, true)
	var slip: float = await _hear("the wire slips back, again", game.slipped.emit, 0.6, true)
	var pulled: float = await _hear("the hanger is torn away", game.pulled_away.emit, 0.8, true)
	await _hear("the hand comes up", game.hand_came.emit, 0.35, false)
	await _hear("the hand takes it and tugs", game.hand_gripped.emit, 0.45, true)
	var tug: AudioStreamPlayer = latch.find_child("Tug", true, false)
	game.hand_gripped.emit()
	await get_tree().create_timer(0.1).timeout
	game.pulled_away.emit()
	if tug.playing:
		_failed += 1
		print("FAIL the tugging must stop when it is torn away")
	await get_tree().create_timer(0.8).timeout
	if pulled < slip + 3.0:
		_failed += 1
		print("FAIL the hanger torn away must be the loudest of them")
	# The things pushed aside, as they are in the story, heard from 1.5 m.
	var route: Node = (load("res://scenes/progression/route.tscn") as PackedScene).instantiate()
	for path: String in ["LockedRoom/ClothesOverHole", "ChildsCloset/ClothesPile", "ChildsCloset/Shoebox/Lid", "ChildsCloset/Blanket"]:
		var sound: MovedSound = route.get_node_or_null(path + "/MovedSound") as MovedSound
		if sound == null or sound.stream == null:
			_failed += 1
			print("FAIL %s has no sound" % path)
			continue
		var thing := Node3D.new()
		thing.add_user_signal("moved")
		thing.position = Vector3(0, 0, -1.5)
		add_child(thing)
		var copy: MovedSound = sound.duplicate()
		thing.add_child(copy)
		await _hear(path.get_file(), thing.emit_signal.bind("moved"), 1.1, true)
		thing.queue_free()
	route.free()
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


## Peak in dBFS of what follows `use`.
func _hear(label: String, use: Callable, seconds: float, wanted: bool) -> float:
	await get_tree().create_timer(0.05).timeout
	_capture.clear_buffer()
	use.call()
	await get_tree().create_timer(seconds).timeout
	var frames: PackedVector2Array = _capture.get_buffer(_capture.get_frames_available())
	var energy: float = 0.0
	var peak: float = 0.0
	for frame: Vector2 in frames:
		energy += (frame.x * frame.x + frame.y * frame.y) * 0.5
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	var peak_db: float = maxf(linear_to_db(peak), -99.0)
	var good: bool = (peak_db > -40.0) == wanted and peak_db < -1.0
	print("%s %-30s RMS %6.1f  peak %6.1f dBFS" % ["CHK " if good else "FAIL", label, maxf(linear_to_db(sqrt(energy / maxi(frames.size(), 1))), -99.0), peak_db])
	if not good:
		_failed += 1
	return peak_db
