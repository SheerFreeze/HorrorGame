@tool
class_name TreeScatter
extends Node3D
## Gray-box trees spread over an area: the woods (scattered, thinning out at the
## edge of a clearing) or an orchard (a grid). Areas are in this node's local
## X/Z metres. Trunks block the player. The trees are made again whenever the
## scene loads or a setting changes; nothing but the settings is saved.

enum Layout { SCATTER, GRID }
enum Canopy { PINE, ROUND }

@export var layout: Layout = Layout.SCATTER:
	set(value):
		layout = value
		_queue_rebuild()
## Where trees may stand: position = north-west corner, size = metres in X and Z.
@export var area: Rect2 = Rect2(-50, -50, 100, 100):
	set(value):
		area = value
		_queue_rebuild()
## Kept clear of trees (scatter only). Size zero means no clearing.
@export var clearing: Rect2 = Rect2(0, 0, 0, 0):
	set(value):
		clearing = value
		_queue_rebuild()
## Metres over which the woods thicken from the clearing's edge.
@export var edge_depth: float = 25.0:
	set(value):
		edge_depth = value
		_queue_rebuild()
## Distance between trees: the average for scatter, the grid step for grid.
@export var spacing: float = 6.0:
	set(value):
		spacing = value
		_queue_rebuild()
@export var canopy: Canopy = Canopy.PINE:
	set(value):
		canopy = value
		_queue_rebuild()
@export var min_height: float = 14.0:
	set(value):
		min_height = value
		_queue_rebuild()
@export var max_height: float = 26.0:
	set(value):
		max_height = value
		_queue_rebuild()
@export var trunk_radius: float = 0.3:
	set(value):
		trunk_radius = value
		_queue_rebuild()
@export var trunk_color: Color = Color(0.17, 0.14, 0.11):
	set(value):
		trunk_color = value
		_queue_rebuild()
@export var leaf_color: Color = Color(0.09, 0.15, 0.10):
	set(value):
		leaf_color = value
		_queue_rebuild()
@export var draw_distance: float = 400.0:
	set(value):
		draw_distance = value
		_queue_rebuild()
@export var random_seed: int = 11:
	set(value):
		random_seed = value
		_queue_rebuild()

var _built: Node3D
var _rebuild_queued: bool = false


func _ready() -> void:
	_rebuild()


func _queue_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


## Where each tree stands, as [x, z, height, girth]. Same seed, same trees.
func tree_spots() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	var spots: Array = []
	if layout == Layout.GRID:
		var x: float = area.position.x
		while x <= area.end.x + 0.01:
			var z: float = area.position.y
			while z <= area.end.y + 0.01:
				spots.append([x + rng.randf_range(-0.5, 0.5), z + rng.randf_range(-0.5, 0.5), rng.randf_range(min_height, max_height), rng.randf_range(0.8, 1.25)])
				z += spacing
			x += spacing
		return spots
	# Scatter: jittered grid cells, thinning near the clearing.
	var x: float = area.position.x
	while x < area.end.x:
		var z: float = area.position.y
		while z < area.end.y:
			var px: float = x + rng.randf() * spacing
			var pz: float = z + rng.randf() * spacing
			var keep: float = 1.0
			if clearing.size.x > 0.0:
				var gap: float = _distance_outside(clearing, Vector2(px, pz)) + rng.randf_range(-8.0, 8.0)
				keep = clampf(gap / edge_depth, 0.0, 1.0)
			if rng.randf() < keep:
				spots.append([px, pz, rng.randf_range(min_height, max_height), rng.randf_range(0.7, 1.4)])
			z += spacing
		x += spacing
	return spots


func _rebuild() -> void:
	_rebuild_queued = false
	if _built != null:
		_built.queue_free()
	_built = Node3D.new()
	_built.name = "Built"
	add_child(_built)  # no owner: never saved

	var spots: Array = tree_spots()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.7
	trunk_mesh.bottom_radius = 1.0
	trunk_mesh.height = 1.0
	trunk_mesh.radial_segments = 7
	trunk_mesh.rings = 1
	trunk_mesh.material = _material(trunk_color)
	var leaf_mesh: Mesh
	if canopy == Canopy.PINE:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 1.0
		cone.height = 1.0
		cone.radial_segments = 8
		cone.rings = 1
		leaf_mesh = cone
	else:
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 1.6
		ball.radial_segments = 10
		ball.rings = 5
		leaf_mesh = ball
	leaf_mesh.surface_set_material(0, _material(leaf_color))

	var trunks := MultiMesh.new()
	trunks.transform_format = MultiMesh.TRANSFORM_3D
	trunks.mesh = trunk_mesh
	trunks.instance_count = spots.size()
	var leaves := MultiMesh.new()
	leaves.transform_format = MultiMesh.TRANSFORM_3D
	leaves.mesh = leaf_mesh
	leaves.instance_count = spots.size()
	var body := StaticBody3D.new()
	body.name = "Trunks"
	_built.add_child(body)
	for i: int in spots.size():
		var s: Array = spots[i]
		var height: float = s[2]
		var girth: float = s[3]
		var radius: float = trunk_radius * girth
		var spin := Basis(Vector3.UP, float(i) * 2.399)
		if canopy == Canopy.PINE:
			trunks.set_instance_transform(i, Transform3D(spin.scaled(Vector3(radius, height * 0.55, radius)), Vector3(s[0], height * 0.275, s[1])))
			var spread: float = height * 0.2 * girth
			leaves.set_instance_transform(i, Transform3D(spin.scaled(Vector3(spread, height * 0.8, spread)), Vector3(s[0], height * 0.58, s[1])))
		else:
			trunks.set_instance_transform(i, Transform3D(spin.scaled(Vector3(radius, height * 0.5, radius)), Vector3(s[0], height * 0.25, s[1])))
			var crown: float = height * 0.42 * girth
			leaves.set_instance_transform(i, Transform3D(spin.scaled(Vector3(crown, crown * 0.8, crown)), Vector3(s[0], height * 0.68, s[1])))
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = 3.0
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = Vector3(s[0], 1.5, s[1])
		body.add_child(collision)
	for multimesh: MultiMesh in [trunks, leaves]:
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.visibility_range_end = draw_distance
		_built.add_child(instance)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	return material


## Metres from the rect's edge: positive outside it, negative inside.
func _distance_outside(rect: Rect2, point: Vector2) -> float:
	if rect.has_point(point):
		return -minf(minf(point.x - rect.position.x, rect.end.x - point.x), minf(point.y - rect.position.y, rect.end.y - point.y))
	var dx: float = maxf(maxf(rect.position.x - point.x, 0.0), point.x - rect.end.x)
	var dz: float = maxf(maxf(rect.position.y - point.y, 0.0), point.y - rect.end.y)
	return Vector2(dx, dz).length()
