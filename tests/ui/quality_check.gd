extends "res://tests/ui/ui_check.gd"
## The graphics quality setting.
## Run: godot --path . -s res://tests/ui/quality_check.gd

func _run() -> void:
	await _begin()
	var s: Node = root.get_node("Settings")
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	menu = main.get_node("PauseMenu")
	var drops: GPUParticles3D = main.get_node("Night/Rain/Drops")
	await _wait(60)
	var full := drops.amount
	_check("starts on High, as before", s.get_value("display", "quality") == 2 and root.msaa_3d == Viewport.MSAA_4X)
	await _tap(KEY_ESCAPE)
	await _click(_c("Choices/Settings"))
	await _click(_c("SettingsMenu/Groups/Display"))
	await _click(_c("SettingsMenu/Pages/Display/Quality/Previous"))
	_check("one click: Medium at once", menu.get_node("SettingsMenu/Pages/Display/Quality/Value").text == "Medium" and root.msaa_3d == Viewport.MSAA_2X and drops.amount == roundi(full * 0.7))
	await _snap("q_menu")
	await _tap(KEY_LEFT)
	_check("Left: Low", menu.get_node("SettingsMenu/Pages/Display/Quality/Value").text == "Low" and root.msaa_3d == Viewport.MSAA_DISABLED)
	await _click(_c("SettingsMenu/Pages/Display/Reset"))
	_check("reset: High, full rain", s.get_value("display", "quality") == 2 and drops.amount == full and root.msaa_3d == Viewport.MSAA_4X)
	await _click(_c("SettingsMenu/Pages/Display/Quality/Next"))
	await _tap(KEY_ESCAPE)
	await _tap(KEY_ESCAPE)
	await _wait(60)
	_check("back in the game, raining, on Low", not paused and drops.emitting and s.get_value("display", "quality") == 0)
	_finish()
