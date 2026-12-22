extends SceneTree
## Shared by the checks in this folder: real key presses and clicks, pictures and the count.
## They draw, so run them one at a time, in a window, and leave the mouse alone meanwhile:
##   godot --path . -s res://tests/ui/bag_check.gd
## Pictures go to user://ui_check. The player's own settings are put aside at the start and
## come back at the end. If a run is killed, running any of these checks to its end brings them back.

const OUT := "user://ui_check/"
const SETTINGS := "user://settings.cfg"
const KEPT := "user://settings_before_check.cfg"
const LONGEST := 60.0

var fails := 0
var menu: CanvasLayer


## The main scene without the story (`Route`): that holds the player at the start and locks doors.
func _level() -> Node3D:
	var level: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var route: Node = level.get_node_or_null("Route")
	if route != null:
		level.remove_child(route)
		route.free()
	return level


## The same as a file, for checks in which the level is started again.
func _level_file() -> String:
	var level: Node3D = _level()
	var packed := PackedScene.new()
	packed.pack(level)
	level.free()
	DirAccess.make_dir_recursive_absolute(OUT)
	var path: String = OUT + "level_without_story.tscn"
	if ResourceSaver.save(packed, path) != OK:
		push_error("could not save the level without the story")
	return path


func _initialize() -> void:
	create_timer(LONGEST).timeout.connect(_too_long)
	_run()


func _run() -> void:
	pass


## A second run, started with "-- again", looks at what the first one left saved.
func _begin() -> bool:
	await _wait(10)
	DirAccess.make_dir_recursive_absolute(OUT)
	# Never the player's own saved game.
	root.get_node("SaveGame").path = OUT + "save_test.dat"
	if OS.get_cmdline_user_args().has("again"):
		return true
	if not FileAccess.file_exists(KEPT):
		# Empty when there were no settings yet.
		var kept := FileAccess.open(KEPT, FileAccess.WRITE)
		kept.store_buffer(FileAccess.get_file_as_bytes(SETTINGS))
		kept.close()
	for group in ["sound", "display", "controls"]:
		root.get_node("Settings").reset(group)
	await _wait(10)
	return false


func _finish(keep_settings := false) -> void:
	print("fails: ", fails)
	if keep_settings:
		print("Now run it once more with: -- again")
	else:
		_give_settings_back()
	quit(mini(fails, 1))


func _give_settings_back() -> void:
	if not FileAccess.file_exists(KEPT):
		return
	var settings := root.get_node("Settings")
	settings._save_timer.stop()
	settings._unsaved = false
	var bytes := FileAccess.get_file_as_bytes(KEPT)
	if bytes.is_empty():
		DirAccess.remove_absolute(SETTINGS)
	else:
		var file := FileAccess.open(SETTINGS, FileAccess.WRITE)
		file.store_buffer(bytes)
		file.close()
	DirAccess.remove_absolute(KEPT)


func _too_long() -> void:
	print("FAIL took longer than ", LONGEST, " s")
	_give_settings_back()
	quit(1)


func _wait(n: int) -> void:
	for i in n: await process_frame
func _snap(n: String) -> void:
	# Without a window nothing is drawn, so there is no picture to wait for.
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + n + ".png")
func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
func _tap(code: Key) -> void:
	_key(code, true)
	await _wait(3)
	_key(code, false)
	await _wait(6)
func _move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = root.get_final_transform() * p
	e.global_position = e.position
	e.relative = Vector2(40, 0)
	e.screen_relative = Vector2(40, 0)
	Input.parse_input_event(e)
	await _wait(3)
func _click(p: Vector2) -> void:
	await _move(p)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = root.get_final_transform() * p
		e.global_position = e.position
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(3)
func _check(what: String, ok: bool) -> void:
	print("PASS " if ok else "FAIL ", what)
	if not ok: fails += 1
func _c(path: String) -> Vector2:
	return (menu.get_node(path) as Control).get_global_rect().get_center()
