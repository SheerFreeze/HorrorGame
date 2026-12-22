class_name MoonShadowSkip
extends Node
## Keeps furniture out of the moon's shadow, which otherwise draws every piece four times over.
## Scene: scenes/levels/moon_shadow_skip.tscn, placed once in a level, after the furniture.
##
## At the start the meshes under Furniture move to their own render layer, and the moon is told
## not to draw that layer in its shadow. The flashlight and the lamps still throw shadows from
## them. In the editor nothing changes: the moon's shadows of furniture only go in the running game.
## Any camera or light with a cull mask must keep this layer on.

## The node the furniture is under.
@export var furniture: NodePath = ^"../Rooms"
## The render layer the furniture moves to (1 to 20). Nothing else may use it.
@export_range(1, 20) var render_layer: int = 11
## Pieces whose scene file name holds one of these keep their moon shadow: they stop the moon at a window.
@export var keeps_shadow: PackedStringArray = ["curtains"]
## Off leaves everything as it was.
@export var enabled: bool = true


func _ready() -> void:
	if enabled:
		_apply.call_deferred()


func _apply() -> void:
	var root: Node = get_node_or_null(furniture)
	var look: Node = get_tree().get_first_node_in_group(&"night_look")
	var moon: DirectionalLight3D = look.get_node_or_null(^"Moon") as DirectionalLight3D if look != null else null
	if root == null or moon == null:
		return
	var bit: int = 1 << (render_layer - 1)
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if _keeps_shadow(node):
			continue
		var shape: GeometryInstance3D = node as GeometryInstance3D
		# Only what is on the first layer: anything set apart on purpose stays there.
		if shape != null and shape.layers == 1:
			shape.layers = bit
		stack.append_array(node.get_children())
	moon.shadow_caster_mask &= ~bit


func _keeps_shadow(node: Node) -> bool:
	if node.scene_file_path.is_empty():
		return false
	var file: String = node.scene_file_path.get_file()
	for part: String in keeps_shadow:
		if file.contains(part):
			return true
	return false
