extends Node3D
## Checks the attic's monster where it stands in the maze: it sleeps until the player is near or the
## flashlight is on it, follows them round the corners and catches a walk, three shots drop it for good,
## and it goes back and stands again when it loses them.
## Run headless: godot --headless --path . --fixed-fps 60 res://tests/attic_thing_check.tscn

const FLOOR: float = 8.55

var _failed: int = 0
var _plan: Dictionary
var _way: Array[Vector3] = []
var _player: PlayerController
var _house: Node3D
var _thing: AtticThing


func _ready() -> void:
	get_tree().create_timer(170.0).timeout.connect(func() -> void: get_tree().quit(1))
	_plan = JSON.parse_string(FileAccess.get_file_as_string("res://tests/attic_maze.json"))
	var spot: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/attic_thing.json"))
	_find_way(Vector2i(spot["cell"][0], spot["cell"][1]))
	_player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	(_player.get_node("Death") as Node).set("listen_to_enemies", false)
	add_child(_player)
	_player.set_physics_process(false)
	var flashlight: Flashlight = _player.find_children("*", "Flashlight", true, false)[0]

	# Asleep.
	await _fresh()
	_put_player(_way[-1])
	await _wait(1.5)
	_check("it stands asleep at its dead end, back to the way in", _thing.state == AtticThing.State.ASLEEP and (-_thing.global_basis.z).dot((_way[1] - _way[0]).normalized()) < -0.9)

	# The flashlight.
	_thing.wake_distance = 0.5
	_put_player(_way[1])
	_look_at_thing()
	await _wait(1.5)
	_check("the player near it in the dark, further than its waking distance, does not wake it", _thing.state == AtticThing.State.ASLEEP)
	flashlight.turn_on()
	_player.rotation.y += PI
	await _wait(1.5)
	_check("nor does a flashlight pointed the other way", _thing.state == AtticThing.State.ASLEEP)
	_look_at_thing()
	await _wait(1.5)
	_check("the flashlight on it wakes it", _thing.state != AtticThing.State.ASLEEP, str(_thing.state))

	# Near, then the chase.
	await _fresh()
	flashlight.call("_set_on", false)
	var caught: Array[int] = [0]
	_thing.caught_player.connect(func() -> void: caught[0] += 1)
	_put_player(_way[1])
	await _wait(0.3)
	_check("the player within its waking distance wakes it", _thing.state == AtticThing.State.TURNING, str(_thing.state))
	var walked: float = await _walk_away(1.8, 60.0, caught)
	_check("it follows round the corners and catches a walking player", caught[0] == 1 and walked > 6.0, "caught %d after %.1f m" % [caught[0], walked])

	await _fresh()
	caught[0] = 0
	_thing.caught_player.connect(func() -> void: caught[0] += 1)
	_put_player(_way[1])
	await _wait(0.3)
	walked = await _walk_away(3.2, 60.0, caught)
	_check("a sprinting player gets away to the end of the way", caught[0] == 0 and _thing.global_position.distance_to(_player.global_position) > 3.0, "caught %d, gap %.1f" % [caught[0], _thing.global_position.distance_to(_player.global_position)])

	# Losing them.
	_thing.give_up_seconds = 2.0
	var stood: Array[int] = [0]
	_thing.stood_again.connect(func() -> void: stood[0] += 1)
	_player.global_position = Vector3(50.0, 4.8, 13.0)
	for i: int in 60 * 60:
		if stood[0] > 0:
			break
		await get_tree().physics_frame
	_check("losing them it walks back and stands again", stood[0] == 1 and _thing.global_position.distance_to(_way[0]) < 0.6 and _thing.state == AtticThing.State.ASLEEP, "%s %s" % [_thing.global_position, _way[0]])

	# Shots.
	await _fresh()
	_thing.take_shot(_thing.global_position + Vector3(0, 1.2, 0), Vector3.FORWARD)
	_check("a shot wakes it", _thing.state == AtticThing.State.TURNING and _thing.health == 2)
	_thing.take_shot(_thing.global_position, Vector3.FORWARD)
	_check("two shots leave it up", _thing.state != AtticThing.State.DEAD and _thing.collision_layer == 8)
	_thing.take_shot(_thing.global_position, Vector3.FORWARD)
	_check("the third drops it", _thing.state == AtticThing.State.DEAD and _thing.collision_layer == 0 and Progress.has(&"attic_thing_01_dead"))
	_house.queue_free()
	await get_tree().process_frame
	_house = (load("res://scenes/levels/house/house.tscn") as PackedScene).instantiate()
	add_child(_house)
	_thing = _house.get_node("AtticMaze/Monsters/AtticThing01")
	await _wait(0.3)
	_put_player(_way[1])
	await _wait(1.0)
	_check("it stays down when the level starts again", _thing.state == AtticThing.State.DEAD)
	Progress.clear()
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _fresh() -> void:
	if _house != null:
		_house.queue_free()
		await get_tree().process_frame
	Progress.clear()
	_house = (load("res://scenes/levels/house/house.tscn") as PackedScene).instantiate()
	add_child(_house)
	_thing = _house.get_node("AtticMaze/Monsters/AtticThing01")
	_thing.restart_when_caught = false
	_way[0] = _thing.global_position
	await _wait(0.3)


## The squares from the monster's dead end back to the hatch, as points on the floor.
func _find_way(from: Vector2i) -> void:
	var open_edges: Dictionary[Vector2i, Array] = {}
	for edge: Array in _plan["open"]:
		var a := Vector2i(edge[0][0], edge[0][1])
		var b := Vector2i(edge[1][0], edge[1][1])
		open_edges.get_or_add(a, []).append(b)
		open_edges.get_or_add(b, []).append(a)
	var goal := Vector2i(_plan["path"][0][0], _plan["path"][0][1])
	var key := Vector2i(_plan["path"][-1][0], _plan["path"][-1][1])
	var came: Dictionary[Vector2i, Vector2i] = {goal: goal}
	var queue: Array[Vector2i] = [goal]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for other: Vector2i in open_edges.get(cell, []):
			if not came.has(other) and not (cell == goal and other == key):
				came[other] = cell
				queue.append(other)
	var at: Vector2i = from
	while true:
		_way.append(Vector3(_plan["x0"] + (at.x + 0.5) * _plan["cell"], FLOOR, _plan["z0"] + (at.y + 0.5) * _plan["cell"]))
		if at == goal:
			break
		at = came[at]
	# Not into the hatch's hole.
	_way[-1] = Vector3(56.3, FLOOR, 11.0)


func _put_player(at: Vector3) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO


func _look_at_thing() -> void:
	var way: Vector3 = _thing.global_position - _player.global_position
	_player.rotation.y = atan2(-way.x, -way.z)


## Moves the player along the way to the hatch at a speed. Returns how far they got.
func _walk_away(speed: float, seconds: float, caught: Array[int]) -> float:
	var walked: float = 0.0
	var next: int = 2
	for i: int in int(seconds * 60.0):
		if caught[0] > 0 or next >= _way.size():
			break
		var gap: Vector3 = _way[next] - _player.global_position
		var step: float = speed / 60.0
		if gap.length() <= step:
			_player.global_position = _way[next]
			next += 1
		else:
			_player.global_position += gap.normalized() * step
		walked += step
		await get_tree().physics_frame
	return walked


func _wait(seconds: float) -> void:
	for i: int in int(seconds * 60.0):
		await get_tree().physics_frame


func _check(what: String, is_good: bool, note: String = "") -> void:
	if not is_good:
		_failed += 1
	print("%s  %s%s" % ["ok  " if is_good else "FAIL", what, "" if is_good or note == "" else "  [%s]" % note.left(300)])
