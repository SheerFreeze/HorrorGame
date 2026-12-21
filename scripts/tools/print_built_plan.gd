extends SceneTree
## Prints the floor plan at its built (scaled) sizes as JSON: rooms, doors,
## straight stairs, spiral stairs and extra walls, per floor. Used to draw the
## blueprints in the build doc so they match the Godot build exactly.
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://scripts/tools/print_built_plan.gd

const TOOL: String = "res://scripts/tools/build_house_scenes.gd"


func _initialize() -> void:
	var script: GDScript = load(TOOL)
	var builder: Object = script.new()
	var plan: Dictionary = {
		"ground": {
			"rooms": builder.call("_map_rooms", script.GROUND_ROOMS),
			"doors": builder.call("_map_doors", script.GROUND_DOORS),
			"stairs": builder.call("_map_stairs", script.GROUND_STAIRS),
			"spirals": builder.call("_map_spirals", script.GROUND_SPIRALS),
			"slabs": builder.call("_map_rects", script.GROUND_SLABS),
		},
		"upper": {
			"rooms": builder.call("_map_rooms", script.UPPER_ROOMS),
			"doors": builder.call("_map_doors", script.UPPER_DOORS),
			"walls": builder.call("_map_walls", script.UPPER_EXTRA_WALLS),
			"holes": builder.call("_map_rects", script.UPPER_HOLES),
		},
		"cellar": {
			"rooms": builder.call("_map_rooms", script.CELLAR_ROOMS),
			"doors": builder.call("_map_doors", script.CELLAR_DOORS),
		},
		"footprint": builder.call("_map_rects", script.FOOTPRINT),
	}
	print(JSON.stringify(plan))
	builder.free()
	quit()
