extends Node
## Takes pictures of the route. Needs a window, so it is a drawing test:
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
	Inventory.clear()
	_level = (load("res://scenes/test/route_test.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_level)
	_player = Progress.find_player(_level)
	var entity: Entity = _level.find_children("*", "Entity", true, false)[0]
	entity.set_physics_process(false)
	entity.show_state = false
	(entity.get_node("Screen/State") as CanvasItem).hide()
	var opening: Opening = _level.get_node("Route/Opening")
	var door: Door = Progress.find_door(_level, opening.door_name)
	await opening.woke_up
	opening.hand_touched_door.connect(_picture.bind("02_hand_holds"))
	await opening.flashlight_taken
	await _picture("01_flashlight_from_the_bag")
	_look_at(door.to_global(Vector3(door.width - 0.05, 1.3, 0.0)))
	await opening.door_started_closing
	await _seconds(1.6)
	await _picture("03_hand_pulls")
	await opening.gun_taken
	await _picture("04_bag")
	await opening.finished
	await _picture("05_gun_out")
	_player.flashlight._set_on(true)
	await _stand(Vector3(15.9, 4.85, 7.6), door.to_global(Vector3(0.7, 1.4, 0.0)))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for i: int in 3:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		Input.parse_input_event(click)
		await _seconds(0.1)
		var up := click.duplicate()
		up.pressed = false
		Input.parse_input_event(up)
		await _seconds(0.4)
	print("PIC rounds after three clicks: %d, mouse captured %s" % [Inventory.rounds, Input.mouse_mode == Input.MOUSE_MODE_CAPTURED])
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _picture("06_holes")
	await _stand(Vector3(9.3, 4.85, 2.6), Vector3(7.5, 5.5, 1.83))
	await _picture("07_clothes")
	(_level.get_node("Route/LockedRoom/ClothesOverHole") as Movable).interact(_player)
	await _seconds(1.0)
	_look_at(Vector3(7.3, 5.05, 1.83))
	await _picture("08_hole")
	await _stand(Vector3(6.3, 4.85, 2.4), Vector3(5.4, 4.95, 0.45))
	await _picture("09_childs_closet")
	for path: String in ["ClothesPile", "Blanket", "Shoebox/Lid"]:
		(_level.get_node("Route/ChildsCloset/" + path) as Movable).interact(_player)
	await _stand(Vector3(5.3, 4.85, 1.25), Vector3(4.85, 4.85, 0.45))
	await _picture("10_tape_player")
	await _stand(Vector3(6.3, 4.85, 1.7), Vector3(6.6, 4.8, 0.75))
	await _picture("11_hanger")
	(_level.get_node("Route/ChildsCloset/Hanger") as KeyItem).interact(_player)
	await _stand(Vector3(5.9, 4.85, 2.5), Vector3(6.3, 5.55, 3.56))
	(_level.get_node("Route/ChildsCloset/LatchPick") as LatchPick).interact(_player)
	await _seconds(0.6)
	var game: LatchGameScreen = _level.get_node("Route/ChildsCloset/LatchPick/Game")
	await _picture("12_trying_the_latch")
	game.steer(LatchGameScreen.HAND)
	game.grip()
	for point: Vector2 in [Vector2(430, 301), Vector2(530, 262)]:
		game.steer(point)
		await _seconds(0.8)
	for i: int in 50:
		game.steer(Vector2(530, 262 - i * 1.5))
		await get_tree().physics_frame
	await _picture("12b_lifting_the_latch")
	game.stays_after_pull = 3.0
	game.good_tries = game.tries_needed - 1
	for i: int in 60:
		game.steer(Vector2(530, 187 - i * 1.5))
		await get_tree().physics_frame
		if game.is_grabbed():
			break
	await game.hand_gripped
	await _picture("12c_hand_on_the_wire")
	if not game.is_pulled:
		await game.pulled_away
	await _seconds(0.05)
	await _picture("12d_snatched")
	await _seconds(0.15)
	await _picture("12e_going")
	game.close()
	Progress.add(&"hanger_lost")
	await _stand(Vector3(2.6, 4.85, 1.9), Vector3(1.3, 5.8, 0.95))
	await _picture("13_hanger_on_pillow")
	var thing: HallThing = _level.get_node("Route/LeftHall/HallThing")
	await _stand(Vector3(4.6, 4.85, 12.2), Vector3(18.6, 6.0, 12.7))
	await _picture("14_empty_hall")
	thing.start()
	await thing.screamed
	await _seconds(0.15)
	await _picture("15_thing_charges")
	await _seconds(0.9)
	_look_at(thing.global_position + Vector3.UP * 1.3)
	await _picture("15_thing_runs")
	while thing.state != HallThing.State.DEAD:
		thing.take_shot(thing.global_position + Vector3.UP, Vector3.RIGHT)
	await _seconds(1.0)
	await _stand(thing.global_position + Vector3(-2.6, 0.05, 1.2), thing.global_position)
	await _picture("16_body")
	await _stand(Vector3(18.95, 4.85, 9.4), door.to_global(Vector3(1.1, 1.05, 0.0)))
	await _picture("17_key_in_door")
	await _stand(Vector3(33.0, 0.05, 30.6), Vector3(33.2, 1.4, 32.1))
	await _picture("18_wall_phone")
	(_level.get_node("Route/MissingBody") as MissingBody)._take_body()
	await _stand((_level.get_node("Route/MissingBody") as Node3D).global_position + Vector3(-2.6, 0.05, 0.9), (_level.get_node("Route/MissingBody") as Node3D).global_position + Vector3(1.0, 0.0, 0.0))
	await _picture("19_body_gone")
	await _stand(Vector3(11.2, 4.85, 17.9), Vector3(11.2, 5.7, 16.5))
	await _picture("20_bedroom_phone")
	await _stand(Vector3(11.3, 4.85, 17.5), Vector3(11.46, 5.7, 16.62))
	await _picture("21_piece_by_phone")
	for id: StringName in [&"note_piece_1", &"note_piece_2", &"note_piece_3"]:
		Progress.add(id)
	var table: TornNoteScreen = _level.get_node("Route/TornNote")
	table.open()
	await _picture("22_pieces_scattered")
	var second: TornPiece = table.get_node("Screen/Table/Piece2")
	second.dragged.emit((table.get_node("Screen/Table/Piece1") as TornPiece).position - second.position)
	second.dropped.emit()
	await _picture("23_two_joined")
	table.close()
	await _stand(Vector3(56.2, 0.05, 28.6), Vector3(56.98, 1.4, 28.95))
	await _picture("24_key_box")
	table.open()
	var third: TornPiece = table.get_node("Screen/Table/Piece3")
	third.dragged.emit(second.position - third.position)
	third.dropped.emit()
	await _picture("25_whole_note")
	table.close()
	var box: KeyBox = _level.get_node("Route/WayOut/KeyBox")
	box.set_shown(box.code)
	await _seconds(1.5)
	_look_at(Vector3(56.98, 1.4, 28.95))
	await _picture("26_box_open")
	await _stand(Vector3(32.3, 0.05, 30.7), Vector3(32.55, 1.5, 32.1))
	await _picture("27_key_rack")
	Progress.add(&"outside_key")
	await _stand(Vector3(32.2, 0.05, 30.0), Vector3(32.6, 0.9, 32.1))
	await _picture("28_keys_gone")
	await _stand(Vector3(35.5, 0.05, 30.5), Vector3(40.5, 0.0, 25.5))
	await _picture("29_mud_through_the_hall")
	await _stand(Vector3(42.6, 0.05, 12.5), Vector3(44.2, 0.9, 14.55))
	await _picture("30_cellar_locks")
	await _stand(Vector3(134.8, 0.1, -55.0), Vector3(137.3, 1.1, -55.0))
	await _picture("31_bucket_in_barn")
	Progress.add(&"well_bucket")
	Progress.add(&"well_rope")
	await _stand(Vector3(150.0, 0.1, 131.6), Vector3(150.0, 0.9, 135.0))
	await _picture("32_well")
	var run: StormRun = _level.get_node("Route/Outside/StormRun")
	run.restart_when_caught = false
	run.uses_entity = false
	(_level.get_node("Route/Outside/WellDraw") as WellDraw).interact(_player)
	await _seconds(6.0)
	_look_at(run.chaser_position() + Vector3.UP * 1.3)
	await _seconds(0.4)
	await _picture("33_out_of_the_well")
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
	_player.set_view(_player.rotation.y, atan2(gap.y, Vector2(gap.x, gap.z).length()))


func _seconds(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _picture(label: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(label + ".png"))
