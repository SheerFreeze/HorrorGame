extends Node3D
## Sends the pistol's and a phone's signals and measures what is heard.
## Run headless: godot --headless --path . res://tests/gun_phone_check.tscn

var _capture := AudioEffectCapture.new()
var _failed: int = 0

@onready var _pistol: Pistol = $Camera/Pistol
@onready var _phone: Phone = $Phone


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(50.0).timeout.connect(func() -> void: get_tree().quit(1))
	_capture.buffer_length = 4.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"), _capture)
	await get_tree().create_timer(0.3).timeout
	_expect(await _hear("nothing yet", func() -> void: pass, 0.3), false)
	_expect(await _hear("shot", _pistol.fired.emit, 0.8), true)
	_expect(await _hear("three shots, 0.24 s apart", _three_shots, 1.4), true)
	_expect(await _hear("dry click", _pistol.emptied.emit, 0.4), true)
	_expect(await _hear("clip out", _pistol.reload_started.emit, 0.9), true)
	for i: int in 3:
		_expect(await _hear("round %d" % (i + 1), _pistol.round_loaded.emit, 0.6), true)
	_expect(await _hear("clip in", _pistol.clip_going_in.emit, 0.9), true)
	# The clip going in may still be ringing out when the computer is busy: it is not what is asked here.
	for player: Node in $Camera/Pistol/PistolSounds.get_children():
		if player.has_method(&"stop"):
			player.stop()
	await get_tree().create_timer(0.2).timeout
	_expect(await _hear("ready", _pistol.reloaded.emit, 0.3), false)
	var wall := Node3D.new()
	add_child(wall)
	_expect(await _hear("hit a wall at 5 m", _pistol.hit.emit.bind(Vector3(0, 1, -4), wall), 0.4), true)
	_expect(await _hear("hit a wall at 20 m", _pistol.hit.emit.bind(Vector3(0, 1, -19), wall), 0.4), true)
	var door_takes: Array[int] = [0]
	($Camera/Pistol/PistolSounds/HitDoor as AudioStreamPlayer3D).finished.connect(func() -> void: door_takes[0] += 1)
	var door: Door = (load("res://scenes/props/door.tscn") as PackedScene).instantiate()
	add_child(door)
	door.position = Vector3(0, 0, -4)
	_expect(await _hear("hit a door at 5 m", _pistol.hit.emit.bind(Vector3(0, 1, -4), door.get_node("Hinge")), 0.5), true)
	if door_takes[0] != 1:
		_failed += 1
		print("FAIL  ^ the door sound played %d times, not once" % door_takes[0])
	var hurt := GDScript.new()
	hurt.source_code = "extends Node3D\nfunc take_shot(_point: Vector3, _direction: Vector3) -> void:\n\tpass\n"
	hurt.reload()
	var body := Node3D.new()
	body.set_script(hurt)
	add_child(body)
	var part := Node3D.new()
	body.add_child(part)
	_expect(await _hear("hit a body at 5 m", _pistol.hit.emit.bind(Vector3(0, 1, -4), part), 0.5), true)

	_phone.silence_seconds = 0.5
	_phone.growl_seconds = 1.5
	_phone.dead_tone_seconds = 1.5
	_expect(await _hear("dead phone picked up", _phone.interact.bind(null), 0.4), true)
	_expect(await _hear("dead line", func() -> void: pass, 1.0), true)
	_expect(await _hear("put down", func() -> void: pass, 0.7), true)
	_expect(await _hear("ringing at 1 m", _phone.ring, 2.0), true)
	# By the ring's own clock, not the test's: a slow run must not slide the pause into the next ring.
	var ring: AudioStreamPlayer3D = $Phone/PhoneSounds/Ring
	await _until_ring_at(ring, 3.1)
	_capture.clear_buffer()
	await _until_ring_at(ring, 4.9)
	_expect(_tell("the pause between rings", _capture.get_buffer(_capture.get_frames_available())), false, -40.0)
	await _until_ring_at(ring, 0.1)
	_expect(await _hear("second ring", func() -> void: pass, 1.0), true)
	_expect(await _hear("picked up in the middle of a ring", _phone.interact.bind(null), 0.45), true)
	_expect(await _hear("what called is on the line", func() -> void: pass, 1.5), true)
	_expect(await _hear("dead line after the call", func() -> void: pass, 1.3), true)
	_expect(await _hear("put down", func() -> void: pass, 0.9), true)
	$Camera.position.z = 15.0
	_expect(await _hear("ringing at 15 m", _phone.ring, 2.0), true)
	_expect(await _hear("ring cut off", _phone.stop_ringing, 0.2), true)
	_expect(await _hear("after the cut", func() -> void: pass, 0.5), false)
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _three_shots() -> void:
	for i: int in 3:
		_pistol.fired.emit()
		await get_tree().create_timer(0.24).timeout


## `quiet_below`: the bell still rings out a little in the pause.
func _expect(peak: float, heard: bool, quiet_below: float = -70.0) -> void:
	if (peak > quiet_below) != heard:
		_failed += 1
		print("FAIL  ^ expected %s" % ("a sound" if heard else "silence"))


## Returns the peak in dBFS. The first 50 ms are left out: they can still hold the sound before.
func _hear(label: String, use: Callable, seconds: float) -> float:
	await get_tree().create_timer(0.05).timeout
	_capture.clear_buffer()
	use.call()
	await get_tree().create_timer(seconds).timeout
	return _tell(label, _capture.get_buffer(_capture.get_frames_available()))


## Waits until the ring's loop (2.7 s of bell, then a pause, 5.4 s in all) is at this second.
func _until_ring_at(ring: AudioStreamPlayer3D, second: float) -> void:
	while absf(ring.get_playback_position() - second) > 0.15:
		await get_tree().process_frame


func _tell(label: String, frames: PackedVector2Array) -> float:
	var energy: float = 0.0
	var peak: float = 0.0
	for frame: Vector2 in frames:
		energy += (frame.x * frame.x + frame.y * frame.y) * 0.5
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	var peak_db: float = maxf(linear_to_db(peak), -99.0)
	print("CHK %-38s RMS %6.1f  peak %6.1f dBFS" % [label, maxf(linear_to_db(sqrt(energy / maxi(frames.size(), 1))), -99.0), peak_db])
	return peak_db
