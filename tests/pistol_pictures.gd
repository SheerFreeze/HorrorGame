extends Node
## Saves pictures of the pistol in the player's hand in the real house, in the dark with the flashlight.
## Run with a window: godot --max-fps 60 --path . res://tests/pistol_pictures.tscn -- --out=<folder>
## It always stops by itself after 50 seconds, so a fault never leaves it drawing.

var _out: String = "user://"


func _ready() -> void:
	get_tree().create_timer(50.0).timeout.connect(get_tree().quit.bind(1))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	var level: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var entity: Entity = level.get_node_or_null("Entity") as Entity
	if entity != null:
		entity.can_hunt = false
	get_tree().current_scene = null
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	var player: PlayerController = level.get_node("Player")
	player.global_position = Vector3(8, 0.05, 20.5)
	Inventory.pick_up(load("res://resources/items/pistol.tres"))
	player.flashlight.turn_on()
	await _frames(150)
	await _save("pistol_game_hip")
	Input.action_press("aim")
	await _frames(60)
	await _save("pistol_game_aim")
	Input.action_release("aim")
	await _frames(40)
	# From the side, close, lit only by the player's own flashlight and the gun's small glow.
	var side: Camera3D = Camera3D.new()
	level.add_child(side)
	var gun: Vector3 = player.pistol.global_position
	var view: Basis = player.pistol.global_basis
	side.fov = 35.0
	side.near = 0.02
	side.look_at_from_position(gun + view * Vector3(0.32, 0.06, -0.16), gun + view * Vector3(0.0, -0.02, -0.05))
	side.make_current()
	await _frames(20)
	await _save("pistol_game_side")
	print("fps %d" % Performance.get_monitor(Performance.TIME_FPS))
	get_tree().quit()


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(file + ".png"))
	print("saved ", file)
