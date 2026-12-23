extends Node
## Takes pictures of the clock puzzle: the drain, the pipe, the wrench in the garage, the
## watch, the clock's face with its hands, the strongbox, and the journal.
## Needs a window, so it is a drawing test:
## run: godot --path . --resolution 1280x720 res://tests/clock_pictures.tscn -- --out=<folder>

var _out: String = "user://"
var _level: Node3D
var _player: PlayerController
var _count: int = 0


func _ready() -> void:
	get_tree().create_timer(130.0).timeout.connect(func() -> void: get_tree().quit(2))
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
	for id: StringName in [&"woke_up", &"closet_latch_lifted", &"hall_thing_dead", &"landing", &"outside_door_tried", &"phone_tried",
			&"phone_rang", &"body_found_gone", &"call_heard", &"outside_key", &"car_keys_gone", &"cellar_locks_seen", &"note_piece_1", &"note_piece_3"]:
		Progress.add(id)
	Progress.save_checkpoint(&"landing", Transform3D(Basis.IDENTITY, Vector3(19.0, 4.85, 12.57)), _level)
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
	var puzzle: Node3D = _level.get_node("Route/ClockPuzzle")
	var sink: Node3D = _level.get_node("Rooms/HallBath/Sink")
	await _stand(sink.to_global(Vector3(0.0, 0.05, 1.3)), puzzle.get_node("DrainWatch/Drain").global_position)
	await _picture("the_drain")
	(sink.get_node("Door1") as CabinetDoor).open(0.05)
	(sink.get_node("Door2") as CabinetDoor).open(0.05)
	await _stand(sink.to_global(Vector3(0.0, 0.05, 1.5)), puzzle.get_node("DrainWatch/Pipe").global_position)
	await _picture("the_pipe_under_the_sink")
	var wrench: Node3D = puzzle.get_node("Wrench")
	await _stand(wrench.global_position + Vector3(0.6, -0.85, 1.4), wrench.global_position)
	await _picture("the_wrench_in_the_garage")
	var watch: WatchScreen = _level.get_node("Route/WatchScreen")
	Journal.keep_thing(&"drain_watch", "The watch", &"watch_screen")
	Progress.add(&"drain_watch")
	watch.open()
	await _picture("the_watch")
	watch.close()
	var box: Strongbox = puzzle.get_node("Strongbox")
	await _stand(box.to_global(Vector3(0.5, 0.05, 1.3)), box.to_global(Vector3(0.0, 0.2, 0.18)))
	await _picture("strongbox_shut")
	var clock: Node3D = _level.find_children("*", "GrandfatherClock", true, false)[0]
	await _stand(clock.to_global(Vector3(0.3, 0.05, 2.2)), clock.to_global(Vector3(0.0, 1.6, 0.0)))
	await _picture("the_clock")
	var setter: ClockSetter = puzzle.get_node("ClockSetter")
	await _stand(clock.to_global(Vector3(0.0, 0.05, 1.2)), clock.to_global(Vector3(0.0, 2.25, 0.0)))
	setter.open()
	await _picture("setting_the_hands")
	var time: Vector2i = WatchScreen.time_for()
	(setter.get_node("Layer/Screen/Face") as DialFace).turn_to(time.x, time.y)
	await _picture("hands_at_the_watchs_time")
	setter.close()
	await _stand(box.to_global(Vector3(0.3, 0.05, 0.9)), box.to_global(Vector3(0.0, 0.1, 0.18)))
	await _picture("strongbox_open")
	# The key rack by the front door, with the study key on its hook.
	await _stand(Vector3(32.45, 0.05, 31.3), _level.get_node("Route/CarKeys/KeyRack").global_position)
	await _picture("key_rack")
	# His own phone, as after the first kill.
	(_level.get_node("Route/Cellphone") as Cellphone)._try()
	await get_tree().create_timer(1.5).timeout
	await _picture("cellphone_no_signal")
	await get_tree().create_timer(3.5).timeout
	await _picture("cellphone_line")
	await get_tree().create_timer(1.0).timeout
	# The safe behind the picture, and the photos.
	var safe: SwitchSafe = _level.get_node("Route/SwitchSafe/Safe")
	await _stand(Vector3(2.9, 0.05, 2.3), safe.global_position)
	await _picture("picture_in_the_study")
	(_level.get_node("Route/SwitchSafe/Picture") as Movable).interact(_player)
	await get_tree().create_timer(1.0).timeout
	await _picture("safe_behind_it")
	var photos: PhotosScreen = _level.get_node("Route/PhotosScreen")
	(_level.get_node("Route/SwitchSafe/PhotoBox") as PhotoBox).interact(_player)
	for side: int in 4:
		await _picture("photo_%d" % (side + 1))
		photos.turn(1)
	photos.close()
	var wanted: Array[bool] = safe.pattern()
	for index: int in wanted.size():
		if wanted[index]:
			for node: Node in _level.get_node("Rooms/%s" % safe.room_names[index]).get_children():
				if node is WallSwitch:
					(node as WallSwitch).interact(_player)
					break
	await get_tree().create_timer(2.0).timeout
	await _picture("safe_open")
	var journal: Journal = _level.get_node("Route/Journal")
	(_level.get_node("Route/TornNote") as TornNoteScreen).open()
	await _picture("torn_note_again")
	(_level.get_node("Route/TornNote") as TornNoteScreen).close()
	journal.open()
	await _picture("journal")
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
