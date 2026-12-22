extends "res://tests/ui/ui_check.gd"
## The brightness setting. Run it twice, the second time with "-- again" at the end:
## that run sees whether it was kept, and gives your own settings back.
## Run: godot --path . -s res://tests/ui/brightness_check.gd

func _mean() -> float:
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGBF)
	im.resize(192, 108, Image.INTERPOLATE_TRILINEAR)
	var t := 0.0
	for x in 192: for y in 108: t += im.get_pixel(x, y).get_luminance()
	return t / (192.0 * 108.0)
func _run() -> void:
	var again: bool = await _begin()
	var s: Node = root.get_node("Settings")
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	menu = main.get_node("PauseMenu")
	var env: Environment = main.get_node("Night/WorldEnvironment").environment
	var player: Node3D = main.get_node("Player")
	await _wait(40)
	if again:
		_check("kept after restart, in the new level", s.get_value("display", "brightness") > 85.0 and env.adjustment_enabled and env.adjustment_brightness > 1.25)
		_finish(); return
	_check("starts in the middle, picture untouched", s.get_value("display", "brightness") == 50.0 and not env.adjustment_enabled)
	var start := player.global_position
	for place in ["bedroom", "lamp", "outside"]:
		if place == "lamp": await _tap(KEY_F)
		if place == "outside":
			await _tap(KEY_F)
			player.global_position = Vector3(28, 0.1, 62)
			await _wait(80)
		for v in [0.0, 50.0, 100.0]:
			s.set_value("display", "brightness", v)
			await _wait(4)
			print(place, " ", v, " scale ", env.adjustment_brightness, " mean light ", await _mean())
			await _snap("b_%s_%d" % [place, int(v)])
	s.reset("display")
	player.global_position = start
	await _wait(5)
	await _tap(KEY_F)
	await _tap(KEY_ESCAPE)
	await _click(_c("Choices/Settings"))
	await _click(_c("SettingsMenu/Groups/Display"))
	await _wait(20)
	_check("game stays hidden behind the other settings", menu.get_node("Backdrop").modulate.a > 0.99)
	var r: Rect2 = menu.get_node("SettingsMenu/Pages/Display/Brightness/Slider").get_global_rect()
	await _click(Vector2(r.position.x + r.size.x * 0.9, r.get_center().y))
	await _wait(20)
	print("fps ", Performance.get_monitor(Performance.TIME_FPS), " backdrop after 20 frames ", menu.get_node("Backdrop").modulate.a)
	await create_timer(0.4).timeout
	print("slider ", s.get_value("display", "brightness"), " scale ", env.adjustment_brightness)
	_check("one click brightens at once, game shown clearly", env.adjustment_brightness > 1.25 and menu.get_node("Backdrop").modulate.a < 0.01)
	await _snap("b_menu")
	await _click(_c("SettingsMenu/Pages/Display/Reset"))
	await _wait(20)
	_check("reset: middle, backdrop back", s.get_value("display", "brightness") == 50.0 and not env.adjustment_enabled and menu.get_node("Backdrop").modulate.a > 0.99)
	await _click(Vector2(r.position.x + r.size.x * 0.9, r.get_center().y))
	await _tap(KEY_ESCAPE)
	await create_timer(0.4).timeout
	_check("Esc from the slider: pause words, backdrop back", menu.get_node("Choices").visible and menu.get_node("Backdrop").modulate.a > 0.99)
	_finish(true)
