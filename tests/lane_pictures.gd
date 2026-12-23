extends Node
## Takes pictures of the barn road: its gate and lever, the lane dark and lit, and the gate
## to the windmill.
## Needs a window, so it is a drawing test:
## run: godot --path . --resolution 1280x720 res://tests/lane_pictures.tscn -- --out=<folder>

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
	var road: LaneLights = _level.get_node("Route/Outside/Lanes/BarnRoad")
	var gate: LaneGate = _level.get_node("Route/Outside/Lanes/GateBarnRoad")
	road.is_deadly = false
	await _stand(Vector3(77.0, 0.1, -14.5), Vector3(78.3, 1.0, -20.0))
	await _picture("gate_and_lever")
	await _stand(Vector3(75.2, 0.1, -17.9), Vector3(75.2, 1.4, -19.6))
	await _picture("the_lever")
	gate.interact(_player)
	await get_tree().create_timer(2.5).timeout
	await _stand(Vector3(78.5, 0.1, -17.5), Vector3(80.0, 1.6, -30.0))
	await _picture("dark_lane")
	var lever: LightLever = road.get_node("Lever")
	lever.interact(_player)
	await get_tree().create_timer(4.6).timeout
	await _picture("lights_coming_on")
	await road.all_on
	await get_tree().create_timer(1.0).timeout
	await _picture("lit_lane")
	await _stand(Vector3(81.5, 0.1, -32.0), Vector3(104.0, 1.8, -55.0))
	await _picture("toward_the_barn")
	var scares: LaneScares = road.get_node("Scares")
	await _stand(Vector3(79.0, 0.1, -24.5), Vector3(77.5, 1.6, -34.0))
	scares.begin(&"Pole")
	await get_tree().create_timer(0.6).timeout
	await _picture("pole_goes_dark")
	scares._end()
	await _stand(Vector3(99.0, 0.1, -53.5), Vector3(97.0, 1.0, -60.0))
	await _picture("windmill_gate")
	await _stand(Vector3(102.0, 0.1, -53.0), Vector3(80.0, 1.6, -30.0))
	await _picture("back_from_the_barn")
	var fridge: Fridge = _level.find_children("*", "Fridge", true, false)[0] as Fridge
	await _stand(fridge.to_global(Vector3(-0.3, 0.05, 2.2)), fridge.to_global(Vector3(-0.1, 1.6, 0.4)))
	await _picture("piece_on_the_freezer")
	await _stand(fridge.to_global(Vector3(-0.15, 0.05, 1.3)), fridge.to_global(Vector3(-0.26, 1.82, 0.48)))
	await _picture("piece_close")
	var in_study: Node3D = _level.get_node("Route/WayOut/PieceInTheStudy")
	await _stand(in_study.global_position * Vector3(1, 0, 1) + Vector3(0.0, 0.05, 1.3), in_study.global_position)
	await _picture("piece_in_the_study")
	fridge.open_door()
	await _stand(fridge.to_global(Vector3(-0.1, 0.05, 1.4)), fridge.to_global(Vector3(-0.2, 0.7, 0.1)))
	await get_tree().create_timer(1.0).timeout
	await _picture("beer_in_the_fridge")
	var beer: Item = load("res://resources/items/beer.tres")
	Inventory.pick_up(beer, 2)
	_player.drink.start(beer)
	await get_tree().create_timer(1.5).timeout
	await _picture("drinking")
	await _player.drink.finished
	_player.drink.start(beer)
	await get_tree().create_timer(9.5).timeout
	await _picture("one_too_many")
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
