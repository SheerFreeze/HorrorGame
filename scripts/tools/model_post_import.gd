@tool
extends EditorScenePostImport
## Runs when a Blender model (.glb) is imported; set it as the model's Import Script.
## A material whose name ends in "_vcol" gets its colour multiplied by the mesh's vertex colours
## (worn edges painted into the model). Godot does not switch that on by itself for materials with a picture.
## A mesh whose name ends in "Shadow" is a plain version that only casts the shadow: it is not seen, and the other
## meshes of that model then cast none. A shadow shows no fine shape, and every caster is drawn again for each shadow layer.
## A mesh whose name ends in "NoShadow" casts none (pictures on a wall).
## A material named in SHARED is swapped for the one material file every such model uses (all furniture has one),
## so the model carries no pictures of its own. Godot takes the "_vcol" off a name before this runs.

const SHARED: Dictionary = {"farm_furniture": "res://resources/materials/farm_furniture.tres"}


func _post_import(scene: Node) -> Object:
	var meshes: Array[Node] = scene.find_children("*", "MeshInstance3D", true, false)
	var has_shadow_mesh: bool = meshes.any(func(node: Node) -> bool: return String(node.name).ends_with("Shadow") and not String(node.name).ends_with("NoShadow"))
	for node: Node in meshes:
		if has_shadow_mesh:
			var is_shadow: bool = String(node.name).ends_with("Shadow")
			(node as MeshInstance3D).cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if is_shadow
					else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		if String(node.name).ends_with("NoShadow"):
			(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mesh: Mesh = (node as MeshInstance3D).mesh
		if mesh == null:
			continue
		for surface: int in mesh.get_surface_count():
			var material: BaseMaterial3D = mesh.surface_get_material(surface) as BaseMaterial3D
			if material != null and SHARED.has(material.resource_name):
				mesh.surface_set_material(surface, load(SHARED[material.resource_name] as String) as Material)
				continue
			if material != null and material.resource_name.ends_with("_vcol"):
				material.vertex_color_use_as_albedo = true
	return scene
