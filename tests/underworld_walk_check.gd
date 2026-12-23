extends Node
## Checks the way down in the real level (scenes/main.tscn): from the cellar's hidden passage onto the stairs,
## the house taken away, the realm put in, to the door at the end of the path and into the cell.
## The player is stood at each place in turn; the walking itself is tried in descent_check, realm_escape_check
## and realm_cell_check. Without the story and the entity, which act on a player who is moved by hand.
## Run headless: godot --headless --fixed-fps 60 --path . res://tests/underworld_walk_check.tscn

var _failed: int = 0
var _level: Node3D
var _player: PlayerController
var _descent: Descent


func _ready() -> void:
	get_tree().create_timer(170.0).timeout.connect(func() -> void:
		print("FAIL  ran out of time")
		get_tree().quit(1))
	Progress.clear()
	_level = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for other: String in ["Route", "Entity"]:
		var node: Node = _level.get_node_or_null(other)
		if node != null:
			_level.remove_child(node)
			node.free()
	add_child(_level)
	_player = _level.get_node("Player")
	(_player.get_node("Death") as Death).restart = false
	_descent = _level.get_node("Descent")
	var rain: Node3D = _level.get_node("Night/Rain")
	var sound: RainSound = _level.get_node("RainSound")
	var camera: Camera3D = get_viewport().get_camera_3d()
	var lightning: Node = _level.get_node("Lightning")
	await _wait(1.0)
	_check("in the house the storm is not shut out", not lightning.call(&"is_storm_shut_out"))

	# The end of the hidden passage: the way onto the stairs is open and its floor is whole.
	# The passage is 1 m high: they are on their belly from the start.
	Input.action_press("crawl")
	await _stand(_descent.to_global(Vector3(-1.0, 0.05, 0)))
	await _wait(0.5)
	_check("the player lies in the hidden passage before the stairs", _player.is_on_floor() and absf(_descent.to_local(_player.global_position).y) < 0.1, str(_descent.to_local(_player.global_position)))
	var view: Vector2 = _player.view_toward(_descent.to_global(Vector3(6.0, 0.4, 0)))
	_player.set_view(view.x, view.y)
	Input.action_press("move_forward")
	await _wait(9.0)
	Input.action_release("move_forward")
	Input.action_release("crawl")
	var place: Vector3 = _descent.to_local(_player.global_position)
	await _wait(1.5)
	place = _descent.to_local(_player.global_position)
	_check("crawling on, they come through the mouth onto the top of the stairs and can stand", place.x > 1.0 and place.y < 0.1 and place.y > -0.5 and _player.is_on_floor() and not _player.is_crawling() if _player.has_method(&"is_crawling") else place.x > 1.0 and place.y < 0.1 and place.y > -0.5 and _player.is_on_floor(), str(place))
	_check("the checkpoint in the mouth is taken", Progress.checkpoint_id() == &"descent_mouth", str(Progress.checkpoint_id()))

	# Down the stairs, point by point.
	await _stand(_at("Points/LoadPoint"))
	_check("the realm starts loading", _descent.is_loading or _descent.is_realm_ready)
	var began: int = Time.get_ticks_msec()
	while not _descent.is_realm_ready and Time.get_ticks_msec() - began < 20000:
		await get_tree().process_frame
	print("      the realm was in after %.1f real seconds" % ((Time.get_ticks_msec() - began) / 1000.0))
	_check("both parts of the realm are in", _descent.is_realm_ready and _descent.get_node("Realm").get_child_count() == 2)
	_check("the house is still there", _level.get_node_or_null("House") != null and (_level.get_node("House") as Node3D).visible)
	await _stand(_at("Points/NoReturn"))
	_check("past the point of no return the way back is closed and the house is out of sight", _descent.is_way_back_closed and (_level.get_node_or_null("House") == null or not (_level.get_node("House") as Node3D).visible))
	_check("the view has the realm's air and sees far", camera.environment == _descent.realm_environment and camera.far >= 200000.0)
	(_descent.get_node("Ambush") as StairAmbush).end()
	began = Time.get_ticks_msec()
	var frames: int = 0
	while _descent.pieces_left() > 0 and frames < 6000:
		await get_tree().process_frame
		frames += 1
	print("      the house was taken away in %d frames (%.1f real seconds)" % [frames, (Time.get_ticks_msec() - began) / 1000.0])
	_check("the house, the property, the rooms are gone", _descent.pieces_left() == 0 and _level.get_node_or_null("House") == null and _level.get_node_or_null("Property") == null and _level.get_node_or_null("Rooms") == null)
	_check("no rain is drawn down here", not rain.visible)

	# The realm.
	var realm: Node3D = _descent.get_node("Realm")
	var entry: Node3D = realm.get_node("RealmEntry")
	await _stand(realm.to_global(Vector3(-2.0, 0.2, 0)))
	_player.set_physics_process(true)
	await _wait(0.6)
	_check("the player stands on the path at the foot of the stairs", _player.is_on_floor() and absf(realm.to_local(_player.global_position).y) < 0.2, str(realm.to_local(_player.global_position)))
	_check("the checkpoint at the foot of the stairs is taken", Progress.checkpoint_id() == &"realm_path_start", str(Progress.checkpoint_id()))
	var zone: RainZone = sound.current_zone()
	_check("the rain is not heard in the realm", zone != null and zone.name == "Realm", zone.name if zone != null else "open air")

	_check("no lightning shows in the realm", lightning.call(&"is_storm_shut_out"))

	# The door at the end and the cell.
	var cell: RealmCell = entry.get_node("Cell")
	var room: Node3D = cell.get_node("Room")
	_check("nothing of the cell is drawn yet", not room.is_visible_in_tree())
	_player.global_position = cell.to_global(Vector3(0, 0.1, 4.6))
	view = _player.view_toward(cell.to_global(Vector3(0, 1.6, -4.0)))
	_player.set_view(view.x, view.y)
	await _wait(1.8)
	_check("before the door they stand on the path, and it has opened on black", _player.is_on_floor() and cell.is_open and not cell.is_entered and not room.is_visible_in_tree(), str(cell.to_local(_player.global_position)))
	Input.action_press("move_forward")
	var waited: float = 0.0
	while not cell.is_sealed and waited < 15.0:
		await _wait(0.05)
		waited += 0.05
	Input.action_release("move_forward")
	place = cell.to_local(_player.global_position)
	_check("walking in, the room is there and the doorway behind is wall", cell.is_entered and cell.is_sealed and room.is_visible_in_tree() and place.z < -1.3, "after %.1f s at %s" % [waited, place])
	_check("the view has the cell's air", camera.environment == cell.cell_environment and camera.far <= 4000.0)
	_check("the cell is the place to come back to", Progress.checkpoint_id() == &"realm_cell", str(Progress.checkpoint_id()))
	frames = 0
	while _descent.pieces_left() > 0 and frames < 6000:
		await get_tree().process_frame
		frames += 1
	_check("the realm is gone", _descent.has_left_realm and entry.get_child_count() == 1 and realm.get_node("RealmFar").get_child_count() == 0, "%d frames, %d and %d children" % [frames, entry.get_child_count(), realm.get_node("RealmFar").get_child_count()])
	await _wait(1.0)
	_check("they still stand on the cell's floor, in the light", _player.is_on_floor() and (room.get_node("CeilingLight") as LightFixture).is_lit() and not rain.visible)
	zone = sound.current_zone()
	_check("in the cell, with the realm gone, the rain is still silent and no lightning shows", zone != null and zone.name == "Realm" and lightning.call(&"is_storm_shut_out"), zone.name if zone != null else "open air")
	var left: Array[String] = []
	for child: Node in _level.get_children():
		left.append(child.name)
	print("      what is left in the level: %s" % ", ".join(left))
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _at(path: String) -> Vector3:
	return (_descent.get_node(path) as Node3D).global_position


## Puts the player somewhere, held still, for half a second.
func _stand(place: Vector3) -> void:
	_player.set_physics_process(false)
	_player.velocity = Vector3.ZERO
	_player.global_position = place
	await _wait(0.5)
	_player.set_physics_process(true)
	await _wait(0.3)


func _check(what: String, is_good: bool, note: String = "") -> void:
	if not is_good:
		_failed += 1
	print("%s  %s%s" % ["ok  " if is_good else "FAIL", what, "" if note == "" else "  [%s]" % note])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
