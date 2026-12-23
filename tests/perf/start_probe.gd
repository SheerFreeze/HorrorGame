extends Node
## Measures the frame rate over time in the main menu, or from the drive up to waking in bed.
## A drawing test (take the drawing turn first); it stops itself.
## run: godot --path . res://tests/perf/start_probe.tscn -- --what=menu or beginning
##   --off=<a,b>   switch things off first: sky (evening held still), rain, mist, moon, loading
## Every line it prints starts with PERF.

var _what: String = "menu"
var _off: PackedStringArray = []
var _place: String = ""


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--what="):
			_what = argument.trim_prefix("--what=")
		if argument.begins_with("--off="):
			_off = argument.trim_prefix("--off=").split(",", false)
	get_tree().create_timer(110.0).timeout.connect(get_tree().quit.bind(0))
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var view: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	Progress.clear()
	Inventory.clear()
	Arrival.always = true
	var path: String = "res://scenes/ui/main_menu.tscn" if _what == "menu" else "res://scenes/main.tscn"
	var scene: Node = (load(path) as PackedScene).instantiate()
	if _off.has("loading"):
		scene.set("level", "res://scenes/ui/note_page.tscn")
	get_tree().root.add_child(scene)
	for pair: Array in [["rain", "Night/Rain"], ["mist", "Night/Mist"]]:
		if _off.has(pair[0]):
			(scene.get_node(pair[1]) as Node3D).hide()
	if _off.has("moon"):
		(scene.get_node("Night/Moon") as Light3D).shadow_enabled = false
	var arrival: Arrival = null
	for node: Node in scene.find_children("*", "", true, false):
		if node is Arrival:
			arrival = node
	if arrival != null:
		arrival.scene_began.connect(func(which: StringName) -> void: _place = which)
		arrival.finished.connect(func(_skipped: bool) -> void: _place = "waking")
		if _off.has("sky"):
			arrival.evening_at_end = arrival.evening_at_start
	var opening: Node = scene.get_node_or_null("Route/Opening")
	var began: int = Time.get_ticks_usec()
	var last: int = began
	var ended: int = 0
	var times: Array[float] = []
	var gpu: float = 0.0
	var cpu: float = 0.0
	while true:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(view) + RenderingServer.get_frame_setup_time_cpu()
		var total: float = 0.0
		for time: float in times:
			total += time
		if total >= 1000.0:
			var sorted: Array[float] = times.duplicate()
			sorted.sort()
			print("PERF %s %5.1fs %-10s fps=%4d median=%6.2f worst=%6.1f gpu=%5.2f render_cpu=%5.2f script=%5.2f draws=%d shadow=%d loaded=%s" % [
				_what, (now - began) / 1e6, _place, roundi(times.size() * 1000.0 / total), sorted[sorted.size() / 2], sorted[-1],
				gpu / times.size(), cpu / times.size(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				RenderingServer.viewport_get_render_info(view, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
				RenderingServer.viewport_get_render_info(view, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
				ResourceLoader.load_threaded_get_status("res://scenes/main.tscn") if _what == "menu" else -1])
			times.clear()
			gpu = 0.0
			cpu = 0.0
		if _what == "menu" and now - began > 25_000_000:
			break
		if _what != "menu" and _place == "waking":
			if ended == 0:
				ended = now
			if now - ended > 12_000_000 or (opening != null and not opening.get("is_playing")):
				break
	get_tree().quit(0)
