@tool
extends EditorScenePostImport
## Runs when a Blender model (.glb) is imported; set it as the model's Import Script.
## A material whose name ends in "_vcol" gets its colour multiplied by the mesh's vertex colours
## (worn edges painted into the model). Godot does not switch that on by itself for materials with a picture.


func _post_import(scene: Node) -> Object:
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		if mesh == null:
			continue
		for surface: int in mesh.get_surface_count():
			var material: BaseMaterial3D = mesh.surface_get_material(surface) as BaseMaterial3D
			if material != null and material.resource_name.ends_with("_vcol"):
				material.vertex_color_use_as_albedo = true
	return scene
