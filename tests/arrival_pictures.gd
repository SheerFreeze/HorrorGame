extends Node
## Takes pictures of the cutscene of arriving, of waking and of the held view on the hand.
## Needs a window, so it is a drawing test:
## run: godot --path . --resolution 1280x720 res://tests/arrival_pictures.tscn -- --out=<folder>
## `--waking` leaves the cutscene out and begins with him waking.

var _out: String = "user://"
var _level: Node3D
var _count: int = 0


func _ready() -> void:
	get_tree().create_timer(110.0).timeout.connect(func() -> void: get_tree().quit(2))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	Progress.clear()
	Inventory.clear()
	Arrival.always = not OS.get_cmdline_user_args().has("--waking")
	_level = (load("res://scenes/test/route_test.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_level)
	var player: PlayerController = Progress.find_player(_level)
	var arrival: Arrival = _level.get_node("Route/Arrival")
	var opening: Opening = _level.get_node("Route/Opening")
	var door: Door = Progress.find_door(_level, opening.door_name)
	# One picture early in each scene and one near its end.
	arrival.scene_began.connect(func(scene_name: StringName) -> void:
		var scene: ArrivalScene = arrival.get_node("Scenes/" + scene_name)
		await get_tree().create_timer(scene.fade_in + 0.4).timeout
		await _picture("%s_start" % scene_name)
		await get_tree().create_timer(maxf(scene.seconds() - scene.fade_in - scene.fade_out - 0.8, 0.1)).timeout
		await _picture("%s_end" % scene_name))
	await opening.woke_up
	await _picture("woke_at_the_clock")
	await opening.flashlight_taken
	await _picture("flashlight_from_the_bag")
	var aside: Vector2 = player.view_toward(opening.get_node("Clock").global_position + Vector3(0.0, 0.3, 1.5))
	player.set_view(aside.x, aside.y)
	await get_tree().create_timer(0.8).timeout
	await _picture("looking_round_with_the_light")
	var view: Vector2 = player.view_toward(door.to_global(Vector3(door.width - 0.05, 1.3, 0.0)))
	player.set_view(view.x, view.y)
	await opening.hand_reached_in
	await _picture("door_before_the_hand")
	await get_tree().create_timer(opening.hand_reach_seconds * 0.6).timeout
	await _picture("hand_coming_round")
	await opening.hand_touched_door
	await _picture("held_on_the_hand")
	opening.look_aside(Vector2(4000.0, 0.0))
	await get_tree().create_timer(0.1).timeout
	await _picture("as_far_aside_as_it_goes")
	print("PIC done, %d pictures" % _count)
	get_tree().quit()


func _picture(label: String) -> void:
	await RenderingServer.frame_post_draw
	_count += 1
	get_viewport().get_texture().get_image().save_png(_out.path_join("%02d_%s.png" % [_count, label]))
