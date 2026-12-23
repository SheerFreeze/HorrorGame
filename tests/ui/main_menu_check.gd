extends "res://tests/ui/ui_check.gd"
## The main menu: Start, Settings, Quit, and back from the pause menu.
## Run: godot --path . -s res://tests/ui/main_menu_check.gd

func _run() -> void:
	await _begin()
	var inv: Node = root.get_node("Inventory")
	inv.pick_up(load("res://resources/items/battery.tres"))
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	await _wait(5)
	var m: Node = current_scene
	menu = m.get_node("Screen")
	_check("mouse free, Start marked", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and _btn("Start").has_focus())
	var rain: Node = m.get_node("RainSound")
	var quiet: float = rain.get(&"volume_db")
	_check("the rain starts far down (%.1f dB)" % quiet, quiet < -30.0)
	await create_timer(3.0).timeout
	_check("faded in", not menu.get_node("Black").visible)
	await _snap("m_menu")
	var cam: Camera3D = m.get_node("Camera")
	var at := cam.position
	await create_timer(2.0).timeout
	print("camera moved ", cam.position.distance_to(at), " m in 2 s, fps ", Performance.get_monitor(Performance.TIME_FPS))
	_check("camera drifts", cam.position.distance_to(at) > 0.02)
	_check("the rain is at its own volume after 5 s (%.1f dB)" % float(rain.get(&"volume_db")), is_equal_approx(rain.get(&"volume_db"), 0.0))
	await _click(_c("Choices/Continue"))
	_check("no saved game: Continue does nothing", current_scene == m and menu.get_node("Choices").visible)
	await _click(_c("Choices/Settings"))
	await create_timer(0.4).timeout
	_check("Settings opens, house darkened", menu.get_node("SettingsMenu").visible and menu.get_node("SettingsShade").modulate.a > 0.99)
	await _snap("m_settings")
	await _click(_c("SettingsMenu/Groups/Display"))
	var r: Rect2 = menu.get_node("SettingsMenu/Pages/Display/Brightness/Slider").get_global_rect()
	await _click(r.get_center())
	await create_timer(0.4).timeout
	_check("Brightness shows the house clearly", menu.get_node("SettingsShade").modulate.a < 0.01)
	await _tap(KEY_ESCAPE)
	await create_timer(0.4).timeout
	_check("Esc closes settings", not menu.get_node("SettingsMenu").visible and menu.get_node("Choices").visible and menu.get_node("SettingsShade").modulate.a < 0.01)
	await _tap(KEY_ESCAPE)
	_check("Esc in the menu does nothing", current_scene == m)
	var t := Time.get_ticks_msec()
	await _click(_c("Choices/Start"))
	while current_scene == null or current_scene.scene_file_path != "res://scenes/main.tscn":
		await process_frame
		if Time.get_ticks_msec() - t > 15000: break
	await _wait(3)
	print("Start to game ms ", Time.get_ticks_msec() - t)
	_check("Start: the game, empty bag, mouse caught", current_scene.has_node("Player") and inv.bag.count_of("battery") == 0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	await _wait(30)
	menu = current_scene.get_node("PauseMenu")
	await _tap(KEY_ESCAPE)
	await _snap("m_pause")
	t = Time.get_ticks_msec()
	await _click(_c("Choices/MainMenu"))
	await _wait(5)
	print("back to menu ms ", Time.get_ticks_msec() - t)
	_check("pause > Main menu goes back, not paused", current_scene.name == "MainMenu" and not paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	menu = current_scene.get_node("Screen")
	await create_timer(2.5).timeout
	print("fails: ", fails, " - now Quit")
	_give_settings_back()
	await _click(_c("Choices/Quit"))
	await create_timer(1.0).timeout
	print("FAIL still running after Quit")
	quit()
func _btn(n: String) -> Button: return menu.get_node("Choices/" + n)
