extends Node
## Saves pictures of the front porch's pillars and railing in the real house: from the yard under the
## flashlight, and close up under a plain lamp.
## Run with a window: godot --max-fps 60 --path . res://tests/porch_pictures.tscn -- --out=<folder>
## It always stops by itself after 90 seconds, so a fault never leaves it drawing.

var _out: String = "user://"


func _ready() -> void:
	get_tree().create_timer(90.0).timeout.connect(get_tree().quit.bind(1))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	var level: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var entity: Entity = level.get_node_or_null("Entity") as Entity
	if entity != null:
		entity.can_hunt = false
		entity.can_haunt = false
		entity.show_state = false
	# A key pressed by the person at the PC must not pause it.
	level.get_node("PauseMenu").free()
	get_tree().current_scene = null
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	var player: PlayerController = level.get_node("Player")
	var pillar: Vector3 = Vector3(-3.4213, 0.0, 39.2021)
	# On the porch, a few steps from the second pillar, flashlight on it.
	# The story puts the player in the bedroom when the level starts: let it, then move.
	await _frames(120)
	player.global_position = pillar + Vector3(4.5, 0.3, -3.2)
	player.velocity = Vector3.ZERO
	player.flashlight.turn_on()
	await _frames(20)
	var eyes: Vector2 = player.view_toward(pillar + Vector3.UP * 1.5)
	player.set_view(eyes.x, eyes.y)
	await _frames(30)
	await _save("porch_game_flashlight")
	eyes = player.view_toward(pillar + Vector3(1.8, 0.6, 0.0))
	player.set_view(eyes.x, eyes.y)
	await _frames(30)
	await _save("porch_game_flashlight_rail")
	eyes = player.view_toward(pillar + Vector3(30.0, 1.4, -3.0))
	player.set_view(eyes.x, eyes.y)
	await _frames(30)
	await _save("porch_game_flashlight_along")
	# Close, under a plain lamp, to check the models themselves.
	player.flashlight.black_out(30.0)
	var lamp: OmniLight3D = OmniLight3D.new()
	level.add_child(lamp)
	lamp.global_position = pillar + Vector3(1.5, 2.2, -2.0)
	lamp.omni_range = 9.0
	lamp.light_energy = 1.6
	var view: Camera3D = Camera3D.new()
	level.add_child(view)
	view.fov = 50.0
	view.make_current()
	for shot: Array in [["porch_game_pillar", Vector3(1.9, 1.7, 4.4), Vector3(0.6, 1.7, 0.0)],
			["porch_game_base", Vector3(0.9, 0.7, 1.3), Vector3(0.2, 0.35, 0.0)],
			["porch_game_capital", Vector3(1.0, 2.5, 1.7), Vector3(0.0, 3.3, 0.0)],
			["porch_game_rail", Vector3(0.5, 1.5, 1.7), Vector3(1.8, 0.6, 0.0)],
			["porch_game_floor", Vector3(2.6, 1.2, -2.6), Vector3(0.3, 0.0, -0.3)],
			["porch_game_ceiling", Vector3(3.0, 1.2, -4.5), Vector3(0.0, 3.7, 0.0)]]:
		view.look_at_from_position(pillar + (shot[1] as Vector3), pillar + (shot[2] as Vector3))
		await _frames(20)
		await _save(shot[0] as String)
	print("fps %d" % Performance.get_monitor(Performance.TIME_FPS))
	get_tree().quit()


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(file + ".png"))
	print("saved ", file)
