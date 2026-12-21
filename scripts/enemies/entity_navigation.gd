class_name EntityNavigation
extends NavigationRegion3D
## Where the entity can walk. Worked out from the real walls, stairs and furniture
## when the level starts, so moved furniture is always taken into account. Doors
## count as open ways, because the entity opens them; locked doors count as walls.

signal ready_to_walk

## The part of the world the entity can walk in, in world coordinates: the house
## with its porches, from the cellar floor to the bedroom ceilings.
@export var walk_area: AABB = AABB(Vector3(-8.0, -3.0, -3.0), Vector3(74.0, 11.0, 43.0))

var is_ready: bool = false
## Doors of the house (not the ones on wardrobes and other furniture).
var doors: Array[Door] = []

var _map: RID
var _locked: Dictionary[Door, bool] = {}
var _baking: bool = false


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	# A map of its own, so its fine grid never clashes with other navigation.
	_map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(_map, navigation_mesh.cell_size)
	NavigationServer3D.map_set_cell_height(_map, navigation_mesh.cell_height)
	NavigationServer3D.map_set_active(_map, true)
	set_navigation_map(_map)
	# Its own copy: a level that starts again may still be working on the old one.
	navigation_mesh = navigation_mesh.duplicate()
	# The walls only have their shapes after the first physics frames.
	await get_tree().physics_frame
	await get_tree().physics_frame
	for node: Node in _level().find_children("*", "Door", true, false):
		if not node.get_parent() is PhysicsBody3D:
			doors.append(node as Door)
	rebuild()


func _exit_tree() -> void:
	if _map.is_valid():
		NavigationServer3D.free_rid(_map)
		_map = RID()


func _physics_process(_delta: float) -> void:
	if _baking or not is_ready:
		return
	for door: Door in _locked:
		if is_instance_valid(door) and door.locked != _locked[door]:
			rebuild()
			return


## Works the walkable area out again, in the background.
func rebuild() -> void:
	_baking = true
	var hidden_hinges: Array[CollisionObject3D] = []
	for door: Door in doors:
		_locked[door] = door.locked
		if not door.locked:
			var hinge: CollisionObject3D = door.get_node("Hinge")
			hidden_hinges.append(hinge)
	var layers: Array[int] = []
	for hinge: CollisionObject3D in hidden_hinges:
		layers.append(hinge.collision_layer)
		hinge.collision_layer = 0
	navigation_mesh.filter_baking_aabb = walk_area
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(navigation_mesh, source, _level())
	for i: int in hidden_hinges.size():
		hidden_hinges[i].collision_layer = layers[i]
	NavigationServer3D.bake_from_source_geometry_data_async(navigation_mesh, source, _on_baked)


func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(_map, from, to, true)


func closest(point: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(_map, point)


func random_point() -> Vector3:
	return NavigationServer3D.map_get_random_point(_map, 1, true)


static func path_length(points: PackedVector3Array) -> float:
	var length: float = 0.0
	for i: int in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
	return length


func _on_baked() -> void:
	if not is_inside_tree():
		return
	NavigationServer3D.region_set_navigation_mesh(get_rid(), navigation_mesh)
	NavigationServer3D.map_force_update(_map)
	_baking = false
	if not is_ready:
		is_ready = true
		ready_to_walk.emit()


## The whole level this entity was placed in.
func _level() -> Node:
	var node: Node = self
	while node.get_parent() != null and node.get_parent() != get_tree().root:
		node = node.get_parent()
	return node
