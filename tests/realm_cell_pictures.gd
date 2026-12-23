extends Node
## Saves pictures of the cell at the end of the realm's path: the door open on black, the cell
## from the doorway, the wall where the doorway was, the toilet and the sink.
## Run with a window: godot --max-fps 60 --path . res://tests/realm_cell_pictures.tscn -- --out=<folder>
## It always stops by itself after 60 seconds, so a fault never leaves it drawing.

var _out: String = "user://"
var _player: PlayerController
var _cell: RealmCell


func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(get_tree().quit.bind(1))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	Progress.clear()
	var level: Node3D = (load("res://scenes/test/descent_test.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	_player = level.get_node("Player")
	(_player.get_node("Death") as Death).restart = false
	var descent: Descent = level.get_node("Descent")
	descent.start_loading()
	while not descent.is_realm_ready:
		await get_tree().process_frame
	descent.close_way_back()
	(descent.get_node("Ambush") as StairAmbush).end()
	_cell = descent.get_node("Realm/RealmEntry/Cell")
	_player.set_physics_process(false)

	_stand(Vector3(0.3, 0.05, 5.4), Vector3(0, 1.3, 0))
	await _wait(1.0)
	await _save("cell_1_the_door_at_the_end_of_the_path")
	_cell.open_entry()
	await _wait(1.8)
	_stand(Vector3(1.2, 0.05, 3.2), Vector3(-0.2, 1.2, 0))
	await _wait(0.4)
	await _save("cell_2_the_door_open_only_black")
	_stand(Vector3(0.0, 0.05, -0.55), Vector3(0, 1.3, -6.0))
	await _wait(0.5)
	await _save("cell_3_inside_looking_at_the_only_door")
	_stand(Vector3(0.0, 0.05, -4.6), Vector3(0, 1.3, -0.5))
	await _wait(0.5)
	await _save("cell_4_looking_back_before_it_goes")
	_cell.seal()
	await _wait(0.5)
	await _save("cell_5_turned_round_the_door_is_gone")
	_stand(Vector3(0.8, 0.05, -2.6), Vector3(-1.3, 0.5, -5.4))
	await _wait(0.4)
	await _save("cell_6_the_toilet")
	_stand(Vector3(-0.9, 0.05, -2.8), Vector3(1.6, 0.9, -4.5))
	await _wait(0.4)
	await _save("cell_7_the_sink")
	get_tree().quit(0)


func _stand(place: Vector3, look_at: Vector3) -> void:
	_player.global_position = _cell.to_global(place)
	var view: Vector2 = _player.view_toward(_cell.to_global(look_at))
	_player.set_view(view.x, view.y)


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(file + ".png"))
	print("saved ", file)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
