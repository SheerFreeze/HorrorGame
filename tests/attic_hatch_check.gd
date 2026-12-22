extends Node3D
## Checks the attic hatch in the upstairs hall: the cord pulls it down, and the ladder can be walked up and down.
## Run headless: godot --headless --path . res://tests/attic_hatch_check.tscn

const ATTIC_FLOOR: float = 8.55
const HALL_FLOOR: float = 4.8

var _failed: int = 0


func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(func() -> void: get_tree().quit(1))
	Progress.clear()
	add_child((load("res://scenes/levels/house/house.tscn") as PackedScene).instantiate())
	await _wait(0.4)
	var hatch: AtticHatch = get_node("House/UpperFloor/AtticHatch")
	var top: Vector3 = hatch.global_position + Vector3(1.3, 0, 0)
	var foot: Vector3 = hatch.global_position + Vector3(-1.85, HALL_FLOOR - hatch.global_position.y, 0)
	_check("shut, the hole is a floor in the attic", absf(_solid_under(hatch.global_position + Vector3(0, 2, 0)) - ATTIC_FLOOR) < 0.02)
	_check("shut, nothing stands in the hall under it", absf(_solid_under(hatch.global_position + Vector3(-0.5, -0.3, 0)) - HALL_FLOOR) < 0.02)
	var eye: Vector3 = Vector3(hatch.global_position.x - 2.2, HALL_FLOOR + 1.7, hatch.global_position.z + 0.6)
	var grip: Vector3 = (hatch.get_node("Hinge/Cord/Grip/Collision") as Node3D).global_position
	_check("the cord can be reached from the hall floor", _aim(eye, grip) == hatch and hatch.get_prompt() == "Pull", "%s, %.2f m away" % [_aim(eye, grip), eye.distance_to(grip)])
	var events: Array[String] = []
	hatch.swing_started.connect(func(opening: bool) -> void: events.append("swing %s" % opening))
	hatch.ladder_dropped.connect(func() -> void: events.append("dropped"))
	hatch.opened.connect(func() -> void: events.append("opened"))
	hatch.key_id = &"attic_pole"
	hatch.interact(null)
	await _wait(0.3)
	_check("locked, it stays up and says so", not hatch.is_open and not hatch.is_moving and hatch.get_prompt() == hatch.locked_message)
	hatch.key_id = &""
	hatch.interact(null)
	await _wait(hatch.swing_seconds + hatch.ladder_seconds + 0.4)
	_check("E on the cord pulls it down", hatch.is_open and events == ["swing true", "dropped", "opened"], str(events))
	var last_step: Node3D = hatch.get_node("Hinge/Lower/Step15")
	_check("the ladder's last step is at the hall floor", last_step.global_position.y > HALL_FLOOR - 0.03 and last_step.global_position.y < HALL_FLOOR + 0.45, "%.2f" % last_step.global_position.y)
	_check("its steps lie level", absf(last_step.global_basis.y.dot(Vector3.UP) - 1.0) < 0.01)
	_check("the hole is open now", _solid_under(hatch.global_position + Vector3(0.9, 2, 0)) < ATTIC_FLOOR - 0.2)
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
	walker.global_position = foot + Vector3(-1.0, 0.05, 0)
	var reached: bool = await _walk(walker, top + Vector3(0.9, 0, 0), 12.0)
	_check("it can be walked up into the attic", reached and absf(walker.global_position.y - ATTIC_FLOOR) < 0.1, "%s" % walker.global_position)
	reached = await _walk(walker, top + Vector3(0.9, 0, -1.5), 4.0)
	_check("up there the attic floor can be walked", reached and absf(walker.global_position.y - ATTIC_FLOOR) < 0.1, "%s" % walker.global_position)
	await _walk(walker, top + Vector3(0.9, 0, 0), 4.0)
	reached = await _walk(walker, foot + Vector3(-1.0, 0, 0), 12.0)
	_check("and back down to the hall", reached and absf(walker.global_position.y - HALL_FLOOR) < 0.1, "%s" % walker.global_position)
	_check("it is remembered as open", Progress.has(hatch.open_id))
	hatch.close()
	await _wait(hatch.swing_seconds + hatch.ladder_seconds + 0.4)
	_check("close() folds it back up and the hole is a floor again", not hatch.is_open and absf(_solid_under(hatch.global_position + Vector3(0, 2, 0)) - ATTIC_FLOOR) < 0.02 and absf(_solid_under(hatch.global_position + Vector3(-0.5, -0.3, 0)) - HALL_FLOOR) < 0.02)
	Progress.clear()
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


## Walks at the player's walking speed toward a point; true when it got within half a metre.
func _walk(walker: CharacterBody3D, to: Vector3, seconds: float) -> bool:
	var frames: int = int(seconds * 60.0)
	for i: int in frames:
		var flat: Vector3 = Vector3(to.x - walker.global_position.x, 0, to.z - walker.global_position.z)
		if flat.length() < 0.25:
			return true
		var move: Vector3 = flat.normalized() * 1.8
		walker.velocity = Vector3(move.x, walker.velocity.y - 9.8 / 60.0 if not walker.is_on_floor() else -0.5, move.z)
		walker.move_and_slide()
		await get_tree().physics_frame
	return false


func _aim(from: Vector3, at: Vector3) -> Node:
	var query := PhysicsRayQueryParameters3D.create(from, from + (at - from).normalized() * 2.0, 3)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var node: Node = hit.get("collider") as Node
	while node != null and not node.has_method("interact"):
		node = node.get_parent()
	return node


func _solid_under(from: Vector3) -> float:
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 8.0, 1))
	return (hit.get("position", Vector3(0, -99, 0)) as Vector3).y


func _check(what: String, is_good: bool, note: String = "") -> void:
	if not is_good:
		_failed += 1
	print("%s  %s%s" % ["ok  " if is_good else "FAIL", what, "" if is_good or note == "" else "  [%s]" % note])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
