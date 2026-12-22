extends "res://tests/ui/ui_check.gd"
## Being killed: the death scene through the player's eyes, the dark, and the level again.
## Run: godot --path . -s res://tests/ui/death_check.gd
## With `-- film` it also saves a picture every 0.3 s of the kill.

func _run() -> void:
	await _begin()
	var film: bool = OS.get_cmdline_user_args().has("film")
	change_scene_to_file("res://scenes/main.tscn")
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
	death.call(&"kill", killer, &"Crawler")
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
		await create_timer(9.0).timeout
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
		var other: Node = again.get_node("Death")
		other.set(&"restart", false)
		other.call(&"kill", null, &"unseen")
		await _wait(3)
		_check("killed by something without a body: dark at once, no scene", (other.get_node("Screen/Black") as Control).visible and current_scene.find_children("*", "DeathScene", true, false).is_empty())
	_finish()
