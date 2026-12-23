extends Node
## Checks the cell at the end of the realm's path: the door opens on black, the room is only there once the player's eyes are through, the doorway
## behind them is gone once it is out of their view, the realm is taken away, the door out is locked,
## and a game that starts again there starts shut in.
## Run headless: godot --headless --fixed-fps 60 --path . res://tests/realm_cell_check.tscn

const LEVEL: PackedScene = preload("res://scenes/test/descent_test.tscn")

var _failed: int = 0
var _level: Node3D
var _player: PlayerController
var _descent: Descent
var _realm: Node3D
var _entry: Node3D
var _cell: RealmCell
var _events: Array[String] = []


func _ready() -> void:
	get_tree().create_timer(150.0).timeout.connect(func() -> void:
		print("FAIL  ran out of time")
		get_tree().quit(1))
	Progress.clear()
	await _start_level()
	await _to_the_bottom()
	await _walk_in()
	await _shut_in()
	await _looking_at_it()
	await _again()
	Input.action_release("move_forward")
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _start_level() -> void:
	_level = LEVEL.instantiate()
	add_child(_level)
	_player = _level.get_node("Player")
	_descent = _level.get_node("Descent")
	(_player.get_node("Death") as Death).restart = false
	_realm = _descent.get_node("Realm")
	await _wait(0.3)


func _to_the_bottom() -> void:
	_descent.start_loading()
	while not _descent.is_realm_ready:
		await _wait(0.1)
	_descent.close_way_back()
	(_descent.get_node("Ambush") as StairAmbush).end()
	_find_cell()
	await _wait(0.3)


func _find_cell() -> void:
	_entry = _realm.get_node("RealmEntry")
	_cell = _entry.get_node("Cell")
	_events.clear()
	for event: String in ["entry_opened", "sealed"]:
		_cell.connect(event, func() -> void: _events.append(event))


func _walk_in() -> void:
	var hinge: Node3D = _cell.get_node("DoorIn/Hinge")
	var room: Node3D = _cell.get_node("Room")
	var door_out: Door = room.get_node("DoorOut")
	_check("at first the door from the realm is shut", absf(hinge.rotation.y) < 0.01 and not _cell.is_open)
	_check("nothing of the room is drawn in the realm", not room.is_visible_in_tree() and not (_cell.get_node("DoorIn/Void") as Node3D).visible)
	_check("the door out is locked", door_out.locked)
	# On the path, 4.6 m before the door, looking at it.
	_put(Vector3(0, 0.1, 4.6), Vector3(0, 1.6, -4.0))
	Input.action_press("move_forward")
	var waited: float = 0.0
	while not _cell.is_open and waited < 6.0:
		await _wait(0.05)
		waited += 0.05
	_check("coming up to it, it opens by itself", _events.has("entry_opened"), "after %.1f s at %s" % [waited, _cell.to_local(_player.global_position)])
	Input.action_release("move_forward")
	await _wait(1.6)
	_check("it swings open toward the path, all the way", absf(rad_to_deg(hinge.rotation.y) + _cell.open_angle) < 1.0 and _cell.to_local(hinge.to_global(Vector3(1.14, 0, 0))).z > 0.9, "%.1f degrees" % rad_to_deg(hinge.rotation.y))
	_check("the open doorway shows only black: still no room", (_cell.get_node("DoorIn/Void") as Node3D).visible and not room.is_visible_in_tree() and not _cell.is_entered)
	Input.action_press("move_forward")
	waited = 0.0
	while not _cell.is_entered and waited < 12.0:
		await get_tree().process_frame
		waited += 1.0 / 60.0
	var eyes: Vector3 = _cell.to_local(get_viewport().get_camera_3d().global_position)
	_check("as their eyes pass the black, the room is there", _cell.is_entered and room.is_visible_in_tree() and eyes.z < -0.2 and eyes.z > -0.45, "eyes at %s" % eyes)
	_check("and the realm is not", _descent.has_left_realm and _nothing_shows(_entry) and _nothing_shows(_realm.get_node("RealmFar")) and not hinge.visible)
	_check("the cell's light is on", (room.get_node("CeilingLight") as LightFixture).is_lit())
	var camera: Camera3D = get_viewport().get_camera_3d()
	_check("the view has the cell's air, not the realm's", camera.environment == _cell.cell_environment and camera.far <= 4000.0)
	waited = 0.0
	while not _cell.is_sealed and waited < 12.0:
		await _wait(0.05)
		waited += 0.05
	Input.action_release("move_forward")
	var place: Vector3 = _cell.to_local(_player.global_position)
	_check("walking straight on, the doorway is gone behind them", _cell.is_sealed and _events.has("sealed"), "after %.1f s at %s" % [waited, place])
	_check("it went while they stood well inside", place.z < -1.3 and place.z > -5.7 and absf(place.x) < 1.85, str(place))
	_check("the path's run counts as over", Progress.has(&"realm_door_reached"))


func _shut_in() -> void:
	await _wait(0.2)
	var room: Node3D = _cell.get_node("Room")
	_check("where the doorway was is wall", (room.get_node("EntryPlug/Mesh") as Node3D).visible and not (_cell.get_node("DoorIn/Void") as Node3D).visible and not (room.get_node("EntryPlug/Collision") as CollisionShape3D).disabled)
	_check("the game remembers it, and the cell is the place to come back to", Progress.has(&"realm_cell_sealed") and Progress.checkpoint_id() == &"realm_cell", str(Progress.checkpoint_id()))
	var waited: float = 0.0
	while _descent.pieces_left() > 0 and waited < 20.0:
		await _wait(0.25)
		waited += 0.25
	print("      taking the realm away took %.1f s" % waited)
	_check("the realm is taken away", _descent.pieces_left() == 0 and _entry.get_child_count() == 1 and _realm.get_node("RealmFar").get_child_count() == 0, "%d left, %d and %d children" % [_descent.pieces_left(), _entry.get_child_count(), _realm.get_node("RealmFar").get_child_count()])
	# Back the way they came.
	_look(Vector3(0, 1.6, 4.0))
	Input.action_press("move_forward")
	await _wait(4.0)
	Input.action_release("move_forward")
	var place: Vector3 = _cell.to_local(_player.global_position)
	_check("there is no way back", place.z < -0.5 and place.y > -0.2, str(place))
	# The door out.
	var door_out: Door = room.get_node("DoorOut")
	_look(Vector3(0, 1.6, -12.0))
	door_out.interact(_player)
	Input.action_press("move_forward")
	await _wait(5.0)
	Input.action_release("move_forward")
	place = _cell.to_local(_player.global_position)
	_check("the door out stays locked and shut", door_out.locked and not door_out.is_ajar() and place.z > -5.7 and place.z < -4.8, str(place))
	_check("the toilet and the sink are there, and solid", room.get_node("Fixtures").get_child_count() >= 5 and (room.get_node("Fixtures") as CSGCombiner3D).use_collision)


## A fresh cell: inside, looking at the doorway the whole time, it stays (black), and it cannot be walked out of.
func _looking_at_it() -> void:
	_level.free()
	Progress.clear()
	await _start_level()
	await _to_the_bottom()
	_cell.open_entry()
	_put(Vector3(0, 0.1, -0.7), Vector3(0, 1.3, -8.0))
	await _wait(0.2)
	_check("put just inside, the room is there and the doorway is still open to walking", _cell.is_entered and not _cell.is_sealed and (_cell.get_node("Room/EntryPlug/Collision") as CollisionShape3D).disabled)
	_put(Vector3(0, 0.1, -3.0), Vector3(0, 1.3, -0.35))
	await _wait(1.0)
	_check("while they look at the doorway from inside, it stays, and is black", not _cell.is_sealed and (_cell.get_node("DoorIn/Void") as Node3D).visible)
	Input.action_press("move_forward")
	await _wait(4.0)
	Input.action_release("move_forward")
	var place: Vector3 = _cell.to_local(_player.global_position)
	_check("but walking at it, there is no way out", place.z < -0.5 and place.y > -0.2 and not _cell.is_sealed, str(place))
	_put(Vector3(0, 0.1, -3.0), Vector3(0, 1.3, -12.0))
	await _wait(0.3)
	_check("back inside, the moment they look away, it is gone", _cell.is_sealed)


## The level starts again with the cell as the checkpoint.
func _again() -> void:
	_level.free()
	await _start_level()
	await _wait(1.5)
	_find_cell()
	var place: Vector3 = _cell.to_local(_player.global_position)
	_check("starting again, the player stands in the cell", absf(place.x) < 1.85 and place.z < -0.6 and place.z > -5.7 and absf(place.y) < 0.3, str(place))
	_check("looking at the door out", (-_player.global_basis.z).dot(-_cell.global_basis.z) > 0.9)
	_check("shut in from the start", _cell.is_sealed and (_cell.get_node("Room/EntryPlug/Mesh") as Node3D).visible and (_cell.get_node("Room") as Node3D).visible)
	var camera: Camera3D = get_viewport().get_camera_3d()
	_check("with the cell's air", camera.environment == _cell.cell_environment, str(camera.environment))
	_check("and no realm outside", _descent.has_left_realm and _entry.get_child_count() == 1, str(_entry.get_child_count()))


## Whether nothing of a part of the realm is drawn any more, the cell aside.
func _nothing_shows(part: Node) -> bool:
	for child: Node in part.get_children():
		if child != _cell and child is Node3D and (child as Node3D).visible:
			return false
	return true


## Stands the player at a place given in the cell's own metres, looking at another.
func _put(place: Vector3, look_at: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = _cell.to_global(place)
	_look(look_at)


func _look(point: Vector3) -> void:
	var view: Vector2 = _player.view_toward(_cell.to_global(point))
	_player.set_view(view.x, view.y)


func _check(what: String, is_good: bool, note: String = "") -> void:
	if not is_good:
		_failed += 1
	print("%s  %s%s" % ["ok  " if is_good else "FAIL", what, "" if note == "" else "  [%s]" % note])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
