extends Node
## Saves pictures of the realm from the stone path, as the player sees it.
## Run with a window: godot --max-fps 60 --path . res://tests/realm_pictures.tscn -- --out=<folder>
## It always stops by itself after 60 seconds, so a fault never leaves it drawing.

var _out: String = "user://"
var _player: PlayerController


func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(get_tree().quit.bind(1))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	var level := Node3D.new()
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	level.add_child((load("res://scenes/levels/realm/realm_vista.tscn") as PackedScene).instantiate())
	_player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	level.add_child(_player)
	(_player.get_node("Head/Camera") as Camera3D).far = 200000.0
	await _stand(Vector3(-5.0, 0.05, 0.0), -90.0, -4.0)
	await _save("realm_1_out_from_the_stairs")
	_player.flashlight.turn_on()
	await _stand(Vector3(-5.0, 0.05, 0.0), -90.0, -28.0)
	await _save("realm_2_down_along_the_path")
	var side: float = _edge_z(-30.0)
	await _stand(Vector3(-30.0, 0.05, side), 180.0, -12.0)
	await _save("realm_3_off_the_side")
	await _stand(Vector3(-30.0, 0.05, side), 180.0, -70.0)
	await _save("realm_4_straight_down")
	await _stand(Vector3(-30.0, 0.05, side - 0.8), 120.0, 30.0)
	await _save("realm_5_up_at_the_crust")
	await _stand(Vector3(-30.0, 0.05, side - 0.8), 90.0, -8.0)
	await _save("realm_6_on_along_the_path")
	print("fps %d, on the floor: %s" % [Performance.get_monitor(Performance.TIME_FPS), _player.is_on_floor()])
	get_tree().quit()


## The side of the path at this X, found by feeling for the slab from above.
func _edge_z(x: float) -> float:
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var z: float = -6.0
	# First onto the slab from one side, then across it to the other.
	while z < 6.0 and space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 2.0, z), Vector3(x, -2.0, z))).is_empty():
		z += 0.1
	for step: int in 80:
		var ray := PhysicsRayQueryParameters3D.create(Vector3(x, 2.0, z + 0.1), Vector3(x, -2.0, z + 0.1))
		if space.intersect_ray(ray).is_empty():
			break
		z += 0.1
	return z - 0.45


## Puts the player somewhere and turns their view. Degrees: 0 looks toward -Z, 90 toward -X.
func _stand(place: Vector3, yaw: float, pitch: float) -> void:
	_player.global_position = place
	_player.velocity = Vector3.ZERO
	_player.set_view(deg_to_rad(yaw), deg_to_rad(pitch))
	for _i: int in 40:
		await get_tree().process_frame


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(file + ".png"))
	print("saved ", file)
