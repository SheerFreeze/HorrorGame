extends Node
## Saves pictures of the entity in the real level, seen by the player's own camera.
## Run with a window: godot --max-fps 60 --path . res://tests/entity_pictures.tscn -- --out=<folder>
## It always stops by itself after 40 seconds, so a fault never leaves it drawing.

var _out: String = "user://"


func _ready() -> void:
	get_tree().create_timer(40.0).timeout.connect(get_tree().quit.bind(1))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	var level: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var entity: Entity = (load("res://scenes/enemies/entity.tscn") as PackedScene).instantiate()
	entity.restart_when_caught = false
	entity.show_state = true
	entity.first_form_seconds = 100000.0
	level.add_child(entity)
	get_tree().current_scene = null
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	var player: PlayerController = level.get_node("Player")
	await entity.get_node("Navigation").ready_to_walk
	player.flashlight._set_on(true)
	entity.is_physical = true
	# Held in the beam in the upstairs hall, then coming, then lit only from the edge.
	await _shot(entity, player, Vector3(23.5, 4.85, 9), Vector3(28.5, 4.8, 9), 0.0, "1_lit_near")
	await _shot(entity, player, Vector3(8, 0.05, 18), Vector3(8, 0, 25), 0.0, "2_great_room")
	await _shot(entity, player, Vector3(8, 0.05, 18), Vector3(8, 0, 23), 24.0, "3_edge_of_light")
	await _shot(entity, player, Vector3(23.4, 4.85, 10.5), Vector3(23.4, 2.2, 17), 0.0, "4_on_the_stairs")
	print("fps %d" % Performance.get_monitor(Performance.TIME_FPS))
	get_tree().quit()


func _shot(entity: Entity, player: PlayerController, from: Vector3, at: Vector3, aside: float, name: String) -> void:
	player.global_position = from
	player.velocity = Vector3.ZERO
	entity.global_position = entity._navigation.closest(at)
	entity._body.gather()
	entity._change_state(Entity.State.CHASE)
	entity._fear_left = 0.0
	for frame: int in 170:
		if frame < 100:
			# Wait in place while it takes shape.
			entity.global_position = entity._navigation.closest(at)
			entity._mover.stop()
			player.global_position = from
		var head: Node3D = player.get_node("Head")
		var gap: Vector3 = entity.global_position + Vector3.UP * 0.7 - head.global_position
		player.rotation.y = atan2(-gap.x, -gap.z) + deg_to_rad(aside)
		head.rotation.x = atan2(gap.y, Vector2(gap.x, gap.z).length())
		await get_tree().process_frame
		if frame == 98 or frame == 150:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [_out, name, frame])
