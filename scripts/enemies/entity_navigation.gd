class_name EntityNavigation
extends NavigationRegion3D
## Where the entity can walk. Worked out from the real walls, stairs and furniture
## when the level starts, so moved furniture is always taken into account. Doors
## count as open ways, because the entity opens them; locked doors count as walls.

signal ready_to_walk

## The part of the world the entity can walk in, in world coordinates: the house
## with its porches, from the cellar floor to the bedroom ceilings.
@export var walk_area: AABB = AABB(Vector3(-8.0, -3.0, -3.0), Vector3(74.0, 11.0, 43.0))
## The land round the house it can walk on as well, in world coordinates: the property up
## to the woods. It is worked out more roughly, and only after the house is ready, so the
## level does not start any later. No size: it never leaves the house and its porches.
@export var outdoor_walk_area: AABB = AABB(Vector3(-170.0, -1.0, -140.0), Vector3(420.0, 5.0, 355.0))
## How fine the land outside is worked out, in metres. Smaller takes longer.
@export_range(0.2, 1.0, 0.1) var outdoor_cell_size: float = 0.4

var is_ready: bool = false
## The land outside is worked out too. False while that is going on, and when there is none.
var is_outdoors_ready: bool = false
## Seconds the last working out took: the house, and the land outside.
var bake_seconds: float = 0.0
var outdoor_bake_seconds: float = 0.0
## Doors of the house (not the ones on wardrobes and other furniture).
var doors: Array[Door] = []

var _map: RID
var _locked: Dictionary[Door, bool] = {}
var _baking: bool = false
var _bake_began: int = 0
var _source: NavigationMeshSourceGeometryData3D
var _outdoor_regions: Array[RID] = []
var _outdoor_meshes: Array[NavigationMesh] = []
var _outdoor_left: int = 0
var _outdoors_joining: bool = false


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
	for region: RID in _outdoor_regions:
		NavigationServer3D.free_rid(region)
	_outdoor_regions.clear()
	if _map.is_valid():
		NavigationServer3D.free_rid(_map)
		_map = RID()


func _physics_process(_delta: float) -> void:
	if _outdoors_joining and _have_outdoors_joined():
		_outdoors_joining = false
		outdoor_bake_seconds = (Time.get_ticks_msec() - _bake_began) / 1000.0
		is_outdoors_ready = true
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
	# The border lets the edge of the area be walked on, so the land outside joins it.
	navigation_mesh.border_size = _border(navigation_mesh.cell_size)
	navigation_mesh.filter_baking_aabb = _with_border(walk_area, navigation_mesh.border_size)
	_bake_began = Time.get_ticks_msec()
	var source := NavigationMeshSourceGeometryData3D.new()
	_source = source
	NavigationServer3D.parse_source_geometry_data(navigation_mesh, source, _level())
	for i: int in hidden_hinges.size():
		hidden_hinges[i].collision_layer = layers[i]
	NavigationServer3D.bake_from_source_geometry_data_async(navigation_mesh, source, _on_baked)


func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(_map, from, to, true)


func closest(point: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(_map, point)


## Somewhere in the house or on its porches.
func random_point() -> Vector3:
	return NavigationServer3D.region_get_random_point(get_rid(), 1, true)


## Somewhere it can walk within `metres` of a point, level with it.
func random_point_near(point: Vector3, metres: float) -> Vector3:
	var offset: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * sqrt(randf()) * metres
	return closest(point + offset)


## Is this spot on the land outside that it can walk on?
func is_on_outdoor_map(point: Vector3) -> bool:
	if not is_outdoors_ready or walk_area.grow(-0.5).has_point(point):
		return false
	var on_map: Vector3 = closest(point)
	return Vector2(on_map.x - point.x, on_map.z - point.z).length() < 0.6 and absf(on_map.y - point.y) < 1.0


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
	bake_seconds = (Time.get_ticks_msec() - _bake_began) / 1000.0
	if not is_ready:
		is_ready = true
		ready_to_walk.emit()
		_bake_outdoors()
	_source = null


## The land outside: four strips round the house, so that nothing lies twice. They only
## change when a building is moved, so they are worked out once.
func _bake_outdoors() -> void:
	if outdoor_walk_area.size.x <= 0.0 or outdoor_walk_area.size.z <= 0.0 or _source == null:
		return
	_bake_began = Time.get_ticks_msec()
	var inner: AABB = walk_area
	var outer: AABB = outdoor_walk_area.merge(inner)
	var low: float = outdoor_walk_area.position.y
	var high: float = outdoor_walk_area.size.y
	var strips: Array[AABB] = [
		AABB(Vector3(outer.position.x, low, outer.position.z), Vector3(inner.position.x - outer.position.x, high, outer.size.z)),
		AABB(Vector3(inner.end.x, low, outer.position.z), Vector3(outer.end.x - inner.end.x, high, outer.size.z)),
		AABB(Vector3(inner.position.x, low, outer.position.z), Vector3(inner.size.x, high, inner.position.z - outer.position.z)),
		AABB(Vector3(inner.position.x, low, inner.end.z), Vector3(inner.size.x, high, outer.end.z - inner.end.z)),
	]
	var border: float = _border(outdoor_cell_size)
	for strip: AABB in strips:
		if strip.size.x < 1.0 or strip.size.z < 1.0:
			continue
		var rough: NavigationMesh = navigation_mesh.duplicate()
		rough.clear()
		rough.cell_size = outdoor_cell_size
		rough.cell_height = 0.2
		rough.agent_radius = border
		rough.agent_height = snappedf(navigation_mesh.agent_height, 0.2)
		rough.agent_max_climb = 0.4
		rough.border_size = border
		rough.filter_baking_aabb = _with_border(strip, border)
		_outdoor_left += 1
		NavigationServer3D.bake_from_source_geometry_data_async(rough, _source, _on_outdoors_baked.bind(rough))


func _on_outdoors_baked(rough: NavigationMesh) -> void:
	if not is_inside_tree() or not _map.is_valid():
		return
	# The same shapes, in a mesh that goes by the map's own grid.
	var mesh := NavigationMesh.new()
	mesh.cell_size = navigation_mesh.cell_size
	mesh.cell_height = navigation_mesh.cell_height
	mesh.vertices = rough.vertices
	for i: int in rough.get_polygon_count():
		mesh.add_polygon(rough.get_polygon(i))
	var region: RID = NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(region, _map)
	NavigationServer3D.region_set_navigation_mesh(region, mesh)
	_outdoor_regions.append(region)
	_outdoor_meshes.append(mesh)
	_outdoor_left -= 1
	if _outdoor_left == 0:
		_outdoors_joining = true


## The map takes new land in over some frames: it counts once every strip answers.
func _have_outdoors_joined() -> bool:
	for i: int in _outdoor_regions.size():
		var mesh: NavigationMesh = _outdoor_meshes[i]
		if mesh.get_polygon_count() == 0:
			continue
		var middle: Vector3 = Vector3.ZERO
		var corners: PackedInt32Array = mesh.get_polygon(0)
		for corner: int in corners:
			middle += mesh.vertices[corner] / corners.size()
		if NavigationServer3D.map_get_closest_point_owner(_map, middle) != _outdoor_regions[i]:
			return false
	return true


## The agent's width in whole cells.
func _border(cell: float) -> float:
	return ceilf(navigation_mesh.agent_radius / cell - 0.001) * cell


func _with_border(area: AABB, border: float) -> AABB:
	return AABB(area.position - Vector3(border, 0.0, border), area.size + Vector3(border, 0.0, border) * 2.0)


## The whole level this entity was placed in.
func _level() -> Node:
	var node: Node = self
	while node.get_parent() != null and node.get_parent() != get_tree().root:
		node = node.get_parent()
	return node
