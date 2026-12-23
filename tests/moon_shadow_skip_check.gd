extends Node
## Checks scenes/levels/moon_shadow_skip.tscn in the main level.
## run: godot --headless --path . res://tests/moon_shadow_skip_check.tscn

var _failed: int = 0


func _ready() -> void:
	get_tree().create_timer(120.0).timeout.connect(func() -> void: get_tree().quit(2))
	_run.call_deferred()


func _run() -> void:
	Progress.clear()
	Inventory.clear()
	var level: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	# The level's own one if it is placed, else one of ours.
	var skip: MoonShadowSkip = level.get_node_or_null("MoonShadowSkip") as MoonShadowSkip
	if skip == null:
		skip = (load("res://scenes/levels/moon_shadow_skip.tscn") as PackedScene).instantiate()
		level.add_child(skip)
	get_tree().root.add_child(level)
	await get_tree().process_frame
	await get_tree().process_frame
	var bit: int = 1 << (skip.render_layer - 1)
	var moon: DirectionalLight3D = level.get_node("Night/Moon")
	var moved: int = 0
	var left: int = 0
	var curtains_moved: int = 0
	var hidden_far: int = 0
	var curtains_hidden: int = 0
	var lights_hidden: int = 0
	for node: Node in level.get_node("Rooms").find_children("*", "GeometryInstance3D", true, false):
		var shape: GeometryInstance3D = node
		var is_curtain: bool = false
		var is_light: bool = false
		var above: Node = shape
		while above != null and above != level:
			if above.scene_file_path.get_file().contains("curtains"):
				is_curtain = true
			if above.is_in_group(&"light_fixtures"):
				is_light = true
			above = above.get_parent()
		if shape.layers == bit:
			moved += 1
			if is_curtain:
				curtains_moved += 1
		elif shape.layers == 1:
			left += 1
		if is_equal_approx(shape.visibility_range_end, skip.hide_beyond):
			hidden_far += 1
			if is_curtain:
				curtains_hidden += 1
			if is_light:
				lights_hidden += 1
	var outside: int = 0
	for path: String in ["House", "Property", "Player"]:
		for node: Node in level.get_node(path).find_children("*", "GeometryInstance3D", true, false):
			if (node as GeometryInstance3D).layers & bit != 0:
				outside += 1
	_check(moved > 1000, "furniture meshes moved to the layer (%d)" % moved)
	_check(left > 0, "curtain meshes stay on the first layer (%d)" % left)
	_check(curtains_moved == 0, "no curtain mesh was moved (%d)" % curtains_moved)
	_check(outside == 0, "nothing of the house, the property or the player is on the layer (%d)" % outside)
	_check(moon.shadow_caster_mask & bit == 0, "the moon leaves the layer out of its shadow")
	_check(moon.shadow_caster_mask & 1 == 1, "the moon still draws the first layer in its shadow")
	_check(skip.hide_beyond > 0.0 and hidden_far > 1000, "furniture meshes are left out beyond %d m (%d)" % [int(skip.hide_beyond), hidden_far])
	_check(curtains_hidden == 0, "curtains are drawn at any distance (%d hidden)" % curtains_hidden)
	_check(lights_hidden == 0, "house lights are drawn at any distance (%d hidden)" % lights_hidden)
	var far_outside: int = 0
	for path: String in ["House", "Player"]:
		for node: Node in level.get_node(path).find_children("*", "GeometryInstance3D", true, false):
			if (node as GeometryInstance3D).visibility_range_end > 0.0:
				far_outside += 1
	_check(far_outside == 0, "nothing of the house or the player is left out by distance (%d)" % far_outside)
	var beam: Light3D = level.get_node("Player/Head/Camera/Flashlight/Beam")
	_check(beam.light_cull_mask & bit != 0 and beam.shadow_caster_mask & bit != 0, "the flashlight still lights the layer and throws its shadows")
	_check((level.get_node("Player/Head/Camera") as Camera3D).cull_mask & bit != 0, "the player's camera sees the layer")
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _check(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	if not good:
		_failed += 1
