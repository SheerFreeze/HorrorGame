extends SceneTree
## Command-line version of the house builder's "Export GLB for Blender" button.
## Run from the project folder:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://scripts/tools/export_house_glb.gd
## Writes assets/models/house_graybox.glb.


func _initialize() -> void:
	var house: Node = load("res://scenes/levels/house_graybox.tscn").instantiate()
	root.add_child(house)
	# Give the CSG shapes a couple of frames to build their meshes.
	await process_frame
	await process_frame
	house.call("export_glb")
	quit()
