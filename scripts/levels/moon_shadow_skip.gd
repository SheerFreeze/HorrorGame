class_name MoonShadowSkip
extends Node
## Keeps furniture out of the moon's shadow, which otherwise draws every piece four times over.
## Scene: scenes/levels/moon_shadow_skip.tscn, placed once in a level, after the furniture.
##
## At the start the meshes under Furniture move to their own render layer, and the moon is told
## not to draw that layer in its shadow. The flashlight and the lamps still throw shadows from
## them. In the editor nothing changes: the moon's shadows of furniture only go in the running game.
## Any camera or light with a cull mask must keep this layer on.
##
## The same pieces are also not drawn from far away (Hide Beyond): from the yard or the road the
## rooms behind the windows are empty. Curtains and the house lights stay, since those show from afar.

## The node the furniture is under.
@export var furniture: NodePath = ^"../Rooms"
## The render layer the furniture moves to (1 to 20). Nothing else may use it.
@export_range(1, 20) var render_layer: int = 11
## Pieces whose scene file name holds one of these keep their moon shadow: they stop the moon at a window.
@export var keeps_shadow: PackedStringArray = ["curtains"]
## Furniture further than this from the camera is not drawn, in metres. 0 draws it at any distance.
@export_range(0.0, 300.0, 1.0, "suffix:m") var hide_beyond: float = 85.0
## Nodes in these groups, and what is under them, are drawn at any distance.
@export var seen_from_afar: Array[StringName] = [&"light_fixtures"]
## Off leaves everything as it was.
@export var enabled: bool = true

## How much nearer a hidden piece must come before it shows again, so none flickers at the edge.
const HIDE_MARGIN: float = 3.0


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
	# Each entry: a node, and whether it may be left out when far away.
	var stack: Array[Array] = [[root, hide_beyond > 0.0]]
	while not stack.is_empty():
		var entry: Array = stack.pop_back()
		var node: Node = entry[0]
		var may_hide: bool = entry[1] and not _is_seen_from_afar(node)
		if _keeps_shadow(node):
			continue
		var shape: GeometryInstance3D = node as GeometryInstance3D
		# Only what is on the first layer: anything set apart on purpose stays there.
		if shape != null and shape.layers == 1:
			shape.layers = bit
			# A piece that already has a distance of its own keeps it.
			if may_hide and shape.visibility_range_end == 0.0:
				shape.visibility_range_end = hide_beyond
				shape.visibility_range_end_margin = HIDE_MARGIN
		for child: Node in node.get_children():
			stack.append([child, may_hide])
	moon.shadow_caster_mask &= ~bit


func _keeps_shadow(node: Node) -> bool:
	if node.scene_file_path.is_empty():
		return false
	var file: String = node.scene_file_path.get_file()
	for part: String in keeps_shadow:
		if file.contains(part):
			return true
	return false


func _is_seen_from_afar(node: Node) -> bool:
	for group: StringName in seen_from_afar:
		if node.is_in_group(group):
			return true
	return false
