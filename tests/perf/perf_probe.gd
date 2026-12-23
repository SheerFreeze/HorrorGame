extends Node
## Measures where the frame time goes, standing at fixed spots in a level.
## A drawing test (take the drawing turn first); headless it only measures scripts and physics.
## run: godot --path . res://tests/perf/perf_probe.tscn -- --level=main --out=<file>
##   --level=main or descent      which level
##   --spot=<name>                only this spot
##   --toggles                    at each spot, also switch single things off and measure again
##   --only=<a,b>                 only these toggles
##   --shadows                    at each spot, count shadow draw calls by light and by what casts them
##   --seconds=<n>                how long each measurement lasts (default 3)
## Every line it prints starts with PERF.

const LEVELS: Dictionary[String, String] = {
	"main": "res://scenes/main.tscn",
	"descent": "res://scenes/test/descent_test.tscn",
}
## Name, where the feet are, what is looked at, flashlight on.
const MAIN_SPOTS: Array[Array] = [
	["bedroom", Vector3(12.4, 4.9, 5.1), Vector3(8.8, 6.0, 13.0), true],
	["upstairs_hall", Vector3(8.8, 4.9, 13.2), Vector3(50.0, 6.0, 13.2), true],
	["great_room", Vector3(10.9, 0.1, 21.9), Vector3(30.0, 1.5, 22.0), true],
	["kitchen", Vector3(47.5, 0.1, 5.9), Vector3(30.0, 1.5, 5.9), true],
	["cellar", Vector3(28.5, -2.6, 16.0), Vector3(6.0, -1.5, 16.0), true],
	["yard_at_house", Vector3(28.5, 0.3, 60.0), Vector3(28.5, 4.0, 16.0), true],
	["yard_at_porch", Vector3(28.5, 0.3, 44.0), Vector3(28.5, 2.0, 32.0), true],
	["on_porch", Vector3(24.0, 0.6, 34.0), Vector3(2.0, 1.5, 34.0), true],
	["hall_from_landing", Vector3(30.7, 4.9, 13.2), Vector3(30.7, 0.5, 24.0), true],
	["hall_looking_up", Vector3(30.7, 0.1, 24.0), Vector3(30.7, 7.0, 15.0), true],
	["under_attic_hatch", Vector3(51.0, 4.9, 12.0), Vector3(54.3, 8.4, 12.0), true],
	["attic_at_hatch", Vector3(51.5, 8.7, 12.0), Vector3(54.3, 7.5, 12.3), true],
	["hidden_passage", Vector3(76.0, -2.65, 22.3), Vector3(82.0, -2.2, 22.3), true],
	["yard_at_woods", Vector3(28.5, 0.3, 60.0), Vector3(-80.0, 3.0, 120.0), true],
	["road", Vector3(28.5, 0.3, 226.0), Vector3(28.5, 4.0, 16.0), true],
	["well", Vector3(150.0, 0.3, 128.0), Vector3(150.0, 1.0, 135.0), true],
	["well_at_house", Vector3(150.0, 0.3, 128.0), Vector3(28.5, 4.0, 16.0), true],
	["tall_grass", Vector3(120.0, 0.3, 60.0), Vector3(28.5, 4.0, 16.0), true],
	["windmill", Vector3(70.0, 0.3, -85.0), Vector3(70.0, 8.0, -100.0), true],
	["yard_no_flashlight", Vector3(28.5, 0.3, 60.0), Vector3(28.5, 4.0, 16.0), false],
]
## The descent's spots are walked in order: the level reacts to each.
const DESCENT_SPOTS: Array[Array] = [
	["descent_top", Vector3(0.8, 0.1, 0.0), Vector3(6.0, 0.5, 0.0), true],
	["descent_load_point", Vector3(2.4, 0.1, 0.0), Vector3(8.0, -1.0, 0.0), true],
	["descent_no_return", Vector3(10.2, -11.8, 12.6), Vector3(4.8, -13.5, 12.6), true],
	["descent_attack", Vector3(4.8, -15.0, 12.6), Vector3(-3.1, -17.0, 12.6), true],
	["descent_arrival", Vector3(-3.1, -18.2, 12.6), Vector3(-30.0, -17.0, 12.6), true],
]

var _level: Node3D
var _player: PlayerController
var _out: String = ""
var _seconds: float = 3.0
var _rows: Array[Dictionary] = []
var _hitches: Array[String] = []
var _began_usec: int = 0


func _ready() -> void:
	get_tree().create_timer(280.0).timeout.connect(func() -> void:
		_say("timed out")
		_finish(2))
	_run.call_deferred()


func _argument(key: String, fallback: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--" + key + "="):
			return argument.trim_prefix("--" + key + "=")
		if argument == "--" + key:
			return "yes"
	return fallback


func _say(text: String) -> void:
	print("PERF " + text)


func _run() -> void:
	var level_name: String = _argument("level", "main")
	_out = _argument("out", "")
	_seconds = float(_argument("seconds", "3"))
	var only_spot: String = _argument("spot", "")
	var with_toggles: bool = _argument("toggles", "") != ""
	var only: PackedStringArray = _argument("only", "").split(",", false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_say("gpu=%s | api=%s | window=%s | headless=%s" % [
		RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name(),
		get_window().size, DisplayServer.get_name() == "headless"])
	_began_usec = Time.get_ticks_usec()
	Progress.clear()
	Inventory.clear()

	var before: int = Time.get_ticks_usec()
	var packed: PackedScene = load(LEVELS[level_name])
	var loaded: int = Time.get_ticks_usec()
	_level = packed.instantiate()
	for extra: String in _argument("add", "").split(",", false):
		_level.add_child((load(extra) as PackedScene).instantiate())
	var made: int = Time.get_ticks_usec()
	get_tree().root.add_child(_level)
	var added: int = Time.get_ticks_usec()
	await get_tree().process_frame
	await get_tree().process_frame
	var first_frames: int = Time.get_ticks_usec()
	_say("load | read_file_ms=%d | make_nodes_ms=%d | enter_tree_ms=%d | first_two_frames_ms=%d | total_ms=%d" % [
		(loaded - before) / 1000, (made - loaded) / 1000, (added - made) / 1000,
		(first_frames - added) / 1000, (first_frames - before) / 1000])
	_watch_hitches()

	_player = Progress.find_player(_level)
	for entity: Node in _level.find_children("*", "Entity", true, false):
		entity.set("can_hunt", false)
		entity.set("restart_when_caught", false)
	var opening: Node = _level.get_node_or_null("Route/Opening")
	if opening != null and opening.get("is_playing"):
		var waited: int = Time.get_ticks_usec()
		while opening.get("is_playing") and Time.get_ticks_usec() - waited < 70_000_000:
			await get_tree().process_frame
		_say("opening took %.1f s" % ((Time.get_ticks_usec() - waited) / 1e6))
	# The entity works out where it can walk in the first seconds.
	await get_tree().create_timer(4.0).timeout
	_census()

	for hatch: Node in _level.find_children("AtticHatch", "", true, false):
		if hatch.has_method("open"):
			hatch.call("open")
	var spots: Array[Array] = MAIN_SPOTS if level_name == "main" else DESCENT_SPOTS
	for spot: Array in spots:
		if only_spot != "" and not only_spot.split(",").has(spot[0]):
			continue
		await _stand(spot[1], spot[2], spot[3])
		var base: Dictionary = await _sample(spot[0], "as_it_is")
		_say("stood at %s (asked %s)" % [_player.global_position.snapped(Vector3.ONE * 0.01), spot[1]])
		if _argument("same-picture", "") != "":
			await _same_picture(spot[0])
		if _argument("shadows", "") != "":
			await _shadow_sources(spot[0], spot[2])
		if _argument("spikes", "") != "":
			await _spikes(spot[0])
		if not with_toggles:
			continue
		for toggle: Array in _toggles():
			if not only.is_empty() and not only.has(toggle[0]):
				continue
			await _compare(spot[0], toggle)
	for line: String in _hitches:
		_say(line)
	_finish(0)


func _finish(code: int) -> void:
	if _out != "":
		var file: FileAccess = FileAccess.open(_out, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(_rows, "\t"))
	get_tree().quit(code)


func _stand(place: Vector3, target: Vector3, flashlight_on: bool) -> void:
	# The hidden passage is a crawl space: go in ducked, and stay so while there.
	if place.y < -2.0 and place.x > 60.0:
		Input.action_press("crouch")
		await get_tree().create_timer(0.8).timeout
	else:
		Input.action_release("crouch")
	_player.global_position = place
	_player.velocity = Vector3.ZERO
	_player.flashlight.charge = 1.0
	if _player.flashlight.is_on != flashlight_on:
		_player.flashlight._set_on(flashlight_on)
	await get_tree().create_timer(0.4).timeout
	var view: Vector2 = _player.view_toward(target)
	_player.set_view(view.x, view.y)
	await get_tree().create_timer(1.0).timeout


## Measures with and without one thing, turn and turn about, so that whatever else the PC
## is doing falls on both alike. Prints what switching it off saves.
func _compare(spot: String, toggle: Array) -> void:
	var keep: float = _seconds
	_seconds = 0.8
	var quiet: bool = true
	var with_it: Array[Dictionary] = []
	var without_it: Array[Dictionary] = []
	for turn: int in 4:
		(toggle[1] as Callable).call(true)
		await get_tree().create_timer(0.35).timeout
		without_it.append(await _sample(spot, toggle[0], toggle[0] == "moving", quiet))
		(toggle[1] as Callable).call(false)
		await get_tree().create_timer(0.35).timeout
		with_it.append(await _sample(spot, "as_it_is", false, quiet))
	_seconds = keep
	var parts: PackedStringArray = []
	var row: Dictionary = {"spot": spot, "variant": "compare_" + str(toggle[0])}
	for key: String in ["median_ms", "gpu_ms", "render_cpu_ms", "draws_seen", "draws_shadow", "tris_seen", "tris_shadow"]:
		var a: float = _middle(with_it, key)
		var b: float = _middle(without_it, key)
		row[key + "_with"] = a
		row[key + "_without"] = b
		parts.append("%s %.2f -> %.2f" % [key.trim_suffix("_ms"), a, b] if key.ends_with("_ms") else "%s %d -> %d" % [key, a, b])
	_rows.append(row)
	_say("  %-28s saves %5.2f ms a frame | %s" % [toggle[0], row["median_ms_with"] - row["median_ms_without"], " | ".join(parts)])


## Counts, so other programs on the PC do not matter: which light draws how many shadows, and of what.
func _shadow_sources(spot: String, target: Vector3) -> void:
	var moon: Light3D = _level.get_node("Night/Moon")
	var beam: Light3D = _player.flashlight.get_node("Beam")
	var lit: Array[Light3D] = []
	for node: Node in _level.find_children("*", "Light3D", true, false):
		var light: Light3D = node
		if light.shadow_enabled and light.is_visible_in_tree():
			lit.append(light)
	var groups: Dictionary[String, Array] = {}
	for path: String in ["Rooms", "House", "Property", "Property/Nature", "Night", "Route", "Descent"]:
		var parent: Node = _level.get_node_or_null(path)
		if parent == null:
			continue
		for child: Node in parent.get_children():
			if path == "Property" and child.name == &"Nature":
				continue
			for mesh: GeometryInstance3D in _casters(child):
				var key: String = _caster_kind(path, child, mesh)
				if not groups.has(key):
					groups[key] = []
				groups[key].append(mesh)
	var all: int = await _shadow_draws(target)
	_say("shadows %-14s all %d draw calls, from %d lights with a shadow" % [spot, all, lit.size()])
	for light: Light3D in lit:
		for other: Light3D in lit:
			other.shadow_enabled = other == light
		var alone: int = await _shadow_draws(target)
		var found: Dictionary[String, int] = {}
		if light == moon or light == beam or alone > 100:
			for key: String in groups:
				for mesh: GeometryInstance3D in groups[key]:
					mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var drop: int = alone - await _shadow_draws(target)
				for mesh: GeometryInstance3D in groups[key]:
					mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				if drop > 0:
					found[key] = drop
		_say("shadows %-14s   %s alone %d | %s" % [spot, _level.get_path_to(light), alone, _top(found, 16)])
	for light: Light3D in lit:
		light.shadow_enabled = true


## The stairs, the attic's maze and hatch, and the story's things that stand in the house.
func _indoor_casters() -> Array[GeometryInstance3D]:
	var found: Array[GeometryInstance3D] = []
	var roots: Array[Node] = [_level.get_node_or_null("House/AtticMaze"), _level.get_node_or_null("House/UpperFloor/AtticHatch")]
	roots.append_array(_level.get_node("House").find_children("Stairs", "", true, false))
	var route: Node = _level.get_node_or_null("Route")
	if route != null:
		for child: Node in route.get_children():
			if child.name != &"Outside":
				roots.append(child)
	for root: Node in roots:
		if root != null:
			for piece: GeometryInstance3D in _casters(root):
				if piece.layers == 1:
					found.append(piece)
	return found


## Everything under a node that throws a plain shadow.
func _casters(root: Node) -> Array[GeometryInstance3D]:
	var found: Array[GeometryInstance3D] = []
	var nodes: Array[Node] = root.find_children("*", "GeometryInstance3D", true, false)
	nodes.append(root)
	for node: Node in nodes:
		var shape: GeometryInstance3D = node as GeometryInstance3D
		if shape != null and shape.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			found.append(shape)
	return found


func _caster_kind(path: String, child: Node, mesh: Node) -> String:
	if path != "Rooms":
		# In the house, the kind of part (Walls, Doors, Windows) inside the floor.
		var inside: String = str(child.get_path_to(mesh)).get_slice("/", 0) if path == "House" and mesh != child else ""
		return "%s/%s%s" % [path, child.name, "/" + inside if inside != "" else ""]
	var above: Node = mesh
	while above != child:
		if above is Drawer:
			return "Rooms: drawers"
		if above is CabinetDoor:
			return "Rooms: small doors"
		if above.is_in_group(&"light_fixtures"):
			return "Rooms: lights and fans"
		if above.scene_file_path.contains("clutter"):
			return "Rooms: clutter"
		above = above.get_parent()
	return "Rooms: furniture"


## The most shadow draw calls in a frame, over some frames with the view moving a little:
## a lamp's shadow is only drawn again when something in it moves.
func _shadow_draws(target: Vector3) -> int:
	var most: int = 0
	var view: Vector2 = _player.view_toward(target)
	for frame: int in 14:
		_player.set_view(view.x + (0.002 if frame % 2 == 0 else -0.002), view.y)
		await get_tree().process_frame
		if frame > 4:
			most = maxi(most, RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(),
				RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
	return most


## Looks for frames that take much longer than the ones around them, and what they stop with.
func _spikes(spot: String) -> void:
	var entities: Array[Node] = _level.find_children("*", "Entity", true, false)
	var rain: Node3D = _level.get_node_or_null("Night/Rain")
	for variant: String in ["as_it_is", "entity_off", "rain_hidden", "level_scripts_off", "physics_off", "moon_shadow_off", "nothing_drawn"]:
		match variant:
			"entity_off":
				entities[0].process_mode = Node.PROCESS_MODE_DISABLED
			"rain_hidden":
				rain.hide()
			"level_scripts_off":
				_level.process_mode = Node.PROCESS_MODE_DISABLED
			"physics_off":
				PhysicsServer3D.set_active(false)
			"moon_shadow_off":
				(_level.get_node("Night/Moon") as Light3D).shadow_enabled = false
			"nothing_drawn":
				_level.process_mode = Node.PROCESS_MODE_DISABLED
				for child: Node in _level.get_children():
					if child is Node3D and child != _player:
						(child as Node3D).hide()
		await get_tree().create_timer(0.5).timeout
		var times: Array[float] = []
		var stamps: Array[float] = []
		var start: int = Time.get_ticks_usec()
		var last: int = start
		while Time.get_ticks_usec() - start < 8_000_000:
			await get_tree().process_frame
			var now: int = Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			stamps.append((now - start) / 1e6)
			last = now
		var sorted: Array[float] = times.duplicate()
		sorted.sort()
		var median: float = sorted[sorted.size() / 2]
		var slow: PackedStringArray = []
		var count: int = 0
		var extra: float = 0.0
		for i: int in times.size():
			if times[i] > median + 4.0:
				count += 1
				extra += times[i] - median
				if slow.size() < 24:
					slow.append("%.2fs:%.0f" % [stamps[i], times[i]])
		_say("spikes %-12s %-18s median=%.2f frames=%d slow=%d (%.1f a second, %.1f ms lost a second) | %s" % [
			spot, variant, median, times.size(), count, count / 8.0, extra / 8.0, " ".join(slow)])
		if entities.size() > 0:
			entities[0].process_mode = Node.PROCESS_MODE_INHERIT
		if rain != null:
			rain.show()
		_level.process_mode = Node.PROCESS_MODE_INHERIT
		PhysicsServer3D.set_active(true)
		(_level.get_node("Night/Moon") as Light3D).shadow_enabled = true
		for child: Node in _level.get_children():
			if child is Node3D:
				(child as Node3D).show()


## Hiding things behind walls must not change the picture: takes it with and without, and counts
## the points that differ. The rain is hidden meanwhile, because it never falls the same twice.
func _same_picture(spot: String) -> void:
	var window: Window = get_window()
	var rain: Node3D = _level.get_node_or_null("Night/Rain")
	if rain != null:
		rain.hide()
	var far_mode: bool = _argument("same-picture", "") == "far"
	# --same-picture=<toggle> compares with and without that toggle.
	var tried: Callable
	for toggle: Array in _toggles():
		if toggle[0] == _argument("same-picture", ""):
			tried = toggle[1]
	var far_pieces: Dictionary = _far_pieces()
	var shots: Array[Image] = []
	for hiding: bool in [true, false, true]:
		if tried.is_valid():
			tried.call(hiding)
		elif far_mode:
			for piece: GeometryInstance3D in far_pieces:
				piece.visibility_range_end = far_pieces[piece] if hiding else 0.0
		else:
			window.use_occlusion_culling = hiding
		await get_tree().create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		var shot: Image = window.get_texture().get_image()
		shot.resize(480, 270, Image.INTERPOLATE_BILINEAR)
		shots.append(shot)
	if tried.is_valid():
		tried.call(false)
	if rain != null:
		rain.show()
	# Two pictures taken the same way show how much the mist alone moves.
	_say("same picture %-18s differs with/without hiding: %s | between two with hiding: %s" % [
		spot, _difference(shots[0], shots[1]), _difference(shots[0], shots[2])])
	var folder: String = _argument("pictures", "")
	if folder != "":
		shots[0].save_png(folder.path_join(spot + "_hiding.png"))
		shots[1].save_png(folder.path_join(spot + "_all_drawn.png"))


## Every mesh that is left out by distance, with that distance.
func _far_pieces() -> Dictionary:
	var pieces: Dictionary = {}
	var rooms: Node = _level.get_node_or_null("Rooms")
	if rooms != null:
		for node: Node in rooms.find_children("*", "GeometryInstance3D", true, false):
			if (node as GeometryInstance3D).visibility_range_end > 0.0:
				pieces[node] = (node as GeometryInstance3D).visibility_range_end
	return pieces


func _difference(a: Image, b: Image) -> String:
	var differing: int = 0
	var most: float = 0.0
	for y: int in a.get_height():
		for x: int in a.get_width():
			var one: Color = a.get_pixel(x, y)
			var two: Color = b.get_pixel(x, y)
			var gap: float = maxf(absf(one.r - two.r), maxf(absf(one.g - two.g), absf(one.b - two.b)))
			most = maxf(most, gap)
			if gap > 0.06:
				differing += 1
	return "%.2f%% of points, largest %.2f" % [100.0 * differing / (a.get_width() * a.get_height()), most]


func _middle(rows: Array[Dictionary], key: String) -> float:
	var values: Array[float] = []
	for row: Dictionary in rows:
		values.append(row[key])
	values.sort()
	return values[values.size() / 2]


## Averages over some seconds. Times in ms.
func _sample(spot: String, variant: String, moving: bool = false, quiet: bool = false) -> Dictionary:
	var viewport: RID = get_viewport().get_viewport_rid()
	var deltas: Array[float] = []
	var sums: Dictionary[String, float] = {}
	var start: int = Time.get_ticks_usec()
	var last: int = start
	var home: Vector3 = _player.global_position
	while Time.get_ticks_usec() - start < int(_seconds * 1e6):
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		deltas.append((now - last) / 1000.0)
		last = now
		if moving:
			var along: float = pingpong((now - start) / 1e6 * 2.0, 3.0) - 1.5
			_player.global_position = home + _player.global_basis.x * along
		var visible_type: int = RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
		var shadow_type: int = RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
		var readings: Dictionary[String, float] = {
			"process_ms": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			"physics_ms": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			"navigation_ms": Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0,
			"render_cpu_ms": RenderingServer.viewport_get_measured_render_time_cpu(viewport) + RenderingServer.get_frame_setup_time_cpu(),
			"gpu_ms": RenderingServer.viewport_get_measured_render_time_gpu(viewport),
			"draws_seen": RenderingServer.viewport_get_render_info(viewport, visible_type, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			"draws_shadow": RenderingServer.viewport_get_render_info(viewport, shadow_type, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			"objects_seen": RenderingServer.viewport_get_render_info(viewport, visible_type, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
			"objects_shadow": RenderingServer.viewport_get_render_info(viewport, shadow_type, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
			"tris_seen": RenderingServer.viewport_get_render_info(viewport, visible_type, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			"tris_shadow": RenderingServer.viewport_get_render_info(viewport, shadow_type, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			"draws_total": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			"tris_total": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			"video_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		}
		for key: String in readings:
			sums[key] = sums.get(key, 0.0) + readings[key]
	if moving:
		_player.global_position = home
	deltas.sort()
	var count: int = deltas.size()
	var total: float = 0.0
	for delta: float in deltas:
		total += delta
	var row: Dictionary = {
		"spot": spot, "variant": variant, "frames": count,
		"frame_ms": total / count, "fps": 1000.0 * count / total,
		"median_ms": deltas[count / 2], "worst_1_in_100_ms": deltas[mini(count - 1, int(count * 0.99))], "longest_ms": deltas[count - 1],
	}
	for key: String in sums:
		row[key] = sums[key] / count
	var slow: int = 0
	for delta: float in deltas:
		if delta > row["median_ms"] * 1.6:
			slow += 1
	row["slow_frames_share"] = float(slow) / count
	if quiet:
		return row
	_rows.append(row)
	_say("%-18s %-16s slow=%4.1f%% fps=%6.1f frame=%6.2f med=%6.2f p99=%6.2f max=%6.1f | gpu=%6.2f rcpu=%5.2f proc=%5.2f phys=%5.2f nav=%4.2f | draws seen=%5d shadow=%5d total=%5d | tris seen=%8d shadow=%8d | objs seen=%5d shadow=%5d | vram=%dMB" % [
		spot, variant, row["slow_frames_share"] * 100.0, row["fps"], row["frame_ms"], row["median_ms"], row["worst_1_in_100_ms"], row["longest_ms"],
		row["gpu_ms"], row["render_cpu_ms"], row["process_ms"], row["physics_ms"], row["navigation_ms"],
		row["draws_seen"], row["draws_shadow"], row["draws_total"], row["tris_seen"], row["tris_shadow"],
		row["objects_seen"], row["objects_shadow"], row["video_mb"]])
	return row


## Things to switch off one at a time: name, then what does it (true) and undoes it (false).
func _toggles() -> Array[Array]:
	var list: Array[Array] = []
	var window: Window = get_window()
	list.append(["moving", func(_on: bool) -> void: pass])
	if window.use_occlusion_culling:
		list.append(["occlusion_off", func(on: bool) -> void: window.use_occlusion_culling = not on])
	list.append(["half_resolution", func(on: bool) -> void: window.scaling_3d_scale = 0.5 if on else 1.0])
	var msaa: Viewport.MSAA = window.msaa_3d
	list.append(["msaa_off", func(on: bool) -> void: window.msaa_3d = Viewport.MSAA_DISABLED if on else msaa])
	list.append(["flashlight_off", func(on: bool) -> void: _player.flashlight._set_on(not on)])
	var beam: Light3D = _player.get_node("Head/Camera/Flashlight/Beam")
	list.append(["flashlight_shadow_off", func(on: bool) -> void: beam.shadow_enabled = not on])
	var world: WorldEnvironment = _level.find_children("*", "WorldEnvironment", true, false)[0]
	var env: Environment = world.environment
	if env.volumetric_fog_enabled:
		list.append(["mist_off", func(on: bool) -> void: env.volumetric_fog_enabled = not on])
	if env.ssao_enabled:
		list.append(["ssao_off", func(on: bool) -> void: env.ssao_enabled = not on])
	if env.glow_enabled:
		list.append(["glow_off", func(on: bool) -> void: env.glow_enabled = not on])
	var moon: DirectionalLight3D = _level.get_node_or_null("Night/Moon")
	if moon != null:
		list.append(["moon_shadow_off", func(on: bool) -> void: moon.shadow_enabled = not on])
		var reach: float = moon.directional_shadow_max_distance
		list.append(["moon_shadow_100m", func(on: bool) -> void: moon.directional_shadow_max_distance = 100.0 if on else reach])
		var atlas: int = ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size")
		list.append(["moon_shadow_4096", func(on: bool) -> void: RenderingServer.directional_shadow_atlas_set_size(4096 if on else atlas, true)])
	var rooms: Node = _level.get_node_or_null("Rooms")
	if rooms != null and moon != null:
		var pieces: Array[GeometryInstance3D] = []
		for node: Node in rooms.find_children("*", "GeometryInstance3D", true, false):
			if (node as GeometryInstance3D).layers == 1:
				pieces.append(node)
		var skip_furniture: Callable = func(on: bool) -> void:
			for piece: GeometryInstance3D in pieces:
				piece.layers = 1 << 10 if on else 1
			moon.shadow_caster_mask = (0xFFFFFFFF & ~(1 << 10)) if on else 0xFFFFFFFF
		list.append(["furniture_out_of_moon_shadow", skip_furniture])
		var far_pieces: Dictionary = _far_pieces()
		if not far_pieces.is_empty():
			# Here "off" is the game with furniture drawn at any distance.
			list.append(["undo_far_furniture", func(on: bool) -> void:
				for piece: GeometryInstance3D in far_pieces:
					piece.visibility_range_end = 0.0 if on else far_pieces[piece]])
	if moon != null:
		# Two fixes tried out here only: what stands indoors but outside Rooms, out of the moon's shadow;
		# and no flashlight shadow from furniture further than 20 m.
		var indoor: Array[GeometryInstance3D] = _indoor_casters()
		list.append(["try_indoor_out_of_moon", func(on: bool) -> void:
			for piece: GeometryInstance3D in indoor:
				piece.layers = 1 << 10 if on else 1])
		var far_away: Array[GeometryInstance3D] = []
		for piece: GeometryInstance3D in _casters(_level.get_node("Rooms")):
			if piece.layers == 1 << 10 and piece.global_position.distance_to(_player.global_position) > 20.0:
				far_away.append(piece)
		list.append(["try_far_no_shadow_20m", func(on: bool) -> void:
			for piece: GeometryInstance3D in far_away:
				piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON])
	var skip: MoonShadowSkip = _level.get_node_or_null("MoonShadowSkip")
	if skip != null and moon != null:
		var bit: int = 1 << (skip.render_layer - 1)
		var moved: Array[GeometryInstance3D] = []
		for node: Node in _level.find_children("*", "GeometryInstance3D", true, false):
			if (node as GeometryInstance3D).layers == bit:
				moved.append(node)
		_say("moon shadow skip: %d meshes moved to layer %d" % [moved.size(), skip.render_layer])
		# Here "off" is the game as it was before the fix.
		list.append(["undo_moon_skip", func(on: bool) -> void:
			for piece: GeometryInstance3D in moved:
				piece.layers = 1 if on else bit
			moon.shadow_caster_mask = 0xFFFFFFFF if on else (0xFFFFFFFF & ~bit)])
	var backdrop: Node = _level.get_node_or_null("Property/Nature/WoodsBackdrop")
	if backdrop != null:
		list.append(["backdrop_woods_no_shadow", func(on: bool) -> void:
			for child: Node in backdrop.get_children():
				(child as GeometryInstance3D).cast_shadow = (
						GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON)])
	for path: String in ["Night/Rain", "Night/Rain/FarDrops", "Night/Rain/Drops", "Night/RainShelter", "Night/Mist", "Rooms", "House", "House/Porch", "House/Outside",
			"Property/Nature", "Property/Nature/TallGrass", "Property/Nature/Woods", "Property/Nature/WoodsBackdrop",
			"Property/Nature/Orchard", "Property/Buildings", "Route"]:
		var node: Node3D = _level.get_node_or_null(path) as Node3D
		if node != null:
			list.append(["hide_" + path.get_file(), func(on: bool) -> void: node.visible = not on])
	var entities: Array[Node] = _level.find_children("*", "Entity", true, false)
	if not entities.is_empty():
		list.append(["entity_off", func(on: bool) -> void:
			entities[0].process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT])
	list.append(["all_scripts_off", func(on: bool) -> void:
		_level.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT])
	return list


## What the level holds, counted once.
func _census() -> void:
	var kinds: Dictionary[String, int] = {}
	var busy: Dictionary[String, int] = {}
	var lights_on: int = 0
	var lights_shadowed: int = 0
	var lights: int = 0
	var drops: int = 0
	var shapes: int = 0
	var sounds_playing: int = 0
	var stack: Array[Node] = [_level]
	var total: int = 0
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		total += 1
		stack.append_array(node.get_children())
		var kind: String = node.get_class()
		kinds[kind] = kinds.get(kind, 0) + 1
		if node is Light3D:
			lights += 1
			var light: Light3D = node
			if light.is_visible_in_tree() and light.light_energy > 0.0:
				lights_on += 1
				if light.shadow_enabled:
					lights_shadowed += 1
		if node is GPUParticles3D and (node as GPUParticles3D).is_visible_in_tree():
			drops += (node as GPUParticles3D).amount
		if node is CollisionShape3D and not (node as CollisionShape3D).disabled:
			shapes += 1
		if (node is AudioStreamPlayer or node is AudioStreamPlayer3D) and node.get("playing"):
			sounds_playing += 1
		var script: Script = node.get_script()
		if script != null and (node.is_processing() or node.is_physics_processing()):
			var name: String = script.resource_path.get_file()
			name += (" frame" if node.is_processing() else "") + (" physics" if node.is_physics_processing() else "")
			busy[name] = busy.get(name, 0) + 1
	_say("census | nodes=%d | lights=%d lit=%d lit_with_shadow=%d | particles=%d | collision_shapes=%d | sounds_playing=%d | physics_objects=%d islands=%d" % [
		total, lights, lights_on, lights_shadowed, drops, shapes, sounds_playing,
		int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)), int(Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT))])
	var moon_light: Light3D = _level.find_child("Moon", true, false) as Light3D
	if moon_light != null:
		var on_layer: int = 0
		for node: Node in _level.find_children("*", "GeometryInstance3D", true, false):
			if (node as GeometryInstance3D).layers == 1 << 10:
				on_layer += 1
		_say("census moon | shadow_caster_mask layer 11 %s | meshes on layer 11: %d" % [
			"ON" if moon_light.shadow_caster_mask & (1 << 10) else "off", on_layer])
	_say("census kinds | " + _top(kinds, 22))
	_say("census scripts running every frame | " + _top(busy, 40))


func _top(counts: Dictionary[String, int], most: int) -> String:
	var names: Array[String] = counts.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return counts[a] > counts[b])
	var parts: PackedStringArray = []
	for name: String in names.slice(0, most):
		parts.append("%s=%d" % [name, counts[name]])
	return ", ".join(parts)


## Notes every frame over 50 ms for the whole run, with when it happened.
func _watch_hitches() -> void:
	var last: int = Time.get_ticks_usec()
	while is_inside_tree():
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		if now - last > 50_000 and _hitches.size() < 40:
			_hitches.append("long frame %d ms at %.1f s" % [(now - last) / 1000, (now - _began_usec) / 1e6])
		last = now
