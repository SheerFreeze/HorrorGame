extends Node
## Checks wind, creaks and woods in the real level: what is heard outdoors, on the porch, indoors and in the cellar.
## Sounds still missing in ambience.tscn are replaced by plain tones, and it says so.
## Run headless: godot --headless --path . res://tests/ambience_check.tscn

const PLACES: Dictionary[String, Vector3] = {
	"lawn": Vector3(28, 0.1, -12), "front porch": Vector3(28, 0.1, 36), "great room": Vector3(6, 0.1, 25),
	"Bedroom 2": Vector3(12.44, 4.85, 6), "cellar": Vector3(28, -2.6, 16),
}

var _failed: int = 0

@onready var _ambience: Node3D = $Ambience
@onready var _wind: WindSound = $Ambience/Wind


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(90.0).timeout.connect(func() -> void: get_tree().quit(1))
	var level: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	level.get_node("Entity").process_mode = Node.PROCESS_MODE_DISABLED
	# The story is taken out before the level starts: its opening holds the player in bed.
	var route: Node = level.get_node_or_null("Route")
	if route != null:
		route.free()
	add_child(level)
	_fill_empty_slots()
	_wind.blend_time = 0.1
	_wind.lull_db = 0.0
	var player: PlayerController = level.get_node("Player")
	await get_tree().create_timer(0.5).timeout
	for place: String in PLACES:
		player.global_position = PLACES[place]
		await get_tree().create_timer(0.6).timeout
		var outside: float = ($Ambience/Wind/Outside as AudioStreamPlayer).volume_db
		var inside: float = ($Ambience/Wind/Inside as AudioStreamPlayer).volume_db
		var heard: Array[bool] = []
		for maker: OccasionalSounds in _makers():
			heard.append(maker.sound_now())
			($"Ambience".get_node(NodePath(maker.name)).get_node("Player") as AudioStreamPlayer3D).stop()
		print("CHK %-12s wind outside %.1f, inside %.1f dB | creaks %s, woods %s, animals %s" % [place, maxf(outside, -99.0), maxf(inside, -99.0), heard[0], heard[1], heard[2]])
		var is_open: bool = place in ["lawn", "front porch"]
		_expect("%s: the right sounds" % place, heard == ([false, true, true] if is_open else [true, false, false]))
		_expect("%s: the right wind" % place, outside > inside if is_open else inside > outside)
	await _check_places_and_waits(player)
	await _compare_with_rain(player)
	_check_gusts()
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _check_places_and_waits(player: PlayerController) -> void:
	player.global_position = PLACES["great room"]
	await get_tree().create_timer(0.3).timeout
	var creaks: OccasionalSounds = $Ambience/HouseCreaks
	var places: Array[Vector3] = []
	creaks.sounded.connect(func(place: Vector3) -> void: places.append(place))
	var ears: Vector3 = get_viewport().get_camera_3d().global_position
	var is_near: bool = true
	for i: int in 50:
		creaks.sound_now()
		(creaks.get_node("Player") as AudioStreamPlayer3D).stop()
		var gap: Vector3 = places[-1] - ears
		is_near = is_near and Vector2(gap.x, gap.z).length() <= creaks.farthest + 0.1 and Vector2(gap.x, gap.z).length() >= creaks.nearest - 0.1
	_expect("50 creaks at the right distance", is_near)
	places.clear()
	creaks.skip_chance = 0.0
	creaks.shortest_wait = 1.0
	creaks.longest_wait = 1.0
	creaks.takes = _make_tone(300.0, 0.2)
	creaks.hush(0.0)
	creaks._wait_left = 0.5
	await get_tree().create_timer(3.0).timeout
	_expect("comes by itself", places.size() in [2, 3])
	places.clear()
	creaks.hush(5.0)
	await get_tree().create_timer(2.0).timeout
	_expect("hush keeps it silent", places.is_empty())


## The loudest 0.3 s of five of each, next to the rain where they are heard.
func _compare_with_rain(player: PlayerController) -> void:
	for maker: OccasionalSounds in _makers():
		maker.skip_chance = 1.0
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 3.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Ambience"), capture)
	var rain_bus: int = AudioServer.get_bus_index("Rain")
	for place: String in ["great room", "lawn"]:
		player.global_position = PLACES[place]
		await get_tree().create_timer(1.5).timeout
		var wind_db: Array[float] = [_wind.outside_db, _wind.inside_db]
		_wind.outside_db = -80.0
		_wind.inside_db = -80.0
		print("CHK %s: rain %.1f dB" % [place, await _loudest(capture, 1.0)])
		AudioServer.set_bus_mute(rain_bus, true)
		for maker: OccasionalSounds in _makers():
			var levels: PackedStringArray = []
			for i: int in 5:
				(maker.get_node("Player") as AudioStreamPlayer3D).stop()
				if maker.sound_now():
					levels.append("%.0f" % await _loudest(capture, 1.0))
			if not levels.is_empty():
				print("CHK   %s: %s dB" % [maker.name, " ".join(levels)])
				(maker.get_node("Player") as AudioStreamPlayer3D).stop()
		_wind.outside_db = wind_db[0]
		_wind.inside_db = wind_db[1]
		await get_tree().create_timer(0.3).timeout
		print("CHK   strongest wind: %.1f dB" % await _loudest(capture, 1.0))
		AudioServer.set_bus_mute(rain_bus, false)


func _loudest(capture: AudioEffectCapture, seconds: float) -> float:
	await get_tree().create_timer(0.05).timeout
	capture.clear_buffer()
	await get_tree().create_timer(seconds).timeout
	var frames: PackedVector2Array = capture.get_buffer(capture.get_frames_available())
	var window: int = int(AudioServer.get_mix_rate() * 0.3)
	var energy: float = 0.0
	var best: float = 0.0
	for i: int in frames.size():
		energy += (frames[i].x * frames[i].x + frames[i].y * frames[i].y) * 0.5
		if i >= window:
			energy -= (frames[i - window].x * frames[i - window].x + frames[i - window].y * frames[i - window].y) * 0.5
		best = maxf(best, energy)
	return maxf(linear_to_db(sqrt(best / window)), -99.0)


func _check_gusts() -> void:
	var low: float = 1.0
	var high: float = 0.0
	for i: int in 600:
		_wind._time = i
		low = minf(low, _wind.get_gust())
		high = maxf(high, _wind.get_gust())
	print("CHK gusts over 10 minutes: %.2f to %.2f" % [low, high])
	_expect("the wind rises and falls", low < 0.3 and high > 0.7)


func _makers() -> Array[OccasionalSounds]:
	return [$Ambience/HouseCreaks, $Ambience/WoodsCreaks, $Ambience/Animals]


func _fill_empty_slots() -> void:
	for maker: OccasionalSounds in _makers():
		if maker.takes == null:
			print("CHK %s: empty in the game, a tone stands in" % maker.name)
			maker.takes = _make_tone(300.0, 0.5)
	for wind: AudioStreamPlayer in [$Ambience/Wind/Outside, $Ambience/Wind/Inside]:
		if wind.stream == null:
			print("CHK wind %s: empty in the game" % wind.name)


func _make_tone(hertz: float, seconds: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(int(48000 * seconds) * 2)
	for i: int in data.size() / 2:
		data.encode_s16(i * 2, int(9000.0 * sin(TAU * hertz * i / 48000.0)))
	var tone := AudioStreamWAV.new()
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate = 48000
	tone.data = data
	return tone


func _expect(what: String, is_so: bool) -> void:
	print("%s %s" % ["  ok " if is_so else "FAIL", what])
	if not is_so:
		_failed += 1
