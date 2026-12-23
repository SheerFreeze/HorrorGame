extends Node
## In the real level: which ground is where, how loud each ground's walking, running and landing takes are,
## and that the cellar rings. Run headless, in real time:
## godot --headless --path . res://tests/footstep_grounds_check.tscn

const PLACES: Dictionary[String, Array] = {
	"great room": [Vector3(6, 0.1, 22), "wood"], "Bedroom 2": [Vector3(12.44, 4.85, 6), "old_wood"],
	"attic": [Vector3(28, 8.6, 16), "old_wood"], "cellar": [Vector3(28, -2.7, 16), "damp"],
	"cellar stair": [Vector3(44.25, -1.2, 20.8), "wood"], "hidden passage": [Vector3(68.78, -2.7, 22.3), "damp"],
	"stairs down": [Vector3(86, -5.5, 22.3), "damp"], "realm": [Vector3(60, -25, 34.9), "stone"],
	"garage": [Vector3(-38, 0.1, 52), "stone"], "lawn": [Vector3(28, 0.1, -12), "grass"], "over the stairs down": [Vector3(88, 0.1, 28), "grass"],
	"turnaround": [Vector3(28, 0.1, 60), "gravel"],
}

var _failed: int = 0
var _heard := AudioEffectCapture.new()


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(85.0).timeout.connect(func() -> void: get_tree().quit(1))
	var level: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	# The story is taken out before the level starts: its opening holds the player in bed.
	var route: Node = level.get_node_or_null("Route")
	if route != null:
		route.free()
	level.get_node("Entity").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(level)
	var player: PlayerController = level.get_node("Player")
	var feet: Footsteps = player.get_node("Footsteps")
	_heard.buffer_length = 2.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Footsteps"), _heard)
	await get_tree().create_timer(1.0).timeout
	player.set_physics_process(false)
	feet.set_physics_process(false)

	for place: String in PLACES:
		player.global_position = PLACES[place][0]
		await get_tree().physics_frame
		await get_tree().physics_frame
		var found: String = feet.current_surface().resource_path.get_file().get_basename()
		_say(found == PLACES[place][1], "%s: %s" % [place, found])

	var speaker := AudioStreamPlayer.new()
	speaker.bus = &"Footsteps"
	add_child(speaker)
	var all: Array[float] = []
	for ground: String in ["wood", "old_wood", "stone", "damp", "grass", "gravel"]:
		var surface: FootstepSurface = load("res://resources/audio/footsteps/%s.tres" % ground)
		for kind: String in ["steps", "run", "land"]:
			var takes: AudioStreamRandomizer = surface.get(kind)
			if takes == null:
				continue
			speaker.stream = takes
			var levels: Array[float] = []
			for i: int in 5:
				_heard.clear_buffer()
				speaker.play()
				await get_tree().create_timer(0.45).timeout
				levels.append(_loudest(80.0))
			levels.sort()
			all.append(levels[2])
			print("      %-8s %-5s %2d takes, loudest 80 ms %.1f dBFS" % [ground, kind, takes.streams_count, levels[2]])
	_say(all.min() > -30.0 and all.max() < -8.0 and all.max() - all.min() < 9.0, "the grounds are alike in loudness (%.1f to %.1f)" % [all.min(), all.max()])

	player.global_position = PLACES["turnaround"][0]
	await get_tree().physics_frame
	feet._play(0.0, true)
	_say(_last(feet) == feet.current_surface().land, "landing on gravel has its own takes")
	var dry: float = await _tail(feet, player, "garage")
	var wet: float = await _tail(feet, player, "cellar")
	_say(wet > dry + 10.0 and wet > -75.0, "the cellar rings on after a step (%.1f dBFS against %.1f in the garage)" % [wet, dry])
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


## What is left 0.55 to 0.8 s after a step there: every take is over by then.
func _tail(feet: Footsteps, player: PlayerController, place: String) -> float:
	player.global_position = PLACES[place][0]
	await get_tree().create_timer(1.5).timeout
	feet._play(0.0)
	await get_tree().create_timer(0.55).timeout
	_heard.clear_buffer()
	await get_tree().create_timer(0.25).timeout
	return _loudest(200.0)


func _last(feet: Footsteps) -> AudioStream:
	return feet._players[(feet._next_player + feet._players.size() - 1) % feet._players.size()].stream


func _loudest(milliseconds: float) -> float:
	var frames: PackedVector2Array = _heard.get_buffer(_heard.get_frames_available())
	var window: int = int(AudioServer.get_mix_rate() * milliseconds / 1000.0)
	var energy: float = 0.0
	var best: float = 0.0
	for i: int in frames.size():
		energy += frames[i].x * frames[i].x
		if i >= window:
			energy -= frames[i - window].x * frames[i - window].x
		best = maxf(best, energy)
	return maxf(linear_to_db(sqrt(best / window)), -120.0)


func _say(good: bool, what: String) -> void:
	print("%s %s" % ["CHK " if good else "FAIL", what])
	if not good:
		_failed += 1
