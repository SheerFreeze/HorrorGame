extends "res://tests/ui/ui_check.gd"
## The short lines at the bottom of the screen, such as "The cellar key".
## Run: godot --path . -s res://tests/ui/message_line_check.gd

func _run() -> void:
	await _begin()
	var progress: Node = root.get_node("Progress")
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var screen: CanvasLayer = main.find_child("StoryScreen", true, false)
	if screen == null:
		screen = load("res://scenes/progression/story_screen.tscn").instantiate()
		main.add_child(screen)
	var line: Label = screen.get_node("Message")
	var player: Node3D = main.get_node("Player")
	await _wait(40)
	await _tap(KEY_F)
	_check("nothing shows at first", line.modulate.a == 0.0)
	progress.message_shown.emit("The cellar key")
	await create_timer(0.5).timeout
	_check("a line fades in", line.text == "The cellar key" and line.modulate.a > 0.99)
	await _snap("l_short")
	progress.message_shown.emit("The line is dead. Whoever called knew I was standing right here, and knew I would pick up.")
	await create_timer(0.6).timeout
	_check("a new line takes its place", line.text.begins_with("The line is dead") and line.modulate.a > 0.99 and line.get_line_count() == 2)
	await _snap("l_long")
	var rest := line.offset_bottom
	await _tap(KEY_TAB)
	await create_timer(0.4).timeout
	_check("it moves clear of the open bag", line.offset_bottom < rest - 300.0 and line.get_global_rect().end.y < (player.get_node("BagScreen/Screen/Sides") as Control).get_global_rect().position.y)
	await _snap("l_bag")
	await _tap(KEY_TAB)
	await create_timer(0.4).timeout
	_check("and back down", line.offset_bottom == rest)
	progress.message_shown.emit("Locked")
	await create_timer(0.5).timeout
	await _tap(KEY_ESCAPE)
	await create_timer(1.0).timeout
	_check("stays up while paused", paused and line.modulate.a > 0.99)
	await _tap(KEY_ESCAPE)
	await create_timer(3.2).timeout
	_check("a short line is gone after about 4 seconds", line.modulate.a == 0.0)
	_finish()
