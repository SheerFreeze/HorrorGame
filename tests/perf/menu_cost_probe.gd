extends Node
## Finds what in the main menu costs time outside of drawing. Headless is fine.
## run: godot --headless --path . res://tests/perf/menu_cost_probe.tscn


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	Engine.max_fps = 0
	var menu: Node = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	menu.set("level", "res://scenes/ui/note_page.tscn")
	get_tree().root.add_child(menu)
	await get_tree().create_timer(3.0).timeout
	await _measure("as it is")
	var by_script: Dictionary[String, Array] = {}
	for node: Node in menu.find_children("*", "", true, false):
		var script: Script = node.get_script()
		if script != null and (node.is_processing() or node.is_physics_processing()):
			var key: String = script.resource_path.get_file()
			if not by_script.has(key):
				by_script[key] = []
			by_script[key].append(node)
	for key: String in by_script:
		for node: Node in by_script[key]:
			node.process_mode = Node.PROCESS_MODE_DISABLED
		await _measure("without %d x %s" % [by_script[key].size(), key])
		for node: Node in by_script[key]:
			node.process_mode = Node.PROCESS_MODE_INHERIT
	menu.process_mode = Node.PROCESS_MODE_DISABLED
	await _measure("all scripts off")
	get_tree().quit(0)


func _measure(what: String) -> void:
	await get_tree().process_frame
	var began: int = Time.get_ticks_usec()
	var frames: int = 0
	var ticks: int = Engine.get_physics_frames()
	while Time.get_ticks_usec() - began < 1_500_000:
		await get_tree().process_frame
		frames += 1
	var spent: float = (Time.get_ticks_usec() - began) / 1000.0
	print("PERF %-44s %7.2f ms a frame, %d physics steps, physics %6.2f ms, script %6.2f ms" % [
		what, spent / frames, Engine.get_physics_frames() - ticks,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
