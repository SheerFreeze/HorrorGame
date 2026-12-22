extends Node
## Saves pictures of the realm as the player sees it, coming out of the stairs and from the stone path.
## Run with a window: godot --max-fps 60 --path . res://tests/realm_pictures.tscn -- --out=<folder>
## It always stops by itself after 80 seconds, so a fault never leaves it drawing.

var _out: String = "user://"
var _player: PlayerController
var _realm: Node3D
var _door: Vector3
var _last: int = 0


func _ready() -> void:
	get_tree().create_timer(80.0).timeout.connect(get_tree().quit.bind(1))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	var level: Node3D = (load("res://scenes/test/descent_test.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	_player = level.get_node("Player")
	(_player.get_node("Death") as Death).restart = false
	var descent: Descent = level.get_node("Descent")
	_realm = descent.get_node("Realm")
	# Straight to the bottom: the realm is loaded, the way back closes, and nothing attacks.
	_player.global_position = _realm.to_global(Vector3(3.5, 0.05, 0.0))
	descent.start_loading()
	while not descent.is_realm_ready:
		await get_tree().process_frame
	descent.close_way_back()
	(descent.get_node("Ambush") as StairAmbush).end()
	_player.flashlight.turn_on()
	var door: Node3D = _realm.get_node("RealmEntry/ExitDoor")
	_door = door.global_position + Vector3.UP * 1.3
	for slab: Node in _realm.get_node("RealmEntry/Path").get_children():
		if slab.name.begins_with("Slab_"):
			_last += 1
	await _stand(Vector3(4.2, 0.05, 0.0), 90.0, -4.0)
	await _save("path_1_from_the_foot_of_the_stairs")
	await _on_slab(1, _door)
	await _save("path_2_the_door_off_to_the_side")
	await _on_slab(1, _slab(_last / 3))
	await _save("path_3_the_way_down")
	await _on_slab(_last / 4, _door)
	await _save("path_4_before_the_bend")
	await _on_slab(_last / 2, _door)
	await _save("path_5_in_the_bend")
	await _on_slab(_last * 3 / 4, _door)
	await _save("path_6_the_last_stretch")
	await _on_slab(_last, _door)
	await _save("path_7_at_the_door")
	await _on_slab(_last - 3, _slab(1) + Vector3.UP * 6.0)
	await _save("path_8_back_up_at_the_stairs")
	print("fps %d, on the path: %s" % [Performance.get_monitor(Performance.TIME_FPS), _player.is_on_floor()])
	get_tree().quit()


## Where the top of a slab of the path is, counted from the stairs.
func _slab(number: int) -> Vector3:
	return (_realm.get_node("RealmEntry/Path/Slab_%02d" % number) as Node3D).to_global(Vector3(0, 0.4, 0))


## Stands the player on a slab, looking at a point.
func _on_slab(number: int, look_at_point: Vector3) -> void:
	_player.global_position = _slab(number)
	_player.velocity = Vector3.ZERO
	for _i: int in 20:
		await get_tree().process_frame
	var view: Vector2 = _player.view_toward(look_at_point)
	_player.set_view(view.x, view.y)
	for _i: int in 30:
		await get_tree().process_frame


## Puts the player somewhere in the realm and turns their view. Degrees: 90 looks along the path (-X), 180 off its +Z side.
func _stand(place: Vector3, yaw: float, pitch: float) -> void:
	_player.global_position = _realm.to_global(place)
	_player.velocity = Vector3.ZERO
	_player.set_view(deg_to_rad(yaw) + _realm.global_rotation.y, deg_to_rad(pitch))
	for _i: int in 40:
		await get_tree().process_frame


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(file + ".png"))
	print("saved ", file)
