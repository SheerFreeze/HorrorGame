extends Node
## Saves pictures of the spare bulb, a blown lamp, the lamp with a new bulb, and the eyes far off in the dark
## before and after the flashlight is raised. In the main scene, with the entity's other tricks off.
## Run with a window: godot --max-fps 60 --path . res://tests/bulb_pictures.tscn -- --out=<folder>
## It always stops by itself after 150 seconds, so a fault never leaves it drawing.

var _out: String = "user://"
var _player: PlayerController
var _entity: Entity


func _ready() -> void:
	get_tree().create_timer(150.0).timeout.connect(get_tree().quit.bind(1))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	var level: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var route: Node = level.get_node_or_null("Route")
	if route != null:
		level.remove_child(route)
		route.free()
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	_player = level.get_node("Player")
	_entity = level.get_node("Entity")
	for off: String in ["uses_figure", "uses_follower", "uses_house", "uses_stalker", "uses_bulb_bursts", "can_hunt", "copies_furniture"]:
		_entity.set(off, false)
	if not _entity._navigation.is_ready:
		await _entity._navigation.ready_to_walk
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0
	_entity._tv.wait_left = 100000.0
	# A table with a lamp and a spare bulb, in the great room.
	var stand := Vector3(8.0, 0.05, 17.0)
	var table: Node3D = _add(level, "res://scenes/props/furniture/living/side_table.tscn", Vector3(8.0, 0.0, 15.2))
	await _frames(3)
	var top: float = _top_of(table)
	var lamp: LightFixture = _add(level, "res://scenes/props/lights/table_lamp.tscn", Vector3(7.85, top, 15.2))
	_add(level, "res://scenes/props/items/light_bulb.tscn", Vector3(8.25, top, 15.3))
	lamp.set_on(false)
	_player.global_position = stand
	_player.flashlight.turn_on()
	_look_at(Vector3(8.1, top + 0.1, 15.25))
	await _frames(40)
	await _save("bulbs_1_spare_bulb_on_a_table")
	lamp.set_on(true)
	await _frames(20)
	lamp.pop()
	await _frames(60)
	Inventory.pick_up(load("res://resources/items/light_bulb.tres") as Item, 1)
	_look_at(lamp.global_position + Vector3.UP * 0.3)
	await _frames(40)
	await _save("bulbs_2_blown_lamp_with_a_bulb_in_the_bag")
	var fitting: BulbFitting = get_tree().get_first_node_in_group(BulbFitting.GROUP) as BulbFitting
	print("fitting begins: ", fitting.try_fit(lamp, _player))
	await get_tree().create_timer(fitting.fit_seconds + 0.5).timeout
	_player.flashlight._set_on(false)
	await _frames(20)
	await _save("bulbs_3_lit_again_with_the_new_bulb")
	print("lamp lit: %s, bulbs left: %d" % [lamp.is_lit(), fitting.bulbs_carried()])
	lamp.set_on(false)
	# The eyes, from the same place.
	var found: bool = false
	for _call: int in 600:
		if _entity._presence._show_eyes():
			found = true
			break
	print("eyes found: ", found)
	if found:
		var at: Vector3 = _entity._presence.global_position
		_entity._presence._blink_left = 1000.0
		print("eyes %.1f m off at %s" % [at.distance_to(_entity.player_eyes()), at])
		_look_at(at)
		await _frames(3)
		await _save("eyes_1_far_off_in_the_dark")
		_player.flashlight.turn_on()
		var steps: int = 0
		while _entity._presence.place == EntityPresence.Place.EYES and steps < 120:
			steps += 1
			await get_tree().physics_frame
		print("gone %d steps after the flashlight came on" % steps)
		await _frames(2)
		await _save("eyes_2_the_flashlight_raised")
	print("fps %d" % Performance.get_monitor(Performance.TIME_FPS))
	get_tree().quit()


func _add(level: Node, path: String, at: Vector3) -> Node3D:
	var node: Node3D = (load(path) as PackedScene).instantiate()
	node.position = at
	level.add_child(node)
	return node


## The height of the top of a piece of furniture, found from above.
func _top_of(piece: Node3D) -> float:
	var from: Vector3 = piece.global_position + Vector3.UP * 2.5
	var query := PhysicsRayQueryParameters3D.create(from, piece.global_position, 1)
	var hit: Dictionary = piece.get_world_3d().direct_space_state.intersect_ray(query)
	return (hit["position"] as Vector3).y if not hit.is_empty() else 0.6


func _look_at(point: Vector3) -> void:
	var gap: Vector3 = point - _player.get_node("Head").global_position
	_player.rotation.y = atan2(-gap.x, -gap.z)
	_player.get_node("Head").rotation.x = atan2(gap.y, Vector2(gap.x, gap.z).length())


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(file + ".png"))
	print("saved ", file)
