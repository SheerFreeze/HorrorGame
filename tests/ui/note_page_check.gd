extends "res://tests/ui/ui_check.gd"
## The page for reading notes.
## Run: godot --path . -s res://tests/ui/note_page_check.gd

func _click_no_check() -> void:
	await _click(Vector2(1300, 500))
func _run() -> void:
	await _begin()
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	menu = main.get_node("PauseMenu")
	var player: CharacterBody3D = main.get_node("Player")
	var page: CanvasLayer = player.get_node("NotePage")
	var head: Node3D = player.get_node("Head")
	var hint: Label = player.get_node("HUD/Prompt")
	var light: Node = player.get_node("Head/Camera/Flashlight")
	await _wait(40)
	_check("starts hidden", not page.visible)
	# A note in the hand's reach, straight ahead.
	var code := GDScript.new()
	code.source_code = "extends StaticBody3D\nvar page: Node\nvar title := \"Welcome\"\nvar text := \"\"\nfunc get_prompt() -> String:\n\treturn \"Read the note\"\nfunc interact(_u: Node3D) -> void:\n\tpage.open(title, text)\n"
	code.reload()
	var note := StaticBody3D.new()
	note.set_script(code)
	note.set("page", page)
	note.set("text", "Thank you for staying with us this weekend.\n\nThere are more blankets in the closet upstairs, and dry wood for the fire beside the back door.\n\nThe lights may flicker when it rains. This is an old house, and nothing is wrong with it. Please keep every door closed at night, also the ones you did not open.\n\nSleep well.")
	note.collision_layer = 2
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.3, 0.3, 0.02)
	note.add_child(shape)
	main.add_child(note)
	note.global_position = head.global_position - player.global_basis.z * 1.0
	note.global_rotation = player.global_rotation
	await _tap(KEY_F)
	await _wait(5)
	_check("hint shows", hint.text.contains("Read the note"))
	await _tap(KEY_E)
	_check("E opens it, same press does not close it", page.visible)
	_check("game runs, mouse hidden, HUD away", not paused and Input.mouse_mode == Input.MOUSE_MODE_HIDDEN and not player.get_node("HUD").visible)
	await create_timer(0.4).timeout
	await _snap("n_page")
	var paper: Rect2 = page.get_node("Screen/Side").get_global_rect()
	print("page ", paper, " lines ", page.get_node("Screen/Side/Paper/Lines/Text").get_line_count())
	var yaw := player.rotation.y
	await _move(Vector2(900, 300))
	await _click_no_check()
	_check("no turning, a click changes nothing", player.rotation.y == yaw and page.visible and Input.mouse_mode == Input.MOUSE_MODE_HIDDEN)
	await _tap(KEY_TAB)
	_check("Tab does not open the bag over it", not player.get_node("BagScreen").visible and page.visible)
	var on: bool = light.is_on
	await _tap(KEY_F)
	_check("the flashlight still works", light.is_on != on)
	await _tap(KEY_F)
	await _tap(KEY_E)
	_check("E puts it down, view free", not page.visible and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and player.get_node("HUD").visible)
	await _tap(KEY_E)
	await _tap(KEY_ESCAPE)
	_check("Esc puts it down, no pause", not page.visible and not paused and not menu.visible)
	await _tap(KEY_ESCAPE)
	_check("Esc again pauses", paused and menu.visible)
	await _tap(KEY_ESCAPE)
	await _tap(KEY_E)
	_check("open again after the pause", page.visible)
	var from := player.global_position
	_key(KEY_S, true)
	var t := Time.get_ticks_msec()
	while page.visible and Time.get_ticks_msec() - t < 4000: await process_frame
	_key(KEY_S, false)
	_check("walking off puts it down", not page.visible and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	print("walked ", player.global_position.distance_to(from))
	page.open("", "Do not go down there.")
	await create_timer(0.4).timeout
	_check("a note without a title", not page.get_node("Screen/Side/Paper/Lines/Title").visible)
	await _snap("n_short")
	# The other look: words only.
	page.open("Welcome", note.get("text"))
	page.get_node("Screen/Side/Paper").add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	for l in ["Title", "Text"]:
		var label: Label = page.get_node("Screen/Side/Paper/Lines/" + l)
		label.add_theme_color_override("font_color", Color(0.96, 0.95, 0.91))
		label.add_theme_constant_override("outline_size", 10)
	await create_timer(0.4).timeout
	await _snap("n_words")
	_finish()
