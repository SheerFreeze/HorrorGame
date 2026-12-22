extends Node
## Plays the opening from bed and measures what the player hears of it, next to the rain.
## Run headless, in real time: godot --headless --path . res://tests/opening_sounds_check.tscn

var _log: Array[String] = []
var _started: int = 0


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(50.0).timeout.connect(func() -> void: get_tree().quit(1))
	Progress.clear()
	var level: Node = (load("res://scenes/test/route_test.tscn") as PackedScene).instantiate()
	level.find_children("*", "Entity", true, false)[0].process_mode = Node.PROCESS_MODE_DISABLED
	add_child(level)
	var opening: Opening = level.get_node("Route/Opening")
	opening.longest_wait = 2.0
	var effects: AudioEffectCapture = _listen(&"Effects")
	var rain: AudioEffectCapture = _listen(&"Ambience")
	_started = Time.get_ticks_msec()
	opening.noise_made.connect(_mark.bind("noise"))
	opening.woke_up.connect(_mark.bind("woke"))
	opening.door_started_closing.connect(_mark.bind("closing"))
	opening.door_shut.connect(_mark.bind("shut"))
	opening.door_locked.connect(_mark.bind("locked"))
	var sound: PackedVector2Array = []
	var rain_sound: PackedVector2Array = []
	var ends: Array[bool] = [false]
	opening.finished.connect(func() -> void: ends[0] = true)
	effects.clear_buffer()
	rain.clear_buffer()
	while not ends[0]:
		await get_tree().create_timer(0.1).timeout
		sound.append_array(effects.get_buffer(effects.get_frames_available()))
		rain_sound.append_array(rain.get_buffer(rain.get_frames_available()))
	print("CHK events: " + ", ".join(_log))
	print("CHK rain, whole time: %.1f dBFS" % _level_db(rain_sound, 0, rain_sound.size()))
	var part: int = int(AudioServer.get_mix_rate() * 0.25)
	for from: int in range(0, sound.size() - part, part):
		var db: float = _level_db(sound, from, from + part)
		if db > -80.0:
			print("CHK %5.2f s  %6.1f dBFS" % [from / AudioServer.get_mix_rate(), db])
	get_tree().quit()


func _mark(label: String) -> void:
	_log.append("%s %.2f" % [label, (Time.get_ticks_msec() - _started) / 1000.0])


func _listen(bus: StringName) -> AudioEffectCapture:
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 2.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), capture)
	return capture


func _level_db(frames: PackedVector2Array, from: int, to: int) -> float:
	var energy: float = 0.0
	for i: int in range(from, to):
		energy += (frames[i].x * frames[i].x + frames[i].y * frames[i].y) * 0.5
	return linear_to_db(sqrt(energy / maxi(to - from, 1)))
