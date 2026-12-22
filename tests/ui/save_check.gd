extends "res://tests/ui/ui_check.gd"
## The saved game: written at a checkpoint, Continue on the main menu brings it back, and
## a new game asks first. It uses a save file of its own, never the player's.
## Run: godot --path . -s res://tests/ui/save_check.gd   (also works with --headless)

func _run() -> void:
	await _begin()
	var inv: Node = root.get_node("Inventory")
	var progress: Node = root.get_node("Progress")
	var save: Node = root.get_node("SaveGame")
	save.delete()
	var level: Node3D = _level()
	root.add_child(level)
	await _wait(20)
	progress.save_checkpoint(&"check_alone", Transform3D.IDENTITY, level)
	await _wait(2)
	_check("a level started by itself saves nothing", not save.exists())
	progress.clear()
	save.is_on = true
	_check("nothing saved at first", not save.exists())
	progress.add(&"check_too_early")
	await _wait(2)
	_check("nothing is written before the first checkpoint", not save.exists())
	progress.clear()

	# A game in which something was done and is carried, then a checkpoint.
	var player: Node3D = level.get_node("Player")
	var flashlight: Node = player.get_node("Head/Camera/Flashlight")
	inv.pick_up(load("res://resources/items/pistol.tres"))
	inv.pick_up(load("res://resources/items/battery.tres"), 2)
	inv.pick_up(load("res://resources/items/ammo.tres"), 9)
	inv.rounds = 5
	inv.chest.add(load("res://resources/items/battery.tres"), 1)
	flashlight.set(&"charge", 0.4)
	progress.add(&"check_done_before")
	progress.remember_value(&"check_number", 417)
	progress.remember_place(&"check_place", Transform3D(Basis.IDENTITY, Vector3(1, 2, 3)))
	var stand: Transform3D = Transform3D(Basis.from_euler(Vector3(0, 1.0, 0)), Vector3(28, 0.2, 60))
	var wrote: Array[bool] = [false]
	save.connect(&"saved", func() -> void: wrote[0] = true)
	progress.save_checkpoint(&"check_point", stand, level)
	await _wait(2)
	_check("a checkpoint writes the save by itself", wrote[0] and save.exists())
	# After the checkpoint: what is done is kept, what is picked up is not (the same as dying).
	inv.pick_up(load("res://resources/items/battery.tres"), 3)
	progress.add(&"check_done_after")
	await _wait(2)
	level.queue_free()
	inv.clear()
	progress.clear()
	await _wait(5)

	# As after quitting: the menu offers to go on.
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	await _wait(5)
	var m: Node = current_scene
	menu = m.get_node("Screen")
	var go_on: Button = menu.get_node("Choices/Continue")
	_check("Continue can be chosen and is marked", not go_on.disabled and go_on.has_focus())
	await create_timer(2.5).timeout
	await _snap("v_continue")
	await _click(_c("Choices/Start"))
	_check("Start asks first, Back marked", menu.get_node("NewGame").visible and not menu.get_node("Choices").visible and (menu.get_node("NewGame/Back") as Button).has_focus() and current_scene == m)
	await _snap("v_question")
	await _tap(KEY_ESCAPE)
	_check("Esc takes the question away", not menu.get_node("NewGame").visible and menu.get_node("Choices").visible)
	await _click(_c("Choices/Start"))
	await _click(_c("NewGame/Back"))
	_check("Back too, and the save is still there", menu.get_node("Choices").visible and save.exists() and current_scene == m)
	await _click(_c("Choices/Continue"))
	var t := Time.get_ticks_msec()
	while current_scene == null or current_scene.scene_file_path != "res://scenes/main.tscn":
		await process_frame
		if Time.get_ticks_msec() - t > 15000: break
	await _wait(30)
	player = current_scene.get_node("Player")
	flashlight = player.get_node("Head/Camera/Flashlight")
	# Without a window the mouse cannot be caught.
	_check("Continue: the game, mouse caught", player != null and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless"))
	_check("at the checkpoint (%.1f m off)" % player.global_position.distance_to(stand.origin), player.global_position.distance_to(stand.origin) < 0.5 and absf(angle_difference(player.global_rotation.y, 1.0)) < 0.05)
	_check("the bag, chest, gun and flashlight as they were there", inv.weapon != null and inv.weapon.id == &"pistol" and inv.rounds == 5 and inv.bag.count_of("battery") == 2 and inv.bag.count_of("ammo") == 9 and inv.chest.count_of("battery") == 1 and is_equal_approx(flashlight.get(&"charge"), 0.4))
	_check("what was done is done, also after the checkpoint", progress.has(&"check_done_before") and progress.has(&"check_done_after") and progress.value_of(&"check_number") == 417 and progress.place_of(&"check_place").origin == Vector3(1, 2, 3))
	var opening: Node = current_scene.get_node_or_null("Route/Opening")
	_check("the opening does not play again", opening == null or opening.get(&"is_playing") != true)
	await _snap("v_loaded")

	# A new game for real wipes it.
	paused = false
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	await _wait(5)
	menu = current_scene.get_node("Screen")
	await create_timer(2.5).timeout
	await _click(_c("Choices/Start"))
	await _click(_c("NewGame/Yes"))
	t = Time.get_ticks_msec()
	while current_scene == null or current_scene.scene_file_path != "res://scenes/main.tscn":
		await process_frame
		if Time.get_ticks_msec() - t > 15000: break
	await _wait(10)
	_check("Start new game: nothing carried, nothing done", inv.bag.count_of("battery") == 0 and inv.weapon == null and not progress.has(&"check_done_before"))

	# A broken file is no save.
	var broken := FileAccess.open(save.path, FileAccess.WRITE)
	broken.store_string("not a saved game")
	broken.close()
	_check("a broken file counts as no save", not save.exists() and save.load_game()["found"] == false)
	save.delete()
	_finish()
