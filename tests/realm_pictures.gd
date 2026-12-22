extends Node
## Saves pictures of the realm as the player sees it, coming out of the stairs and from the stone path.
## Run with a window: godot --max-fps 60 --path . res://tests/realm_pictures.tscn -- --out=<folder>
## It always stops by itself after 80 seconds, so a fault never leaves it drawing.

var _out: String = "user://"
var _player: PlayerController
var _realm: Node3D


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
	await _stand(Vector3(4.2, 0.05, 0.0), 90.0, -4.0)
	await _save("realm_1_from_the_foot_of_the_stairs")
	await _stand(Vector3(-5.0, 0.05, 0.0), 90.0, -10.0)
	await _save("realm_2_stepping_out")
	var side: float = _edge_z(-30.0)
	await _stand(Vector3(-30.0, 0.05, side), 180.0, -14.0)
	await _save("realm_3_off_the_side")
	await _stand(Vector3(-30.0, 0.05, side), 180.0, -45.0)
	await _save("realm_4_down_at_an_angle")
	await _stand(Vector3(-30.0, 0.05, side), 180.0, -78.0)
	await _save("realm_5_straight_down")
	await _stand(Vector3(-30.0, 0.05, side - 0.8), 60.0, 25.0)
	await _save("realm_6_up_at_the_crust")
	await _stand(Vector3(-30.0, 0.05, side - 0.8), 90.0, -8.0)
	await _save("realm_7_on_along_the_path")
	await _stand(Vector3(-45.0, 0.05, _edge_z(-45.0) - 0.8), -90.0, 8.0)
	await _save("realm_8_back_at_the_stairs")
	print("fps %d, on the path: %s" % [Performance.get_monitor(Performance.TIME_FPS), _player.is_on_floor()])
	get_tree().quit()


## The +Z side of the path at this X of the realm, found by feeling for the slabs from above.
func _edge_z(x: float) -> float:
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var last: float = 0.0
	var z: float = -6.0
	while z < 6.0:
		var from: Vector3 = _realm.to_global(Vector3(x, 2.0, z))
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0)).is_empty():
			last = z
		z += 0.1
	return last - 0.35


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
