extends Node3D
## Works the key box the way a player does and measures its sounds from 1 m.
## Run headless: godot --headless --path . res://tests/key_box_sounds_check.tscn

var _failed: int = 0
var _capture := AudioEffectCapture.new()

@onready var _box: KeyBox = $KeyBox


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(40.0).timeout.connect(func() -> void: get_tree().quit(1))
	_capture.buffer_length = 3.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"), _capture)
	Progress.clear()
	await get_tree().create_timer(0.3).timeout
	var code: String = _box.code
	var wrong: String = "%d00" % ((int(code[0]) + 5) % 10)
	_box.set_shown(wrong)
	await _hear("nothing", func() -> void: pass, 0.3, false)
	await _hear("one wheel turned", (_box.get_node("Dial2") as KeyBoxDial).interact.bind(null), 0.3, true)
	await _hear("pulled while locked", _box.interact.bind(null), 0.8, true)
	_say(not _box.is_open, "it is still shut")
	_stop_all()
	await _hear("the right numbers: the latch", _box.set_shown.bind(code), minf(_box.open_delay, 0.3), true)
	_say(_box.is_open, "it is open")
	await _hear("then the door", func() -> void: pass, 0.8, true)
	_stop_all()
	await get_tree().create_timer(0.3).timeout
	await _hear("open: pulling it gives nothing", _box.interact.bind(null), 0.4, false)
	Progress.clear()
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _stop_all() -> void:
	for player: AudioStreamPlayer3D in _box.get_node("KeyBoxSounds").get_children():
		player.stop()


func _say(good: bool, what: String) -> void:
	print("%s %s" % ["CHK " if good else "FAIL", what])
	if not good:
		_failed += 1


func _hear(label: String, use: Callable, seconds: float, wanted: bool) -> void:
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
	var good: bool = (peak_db > -50.0) == wanted and peak_db < -1.0
	print("%s %-34s RMS %6.1f  peak %6.1f dBFS" % ["CHK " if good else "FAIL", label, maxf(linear_to_db(sqrt(energy / maxi(frames.size(), 1))), -99.0), peak_db])
	if not good:
		_failed += 1
