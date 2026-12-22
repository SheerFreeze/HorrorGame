extends Node
## Saves pictures of the Crawler's Blender model crawling at the player in the real house,
## in the dark with the flashlight, and from the side under a plain lamp.
## Run with a window: godot --max-fps 60 --path . res://tests/crawler_pictures.tscn -- --out=<folder>
## It always stops by itself after 90 seconds, so a fault never leaves it drawing.
## crawl_NN.png and chase_NN.png are 24 pictures a second of the crawl and of the chase, for moving previews.

const FRAME: float = 1.0 / 24.0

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
	# The upstairs hall: long, empty and dark.
	player.global_position = Vector3(23.5, 4.85, 9)
	player.flashlight.turn_on()
	await _frames(120)
	var crawler: CrawlerBody = (load("res://scenes/enemies/crawler_body.tscn") as PackedScene).instantiate()
	crawler.plays_by_itself = false
	level.add_child(crawler)
	var toward: Vector3 = Vector3.RIGHT
	var start: Vector3 = Vector3(28.6, 4.8, 9)
	crawler.global_position = start
	crawler.look_at(Vector3(player.global_position.x, start.y, player.global_position.z), Vector3.UP)
	var eyes: Vector2 = player.view_toward(start + Vector3(-0.45, 0.4, 0.0))
	player.set_view(eyes.x, eyes.y)
	await _frames(30)
	# Two rounds of the crawl, coming at the player at the speed it was made for.
	await _come(player, crawler, 0.53, 80, "crawl")
	# The chase from the same place: the scuttle at 3 metres a second.
	crawler.global_position = start
	await _come(player, crawler, 3.0, 32, "chase")
	crawler.move_at(0.53)
	# From the side and from in front, close, under a plain lamp, to check the model itself.
	player.flashlight.black_out(30.0)
	var lamp: OmniLight3D = OmniLight3D.new()
	level.add_child(lamp)
	lamp.global_position = crawler.global_position + Vector3.UP * 1.6 + toward * 0.3
	lamp.omni_range = 5.0
	lamp.light_energy = 1.2
	var side: Camera3D = Camera3D.new()
	level.add_child(side)
	side.fov = 50.0
	var across: Vector3 = toward.cross(Vector3.UP)
	var middle: Vector3 = crawler.global_position + toward * 0.25 + Vector3.UP * 0.35
	side.look_at_from_position(middle + across * 1.9 + Vector3.UP * 0.3, middle)
	side.make_current()
	await _frames(20)
	await _save("crawler_game_side")
	side.look_at_from_position(middle - toward * 1.5 + across * 0.5 + Vector3.UP * 0.25, middle - toward * 0.3)
	await _frames(20)
	await _save("crawler_game_front")
	print("fps %d" % Performance.get_monitor(Performance.TIME_FPS))
	get_tree().quit()


func _come(player: PlayerController, crawler: CrawlerBody, speed: float, pictures: int, file: String) -> void:
	crawler.move_at(speed)
	for frame: int in pictures:
		crawler.advance(FRAME)
		crawler.global_position += Vector3.LEFT * speed * FRAME
		var eyes: Vector2 = player.view_toward(crawler.global_position + Vector3(-0.45, 0.4, 0.0))
		player.set_view(eyes.x, eyes.y)
		await _frames(2)
		await _save("%s_%02d" % [file, frame])


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(file + ".png"))
	print("saved ", file)
