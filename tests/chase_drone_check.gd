extends Node
## Works the chase drone by hand and measures it on its bus.
## Run headless: godot --headless --path . res://tests/chase_drone_check.tscn

var _failed: int = 0
var _capture := AudioEffectCapture.new()
var _peak: float = 0.0

@onready var _drone: ChaseDrone = $ChaseDrone


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(50.0).timeout.connect(func() -> void: get_tree().quit(1))
	_capture.buffer_length = 3.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Chase"), _capture)
	_drone.fade_in = 0.2
	_drone.fade_out = 0.3
	_drone.follow_time = 0.05
	_drone.set_distance(40.0)
	_expect("before a chase", await _hear(1.0), -200.0, -70.0)
	_drone.start()
	var far: float = await _at(40.0)
	var middle: float = await _at(12.0)
	var near: float = await _at(1.0)
	_expect("far is quieter than the middle", middle - far, 1.0, 40.0)
	_expect("the middle is quieter than near", near - middle, 1.0, 40.0)
	_expect("cutoff far (Hz)", _cutoff_at(40.0), 149.0, 151.0)
	_expect("cutoff near (Hz)", _cutoff_at(1.0), 19900.0, 20100.0)
	_expect("highest peak (dBFS), under the limiter at -1", linear_to_db(_peak), -12.0, -1.0)
	_drone.stop()
	await get_tree().create_timer(1.0).timeout
	_expect("after the chase", await _hear(1.0), -200.0, -70.0)
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _cutoff_at(metres: float) -> float:
	_drone.set_distance(metres)
	for i: int in 30:
		_drone._process(0.1)
	return _drone.get_cutoff_hz()


func _at(metres: float) -> float:
	_drone.set_distance(metres)
	await get_tree().create_timer(0.8).timeout
	var level: float = await _hear(2.0)
	print("CHK %4.0f m: cutoff %5.0f Hz, RMS %.1f dBFS" % [metres, _drone.get_cutoff_hz(), level])
	return level


## RMS over these seconds, in dBFS.
func _hear(seconds: float) -> float:
	_capture.clear_buffer()
	await get_tree().create_timer(seconds).timeout
	var frames: PackedVector2Array = _capture.get_buffer(_capture.get_frames_available())
	var energy: float = 0.0
	for frame: Vector2 in frames:
		energy += (frame.x * frame.x + frame.y * frame.y) / 2.0
		_peak = maxf(_peak, maxf(absf(frame.x), absf(frame.y)))
	return maxf(linear_to_db(sqrt(energy / maxi(frames.size(), 1))), -199.0)


func _expect(label: String, value: float, lowest: float, highest: float) -> void:
	var good: bool = value >= lowest and value <= highest
	print("%s %s: %.1f%s" % ["CHK " if good else "FAIL", label, value, "" if good else "  (wanted %.1f to %.1f)" % [lowest, highest]])
	if not good:
		_failed += 1
