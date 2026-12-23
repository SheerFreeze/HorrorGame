extends "res://tests/ui/ui_check.gd"
## Being killed: the death scene through the player's eyes, the dark, and the level again.
## Run: godot --path . -s res://tests/ui/death_check.gd
## With `-- film` it also saves a picture every 0.3 s of the kill.

func _run() -> void:
	await _begin()
	var film: bool = OS.get_cmdline_user_args().has("film")
	change_scene_to_file(_level_file())
	await _wait(40)
	var player: Node3D = current_scene.get_node("Player")
	var death: Node = player.get_node("Death")
	var camera: Camera3D = player.get_node("Head/Camera")
	_check("alive: nothing black, the player moves", not (death.get_node("Screen/Black") as Control).visible and player.is_physics_processing())
	await _tap(KEY_F)
	await _tap(KEY_TAB)
	await _wait(5)
	var killer := Node3D.new()
	current_scene.add_child(killer)
	killer.global_position = player.global_position - player.global_basis.z * 1.2
	var beats: Array[StringName] = []
	var ended: Array[bool] = [false]
	death.connect(&"finished", func() -> void: ended[0] = true)
	death.call(&"kill", killer, &"HallThing")
	await _wait(2)
	var scene: Node3D = current_scene.find_children("*", "DeathScene", true, false)[0]
	scene.connect(&"beat", func(what: StringName) -> void: beats.append(what))
	_check("the bag shuts, the gun and the crosshair go", get_nodes_in_group(&"open_screen").is_empty() and not (player.get_node("Head/Camera/Pistol") as Node3D).visible and not (player.get_node("HUD") as CanvasLayer).visible)
	_check("the player cannot move or look", not player.is_physics_processing() and not player.is_processing_unhandled_input())
	_check("the scene stands at the player's feet and faces the killer", scene.global_position.is_equal_approx(player.global_position) and (-scene.global_basis.z).dot((killer.global_position - player.global_position).normalized()) > 0.99)
	_check("the killer in the level is hidden", not killer.visible)
	var eyes: Node3D = scene.get_node("Victim/Eyes")
	var shots: int = 0
	var lowest: float = 99.0
	var followed: bool = true
	var time: float = 0.0
	while not ended[0] and time < 12.0:
		await process_frame
		time += root.get_process_delta_time()
		if is_instance_valid(camera) and time < 6.0:
			lowest = minf(lowest, camera.global_position.y - player.global_position.y)
		if time > 0.4 and not ended[0] and is_instance_valid(eyes) and is_instance_valid(camera):
			followed = followed and (not eyes.is_inside_tree() or camera.global_position.distance_to(eyes.global_position) < 0.3)
		if film and time > shots * 0.3 and time < 6.3:
			await _snap("d_%02d" % shots)
			shots += 1
	_check("the view follows the eyes of the body", followed)
	_check("the view ends on the floor (%.2f m up)" % lowest, lowest < 0.4)
	_check("it takes 6.6 s and 1.4 s of dark (%.1f s)" % time, time > 7.5 and time < 8.6)
	_check("the moments for sounds came: %s" % [beats], beats.count(&"stab") == 3 and beats.has(&"grab") and beats.has(&"slam"))
	await _wait(20)
	var again: Node3D = current_scene.get_node_or_null("Player") if current_scene != null else null
	_check("the level starts again with a new player", again != null and again != player and again.is_physics_processing() and not (again.get_node("Death/Screen/Black") as Control).visible)
	var entity: Node3D = null if again == null else current_scene.get_node_or_null("Entity") as Node3D
	if entity != null:
		entity.set(&"is_physical", true)
		entity.emit_signal(&"caught")
		entity.set(&"is_physical", false)
		await _wait(3)
		_check("caught by the entity: its own restart is off, it is hidden and a death scene plays", entity.get(&"restart_when_caught") == false and not entity.visible and current_scene.find_children("*", "DeathScene", true, false).size() == 1)
		await create_timer(10.5).timeout
		again = current_scene.get_node_or_null("Player") if current_scene != null else null
		_check("and the level starts again after it", again != null and not is_instance_valid(entity))
		entity = current_scene.get_node_or_null("Entity") as Node3D
		entity.set(&"restart_when_caught", false)
		entity.set(&"is_physical", true)
		entity.emit_signal(&"caught")
		entity.set(&"is_physical", false)
		await _wait(3)
		_check("an enemy with its restart off is left alone", not again.get_node("Death").get(&"is_dying"))
	if again != null:
		# A catch that is not a real death: the same up to the black, then the player wakes elsewhere.
		var code := GDScript.new()
		code.source_code = "extends Node3D\nvar restart_when_caught := true\nvar woke_calls := 0\nfunc is_catch_false() -> bool:\n\treturn true\nfunc wake_elsewhere() -> void:\n\twoke_calls += 1\n\tget_parent().get_node(\"Player\").global_position = Vector3(28, 0.2, 60)\n"
		code.reload()
		var faker := Node3D.new()
		faker.set_script(code)
		current_scene.add_child(faker)
		faker.global_position = again.global_position - again.global_basis.z * 1.2
		var dying: Node = again.get_node("Death")
		var look: Transform3D = (again.get_node("Head/Camera") as Camera3D).transform
		var woke: Array[bool] = [false]
		dying.connect(&"woke", func() -> void: woke[0] = true)
		dying.call(&"_on_caught", faker)
		await _wait(3)
		_check("a false catch plays a death scene like a real one", dying.get(&"is_dying") == true and current_scene.find_children("*", "DeathScene", true, false).size() == 1 and not again.is_physics_processing())
		var waited: float = 0.0
		while dying.get(&"is_dying") == true and waited < 12.0:
			await process_frame
			waited += root.get_process_delta_time()
		await _wait(3)
		_check("eyes opening: the black is fading, the view is out of focus, the player can move already", (dying.get_node("Screen/Blur") as Control).visible and (dying.get_node("Screen/Black") as Control).visible and (dying.get_node("Screen/Black") as Control).modulate.a < 1.0 and again.is_physics_processing() and not woke[0])
		var clearing: float = 0.0
		while not woke[0] and clearing < 8.0:
			await process_frame
			clearing += root.get_process_delta_time()
		await _wait(3)
		_check("the view is sharp again after %.1f s" % clearing, woke[0] and not (dying.get_node("Screen/Blur") as Control).visible and clearing > 3.0 and clearing < 5.0)
		_check("then no new level: the player wakes where the enemy put them (%.1f s)" % waited, woke[0] and is_instance_valid(again) and current_scene.get_node("Player") == again and again.global_position.distance_to(Vector3(28, 0.2, 60)) < 1.0 and faker.get(&"woke_calls") == 1)
		_check("and is given back whole: moving, view, gun, crosshair, no black, no scene left", again.is_physics_processing() and again.is_processing_unhandled_input() and (again.get_node("Head/Camera") as Camera3D).transform.is_equal_approx(look) and (again.get_node("HUD") as CanvasLayer).visible and not (dying.get_node("Screen/Black") as Control).visible and dying.get(&"is_dying") == false and current_scene.find_children("*", "DeathScene", true, false).is_empty() and faker.visible and faker.get(&"restart_when_caught") == true)
		faker.queue_free()
		var other: Node = again.get_node("Death")
		other.set(&"restart", false)
		other.call(&"kill", null, &"unseen")
		await _wait(3)
		_check("killed by something without a body: dark at once, no scene", (other.get_node("Screen/Black") as Control).visible and current_scene.find_children("*", "DeathScene", true, false).is_empty())
		await _crawler(again, film)
	_finish()


## The Crawler has a scene of its own: its model plays its `kill` and the player stays standing.
func _crawler(player: Node3D, film: bool) -> void:
	# The dark of the kill before this one has to be over.
	await create_timer(2.0).timeout
	var death: Node = player.get_node("Death")
	var camera: Camera3D = player.get_node("Head/Camera")
	death.set(&"is_dying", false)
	(death.get_node("Screen/Black") as Control).hide()
	var killer := Node3D.new()
	current_scene.add_child(killer)
	killer.global_position = player.global_position - player.global_basis.z * 1.2
	var made_for_it: bool = true
	for i: int in 6:
		var picked: Node = death.call(&"_pick", &"Crawler")
		made_for_it = made_for_it and picked.name == &"DeathByCrawler"
		picked.free()
	_check("the Crawler always gets its own scene", made_for_it)
	var beats: Array[StringName] = []
	var ended: Array[bool] = [false]
	death.connect(&"finished", func() -> void: ended[0] = true)
	death.call(&"kill", killer, &"Crawler")
	await _wait(2)
	var scene: Node3D = current_scene.find_children("*", "DeathScene", true, false)[0]
	scene.connect(&"beat", func(what: StringName) -> void: beats.append(what))
	var model: AnimationPlayer = scene.get_node("Killer/Model/AnimationPlayer")
	var lowest: float = 99.0
	var played: bool = false
	var shots: int = 0
	var time: float = 0.0
	while not ended[0] and time < 14.0:
		await process_frame
		time += root.get_process_delta_time()
		played = played or (model.current_animation == &"kill" and model.current_animation_position > 3.0)
		lowest = minf(lowest, camera.global_position.y - player.global_position.y)
		if film and time > shots * 0.4 and time < 8.0:
			await _snap("c_%02d" % shots)
			shots += 1
	_check("its model plays its kill", played)
	_check("the player stays on their feet (%.2f m up at the lowest)" % lowest, lowest > 1.5)
	_check("it takes 8 s and 1.4 s of dark (%.1f s)" % time, time > 9.0 and time < 10.0)
	_check("its moments for sounds came: %s" % [beats], beats.has(&"grab") and beats.has(&"tongue") and beats.has(&"choke") and beats.has(&"open") and beats.has(&"swallow"))
