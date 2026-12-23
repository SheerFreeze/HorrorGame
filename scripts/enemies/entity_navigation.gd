class_name EntityNavigation
extends NavigationRegion3D
## Where the entity can walk. Worked out from the real walls, stairs and furniture
## when the level starts, so moved furniture is always taken into account. Doors
## count as open ways, because the entity opens them; locked doors count as walls.

signal ready_to_walk
## Worked out again, the attic too where there is one.
signal rebuilt

## The part of the world the entity can walk in, in world coordinates: the house
## with its porches, from the cellar floor to the bedroom ceilings.
@export var walk_area: AABB = AABB(Vector3(-8.0, -3.0, -3.0), Vector3(74.0, 11.0, 43.0))
## The land round the house it can walk on as well, in world coordinates: the property up
## to the woods. It is worked out more roughly, and only after the house is ready, so the
## level does not start any later. No size: it never leaves the house and its porches.
@export var outdoor_walk_area: AABB = AABB(Vector3(-170.0, -1.0, -140.0), Vector3(420.0, 5.0, 355.0))
## How fine the land outside is worked out, in metres. Smaller takes longer.
@export_range(0.2, 1.0, 0.1) var outdoor_cell_size: float = 0.4
## The attic: how far above the top of Walk Area it can walk in a level that has an attic
## hatch (scenes/props/attic_hatch.tscn), in metres. 0: never above Walk Area. It only
## knows the ladder and the attic while the hatch is down, or while the player is up there.
@export var attic_height: float = 7.5

var is_ready: bool = false
## The land outside is worked out too. False while that is going on, and when there is none.
var is_outdoors_ready: bool = false
## Seconds the last working out took: the house, and the land outside.
var bake_seconds: float = 0.0
## Seconds the attic took after that, in the background. 0: there is none.
var attic_bake_seconds: float = 0.0
var outdoor_bake_seconds: float = 0.0
## Doors of the house (not the ones on wardrobes and other furniture).
var doors: Array[Door] = []
## The attic hatches of the house. Their ladders are walked like stairs; shut, they are
## pulled down like a door is opened.
var hatches: Array[AtticHatch] = []
## Whoever may be up in the attic: the player, and the entity while it has a body. Set by the entity.
var attic_visitors: Array[Node3D] = []
## The entity's own body is up the ladder or in the attic. Set by the entity.
var is_walker_up: bool = false
## The ladder and the attic are part of where it walks right now.
var is_attic_known: bool = false
## Milliseconds the map took for the last change between knowing and not knowing the attic.
var attic_swap_msec: float = 0.0

## How often the walkable area has been asked for again, and which of those askings the
## map now in use answers: it is up to date once the two are the same.
var builds_in: int = 0
var _builds_asked: int = 0
var _house_build: int = 0

var _map: RID
var _locked: Dictionary[Door, bool] = {}
var _baking: bool = false
var _bake_began: int = 0
var _source: NavigationMeshSourceGeometryData3D
var _outdoor_regions: Array[RID] = []
var _outdoor_meshes: Array[NavigationMesh] = []
var _outdoor_left: int = 0
var _outdoors_joining: bool = false
## The same walkable area with the ladders down and the attic on top.
var _mesh_with_attic: NavigationMesh
var _has_attic: bool = false
var _attic_bakes: int = 0
var _attic_began: int = 0
var _attic_asked: bool = false
var _swap_began: int = 0
## Somewhere on the attic floor.
var _attic_spot: Vector3 = Vector3.INF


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
	if attic_height > 0.0:
		for node: Node in _level().find_children("*", "AtticHatch", true, false):
			hatches.append(node as AtticHatch)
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
	if _has_attic and _mesh_with_attic != null:
		if _is_attic_wanted() != _attic_asked:
			_know_attic(not _attic_asked)
		if is_attic_known != _attic_asked:
			# The map takes a change in over some frames: it counts once the attic answers.
			var on_map: Vector3 = closest(_attic_spot)
			if (on_map.distance_to(_attic_spot) < 0.3) == _attic_asked:
				is_attic_known = _attic_asked
				attic_swap_msec = (Time.get_ticks_usec() - _swap_began) / 1000.0
	for door: Door in _locked:
		if is_instance_valid(door) and door.locked != _locked[door]:
			rebuild()
			return


## Works the walkable area out again, in the background.
func rebuild() -> void:
	_baking = true
	_builds_asked += 1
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
	# Into a mesh of its own: touching the one in use would put that one on the map as it
	# is, without the attic, under whoever is up there.
	var fresh: NavigationMesh = navigation_mesh.duplicate()
	fresh.clear()
	fresh.border_size = _border(fresh.cell_size)
	# The house is worked out without the hatch's ladder; the attic follows afterwards.
	var hatch_parts: Array[CollisionObject3D] = []
	for hatch: AtticHatch in hatches:
		if is_instance_valid(hatch):
			hatch_parts.append(hatch.get_node("Plug"))
			hatch_parts.append(hatch.get_node("Ramp"))
	var part_layers: Array[int] = []
	for part: CollisionObject3D in hatch_parts:
		part_layers.append(part.collision_layer)
		part.collision_layer = 0
	fresh.filter_baking_aabb = _with_border(walk_area, fresh.border_size)
	_bake_began = Time.get_ticks_msec()
	var source := NavigationMeshSourceGeometryData3D.new()
	_source = source
	NavigationServer3D.parse_source_geometry_data(fresh, source, _level())
	for i: int in hidden_hinges.size():
		hidden_hinges[i].collision_layer = layers[i]
	for i: int in hatch_parts.size():
		hatch_parts[i].collision_layer = part_layers[i]
	NavigationServer3D.bake_from_source_geometry_data_async(fresh, source, _on_baked.bind(fresh, source, _builds_asked))


## The number of the last time the walkable area was asked for again: what was moved
## before that is on the map once `builds_in` has come up to it.
func builds_asked() -> int:
	return _builds_asked


## True while the walkable area is being worked out again.
func is_working() -> bool:
	return _baking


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
	# The house reaches up to the roof: the attic is not the land outside.
	var house: AABB = walk_area.grow(-0.5)
	house.size.y += 100.0
	if not is_outdoors_ready or house.has_point(point):
		return false
	var on_map: Vector3 = closest(point)
	return Vector2(on_map.x - point.x, on_map.z - point.z).length() < 0.6 and absf(on_map.y - point.y) < 1.0


static func path_length(points: PackedVector3Array) -> float:
	var length: float = 0.0
	for i: int in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
	return length


func _on_baked(fresh: NavigationMesh, source: NavigationMeshSourceGeometryData3D, build: int) -> void:
	if not is_inside_tree() or source != _source:
		# Not the newest: something changed again while this one was worked out.
		return
	_house_build = build
	# Worked out again while the attic counts (a door was unlocked, something was moved out
	# of a way): the map it has stays until the new one with the attic is in, so that one
	# that is up there never stands on nothing.
	var keeps_attic: bool = _attic_asked and _mesh_with_attic != null and _has_hatch()
	# This puts the new house on the map, without the attic.
	navigation_mesh = fresh
	if not keeps_attic:
		_has_attic = false
		is_attic_known = false
		_attic_asked = false
		_mesh_with_attic = null
		NavigationServer3D.region_set_navigation_mesh(get_rid(), navigation_mesh)
	else:
		NavigationServer3D.region_set_navigation_mesh(get_rid(), _mesh_with_attic)
	NavigationServer3D.map_force_update(_map)
	_baking = false
	bake_seconds = (Time.get_ticks_msec() - _bake_began) / 1000.0
	var was_ready: bool = is_ready
	if not is_ready:
		is_ready = true
		ready_to_walk.emit()
	_bake_attic()
	if not _has_hatch():
		builds_in = build
		rebuilt.emit()
	if not was_ready:
		_bake_outdoors()
	_source = null


## The same house once more with the ladders down and the attic on top, in the background,
## so the level starts no later. Kept beside the first one, and used while the attic counts.
func _bake_attic() -> void:
	_attic_bakes += 1
	var top: float = walk_area.end.y
	var slope: float = navigation_mesh.agent_max_slope
	var any: bool = false
	for hatch: AtticHatch in hatches:
		if not is_instance_valid(hatch):
			continue
		var ladder: CollisionShape3D = hatch.get_node("Ramp/Collision")
		var box: BoxShape3D = ladder.shape as BoxShape3D
		if box == null:
			continue
		any = true
		top = maxf(top, hatch.global_position.y + attic_height)
		slope = maxf(slope, minf(hatch.open_angle + 2.0, 60.0))
		# The top of the ladder's ramp, as two triangles, wound both ways.
		var half: Vector3 = box.size * 0.5
		var a := Vector3(-half.x, half.y, -half.z)
		var b := Vector3(half.x, half.y, -half.z)
		var c := Vector3(half.x, half.y, half.z)
		var d := Vector3(-half.x, half.y, half.z)
		_source.add_faces(PackedVector3Array([a, b, c, a, c, d, a, c, b, a, d, c]), ladder.global_transform)
	if not any:
		builds_in = _house_build
		return
	var area: AABB = walk_area
	area.size.y = top - area.position.y
	var whole: NavigationMesh = navigation_mesh.duplicate()
	whole.clear()
	whole.agent_max_slope = slope
	whole.filter_baking_aabb = _with_border(area, whole.border_size)
	_attic_began = Time.get_ticks_msec()
	NavigationServer3D.bake_from_source_geometry_data_async(whole, _source, _on_attic_baked.bind(whole, _attic_bakes))


func _on_attic_baked(whole: NavigationMesh, bake: int) -> void:
	# A newer one is on its way: the doors have changed since.
	if not is_inside_tree() or not _map.is_valid() or bake != _attic_bakes:
		return
	_drop_roof(whole)
	_mesh_with_attic = whole
	builds_in = _house_build
	attic_bake_seconds = (Time.get_ticks_msec() - _attic_began) / 1000.0
	if _attic_asked:
		# It was in use all along: the new one takes its place.
		_swap_began = Time.get_ticks_usec()
		NavigationServer3D.region_set_navigation_mesh(get_rid(), whole)
		NavigationServer3D.map_force_update(_map)
	rebuilt.emit()


func _has_hatch() -> bool:
	for hatch: AtticHatch in hatches:
		if is_instance_valid(hatch):
			return true
	return false


## Is this spot on a hatch's ladder or in the attic?
func is_up(point: Vector3) -> bool:
	return is_in_attic(point) or hatch_at(point) != null


## Is this spot in the attic?
func is_in_attic(point: Vector3) -> bool:
	for hatch: AtticHatch in hatches:
		if is_instance_valid(hatch) and point.y > hatch.global_position.y - 0.2:
			return true
	return false


## Is the player (anyone in attic_visitors) up in the attic itself, past the hatch?
func is_visitor_in_attic() -> bool:
	for visitor: Node3D in attic_visitors:
		if is_instance_valid(visitor) and is_in_attic(visitor.global_position):
			return true
	return false


## The hatch whose ladder or hole this spot is on, or null.
func hatch_at(point: Vector3) -> AtticHatch:
	for hatch: AtticHatch in hatches:
		# Not the hall floor at its foot.
		if is_instance_valid(hatch) and _is_on_ladder(hatch, point, 0.25) and point.y > _ladder_foot(hatch) + 0.3:
			return hatch
	return null


## The attic counts while a hatch is down (or coming down), and while the player is up there.
func _is_attic_wanted() -> bool:
	for hatch: AtticHatch in hatches:
		if is_instance_valid(hatch) and hatch.is_open:
			return true
	if is_walker_up:
		return true
	for visitor: Node3D in attic_visitors:
		if not is_instance_valid(visitor):
			continue
		var at: Vector3 = visitor.global_position
		var on_ladder: AtticHatch = hatch_at(at)
		# Under a shut, locked hatch nobody is on their way up.
		if on_ladder != null and not on_ladder.is_open and on_ladder.is_locked():
			on_ladder = null
		if (is_in_attic(at) or on_ladder != null) and _with_border(walk_area, 1.0).has_point(Vector3(at.x, walk_area.position.y, at.z)):
			return true
	return false


func _know_attic(known: bool) -> void:
	_swap_began = Time.get_ticks_usec()
	_attic_asked = known
	NavigationServer3D.region_set_navigation_mesh(get_rid(), _mesh_with_attic if known else navigation_mesh)


## Within the ladder's box, seen from the hatch: from the hall floor up to just over the hole.
func _is_on_ladder(hatch: AtticHatch, point: Vector3, margin: float) -> bool:
	var ladder: CollisionShape3D = hatch.get_node("Ramp/Collision")
	var box: BoxShape3D = ladder.shape as BoxShape3D
	if box == null:
		return false
	var at: Vector3 = ladder.global_transform.affine_inverse() * point
	var half: Vector3 = box.size * 0.5
	return absf(at.x) < half.x + margin and absf(at.z) < half.z + margin and at.y > -half.y - margin and at.y < half.y + 0.9


## The height of the floor the ladder stands on.
func _ladder_foot(hatch: AtticHatch) -> float:
	var ladder: CollisionShape3D = hatch.get_node("Ramp/Collision")
	var half: Vector3 = (ladder.shape as BoxShape3D).size * 0.5
	var lowest: float = INF
	for z: float in [-1.0, 1.0]:
		lowest = minf(lowest, (ladder.global_transform * (half * Vector3(0.0, 1.0, z))).y)
	return lowest


## Takes the roof's outside out of the walkable area: whatever lies under the open sky up there.
func _drop_roof(whole: NavigationMesh) -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var vertices: PackedVector3Array = whole.vertices
	var kept: Array[PackedInt32Array] = []
	for i: int in whole.get_polygon_count():
		var corners: PackedInt32Array = whole.get_polygon(i)
		var middle: Vector3 = Vector3.ZERO
		for corner: int in corners:
			middle += vertices[corner] / corners.size()
		if is_in_attic(middle):
			var query := PhysicsRayQueryParameters3D.create(middle + Vector3.UP * 0.3, middle + Vector3.UP * 40.0, 1)
			if space.intersect_ray(query).is_empty():
				continue
			if not _has_attic:
				_attic_spot = middle
			_has_attic = true
		kept.append(corners)
	whole.clear_polygons()
	for corners: PackedInt32Array in kept:
		whole.add_polygon(corners)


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
