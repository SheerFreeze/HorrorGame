extends Node3D
## Checks the key box: it stays shut until the three wheels show the code, then gives up its key.
## Run headless: godot --headless --path . res://tests/key_box_check.tscn

const BOX: PackedScene = preload("res://scenes/props/storage/key_box.tscn")

var _failed: int = 0


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(40.0).timeout.connect(func() -> void: get_tree().quit(1))
	Progress.clear()
	var box: KeyBox = _new_box()
	var opened: Array[bool] = []
	box.opened.connect(func() -> void: opened.append(true))
	await _wait(0.2)
	_check("starts shut, showing 000", not box.is_open and box.shown() == "000")
	_check("looking at the door finds the box", _aim(Vector3(0, 0.05, 1)) == box and box.get_prompt() == "Open")
	box.interact(null)
	_check("pulling at it says it is locked", box.get_prompt() == "Locked" and not box.is_open)
	var dial: KeyBoxDial = _aim(Vector3(-0.06, -0.12, 1)) as KeyBoxDial
	_check("looking at a wheel finds that wheel", dial == box.get_node("Dial1"))
	_check("the key cannot be reached through the door", not _can_reach_key(box))
	# 374 from 000, by hand: 3, 7 and 4 presses.
	var presses: Array[int] = [3, 7, 4]
	for index: int in 3:
		var wheel: KeyBoxDial = box.get_node("Dial%d" % (index + 1))
		for press: int in presses[index]:
			_check("still shut before the last number", not box.is_open) if index == 2 else null
			wheel.interact(null)
	_check("the code opens it, once", box.is_open and opened.size() == 1 and box.shown() == "374")
	(box.get_node("Dial1") as KeyBoxDial).interact(null)
	_check("the wheels are stuck afterwards", box.shown() == "374")
	await _wait(1.4)
	_check("the door has swung open", absf(rad_to_deg((box.get_node("Door") as Node3D).rotation.y) + box.open_angle) < 1.0)
	_check("the right number faces front", _front_number(box.get_node("Dial2")) == "7")
	_check("the key can be reached now", _can_reach_key(box))
	var key: Node = _aim(Vector3(0, 0.05, 1))
	_check("looking inside finds the key", key is KeyItem)
	if key is KeyItem:
		key.call("interact", null)
	await _wait(0.1)
	_check("taking it gives the outside key", Progress.has(&"outside_key") and box.get_node_or_null("Key") == null)
	box.free()
	var again: KeyBox = _new_box()
	await _wait(0.1)
	_check("it is still open when the level starts again", again.is_open and again.shown() == "374" and again.get_node_or_null("Key") == null)
	again.free()
	Progress.clear()
	var wrong: KeyBox = _new_box()
	await _wait(0.1)
	wrong.set_shown("375")
	_check("a wrong code keeps it shut", not wrong.is_open)
	wrong.set_shown("374")
	_check("set_shown with the code opens it", wrong.is_open)
	Progress.clear()
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _new_box() -> KeyBox:
	var box: KeyBox = BOX.instantiate()
	add_child(box)
	return box


## What the player would use, looking straight at the box from the front: as the player does it.
func _aim(from: Vector3) -> Node:
	var query := PhysicsRayQueryParameters3D.create(from, Vector3(from.x, from.y, -0.5), 3)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var node: Node = hit.get("collider") as Node
	while node != null and not node.has_method("interact"):
		node = node.get_parent()
	return node


func _can_reach_key(_box: KeyBox) -> bool:
	return _aim(Vector3(0, 0.05, 1)) is KeyItem


## The number on a wheel that points most toward the front.
func _front_number(dial: Node) -> String:
	var best: Label3D = null
	for node: Node in dial.get_node("Wheel").get_children():
		var label: Label3D = node as Label3D
		if label != null and (best == null or label.global_basis.z.z > best.global_basis.z.z):
			best = label
	return best.text if best != null and best.global_position.z > dial.get_node("Wheel").global_position.z else "none"


func _check(what: String, is_good: bool) -> void:
	if not is_good:
		_failed += 1
	print("%s  %s" % ["ok  " if is_good else "FAIL", what])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
