extends Node
## Takes pictures of the first route. Needs a window, so it is a drawing test:
## run: godot --path . --resolution 1280x720 res://tests/route_pictures.tscn -- --out=<folder>

var _out: String = "user://"
var _level: Node3D
var _player: PlayerController


func _ready() -> void:
	get_tree().create_timer(150.0).timeout.connect(func() -> void: get_tree().quit(2))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	Progress.clear()
	_level = (load("res://scenes/test/route_test.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_level)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_player = Progress.find_player(_level)
	var entity: Entity = _level.find_children("*", "Entity", true, false)[0]
	entity.set_physics_process(false)
	entity.show_state = false
	(entity.get_node("Screen/State") as CanvasItem).hide()
	var opening: Opening = _level.get_node("Route/Opening")
	var door: Door = Progress.find_door(_level, opening.door_name)
	await opening.woke_up
	await _picture("1_awake")
	_look_at(door.to_global(Vector3(0.7, 1.15, 0.0)))
	await _seconds(0.4)
	await _picture("2_door_open_a_crack")
	await opening.door_started_closing
	await _seconds(2.2)
	await _picture("3_door_closing")
	await opening.door_locked
	await _picture("4_door_locked")
	await opening.finished
	_player.flashlight._set_on(true)
	await _stand(Vector3(15.3, 4.85, 6.6), door.to_global(Vector3(0.7, 1.1, 0.0)))
	await _picture("5_locked_prompt")
	await _stand(Vector3(8.85, 4.85, 3.0), Vector3(7.3, 5.0, 1.83))
	await _picture("6_closet_hole")
	await _stand(Vector3(18.95, 4.85, 9.6), door.to_global(Vector3(0.7, 1.2, 0.0)))
	await _picture("7_door_from_outside")
	await _stand(Vector3(13.0, 0.05, 26.1), Vector3(13.0, 0.48, 25.06))
	await _picture("8_note_and_key")
	(_level.get_node("Route/GreatRoomTable/WelcomeNote") as Note).interact(_player)
	await get_tree().process_frame
	await get_tree().process_frame
	await _picture("9_reading")
	get_tree().paused = false
	get_tree().quit()


func _stand(place: Vector3, target: Vector3) -> void:
	_player.global_position = place
	_player.velocity = Vector3.ZERO
	await _seconds(0.3)
	_look_at(target)
	await _seconds(0.7)


func _look_at(point: Vector3) -> void:
	var gap: Vector3 = point - (_player.get_node("Head") as Node3D).global_position
	_player.rotation.y = atan2(-gap.x, -gap.z)
	(_player.get_node("Head") as Node3D).rotation.x = atan2(gap.y, Vector2(gap.x, gap.z).length())


func _seconds(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _picture(label: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(label + ".png"))
