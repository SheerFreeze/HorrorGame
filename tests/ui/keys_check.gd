extends "res://tests/ui/ui_check.gd"
## Changing keys on the Controls page. Run it twice, the second time with "-- again" at the end:
## that run sees whether the keys were kept, and gives your own settings back.
## Run: godot --path . -s res://tests/ui/keys_check.gd

const P := "SettingsMenu/Pages/Controls/"
func _val(row: String) -> String: return menu.get_node(P + row + "/Value").text
func _button(b: int, at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = b
		e.position = root.get_final_transform() * at
		e.global_position = e.position
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(3)
func _run() -> void:
	var again: bool = await _begin()
	var s: Node = root.get_node("Settings")
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	menu = main.get_node("PauseMenu")
	var player: CharacterBody3D = main.get_node("Player")
	var fl: Node = player.get_node("Head/Camera/Flashlight")
	var beam: Light3D = fl.get_node("Beam")
	await _wait(40)
	if again:
		_check("kept after a restart", s.key_name("interact") == "F" and s.key_name("flashlight") == "E" and s.key_name("move_forward") == "Up")
		await _tap(KEY_ESCAPE)
		await _click(_c("Choices/Settings"))
		await _click(_c("SettingsMenu/Groups/Controls"))
		await _click(_c(P + "Reset"))
		_check("reset: every key back", _val("Use") == "E" and _val("Flashlight") == "F" and _val("Forward") == "W" and _val("Crouch") == "C or Ctrl" and _val("Run") == "Shift")
		_finish(); return
	await _tap(KEY_ESCAPE)
	await _click(_c("Choices/Settings"))
	await _click(_c("SettingsMenu/Groups/Controls"))
	await _snap("k_page")
	_check("normal keys shown", _val("Use") == "E" and _val("Crouch") == "C or Ctrl" and _val("Run") == "Shift" and _val("Forward") == "W")
	await _click(_c(P + "Use"))
	_check("click: waits for a key", _val("Use") == "Press a key")
	await _snap("k_wait")
	await _move(_c(P + "Left"))
	_check("pointing elsewhere does not move on", menu.get_node(P + "Use").has_focus())
	await _tap(KEY_ESCAPE)
	_check("Esc cancels only the waiting", _val("Use") == "E" and menu.get_node("SettingsMenu").visible)
	await _click(_c(P + "Use"))
	await _tap(KEY_F)
	_check("F taken: use and flashlight swap", _val("Use") == "F" and _val("Flashlight") == "E")
	await _wait(5)
	await _snap("k_swap")
	await _click(_c(P + "Run"))
	await _tap(KEY_CTRL)
	_check("Ctrl to run: crouch keeps C only", _val("Run") == "Ctrl" and _val("Crouch") == "C")
	await _click(_c(P + "Crawl"))
	await _button(MOUSE_BUTTON_WHEEL_UP, _c(P + "Crawl"))
	_check("wheel is ignored", _val("Crawl") == "Press a key")
	await _button(MOUSE_BUTTON_XBUTTON1, _c(P + "Crawl"))
	_check("side mouse button works", _val("Crawl") == "Mouse 4")
	await _click(_c(P + "Forward"))
	await _tap(KEY_UP)
	_check("arrow key works, stays on the row", _val("Forward") == "Up" and menu.get_node(P + "Forward").has_focus())
	await _tap(KEY_ENTER)
	_check("Enter starts waiting too", _val("Forward") == "Press a key")
	await _tap(KEY_ESCAPE)
	for i in 3: await _tap(KEY_ESCAPE) if menu.visible else await _wait(1)
	_check("back in the game", not paused and not menu.visible)
	await _tap(KEY_E)
	await _wait(3)
	_check("E now turns the flashlight on", beam.visible)
	var at := player.global_position
	_key(KEY_W, true)
	await _wait(30)
	_key(KEY_W, false)
	_check("W does nothing now", player.global_position.distance_to(at) < 0.05)
	_key(KEY_UP, true)
	await _wait(30)
	_check("Up walks", player.velocity.length() > 1.0)
	_key(KEY_CTRL, true)
	await _wait(30)
	print("speed with Ctrl ", player.velocity.length())
	_check("Ctrl runs, no crouch", player.current_gait() == 3)
	_key(KEY_CTRL, false)
	_key(KEY_UP, false)
	var things := main.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.get_script() != null and n.get_script().resource_path.ends_with("battery.gd"))
	var battery: Node3D = things[0]
	player.set_physics_process(false)
	var cam: Node3D = player.get_node("Head")
	player.global_rotation = Vector3.ZERO
	for off in [Vector3(0, 0.35, 0.8), Vector3(0.8, 0.35, 0), Vector3(-0.8, 0.35, 0), Vector3(0, 0.35, -0.8)]:
		player.global_position = battery.global_position + off - (cam.global_position - player.global_position)
		cam.look_at(battery.global_position + Vector3(0, 0.02, 0))
		await _wait(6)
		if player.get_node("HUD/Prompt").text != "": break
	print("hint: ", player.get_node("HUD/Prompt").text)
	_check("hint shows F", player.get_node("HUD/Prompt").text.begins_with("F   "))
	await _snap("k_hint")
	fl.charge = 0.2
	await _tap(KEY_F)
	await _wait(5)
	_check("F takes the battery", not is_instance_valid(battery) or battery.is_queued_for_deletion())
	await _wait(60)
	_finish(true)
