extends Node
## Checks the stairs down to the realm: the player can walk them, and loading and taking away are spread over frames.
## Run headless: godot --headless --fixed-fps 60 --path . res://tests/descent_check.tscn

const LEVEL: PackedScene = preload("res://scenes/test/descent_test.tscn")

var _failed: int = 0
var _level: Node3D
var _player: PlayerController
var _descent: Descent
var _events: Array[String] = []
## The most nodes that left the house, and the most parts that came, in one frame.
var _most_gone: int = 0
var _most_came: int = 0
var _frames_going: int = 0
var _steps: int = 0


func _ready() -> void:
	get_tree().create_timer(230.0).timeout.connect(func() -> void:
		print("FAIL  ran out of time")
		get_tree().quit(1))
	Progress.clear()
	_level = LEVEL.instantiate()
	add_child(_level)
	_player = _level.get_node("Player")
	_descent = _level.get_node("Descent")
	for event: String in ["load_started", "way_back_closed", "attack_point_reached", "realm_ready", "arrived", "unload_finished"]:
		_descent.connect(event, func() -> void: _events.append(event))
	var ambush: StairAmbush = _descent.get_node("Ambush")
	var creature: Node3D = ambush.get_node("Creature")
	var glow: Light3D = ambush.get_node("Glow")
	var light: Flashlight = _player.flashlight
	light.turn_on()
	ambush.reached_player.connect(func() -> void: _events.append("reached_player"))
	ambush.creature_stepped.connect(func(_place: Vector3) -> void: _steps += 1)
	_watch()
	await _wait(0.5)
	var realm: Node3D = _descent.get_node("Realm")
	var house: Node = _level.get_node("StandInHouse")
	var pieces: int = _count(house)
	_check("nothing happens before the player moves", _events.is_empty() and realm.get_child_count() == 0)
	_check("the seal is open and the bottom is shut at the start", not _blocks("Seal") and _blocks("EndWall"))

	var point: Callable = func(name: String) -> Vector3: return (_descent.get_node("Points/" + name) as Node3D).global_position
	var top: Vector3 = _descent.to_global(Vector3(2.6, 0, 0))
	_check("walks to the top of the stairs", await _walk([top]))
	_check("loading has started there", _events.has("load_started"))
	var landing_1: Vector3 = _descent.to_global(Vector3(12.6, -5.04, 0))
	_check("walks down the first flight", await _walk([landing_1], 20.0), "at %s" % _player.global_position)
	_check("the house is all still there on the first flight", _count(house) == pieces and not _events.has("way_back_closed"))
	var landing_2: Vector3 = _descent.to_global(Vector3(12.6, -11.16, 12.6))
	_check("walks down the second flight", await _walk([landing_2], 20.0), "at %s" % _player.global_position)
	_check("the realm is in before the second bend, both parts", _events.has("realm_ready") and realm.get_child_count() == 2, str(_events))
	_check("never two parts in one frame", _most_came == 1, str(_most_came))
	_check("the bottom has opened", not _blocks("EndWall"))
	_check("the way back is still open on the second landing", not _blocks("Seal"))
	_check("the flashlight flickers by now, but still shines", ambush.is_flickering and light.flicker_always and not light.is_blacked_out() and not creature.visible)
	_check("walks on to the attack point", await _walk([point.call("AttackPoint")], 20.0), "at %s" % _player.global_position)
	_check("the way back closed first, then the attack point", _events.find("way_back_closed") >= 0 and _events.find("way_back_closed") < _events.find("attack_point_reached"), str(_events))
	_check("the seal is shut", _blocks("Seal"))
	_check("the flashlight has failed and the glow is coming up", light.is_blacked_out() and ambush.has_flashlight_failed and glow.visible)
	_check("the flicker got worse on the way", light.flicker_rate > 2.0, str(light.flicker_rate))
	var first_gap: float = ambush.creature_distance()
	_check("the creature is there, well below", creature.visible and first_gap > 5.0 and creature.global_position.y < _player.global_position.y - 2.0, str(first_gap))
	await _wait(5.0)
	var gap: float = ambush.creature_distance()
	_check("it comes up slowly", gap < first_gap - 1.0 and gap > first_gap - 3.0, "%.2f then %.2f" % [first_gap, gap])
	_check("the flashlight stays dark", light.is_blacked_out())
	_check("the glow stays faint", glow.light_energy > 0.0 and glow.light_energy <= ambush.glow_energy + 0.001, str(glow.light_energy))
	var waited: float = 0.0
	while not ambush.has_reached_player and waited < 40.0:
		await _wait(0.5)
		waited += 0.5
	_check("it reaches the player and stops", ambush.has_reached_player and _events.has("reached_player") and ambush.creature_distance() <= ambush.catch_distance + 0.1, "%.1f s, %.2f m" % [waited, ambush.creature_distance()])
	_check("its steps were told", _steps > 5, str(_steps))
	ambush.end()
	await _wait(1.2)
	_check("ending it puts the flashlight back", not light.is_blacked_out() and not light.flicker_always and is_equal_approx(light.flicker_rate, 1.0) and not creature.visible, str(light.flicker_rate))
	var bottom: Vector3 = point.call("Arrival")
	_check("walks to the bottom", await _walk([bottom], 20.0), "at %s" % _player.global_position)
	_check("arrived", _events.has("arrived"))
	await _wait(1.0)
	_check("the house is gone", not is_instance_valid(house) and _events.has("unload_finished"))
	_check("it went a few pieces at a time", _most_gone <= 12 and _frames_going >= 10, "%d at most in a frame, over %d frames, %d nodes" % [_most_gone, _frames_going, pieces])
	_check("walks out onto the realm's floor", await _walk([realm.to_global(Vector3(-4.0, 0, 0))], 12.0), "at %s" % _player.global_position)
	_check("stands on it", _player.is_on_floor() and absf(_player.global_position.y - realm.global_position.y) < 0.2, str(_player.global_position.y))
	_check("cannot go back up past the seal", not await _walk([landing_2, landing_1, top], 45.0))
	Input.action_release("move_forward")
	Input.action_release("sprint")
	print("events: %s" % str(_events))
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


## Counts, every frame, how much came and went.
func _watch() -> void:
	var house: Node = _level.get_node("StandInHouse")
	var realm: Node = _descent.get_node("Realm")
	var before: int = _count(house)
	var parts: int = 0
	while is_instance_valid(_descent):
		await get_tree().process_frame
		var now: int = _count(house) if is_instance_valid(house) else 0
		if now < before:
			_most_gone = maxi(_most_gone, before - now)
			_frames_going += 1
		before = now
		_most_came = maxi(_most_came, realm.get_child_count() - parts)
		parts = realm.get_child_count()


func _count(node: Node) -> int:
	return node.find_children("*", "", true, false).size() + 1


func _blocks(wall: String) -> bool:
	var shape: CollisionShape3D = _descent.get_node(wall + "/Collision")
	return not shape.disabled and (_descent.get_node(wall) as Node3D).visible


## Walks with the real keys, as a player would, sprinting. False if a point is not reached in time.
func _walk(points: Array[Vector3], seconds: float = 12.0) -> bool:
	Input.action_press("sprint")
	for target: Vector3 in points:
		var left: float = seconds
		while Vector2(_player.global_position.x - target.x, _player.global_position.z - target.z).length() > 0.35 or absf(_player.global_position.y - target.y) > 1.2:
			_player.rotation.y = atan2(_player.global_position.x - target.x, _player.global_position.z - target.z)
			Input.action_press("move_forward")
			await get_tree().physics_frame
			left -= 1.0 / Engine.physics_ticks_per_second
			if left <= 0.0:
				Input.action_release("move_forward")
				return false
	Input.action_release("move_forward")
	return true


func _check(what: String, is_good: bool, note: String = "") -> void:
	if not is_good:
		_failed += 1
	print("%s  %s%s" % ["ok  " if is_good else "FAIL", what, "" if is_good or note == "" else "  [%s]" % note])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
