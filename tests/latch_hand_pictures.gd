extends Node
## Takes pictures of the hand that takes the hanger: coming, open, shut, tugging, tearing it away.
## Only the close look is drawn, no level. Needs a window, so it is a drawing test:
## run: godot --path . --resolution 1280x720 res://tests/latch_hand_pictures.tscn -- --out=<folder>

const TIMES: Dictionary[String, float] = {
	"coming": 0.08, "nearly_there": 0.18, "open": 0.35, "closing": 0.43, "shut": 0.52, "tugging": 0.61, "torn": 1.03, "going": 1.13, "gone": 1.4,
}

var _out: String = "user://"


func _ready() -> void:
	get_tree().create_timer(40.0).timeout.connect(func() -> void: get_tree().quit(2))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
	var game: LatchGameScreen = (load("res://scenes/progression/latch_game.tscn") as PackedScene).instantiate()
	add_child(game)
	game.open()
	game.shake = 0.0
	game.stays_after_pull = 5.0
	game.good_tries = game.tries_needed - 1
	game.grip()
	for point: Vector2 in [Vector2(430, 301), Vector2(530, 262)]:
		game.steer(point)
		await get_tree().create_timer(0.8).timeout
	var up: float = 262.0
	while not game.is_grabbed() and up > 40.0:
		up -= 1.5
		game.steer(Vector2(530, up))
		await get_tree().physics_frame
	# From here on it is moved by hand, so every picture is at its exact time.
	game.set_physics_process(false)
	var time: float = 0.0
	var count: int = 0
	for label: String in TIMES:
		while time < TIMES[label]:
			game._physics_process(1.0 / 60.0)
			time += 1.0 / 60.0
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		count += 1
		get_viewport().get_texture().get_image().save_png(_out.path_join("%02d_%s.png" % [count, label]))
	print("PIC done, %d pictures" % count)
	get_tree().quit()
