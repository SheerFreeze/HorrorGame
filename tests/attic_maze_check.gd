extends Node3D
## Checks the attic maze against its plan (tests/attic_maze.json): every passage is open, every wall is shut, there is
## room to stand, the way through can be walked from the hatch to the key, and the shortcut is blocked.
## Run headless: godot --headless --path . --fixed-fps 60 res://tests/attic_maze_check.tscn

const FLOOR: float = 8.55

var _failed: int = 0
var _plan: Dictionary


func _ready() -> void:
	get_tree().create_timer(120.0).timeout.connect(func() -> void: get_tree().quit(1))
	_plan = JSON.parse_string(FileAccess.get_file_as_string("res://tests/attic_maze.json"))
	add_child((load("res://scenes/levels/house/house.tscn") as PackedScene).instantiate())
	await get_tree().create_timer(0.5).timeout
	var used: Dictionary[Vector2i, bool] = {}
	for cell: Array in _plan["used"]:
		used[Vector2i(cell[0], cell[1])] = true
	var open_edges: Dictionary[String, bool] = {}
	for edge: Array in _plan["open"]:
		open_edges[_key(Vector2i(edge[0][0], edge[0][1]), Vector2i(edge[1][0], edge[1][1]))] = true
	var blocked_passages: Array[String] = []
	var open_walls: Array[String] = []
	var low: Array[String] = []
	var walls: int = 0
	for cell: Vector2i in used:
		if _headroom(_middle(cell)) < 1.82:
			low.append("%s %.2f" % [cell, _headroom(_middle(cell))])
		for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var other: Vector2i = cell + step
			if not used.has(other):
				continue
			var is_open: bool = open_edges.has(_key(cell, other))
			var hit: bool = _blocked(_middle(cell), _middle(other))
			if is_open and hit:
				blocked_passages.append("%s-%s" % [cell, other])
			elif not is_open:
				walls += 1
				if not hit:
					open_walls.append("%s-%s" % [cell, other])
	_check("all %d passages of the plan are open" % open_edges.size(), blocked_passages.is_empty(), str(blocked_passages))
	_check("all %d walls between squares are shut" % walls, open_walls.is_empty(), str(open_walls))
	_check("every one of the %d squares has room to stand" % used.size(), low.is_empty(), str(low))
	var outside: bool = true
	for cell: Vector2i in used:
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not used.has(cell + step) and not _blocked(_middle(cell), _middle(cell + step)):
				outside = false
	_check("no square opens onto the rest of the attic or a solid part", outside)
	var path: Array = _plan["path"]
	var start: Vector2i = Vector2i(path[0][0], path[0][1])
	var goal: Vector2i = Vector2i(path[-1][0], path[-1][1])
	_check("the key's square is beside the hatch's but shut off from it", start.distance_to(goal) == 1.0 and _blocked(_middle(start), _middle(goal)))
	_check("what shuts it off is the one piece to push aside", _first_hit(_middle(start) + Vector3(1.05, 0, 0), _middle(goal) + Vector3(1.05, 0, 0)) == get_node("House/AtticMaze/Shortcut/Blocker"), str(_first_hit(_middle(start) + Vector3(1.05, 0, 0), _middle(goal) + Vector3(1.05, 0, 0))))
	var hatch: AtticHatch = get_node("House/UpperFloor/AtticHatch")
	hatch.open()
	await get_tree().create_timer(hatch.swing_seconds + hatch.ladder_seconds + 0.3).timeout
	var walker := CharacterBody3D.new()
	walker.floor_max_angle = 0.96
	walker.floor_snap_length = 0.3
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.2
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	walker.add_child(shape)
	add_child(walker)
	walker.global_position = Vector3(51.4, 4.85, 12.0)
	var up: bool = await _walk(walker, Vector3(56.2, 0, 12.0), 12.0)
	_check("the ladder comes up inside the maze", up and absf(walker.global_position.y - FLOOR) < 0.1, str(walker.global_position))
	var walked: bool = true
	# The first square holds the hatch's hole: leave it along the side the ladder comes up on.
	await _walk(walker, Vector3(56.2, 0, 10.8), 4.0)
	for cell: Array in path.slice(1):
		if not await _walk(walker, _middle(Vector2i(cell[0], cell[1])), 6.0):
			walked = false
			print("      stuck going to ", cell, " at ", walker.global_position)
			break
	_check("the way through can be walked from the hatch to the key (%d squares)" % path.size(), walked and walker.global_position.distance_to(_middle(goal) + Vector3(0, -1.0, 0)) < 0.6, str(walker.global_position))
	var spots: Node = get_node("House/AtticMaze/Spots")
	var bad: Array[String] = []
	for spot: Node3D in spots.get_children():
		if _headroom(spot.global_position + Vector3(0, 1.0, 0)) < 1.8 or absf(_floor_under(spot.global_position + Vector3(0, 1.0, 0)) - FLOOR) > 0.05:
			bad.append(spot.name)
	_check("all %d marked spots stand in open floor" % spots.get_child_count(), bad.is_empty() and spots.get_child_count() == _plan["tips"].size(), str(bad))
	# The walker now stands in the key's square.
	Progress.clear()
	var key: Node3D = get_node("House/AtticMaze/KeyPlace/Key")
	_check("the key lies within reach of its square", key.global_position.distance_to(walker.global_position) < 2.2 and key.global_position.y - FLOOR < 1.2, str(key.global_position))
	key.call("interact", walker)
	_check("taking it gives one of the cellar door's keys", Progress.has(&"cellar_key_house_1"))
	var blocker: OneSideMovable = get_node("House/AtticMaze/Shortcut/Blocker")
	var hatch_side := Node3D.new()
	add_child(hatch_side)
	hatch_side.global_position = _middle(start) + Vector3(1.0, 0, 0)
	var refusals: Array[int] = [0]
	blocker.refused.connect(func() -> void: refusals[0] += 1)
	blocker.interact(hatch_side)
	await get_tree().create_timer(blocker.seconds + 0.3).timeout
	_check("from the hatch side it does not move", refusals[0] == 1 and not blocker.is_moved and _blocked(_middle(start) + Vector3(1.05, 0, 0), _middle(goal) + Vector3(1.05, 0, 0)))
	blocker.interact(walker)
	await get_tree().create_timer(blocker.seconds + 0.3).timeout
	_check("from the key side it moves and stays moved", blocker.is_moved and Progress.has(&"attic_shortcut_open"))
	var back: bool = await _walk(walker, _middle(goal) + Vector3(0.75, 0, 0), 4.0) and await _walk(walker, Vector3(56.3, 0, 12.3), 6.0)
	_check("then it is a few steps back to the top of the ladder", back, str(walker.global_position))
	back = await _walk(walker, Vector3(52.0, 0, 12.0), 10.0)
	_check("and down the ladder to the hall", back and walker.global_position.y < 5.2, str(walker.global_position))
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _middle(cell: Vector2i) -> Vector3:
	return Vector3(_plan["x0"] + (cell.x + 0.5) * _plan["cell"], FLOOR + 1.0, _plan["z0"] + (cell.y + 0.5) * _plan["cell"])


func _key(a: Vector2i, b: Vector2i) -> String:
	return "%s|%s" % ([a, b] if a < b else [b, a])


func _first_hit(from: Vector3, to: Vector3) -> Node:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).get("collider") as Node


## Whether a body as wide as the player is stopped between two points.
func _blocked(from: Vector3, to: Vector3) -> bool:
	var side: Vector3 = (to - from).normalized().cross(Vector3.UP) * 0.25
	for offset: Vector3 in [Vector3.ZERO, side, -side]:
		if _first_hit(from + offset, to + offset) != null:
			return true
	return false


func _headroom(at: Vector3) -> float:
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.UP * 10.0, 1))
	return (hit.get("position", at + Vector3.UP * 10.0) as Vector3).y - FLOOR


func _floor_under(at: Vector3) -> float:
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 6.0, 1))
	return (hit.get("position", Vector3(0, -99, 0)) as Vector3).y


func _walk(walker: CharacterBody3D, to: Vector3, seconds: float) -> bool:
	for i: int in int(seconds * 60.0):
		var flat: Vector3 = Vector3(to.x - walker.global_position.x, 0, to.z - walker.global_position.z)
		if flat.length() < 0.25:
			return true
		var move: Vector3 = flat.normalized() * 1.8
		walker.velocity = Vector3(move.x, -0.5 if walker.is_on_floor() else walker.velocity.y - 9.8 / 60.0, move.z)
		walker.move_and_slide()
		await get_tree().physics_frame
	return false


func _check(what: String, is_good: bool, note: String = "") -> void:
	if not is_good:
		_failed += 1
	print("%s  %s%s" % ["ok  " if is_good else "FAIL", what, "" if is_good or note == "" else "  [%s]" % note.left(300)])
