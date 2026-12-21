extends Node3D
## Opens and closes one door and measures what it plays.
## Run headless: godot --headless --path . res://tests/doors_check.tscn

var _capture := AudioEffectCapture.new()

@onready var _door: Door = $Door
@onready var _sounds: DoorSounds = $Door/DoorSounds
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(50.0).timeout.connect(func() -> void: get_tree().quit(1))
	_capture.buffer_length = 4.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"), _capture)
	_sounds.creak_chance = 1.0
	_stand(1.2)
	await _wait(20)
	for i: int in 3:
		await _use("open")
		await _use("close")
	_sounds.creak_chance = 0.0
	await _use("open, no creak")
	await _use("close, no creak")
	_door.heavy = true
	await _use("open, no creak")
	await _use("close, heavy")
	_door.heavy = false
	_door.locked = true
	await _use("locked")
	await _use("locked")
	_door.locked = false
	for metres: float in [3.0, 6.0, 12.0, 24.0]:
		_stand(metres)
		await _use("open at %d m" % metres)
		await _use("close at %d m" % metres)
	# Turned round halfway: no second knob, and it must still shut with a sound.
	_stand(1.2)
	_sounds.creak_chance = 1.0
	_door.interact(_camera)
	await _wait(15)
	print("CHK halfway: knob playing %s, creak playing %s" % [_sounds.get_node("Knob").playing, _sounds.get_node("Hinge").playing])
	await _use("closed from halfway")
	print("CHK after: still playing knob/hinge/frame %s %s %s" % [_sounds.get_node("Knob").playing, _sounds.get_node("Hinge").playing, _sounds.get_node("Frame").playing])
	get_tree().quit()


func _wait(frames: int) -> void:
	for i: int in frames:
		await get_tree().physics_frame


func _stand(metres: float) -> void:
	_camera.position = Vector3(0.45, 1.6, metres)


func _use(label: String) -> void:
	_capture.clear_buffer()
	_door.interact(_camera)
	await _wait(110)
	var frames: PackedVector2Array = _capture.get_buffer(_capture.get_frames_available())
	var window: int = int(AudioServer.get_mix_rate() * 0.08)
	var energy: float = 0.0
	var best: float = 0.0
	var peak: float = 0.0
	var parts: PackedStringArray = []
	var part_energy: float = 0.0
	var part: int = int(AudioServer.get_mix_rate() * 0.1)
	for i: int in frames.size():
		var power: float = (frames[i].x * frames[i].x + frames[i].y * frames[i].y) * 0.5
		energy += power
		part_energy += power
		if i >= window:
			energy -= (frames[i - window].x * frames[i - window].x + frames[i - window].y * frames[i - window].y) * 0.5
		best = maxf(best, energy)
		peak = maxf(peak, maxf(absf(frames[i].x), absf(frames[i].y)))
		if i % part == part - 1:
			parts.append("%d" % maxf(linear_to_db(sqrt(part_energy / part)), -99.0))
			part_energy = 0.0
	print("CHK %-20s 80 ms %6.1f  peak %6.1f dBFS | each 0.1 s: %s" % [label, linear_to_db(sqrt(best / window)), linear_to_db(peak), " ".join(parts)])
