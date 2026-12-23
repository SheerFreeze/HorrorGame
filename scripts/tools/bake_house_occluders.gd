extends SceneTree
## Writes what hides things from view inside the house: scenes/levels/house/house_occluders.tscn.
## The game then skips drawing furniture and rooms that are behind walls and floors.
## It is made from the house's own walls, floors and roof, so run it again whenever those move,
## or things will vanish behind walls that are no longer there. Doors and windows hide nothing.
## Run from the project folder:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://scripts/tools/bake_house_occluders.gd

const HOUSE_SCENE: String = "res://scenes/levels/house/house.tscn"
const OUT_SCENE: String = "res://scenes/levels/house/house_occluders.tscn"
const OUT_FOLDER: String = "res://resources/occluders/"
## Only these parts of the house hide things. The porch and the attic maze are left out.
const PARTS: PackedStringArray = ["Cellar", "GroundFloor", "UpperFloor", "Roof"]


func _initialize() -> void:
	var house: Node3D = load(HOUSE_SCENE).instantiate()
	root.add_child(house)
	# Give the CSG shapes a couple of frames to build their meshes.
	await process_frame
	await process_frame

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_FOLDER))
	var out := Node3D.new()
	out.name = "HouseOccluders"
	var triangles: int = 0
	for part: String in PARTS:
		var floor_scene: Node = house.get_node_or_null(part)
		if floor_scene == null:
			continue
		for combiner: Node in floor_scene.find_children("*", "CSGCombiner3D", true, false):
			var csg: CSGCombiner3D = combiner
			# A combiner inside another is already part of the outer one.
			if csg.get_parent() is CSGShape3D:
				continue
			var mesh: ArrayMesh = csg.bake_static_mesh()
			if mesh == null or mesh.get_surface_count() == 0:
				continue
			var points := PackedVector3Array()
			var corners := PackedInt32Array()
			for surface: int in mesh.get_surface_count():
				var arrays: Array = mesh.surface_get_arrays(surface)
				var surface_points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var start: int = points.size()
				points.append_array(surface_points)
				if arrays[Mesh.ARRAY_INDEX] != null:
					for index: int in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array):
						corners.append(start + index)
				else:
					for index: int in surface_points.size():
						corners.append(start + index)
			var occluder := ArrayOccluder3D.new()
			occluder.set_arrays(points, corners)
			var name: String = "%s_%s" % [part, csg.name]
			var path: String = OUT_FOLDER + "house_%s.res" % name.to_snake_case()
			ResourceSaver.save(occluder, path)
			var instance := OccluderInstance3D.new()
			instance.name = name
			instance.occluder = load(path)
			out.add_child(instance)
			# The house stands at 0,0,0, and this scene goes inside it.
			instance.transform = house.global_transform.affine_inverse() * csg.global_transform
			instance.owner = out
			triangles += corners.size() / 3
	var packed := PackedScene.new()
	packed.pack(out)
	var error: Error = ResourceSaver.save(packed, OUT_SCENE)
	if error == OK:
		print("House occluders written: %d pieces, %d triangles" % [out.get_child_count(), triangles])
	else:
		push_error("House occluders failed: %s" % error_string(error))
	out.free()
	quit()
