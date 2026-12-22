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
	var skip: MoonShadowSkip = (load("res://scenes/levels/moon_shadow_skip.tscn") as PackedScene).instantiate()
	level.add_child(skip)
	get_tree().root.add_child(level)
	await get_tree().process_frame
	await get_tree().process_frame
	var bit: int = 1 << (skip.render_layer - 1)
	var moon: DirectionalLight3D = level.get_node("Night/Moon")
	var moved: int = 0
	var left: int = 0
	var curtains_moved: int = 0
	for node: Node in level.get_node("Rooms").find_children("*", "GeometryInstance3D", true, false):
		var shape: GeometryInstance3D = node
		if shape.layers == bit:
			moved += 1
			var above: Node = shape
			while above != null and above != level:
				if above.scene_file_path.get_file().contains("curtains"):
					curtains_moved += 1
				above = above.get_parent()
		elif shape.layers == 1:
			left += 1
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
	var beam: Light3D = level.get_node("Player/Head/Camera/Flashlight/Beam")
	_check(beam.light_cull_mask & bit != 0 and beam.shadow_caster_mask & bit != 0, "the flashlight still lights the layer and throws its shadows")
	_check((level.get_node("Player/Head/Camera") as Camera3D).cull_mask & bit != 0, "the player's camera sees the layer")
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _check(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	if not good:
		_failed += 1
