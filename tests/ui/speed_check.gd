extends "res://tests/ui/ui_check.gd"
## How fast this computer loads and draws the game: loading times, then frames per second
## on each graphics quality, in three places. It only measures; there is no pass or fail.
## The frame limit is off meanwhile, so numbers above the screen's own rate are normal.
## Run: godot --path . -s res://tests/ui/speed_check.gd

const LEVEL := "res://scenes/main.tscn"
const MEASURE := 2.5
const NAMES := ["Low", "Medium", "High"]
## Where the player stands and which way they look (degrees).
const PLACES := {
	"bedroom": [Vector3.INF, 0.0],
	"front yard, to the house": [Vector3(28, 0.1, 62), 0.0],
	"front yard, to the woods": [Vector3(28, 0.1, 62), 180.0],
}


func _run() -> void:
	await _begin()
	print("card: ", RenderingServer.get_video_adapter_name(), ", ", RenderingServer.get_video_adapter_api_version())
	print("screen ", DisplayServer.screen_get_size(), " at ", DisplayServer.screen_get_refresh_rate(), " Hz, window ", root.size)
	var t := Time.get_ticks_msec()
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	await _wait(3)
	print("menu on screen after ms: ", Time.get_ticks_msec() - t)
	# The menu loads the level behind itself. Asking for it here too only watches that.
	t = Time.get_ticks_msec()
	var slowest := 0
	var last := Time.get_ticks_msec()
	while ResourceLoader.load_threaded_get_status(LEVEL) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await process_frame
		slowest = maxi(slowest, Time.get_ticks_msec() - last)
		last = Time.get_ticks_msec()
	print("level loaded behind the menu, more ms: ", Time.get_ticks_msec() - t, ", longest frame ms: ", slowest)
	var packed: PackedScene = ResourceLoader.load_threaded_get(LEVEL)
	t = Time.get_ticks_msec()
	change_scene_to_packed(packed)
	await _wait(3)
	print("from menu into the game ms: ", Time.get_ticks_msec() - t)

	var player: CharacterBody3D = current_scene.get_node("Player")
	player.set_physics_process(false)
	var home := player.global_position
	await _tap(KEY_F)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var place_number := 0
	for place: String in PLACES:
		var at: Vector3 = PLACES[place][0]
		player.global_position = home if at == Vector3.INF else at
		player.global_rotation.y = deg_to_rad(PLACES[place][1])
		for quality in 3:
			root.get_node("Settings").set_value("display", "quality", quality)
			await create_timer(0.8).timeout
			await _measure("%s, %s" % [place, NAMES[quality]])
			await _snap("v_%d_%s" % [place_number, NAMES[quality].to_lower()])
		place_number += 1
	_finish()


func _measure(what: String) -> void:
	var times: Array[float] = []
	var from := Time.get_ticks_usec()
	var last := from
	while Time.get_ticks_usec() - from < MEASURE * 1e6:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	var total: float = times.reduce(func(sum: float, ms: float) -> float: return sum + ms, 0.0)
	times.sort()
	print("%s: %d fps, slowest 1%% of frames %.1f ms" % [what, roundi(times.size() * 1000.0 / total), times[floori(times.size() * 0.99)]])
