extends Node
## Saves pictures of the fight on the stairs down, in the test level, as the player sees it.
## Run with a window: godot --max-fps 60 --path . res://tests/descent_pictures.tscn -- --out=<folder>
## It always stops by itself after 100 seconds, so a fault never leaves it drawing.

var _out: String = "user://"
var _player: PlayerController
var _ambush: StairAmbush
var _creature: Node3D


func _ready() -> void:
	get_tree().create_timer(100.0).timeout.connect(get_tree().quit.bind(1))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	var level: Node3D = (load("res://scenes/test/descent_test.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	_player = level.get_node("Player")
	var descent: Descent = level.get_node("Descent")
	_ambush = descent.get_node("Ambush")
	_creature = _ambush.get_node("Creature")
	_ambush.restart_when_killed = false
	var pistol: Pistol = _player.get_node("Head/Camera/Pistol")
	pistol.spread_hip = 0.0
	Inventory.weapon = load("res://resources/items/pistol.tres") as Item
	Inventory.rounds = 13
	# On the third flight, above the attack point, looking down the stairs.
	_player.global_position = descent.to_global(Vector3(7.6, -13.3, 12.6))
	var down: Vector2 = _player.view_toward(descent.to_global(Vector3(-0.6, -17.0, 12.6)))
	_player.set_view(down.x, down.y)
	_player.flashlight.turn_on()
	descent.start_loading()
	await _seconds(2.5)
	await _save("1_flashlight_still_works")

	descent.close_way_back()
	_ambush.climb_speed = 1.5
	# Standing here is past the attack point, so the creature is sent.
	_player.global_position = descent.to_global(Vector3(4.6, -15.0, 12.6))
	await _seconds(0.3)
	_ambush.send_creature()
	await _seconds(_ambush.glow_seconds + 0.5)
	while _ambush.creature_distance() > 6.5:
		await get_tree().process_frame
	_ambush.climb_speed = 0.05
	_aim()
	await _seconds(0.5)
	await _save("2_flashlight_dead_it_comes_up")

	# The first shot of a run can cost a long frame, so the flash may be over before it is drawn: try twice.
	for shot: int in 2:
		_ambush.climb_speed = 1.5
		while _ambush.creature_distance() > 6.5:
			await get_tree().process_frame
		_ambush.climb_speed = 0.05
		_aim()
		await get_tree().process_frame
		var before: int = Time.get_ticks_msec()
		pistol.shoot()
		await _save("3_muzzle_flash_far_shot_%d" % (shot + 1))
		print("shot %d: %d ms until it was drawn" % [shot + 1, Time.get_ticks_msec() - before])
		await _seconds(1.0)
	await _save("4_after_the_shots")

	_ambush.climb_speed = 1.5
	while _ambush.creature_distance() > 3.2:
		await get_tree().process_frame
	_aim()
	await get_tree().process_frame
	pistol.shoot()
	await _save("5_muzzle_flash_near")

	while not _ambush.is_struggling:
		await get_tree().process_frame
	await _seconds(0.3)
	await _save("6_it_has_hold_press_the_key")
	for press: int in _ambush.presses:
		await get_tree().process_frame
		Input.action_press(_ambush.asked_action)
		await _frames(2)
		for action: StringName in _ambush.asked_actions:
			Input.action_release(action)
		await _frames(2)
	await _seconds(0.5)
	await _save("7_torn_free")

	while not _ambush.is_driven_off and not _ambush.has_killed:
		while _ambush.creature_distance() > 4.5 and not _ambush.is_driven_off:
			await get_tree().process_frame
		_aim()
		await get_tree().physics_frame
		pistol.shoot()
		await _seconds(pistol.shot_seconds + 0.1)
	await _seconds(_ambush.flashlight_back_seconds + 3.0)
	_player.set_view(down.x, down.y)
	await _seconds(0.5)
	await _save("8_driven_off_flashlight_back")
	print("fps %d, hits %d" % [Performance.get_monitor(Performance.TIME_FPS), _ambush.hits])
	get_tree().quit()


func _aim() -> void:
	var view: Vector2 = _player.view_toward(_creature.global_position + Vector3.UP * 1.3)
	_player.set_view(view.x, view.y)


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _seconds(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(file + ".png"))
	print("saved ", file)
