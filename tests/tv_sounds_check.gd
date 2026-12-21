extends Node3D
## Measures what a TV plays: on, off, the hush before a picture, and from far away.
## Run headless: godot --headless --path . res://tests/tv_sounds_check.tscn

var _capture := AudioEffectCapture.new()
var _pictures: int = 0

@onready var _tv: Television = $TvStand
@onready var _sounds: TvSounds = $TvStand/TvSounds
@onready var _static: AudioStreamPlayer3D = $TvStand/TvSounds/Static
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(40.0).timeout.connect(func() -> void: get_tree().quit(1))
	_capture.buffer_length = 9.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"), _capture)
	_tv.picture_shown.connect(func() -> void: _pictures += 1)
	_stand(2.0)
	await _hear("off at the start", 0.5)
	_tv.set_on(true)
	await _hear("switched on", 1.0)
	print("CHK loops: %s, %.2f s" % [(_static.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, _static.stream.get_length()])
	await _hear("past the end of the loop", 8.5)
	for metres: float in [1.0, 5.0, 10.0, 15.0, 25.0]:
		_stand(metres)
		await _wait(0.2)
		await _hear("static at %d m" % metres, 0.5)
	_stand(2.0)
	await _wait(0.2)
	# As the entity does it: calm rises over 0.22 s, then the picture.
	_capture.clear_buffer()
	for step: int in 14:
		_tv.calm = step / 13.0
		await get_tree().physics_frame
	_tv.show_picture(null)
	await _hear("hush, picture for 0.5 s", 0.5, false)
	_tv.hide_picture()
	_tv.calm = 0.0
	_tv.set_on(false)
	await _hear("dead", 0.6)
	print("CHK static still playing: %s, pictures: %d" % [_static.playing, _pictures])
	_tv.set_on(true)
	_tv.set_on(false)
	_tv.set_on(true)
	await _hear("off and on quickly", 0.6)
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _stand(metres: float) -> void:
	_camera.position = Vector3(0.0, 1.6, metres)


func _hear(label: String, seconds: float, start_fresh: bool = true) -> void:
	if start_fresh:
		_capture.clear_buffer()
	await _wait(seconds)
	var frames: PackedVector2Array = _capture.get_buffer(_capture.get_frames_available())
	var part: int = int(AudioServer.get_mix_rate() * (0.5 if seconds > 2.0 else 0.1))
	var parts: PackedStringArray = []
	var energy: float = 0.0
	var peak: float = 0.0
	for i: int in frames.size():
		energy += (frames[i].x * frames[i].x + frames[i].y * frames[i].y) * 0.5
		peak = maxf(peak, maxf(absf(frames[i].x), absf(frames[i].y)))
		if i % part == part - 1:
			parts.append("%d" % maxf(linear_to_db(sqrt(energy / part)), -99.0))
			energy = 0.0
	print("CHK %-26s peak %6.1f | %s" % [label, linear_to_db(peak), " ".join(parts)])
