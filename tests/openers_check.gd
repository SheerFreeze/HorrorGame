extends Node3D
## Checks drawers and cabinet doors: they open and shut with E, hide what is in them while shut, and can be locked.
## Run headless: godot --headless --path . res://tests/openers_check.tscn

const DRESSER: PackedScene = preload("res://scenes/props/furniture/bedroom/dresser.tscn")
const COUNTER: PackedScene = preload("res://scenes/props/furniture/kitchen/counter.tscn")
const BATTERY: PackedScene = preload("res://scenes/props/items/battery.tscn")

var _failed: int = 0


func _ready() -> void:
	get_tree().create_timer(40.0).timeout.connect(func() -> void: get_tree().quit(1))
	Progress.clear()
	var dresser: Node3D = DRESSER.instantiate()
	add_child(dresser)
	var counter: Node3D = COUNTER.instantiate()
	counter.position = Vector3(5, 0, 0)
	add_child(counter)
	var drawers: Array[Node] = dresser.find_children("*", "Drawer", true, false)
	_check("the dresser has six drawers, the counter two drawers and two doors", drawers.size() == 6 and counter.find_children("*", "Drawer", true, false).size() == 2 and counter.find_children("*", "CabinetDoor", true, false).size() == 2)
	var drawer: Drawer = dresser.get_node("Drawer1")
	# Something in the drawer, as it would be placed in the editor: under the drawer node.
	var battery: Node3D = BATTERY.instantiate()
	drawer.add_child(battery)
	battery.position = Vector3(0.0, -0.1, -0.3)
	await _wait(0.2)
	var front: Vector3 = drawer.global_position
	_check("shut, the whole front is solid: nothing walks into it", _solid_from_front(dresser, 0.5, 0.4) > 0.36 and _solid_from_front(dresser, -0.5, 1.1) > 0.36 and _solid_from_front(counter, 0.3, 0.4) > 0.33 and _solid_from_front(counter, -0.3, 0.95) > 0.33)
	_check("looking at a drawer finds it", _aim(front + Vector3(0, 0.3, 1.2), front) == drawer and drawer.get_prompt() == "Open")
	_check("what is in it cannot be reached while it is shut", _aim(front + Vector3(0, 0.9, 0.7), battery.global_position) != battery)
	var events: Array[String] = []
	drawer.slide_started.connect(func(opening: bool) -> void: events.append("start %s" % opening))
	drawer.slide_ended.connect(func(shut: bool) -> void: events.append("end %s" % shut))
	drawer.interact(null)
	await _wait(0.8)
	_check("E slides it out, with what is in it", drawer.is_open and absf(drawer.global_position.z - front.z - drawer.pull_out) < 0.01 and absf(battery.global_position.z - (front.z - 0.3 + drawer.pull_out)) < 0.01)
	_check("now what is in it can be reached from above", _aim(battery.global_position + Vector3(0, 0.8, 0.35), battery.global_position) == battery, str(_aim(battery.global_position + Vector3(0, 0.8, 0.35), battery.global_position)))
	_check("the other drawers stayed shut", not (dresser.get_node("Drawer2") as Drawer).is_open)
	drawer.interact(null)
	await _wait(0.8)
	_check("E slides it back in", not drawer.is_open and absf(drawer.global_position.z - front.z) < 0.01 and drawer.get_prompt() == "Open")
	_check("it told when it started and stopped", events == ["start true", "end false", "start false", "end true"], str(events))
	_check("the top is still where things stand on it", _floor_under(dresser.global_position + Vector3(0.5, 2.0, 0)) > 1.34)
	var locked: Drawer = dresser.get_node("Drawer3")
	locked.key_id = &"desk_key"
	locked.interact(null)
	await _wait(0.6)
	_check("a locked drawer stays shut and says so", not locked.is_open and locked.get_prompt() == "Locked")
	Progress.add(&"desk_key")
	locked.interact(null)
	await _wait(0.8)
	_check("with its key it opens", locked.is_open)

	var left: CabinetDoor = counter.get_node("DoorLeft")
	var right: CabinetDoor = counter.get_node("DoorRight")
	var inside: Vector3 = counter.global_position + Vector3(-0.35, 0.25, 0.0)
	var eye: Vector3 = counter.global_position + Vector3(-0.35, 0.6, 1.5)
	_check("looking at a cabinet door finds it", _aim(eye, inside) == left)
	left.interact(null)
	right.interact(null)
	await _wait(0.9)
	var left_handle: Vector3 = (left.get_node("Handle") as Node3D).global_position
	var right_handle: Vector3 = (right.get_node("Handle") as Node3D).global_position
	_check("both doors swing out toward the room, each to its own side", left.is_open and right.is_open and left_handle.z > counter.global_position.z + 0.6 and right_handle.z > counter.global_position.z + 0.6 and left_handle.x < counter.global_position.x - 0.7 and right_handle.x > counter.global_position.x + 0.7, "%s %s" % [left_handle, right_handle])
	_check("the way inside is free now", _aim(eye, inside) != left)
	left.interact(null)
	await _wait(0.9)
	_check("E shuts it again", not left.is_open and _aim(eye, inside) == left)
	_check("the counter top is still where things stand on it", _floor_under(counter.global_position + Vector3(0.3, 2.0, 0)) > 1.14)
	_check("drawers and doors are in the group openables", get_tree().get_nodes_in_group(&"openables").size() == 10)
	(counter.get_node("Drawer1") as Drawer).open(0.05)
	await _wait(0.2)
	_check("open(0.05) throws a drawer open at once", (counter.get_node("Drawer1") as Drawer).position.z > 0.7)
	Progress.clear()
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


## What the player would use, looking from one point at another: as the player's own ray does it.
func _aim(from: Vector3, at: Vector3) -> Node:
	var query := PhysicsRayQueryParameters3D.create(from, from + (at - from).normalized() * 2.5, 3)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var node: Node = hit.get("collider") as Node
	while node != null and not node.has_method("interact"):
		node = node.get_parent()
	return node


## How far forward (its own +Z) a piece is solid at a place on its front.
func _solid_from_front(piece: Node3D, x: float, y: float) -> float:
	var from: Vector3 = piece.global_position + Vector3(x, y, 2.0)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.BACK * -3.0, 1))
	return (hit.get("position", Vector3(0, 0, -99)) as Vector3).z - piece.global_position.z


## The height of what is solid under a point.
func _floor_under(from: Vector3) -> float:
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 5.0, 1))
	return (hit.get("position", Vector3(0, -99, 0)) as Vector3).y


func _check(what: String, is_good: bool, note: String = "") -> void:
	if not is_good:
		_failed += 1
	print("%s  %s%s" % ["ok  " if is_good else "FAIL", what, "" if is_good or note == "" else "  [%s]" % note])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
