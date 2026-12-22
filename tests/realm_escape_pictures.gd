extends Node
## Saves pictures of the run along the realm's path: the stairs breaking off, the path falling, the things to dodge, the long fall.
## Run with a window: godot --max-fps 60 --path . res://tests/realm_escape_pictures.tscn -- --out=<folder>
## It always stops by itself after 130 seconds, so a fault never leaves it drawing.

var _out: String = "user://"
var _player: PlayerController
var _realm: Node3D
var _entry: Node3D


func _ready() -> void:
	get_tree().create_timer(130.0).timeout.connect(get_tree().quit.bind(1))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	Progress.clear()
	var level: Node3D = (load("res://scenes/test/descent_test.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	_player = level.get_node("Player")
	var death: Death = _player.get_node("Death")
	death.restart = false
	var descent: Descent = level.get_node("Descent")
	_realm = descent.get_node("Realm")
	_player.global_position = _realm.to_global(Vector3(3.5, 0.05, 0.0))
	descent.start_loading()
	while not descent.is_realm_ready:
		await get_tree().process_frame
	descent.close_way_back()
	(descent.get_node("Ambush") as StairAmbush).end()
	_entry = _realm.get_node("RealmEntry")
	var escape: RealmEscape = _entry.get_node("Escape")
	var hazards: Node3D = _entry.get_node("Hazards")

	# The stop: stand in it and let it play.
	_player.global_position = (escape.get_node("StopPoint") as Node3D).global_position + Vector3(0.5, -1.4, 0)
	await escape.looked_back
	await _wait(0.9)
	await _save("escape_1_the_stairs_break_off")
	await _wait(1.6)
	await _save("escape_2_the_path_goes_after_them")
	while _player.is_held():
		await get_tree().process_frame
	# From further on, looking back at the falling.
	await _on_slab(11, _slab(8) + Vector3.UP)
	await _wait(1.2)
	await _save("escape_3_the_path_falling_behind")
	escape.crumble_speed = 0.25

	var rock: FallingRock = hazards.get_node("Rock_1")
	_stand(rock.to_global(Vector3(-1.2, 0, 5.6)))
	_look(rock.to_global(Vector3(0, 3.0, 0)))
	await rock.loosened
	await _wait(0.5)
	await _save("escape_4_a_rock_about_to_fall")
	await rock.fell
	await _wait(0.22)
	await _save("escape_5_the_rock_falling")

	var roof: RoofSlab = hazards.get_node("RoofSlab")
	_stand(roof.to_global(Vector3(0, 0, 8.6)))
	_look(roof.to_global(Vector3(0, 1.0, 0)))
	await roof.landed
	await _wait(0.3)
	await _save("escape_6_the_roof_across_the_path")
	_stand(roof.to_global(Vector3(0, 0, 2.2)))
	Input.action_press("crawl")
	await _wait(1.0)
	_look(roof.to_global(Vector3(0, 0.3, -3.0)))
	await _wait(0.3)
	await _save("escape_7_crawling_under_it")
	Input.action_release("crawl")

	var fire: Fireball = hazards.get_node("Fire_1")
	_stand(fire.to_global(Vector3(0, 0, 5.5)))
	_look(fire.to_global(Vector3(0, 0.6, 0)))
	await fire.launched
	await _wait(fire.flight_seconds * 0.42)
	await _save("escape_8_a_fireball_crossing")

	# Lava far below, rising: the spout that stands highest right now.
	var best: Node3D = null
	for spout: Node in _realm.get_node("RealmFar/Spouts").get_children():
		if best == null or (spout as Node3D).scale.y > best.scale.y:
			best = spout
	_look(best.global_position + Vector3.UP * 1200.0)
	await _wait(0.3)
	await _save("escape_9_lava_rising_far_below")

	# The long fall.
	var zone: FallZone = _entry.get_node("Fall")
	_player.global_position = fire.to_global(Vector3(9.0, 0.0, 0))
	await zone.player_fell
	await _wait(2.5)
	await _save("fall_1_after_two_seconds")
	await _wait(4.5)
	await _save("fall_2_after_seven_seconds")
	await _wait(3.6)
	await _save("fall_3_just_before_the_lava")
	print("fps %d" % Performance.get_monitor(Performance.TIME_FPS))
	await zone.hit_lava
	await _wait(0.3)
	await _save("fall_4_the_dark")
	get_tree().quit()


## Puts the player on the path at a place, whatever its height there.
func _stand(place: Vector3) -> void:
	var from: Vector3 = place + Vector3.UP * 6.0
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 14.0))
	_player.global_position = (hit["position"] as Vector3) + Vector3.UP * 0.05 if not hit.is_empty() else place
	_player.velocity = Vector3.ZERO


func _slab(number: int) -> Vector3:
	return (_entry.get_node("Path/Slab_%02d" % number) as Node3D).to_global(Vector3(0, 0.4, 0))


func _on_slab(number: int, look_at_point: Vector3) -> void:
	_player.global_position = _slab(number)
	_player.velocity = Vector3.ZERO
	for _i: int in 10:
		await get_tree().process_frame
	_look(look_at_point)


func _look(point: Vector3) -> void:
	var view: Vector2 = _player.view_toward(point)
	_player.set_view(view.x, view.y)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(file + ".png"))
	print("saved ", file)
