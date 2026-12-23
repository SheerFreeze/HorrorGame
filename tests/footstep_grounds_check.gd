extends Node
## In the real level: which ground is where, that the player has their own steps there and the one behind them others,
## and how loud all of them are. Run headless, in real time:
## godot --headless --path . res://tests/footstep_grounds_check.tscn

const PLACES: Dictionary[String, Array] = {
	"great room": [Vector3(6, 0.1, 22), "wood"], "Bedroom 2": [Vector3(12.44, 4.85, 6), "old_wood"],
	"attic": [Vector3(28, 8.6, 16), "old_wood"], "cellar": [Vector3(28, -2.7, 16), "damp"],
	"cellar stair": [Vector3(44.25, -1.2, 20.8), "wood"], "hidden passage": [Vector3(68.78, -2.7, 22.3), "damp"],
	"stairs down": [Vector3(86, -5.5, 22.3), "damp"], "realm": [Vector3(60, -25, 34.9), "stone"],
	"garage": [Vector3(-38, 0.1, 52), "stone"], "lawn": [Vector3(28, 0.1, -12), "grass"], "over the stairs down": [Vector3(88, 0.1, 28), "grass"],
	"turnaround": [Vector3(28, 0.1, 60), "gravel"],
}

## The user's choice: the player keeps the first recordings.
const PLAYER_TAKES: Dictionary[String, String] = {
	"wood": "wood", "old_wood": "wood", "stone": "stone", "damp": "stone", "gravel": "gravel", "grass": "grass",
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
		for kind: String in ["steps", "follower_steps", "follower_run"]:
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
			print("      %-8s %-14s %2d takes, loudest 80 ms %.1f dBFS" % [ground, kind, takes.streams_count, levels[2]])
	_say(all.min() > -30.0 and all.max() < -8.0 and all.max() - all.min() < 9.0, "the grounds are alike in loudness (%.1f to %.1f)" % [all.min(), all.max()])

	for ground: String in PLAYER_TAKES:
		var surface: FootstepSurface = load("res://resources/audio/footsteps/%s.tres" % ground)
		_say(surface.steps.resource_path.get_file() == PLAYER_TAKES[ground] + "_takes.tres" and surface.follower_steps != null and surface.follower_steps != surface.steps, "%s: the player has the %s steps, the follower its own" % [ground, PLAYER_TAKES[ground]])
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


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
