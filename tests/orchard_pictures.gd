extends Node
## Takes pictures of the well rope's way: the barn, the empty hook at the windmill, the tree
## in the orchard, what hangs there, and what is left of it.
## Needs a window, so it is a drawing test:
## run: godot --path . --resolution 1280x720 res://tests/orchard_pictures.tscn -- --out=<folder>

var _out: String = "user://"
var _level: Node3D
var _player: PlayerController
var _count: int = 0


func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(func() -> void: get_tree().quit(2))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	Progress.clear()
	Inventory.clear()
	_level = (load("res://scenes/test/route_test.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_level)
	# A level without a checkpoint is a new game, so what is done is said after it is in.
	for id: StringName in [&"woke_up", &"closet_latch_lifted", &"hall_thing_dead", &"cellphone_tried", &"landing"]:
		Progress.add(id)
	Progress.save_checkpoint(&"landing", Transform3D(Basis.IDENTITY, Vector3(48.5, 0.05, 27.5)), _level)
	_level.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_level = (load("res://scenes/test/route_test.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_level)
	_player = Progress.find_player(_level)
	await get_tree().create_timer(1.0).timeout
	for node: Node in _level.find_children("*", "Entity", true, false):
		node.set("can_hunt", false)
		node.set("can_haunt", false)
	_player.flashlight.turn_on()
	Progress.add(&"outside_key")
	await _stand(Vector3(134.6, 0.1, -55.0), Vector3(137.4, 1.3, -54.7))
	await _picture("bucket_and_list")
	Progress.add(&"well_bucket")
	await _stand(Vector3(76.0, 0.1, -98.6), Vector3(72.4, 0.8, -99.6))
	await _picture("empty_hook")
	await _stand(Vector3(74.2, 0.1, -99.0), Vector3(71.5, 0.0, -95.0))
	await _picture("apples_and_drag_marks")
	Progress.add(&"rope_hook_empty")
	var shape: HangingShape = _level.get_node("Route/Outside/HangingShape")
	var tree: Vector3 = shape.global_position
	await _stand(tree + Vector3(3.5, 0.1, 7.0), tree + Vector3(1.0, 1.1, 0.0))
	await _picture("from_the_row")
	await _stand(tree + Vector3(1.0, 0.1, 2.4), tree + Vector3(0.8, 1.2, 0.0))
	await _picture("hanging")
	await _stand(tree + Vector3(0.1, 0.1, 1.4), tree + Vector3(0.12, 1.3, 0.1))
	await _picture("at_the_knot")
	Input.action_press("interact")
	shape.interact(_player)
	await shape.hit_ground
	Input.action_release("interact")
	await get_tree().create_timer(1.0).timeout
	await _stand(tree + Vector3(1.6, 0.1, 2.6), tree + Vector3(1.6, 0.1, 0.1))
	await _picture("fallen")
	shape.interact(_player)
	await _stand(tree + Vector3(3.0, 0.1, 25.0), tree + Vector3(3.0, 1.0, 60.0))
	await _stand(tree + Vector3(1.0, 0.1, 3.0), tree + Vector3(3.6, 0.0, 0.1))
	await _picture("gone")
	print("PIC done, %d pictures" % _count)
	get_tree().quit()


func _stand(place: Vector3, looking_at: Vector3) -> void:
	_player.global_position = place
	_player.velocity = Vector3.ZERO
	await get_tree().create_timer(0.3).timeout
	var view: Vector2 = _player.view_toward(looking_at)
	_player.set_view(view.x, view.y)
	await get_tree().create_timer(0.5).timeout


func _picture(label: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_count += 1
	get_viewport().get_texture().get_image().save_png(_out.path_join("%02d_%s.png" % [_count, label]))
