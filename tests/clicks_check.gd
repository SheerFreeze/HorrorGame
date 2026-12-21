extends Node3D
## Uses the flashlight, a wall switch and lamps, and measures what is heard.
## Run headless: godot --headless --path . res://tests/clicks_check.tscn

var _capture := AudioEffectCapture.new()

@onready var _flashlight: Flashlight = $Camera/Flashlight


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Never leave a broken run going.
	get_tree().create_timer(40.0).timeout.connect(func() -> void: get_tree().quit(1))
	_capture.buffer_length = 2.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"), _capture)
	await get_tree().create_timer(0.3).timeout
	await _hear("nothing yet", func() -> void: pass)
	await _hear("flashlight on", _press_f)
	await _hear("flashlight off", _press_f)
	await _hear("drained by the entity", _flashlight.add_charge.bind(-0.5))
	get_tree().paused = true
	await _hear("battery in, bag open", _flashlight.add_charge.bind(0.5))
	get_tree().paused = false
	var wall: WallSwitch = $Room/WallSwitch
	await _hear("wall switch on", wall.interact.bind(null))
	print("CHK ceiling light lit: %s" % ($Room/CeilingLight as LightFixture).is_lit())
	await _hear("wall switch off", wall.interact.bind(null))
	for lamp: LightFixture in [$Lamp1, $Lamp2, $Lamp3]:
		await _hear("%s on" % lamp.name, lamp.interact.bind(null))
		print("CHK   plays %s" % (lamp.get_node("LightSounds/Click") as AudioStreamPlayer3D).stream.resource_path.get_file())
		await _hear("%s off" % lamp.name, lamp.interact.bind(null))
		print("CHK   plays %s" % (lamp.get_node("LightSounds/Click") as AudioStreamPlayer3D).stream.resource_path.get_file())
	var fan: CeilingFan = $Fan
	await _hear("fan chain", fan.interact.bind(null))
	# A lamp worked from the wall: only the wall switch clicks.
	wall.lights = [$Lamp1]
	await _hear("wall switch, picked lamp", wall.interact.bind(null))
	print("CHK   the lamp itself is %s" % ("clicking" if ($Lamp1/LightSounds/Click as AudioStreamPlayer3D).get_playback_position() > 0.0 else "quiet"))
	await _hear("and off again", wall.interact.bind(null))
	wall.lights = []
	await _hear("bulb pops", ($Lamp1 as LightFixture).pop)
	await _hear("ceiling bulb pops", ($Room/CeilingLight as LightFixture).pop)
	await _hear("wall switch, dead bulb", wall.interact.bind(null))
	$Camera.position.z = 12.0
	await _hear("wall switch at 12 m", wall.interact.bind(null))
	await _hear("lamp at 12 m", ($Lamp2 as LightFixture).interact.bind(null))
	get_tree().quit()


func _press_f() -> void:
	var press := InputEventAction.new()
	press.action = "flashlight"
	press.pressed = true
	Input.parse_input_event(press)


func _hear(label: String, use: Callable) -> void:
	_capture.clear_buffer()
	use.call()
	await get_tree().create_timer(0.7).timeout
	var frames: PackedVector2Array = _capture.get_buffer(_capture.get_frames_available())
	var window: int = int(AudioServer.get_mix_rate() * 0.02)
	var energy: float = 0.0
	var best: float = 0.0
	var peak: float = 0.0
	var last_heard: int = 0
	for i: int in frames.size():
		var power: float = (frames[i].x * frames[i].x + frames[i].y * frames[i].y) * 0.5
		energy += power
		if i >= window:
			energy -= (frames[i - window].x * frames[i - window].x + frames[i - window].y * frames[i - window].y) * 0.5
		best = maxf(best, energy)
		peak = maxf(peak, maxf(absf(frames[i].x), absf(frames[i].y)))
		if power > 0.000001:
			last_heard = i
	print("CHK %-24s 20 ms %6.1f  peak %6.1f dBFS  until %.2f s" % [label, linear_to_db(sqrt(maxf(best, 0.0) / window)), linear_to_db(peak), last_heard / AudioServer.get_mix_rate()])
