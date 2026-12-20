extends SceneTree
## Writes the house gray-box (walls, floors, ceilings, stairs) to a GLB at
## real-world scale, as a reference to model the real house over in Blender.
## Doors are left out: they stay door.tscn instances in Godot.
## Run from the project folder:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://scripts/tools/export_house_glb.gd
## Writes assets/models/house_graybox.glb.

const HOUSE_SCENE: String = "res://scenes/levels/house/house.tscn"
const OUT_PATH: String = "res://assets/models/house_graybox.glb"


func _initialize() -> void:
	var house: Node3D = load(HOUSE_SCENE).instantiate()
	root.add_child(house)
	# Give the CSG shapes a couple of frames to build their meshes.
	await process_frame
	await process_frame

	var export_root := Node3D.new()
	export_root.name = "HouseGraybox"
	for combiner: Node in house.find_children("*", "CSGCombiner3D", true, false):
		var csg: CSGCombiner3D = combiner
		var mesh: ArrayMesh = csg.bake_static_mesh()
		if mesh == null:
			continue
		var instance := MeshInstance3D.new()
		instance.name = "%s_%s" % [csg.get_parent().name, csg.name]
		instance.mesh = mesh
		instance.transform = csg.global_transform
		export_root.add_child(instance)
	for stair: Node in house.find_children("Stair_*", "Node3D", true, false):
		for step: Node in stair.get_children():
			if step is MeshInstance3D:
				var copy := MeshInstance3D.new()
				copy.name = "%s_%s" % [stair.name, step.name]
				copy.mesh = (step as MeshInstance3D).mesh
				copy.transform = (step as MeshInstance3D).global_transform
				export_root.add_child(copy)
	for node: Node in export_root.get_children():
		node.owner = export_root

	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var path: String = ProjectSettings.globalize_path(OUT_PATH)
	var error: Error = document.append_from_scene(export_root, state)
	if error == OK:
		error = document.write_to_filesystem(state, path)
	export_root.free()
	if error == OK:
		print("House gray-box exported to ", path)
	else:
		push_error("House gray-box export failed: %s" % error_string(error))
	quit()
