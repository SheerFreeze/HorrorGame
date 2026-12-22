extends Node
## Walks the real player over each surface and prints what the footsteps did.
## Run headless: godot --headless --path . res://tests/footsteps_check.tscn
## One part only, or three runs side by side: add -- surfaces, -- wood or -- grass

var _steps: int = 0
var _failed: int = 0

var _player: PlayerController
var _feet: Footsteps
var _rain: RainSound


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(150.0).timeout.connect(func() -> void: get_tree().quit(1))
	# The story is taken out before the level starts: its opening holds the player in bed.
	var level: Node = (load("res://scenes/test/sound_test.tscn") as PackedScene).instantiate()
	var route: Node = level.get_node_or_null("Main/Route")
	if route != null:
		route.free()
	add_child(level)
	_player = level.get_node("Main/Player")
	_feet = _player.get_node("Footsteps")
	_rain = level.get_node("Main/RainSound")
	_feet.stepped.connect(func(_p: Vector3, _g: PlayerController.Gait, _l: float) -> void: _steps += 1)
	await _wait(20)
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 5.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Footsteps"), capture)
	if _is_wanted("surfaces"):
		await _check_surfaces()
	await _check_gaits(capture)
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


## Every part, unless some are named.
func _is_wanted(part: String) -> bool:
	var named: PackedStringArray = OS.get_cmdline_user_args()
	return named.is_empty() or named.has(part)


func _check_surfaces() -> void:
	await _surface("turnaround", Vector3(28, 0.1, 60))
	await _surface("back lawn", Vector3(28, 0.1, -12))
	await _surface("orchard side", Vector3(85, 0.1, 10))
	await _surface("cellar stair", Vector3(44.25, -1.2, 20.8))
	await _surface("front porch", Vector3(28, 0.1, 36))
	await _surface("left porch", Vector3(-3.6, 0.1, 20))
	await _surface("right porch", Vector3(60.7, 0.1, 20))
	await _surface("great room", Vector3(6, 0.1, 22))
	await _surface("Bedroom 2", Vector3(12.44, 4.85, 6))
	await _surface("cellar", Vector3(28, -2.6, 16))
	await _surface("garage", Vector3(-38, 0.1, 52))
	await _surface("barn", Vector3(115, 0.1, -55))
	for road: String in ["Road_Driveway", "Road_Service", "Road_GarageSpur"]:
		var path: Path3D = $SoundTest/Main/Property/Roads.get_node(road)
		var middle: Vector3 = path.to_global(path.curve.sample_baked(path.curve.get_baked_length() * 0.5))
		await _surface(road, middle + Vector3.UP * 0.4)
	# Against a wall: hold forward, no movement.
	_put(Vector3(6, 0.1, 22))
	Input.action_press("move_left")
	await _wait(360)
	_steps = 0
	await _wait(120)
	Input.action_release("move_left")
	print("CHK pushing against a wall: %d steps, speed %.2f" % [_steps, _player.get_real_velocity().length()])
	_steps = 0
	await _wait(120)
	print("CHK standing still: %d steps" % _steps)
	_put(Vector3(28, 2.0, 60))
	await _wait(90)
	print("CHK dropped from 2 m: %d landing sound" % _steps)


func _check_gaits(capture: AudioEffectCapture) -> void:
	for spot: Array in [["wood", Vector3(28, 0.1, 36)], ["grass", Vector3(28, 0.1, -12)]]:
		if not _is_wanted(spot[0]):
			continue
		for actions: Array in [["move_right"], ["move_right", "sprint"], ["move_right", "crouch"], ["move_right", "crawl"]]:
			await _gait(spot[0], spot[1], actions, capture)


func _wait(frames: int) -> void:
	for i: int in frames:
		await get_tree().physics_frame


func _put(at: Vector3) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO


func _surface(label: String, at: Vector3) -> void:
	_put(at)
	await _wait(40)
	var surface: FootstepSurface = _feet.current_surface()
	var rain: RainZone = _rain.current_zone()
	print("CHK %-16s -> %-7s rain zone %-14s%s" % [label, surface.resource_path.get_file().get_basename(), rain.name if rain != null else &"open air", "" if _player.is_on_floor() else "  (NOT ON FLOOR)"])


func _gait(label: String, at: Vector3, actions: Array, capture: AudioEffectCapture) -> void:
	_put(at)
	for action: String in actions:
		Input.action_press(action)
	await _wait(60)
	_steps = 0
	capture.clear_buffer()
	await _wait(180)
	var frames: PackedVector2Array = capture.get_buffer(capture.get_frames_available())
	var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	for action: String in actions:
		Input.action_release(action)
	# Level of the loudest 80 ms, and the peak.
	var window: int = int(AudioServer.get_mix_rate() * 0.08)
	var energy: float = 0.0
	var best: float = 0.0
	var peak: float = 0.0
	for i: int in frames.size():
		energy += frames[i].x * frames[i].x
		if i >= window:
			energy -= frames[i - window].x * frames[i - window].x
		best = maxf(best, energy)
		peak = maxf(peak, absf(frames[i].x))
	print("CHK %-6s %-22s %.2f m/s  %.1f steps/s  80 ms %.1f dBFS  peak %.1f dBFS" % [label, "+".join(actions), speed, _steps / 3.0, linear_to_db(sqrt(best / window)), linear_to_db(peak)])
	if speed < 0.3 or _steps == 0 or peak <= 0.0:
		_failed += 1
		print("FAIL %s %s: no walking or nothing heard. Is something in the way?" % [label, "+".join(actions)])
	await _wait(60)
