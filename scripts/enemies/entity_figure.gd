class_name EntityFigure
extends Node3D
## The figure: someone who stands at the end of a hall, in a doorway, at the top of the
## stairs or outside a window, and does nothing. It comes only where the player is not
## looking. The flashlight makes it go; now and then it stays for a second, and then the
## flashlight fails. It cannot be touched and never hunts. Where it can stand is worked
## out from the level each time. Scene: scenes/enemies/entity_figure.tscn, whose Shape
## holds the look. Numbers come from entity.gd.

signal appeared(place: Vector3)
## The player sees it for the first time.
signal seen(place: Vector3)
## The player looked away, and now it is nearer.
signal moved_closer(place: Vector3)
## The flashlight is on it and it does not go. The flashlight fails right after.
signal stayed(place: Vector3)
## It goes. `why` is Light, Stayed, SteppedAside, Unseen, Hunt or Sent.
signal gone(place: Vector3, why: StringName)

enum Phase { GONE, STANDING, STEPPING, DISSOLVING }
enum Kind { HALL, DOORWAY, STAIRS, WINDOW }

## Degrees from the middle of the view that count as seen when it comes or moves; a bit
## more than the corners of the screen.
const VIEW_ANGLE: float = 63.0
const HEIGHT: float = 2.1
const RADIUS: float = 0.3
## Heights that are checked for sight and light: head, chest and hips.
const POINTS: Array[float] = [1.9, 1.4, 0.95]
## Chance of each kind of place, in the order of Kind.
const KIND_CHANCES: Array[float] = [0.2, 0.25, 0.15, 0.4]
## The player is this near a window for it to count as one they can look out of.
const WINDOW_NEAR: float = 14.0
## A hall has walls at most this far to both sides.
const HALL_SIDE: float = 5.0
const LOOK_AWAY_SECONDS: float = 0.5
## It takes at most this long to step out of sight.
const STEP_SECONDS: float = 2.0

var phase: Phase = Phase.GONE
var kind: Kind = Kind.HALL
## How squarely the player looks at it, 0 to 1.
var gaze: float = 0.0
var was_seen: bool = false
var has_moved: bool = false
## Decided when it appears.
var will_stay: bool = false
## Seconds before it may come again.
var wait_left: float = 0.0
## The window it stands outside of, or stood outside of last.
var window: Node3D

var _entity: Entity
var _senses: EntitySenses
var _navigation: EntityNavigation
var _meshes: Array[GeometryInstance3D] = []
var _windows: Array[Node3D] = []
var _pane_rids: Array[RID] = []
var _trees: PackedVector3Array = []
var _grass: Array[AABB] = []
## The landings at the top of the stairs, and how far through the walkable area it has
## looked for them.
var _stairs: PackedVector3Array = []
var _polygons_done: int = 0
## Looking for a place: a little each frame, so it costs no hitch.
var _is_searching: bool = false
var _spots: PackedVector3Array = []
var _spot_windows: Array[Node3D] = []
var _spots_kind: Kind = Kind.HALL
## A good place that has no score yet, and its window.
var _found: Vector3 = Vector3.INF
var _found_window: Node3D
var _best_place: Vector3 = Vector3.INF
var _best_score: float = -INF
var _best_window: Node3D
var _must_appear: bool = false
var _must_stay: bool = false
var _try_left: float = 0.0
var _unseen: float = 0.0
var _away: float = 0.0
var _lit: float = 0.0
var _lamp_check_left: float = 0.0
var _solid: float = 0.0
var _swirl: ShadowSwirl
var _step_to: Vector3 = Vector3.ZERO
var _step_left: float = 0.0
## Seconds left in which it may stand outside the next window.
var _follow_left: float = 0.0
var _is_following: bool = false


func _ready() -> void:
	top_level = true
	_swirl = get_node_or_null("Swirl") as ShadowSwirl
	for mesh: Node in find_children("*", "GeometryInstance3D"):
		_meshes.append(mesh as GeometryInstance3D)
	_show(0.0)


func setup(entity: Entity, senses: EntitySenses, navigation: EntityNavigation) -> void:
	_entity = entity
	_senses = senses
	_navigation = navigation
	start_afresh()
	var level: Node = entity
	while level.get_parent() != null and level.get_parent() != get_tree().root:
		level = level.get_parent()
	for node: Node in level.find_children("*", "StaticBody3D", true, false):
		if EntitySenses.is_window(node):
			_windows.append(node as Node3D)
			_pane_rids.append((node as StaticBody3D).get_rid())
	for node: Node in level.find_children("*", "Node3D", true, false):
		if node.scene_file_path.contains("_tree.tscn"):
			_trees.append((node as Node3D).global_position)
	for node: Node in level.find_children("*", "MultiMeshInstance3D", true, false):
		if node.get_parent().name == &"TallGrass":
			var tile: MultiMeshInstance3D = node as MultiMeshInstance3D
			_grass.append(tile.global_transform * tile.get_aabb())


## The wait begins again, never shorter than what was left of it.
func start_afresh() -> void:
	wait_left = maxf(wait_left, randf_range(30.0, maxf(_entity.figure_shortest, 30.0)))


## Gone this instant, seen or not, and nothing asked for is still to come.
func vanish() -> void:
	_must_appear = false
	_must_stay = false
	_follow_left = 0.0
	_is_searching = false
	if phase == Phase.STANDING or phase == Phase.STEPPING:
		_vanish(&"Sent")
	_follow_left = 0.0
	phase = Phase.GONE
	gaze = 0.0
	_show(0.0)


## What it finishes by itself, also when a hunt has started.
func _physics_process(delta: float) -> void:
	match phase:
		Phase.DISSOLVING:
			_show(_solid - delta / maxf(_entity.figure_dissolve_seconds, 0.01))
			if _solid <= 0.0:
				phase = Phase.GONE
		Phase.STEPPING:
			_step_left -= delta
			global_position = global_position.move_toward(_step_to, _entity.figure_step_speed * delta)
			if not _is_in_view(global_position):
				_vanish(&"SteppedAside")
			elif _step_left <= 0.0 or global_position.is_equal_approx(_step_to):
				_dissolve(&"SteppedAside")


## Called while the entity has no body.
func update(delta: float) -> void:
	wait_left = maxf(wait_left - delta, 0.0)
	_follow_left = maxf(_follow_left - delta, 0.0)
	match phase:
		Phase.GONE:
			gaze = 0.0
			_find_stairs()
			if _is_searching:
				_search_on()
				return
			_try_left -= delta
			if _try_left <= 0.0:
				_try_left = 0.25
				_try_to_appear()
		Phase.STANDING:
			_stand(delta)
		_:
			gaze = _measure_gaze()


func is_standing() -> bool:
	return phase != Phase.GONE


## Turns up as soon as there is a place the player does not see, whatever their sanity.
func appear_soon(stays: bool) -> void:
	if phase == Phase.STANDING:
		will_stay = will_stay or stays
	else:
		_must_appear = true
		_must_stay = stays
		_try_left = 0.0


## Asked for, and still looking for a place. Other tricks make way.
func is_wanted() -> bool:
	return _must_appear


## Sends it away: a short dissolve when the player may see it.
func leave(why: StringName) -> void:
	_must_appear = false
	_must_stay = false
	_follow_left = 0.0
	_is_searching = false
	if phase != Phase.STANDING and phase != Phase.STEPPING:
		return
	if _is_in_view(global_position):
		_dissolve(why)
	else:
		_vanish(why)


func describe() -> String:
	if phase == Phase.GONE:
		return "figure: " + ("coming" if _must_appear else ("may follow" if _follow_left > 0.0 else "free in %d s" % ceili(wait_left)))
	var place: String = ["down a hall", "in a doorway", "up the stairs", "outside a window"][kind]
	var text: String = "figure: %s, %.1f m" % [place, global_position.distance_to(_senses.player_floor())]
	text += ", seen" if was_seen else ", unseen for %d s" % roundi(_unseen)
	if has_moved:
		text += ", came closer"
	if will_stay:
		text += ", will stay"
	return text


func _try_to_appear() -> void:
	if not _must_appear:
		if not _entity.uses_figure or _entity.get_sanity() >= _entity.figure_sanity_below:
			return
		if _follow_left <= 0.0 and wait_left > 0.0:
			return
	if _entity.is_other_trick_on():
		return
	if not _must_appear and wait_left > 0.0:
		# It was just outside a window: now outside another one.
		_is_following = true
		_try_kind(Kind.WINDOW, window)
		return
	_is_following = false
	var left: float = randf()
	for i: int in KIND_CHANCES.size():
		left -= KIND_CHANCES[i]
		if left <= 0.0:
			_try_kind(i as Kind, null)
			return


func _try_kind(wanted: Kind, except: Node3D) -> void:
	_is_searching = true
	_found = Vector3.INF
	_spots.clear()
	_spot_windows.clear()
	_spots_kind = wanted
	_best_place = Vector3.INF
	_best_score = -INF
	match wanted:
		Kind.HALL:
			for _i: int in 16:
				_spots.append(_far_end(TAU * randf()))
		Kind.DOORWAY:
			_spots = _doorways()
		Kind.STAIRS:
			_spots = _stairs.duplicate()
		Kind.WINDOW:
			for choice: Node3D in _windows_near():
				if choice == except:
					continue
				for _i: int in 3:
					_spots.append(_spot_outside(choice))
					_spot_windows.append(choice)


## One step: scores the place it found, looks at the next spot, or takes the best place.
func _search_on() -> void:
	if _found != Vector3.INF:
		# Outside toward the trees, inside at the far end.
		var score: float = -_distance_to_trees(_found) if _spots_kind == Kind.WINDOW else _score_inside(_found)
		if score > _best_score:
			_best_score = score
			_best_place = _found
			_best_window = _found_window
		_found = Vector3.INF
		return
	while not _spots.is_empty():
		var i: int = _spots.size() - 1
		var spot: Vector3 = _spots[i]
		_spots.remove_at(i)
		var distance: float = spot.distance_to(_senses.player_floor())
		if spot == Vector3.INF or distance < _entity.figure_nearest or distance > _entity.figure_farthest \
				or not _is_open(spot + Vector3.UP * POINTS[1]):
			continue
		if _is_good_place(spot, _spots_kind):
			_found = _ground(spot)
			_found_window = _spot_windows[i] if _spots_kind == Kind.WINDOW else null
		return
	_is_searching = false
	# The player may have moved since.
	if _best_place == Vector3.INF or _entity.is_other_trick_on() or not _is_good_place(_best_place, _spots_kind):
		return
	kind = _spots_kind
	if kind == Kind.WINDOW:
		window = _best_window
	_put(_best_place)


func _score_inside(place: Vector3) -> float:
	var score: float = place.distance_to(_senses.player_floor())
	var toward: Vector3 = _flat(_senses.player_floor() - place)
	var chest: Vector3 = place + Vector3.UP * 1.4
	if not _senses.first_hit(chest, chest - toward * 3.5, []).is_empty():
		score += 4.0
	# Best of all where it can slip out of sight when the player comes near.
	var eyes: Vector3 = place + toward * _entity.figure_step_distance
	eyes.y = _senses.player_eyes().y
	if _find_way_out(place, eyes, false) != Vector3.INF:
		score += 8.0
	return score


func _put(place: Vector3) -> void:
	phase = Phase.STANDING
	global_position = place
	_face_player()
	will_stay = _must_stay or randf() < _entity.figure_stay_chance
	_must_appear = false
	_must_stay = false
	_follow_left = 0.0
	wait_left = randf_range(_entity.figure_shortest, maxf(_entity.figure_longest, _entity.figure_shortest))
	was_seen = false
	has_moved = false
	gaze = 0.0
	_unseen = 0.0
	_away = 0.0
	_lit = 0.0
	_lamp_check_left = 0.0
	_show(1.0)
	appeared.emit(place)


func _stand(delta: float) -> void:
	gaze = _measure_gaze()
	if gaze > 0.0:
		_unseen = 0.0
		if not was_seen:
			was_seen = true
			seen.emit(global_position)
			_entity.lose_sanity(_entity.sanity_lost_by_figure)
	else:
		_unseen += delta
	if _lit > 0.0 or _is_lit():
		_stand_in_light(delta)
		return
	if _is_in_lamp_light(delta):
		_dissolve(&"Light")
		return
	var gap: Vector3 = _senses.player_floor() - global_position
	if Vector2(gap.x, gap.z).length() < _entity.figure_step_distance and absf(gap.y) < 2.0:
		_step_aside()
		return
	if _is_in_view(global_position):
		_away = 0.0
		return
	# From here on the player does not see it, not even at the edge of the screen.
	_face_player()
	_away += delta
	if _unseen >= _entity.figure_wait_seconds:
		_vanish(&"Unseen")
	elif was_seen and not has_moved and _away >= LOOK_AWAY_SECONDS:
		_away = 0.0
		_come_closer()


func _stand_in_light(delta: float) -> void:
	if not will_stay:
		_dissolve(&"Light")
		return
	if _lit <= 0.0:
		stayed.emit(global_position)
	_lit += delta
	if _lit < _entity.figure_lit_seconds:
		return
	if _senses.is_flashlight_on():
		# The flashlight goes out, and when it is back there is nobody.
		_entity.cut_flashlight(_entity.figure_black_seconds)
		_vanish(&"Stayed")
	else:
		_dissolve(&"Stayed")


func _step_aside() -> void:
	_step_to = _find_way_out(global_position, _senses.player_eyes(), kind == Kind.WINDOW)
	_step_left = STEP_SECONDS
	if _step_to == Vector3.INF:
		# Nowhere to go: it melts into the dark where it stands.
		_dissolve(&"SteppedAside")
	else:
		phase = Phase.STEPPING


func _come_closer() -> void:
	var toward: Vector3 = _senses.player_floor() - global_position
	toward.y = 0.0
	var metres: float = minf(_entity.figure_closer_metres, toward.length() - _entity.figure_step_distance - 1.0)
	if metres < 0.7:
		return
	var place: Vector3 = _ground(global_position + toward.normalized() * metres)
	if place == Vector3.INF or not _is_standable(place) or not _is_whole_open(place) or _is_in_view(place):
		return
	has_moved = true
	global_position = place
	_face_player()
	moved_closer.emit(place)


func _dissolve(why: StringName) -> void:
	phase = Phase.DISSOLVING
	_end(why)


func _vanish(why: StringName) -> void:
	phase = Phase.GONE
	_show(0.0)
	_end(why)


func _end(why: StringName) -> void:
	gaze = 0.0
	if kind == Kind.WINDOW and was_seen and not _is_following and why != &"Hunt" and why != &"Sent" \
			and randf() < _entity.figure_next_window_chance:
		_follow_left = _entity.figure_next_window_seconds
	gone.emit(global_position, why)


func _show(solid: float) -> void:
	var before: float = _solid
	_solid = clampf(solid, 0.0, 1.0)
	visible = _solid > 0.0
	if _swirl != null:
		# The smoke round it comes and goes with it.
		var wanted: bool = _solid >= before and _solid > 0.0 and _entity != null and _entity.uses_shadow
		if wanted and not _swirl.is_gathered():
			_swirl.gather(0.0)
		elif not wanted and _swirl.is_gathered():
			_swirl.come_apart(_entity.figure_dissolve_seconds * _solid if _entity != null else 0.0)
	for mesh: GeometryInstance3D in _meshes:
		mesh.set_instance_shader_parameter("solid", _solid)


func _face_player() -> void:
	var toward: Vector3 = _senses.player_floor() - global_position
	global_rotation = Vector3(0.0, atan2(-toward.x, -toward.z), 0.0)


# What the player sees of it.

func _measure_gaze() -> float:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return 0.0
	for height: float in POINTS:
		var point: Vector3 = global_position + Vector3.UP * height
		if camera.is_position_in_frustum(point) and _is_open(point):
			return clampf(remap(_angle_from_view(point), 8.0, 40.0, 1.0, 0.25), 0.25, 1.0)
	return 0.0


## Could any part be on the player's screen, with a margin around the edges?
func _is_in_view(place: Vector3) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return true
	var eye: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_basis.z
	var least: float = cos(deg_to_rad(VIEW_ANGLE))
	var side: Vector3 = _side(place)
	var query: PhysicsRayQueryParameters3D = _senses.sight_query(_pane_rids)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	# A shoulder past a door post is enough, so the points are close together.
	for step: int in 21:
		for out: float in [0.0, -0.32, 0.32, -0.16, 0.16]:
			var point: Vector3 = place + Vector3.UP * (HEIGHT - 0.1 * step) + side * out
			if forward.dot((point - eye).normalized()) <= least:
				continue
			query.to = point
			var hit: Dictionary = space.intersect_ray(query)
			if hit.is_empty() or hit["collider"] is LightFixture:
				return true
	return false


func _is_lit() -> bool:
	for height: float in POINTS:
		if _senses.is_light_on(global_position + Vector3.UP * height, _entity.figure_light_reach, _entity.light_angle, _entity.light_weakest_charge, true):
			return true
	return false


func _is_in_lamp_light(delta: float) -> bool:
	_lamp_check_left -= delta
	if _lamp_check_left > 0.0:
		return false
	_lamp_check_left = 0.25
	return not _senses.lamps_on(global_position + Vector3.UP * 0.9).is_empty()


## Nothing between the player's eyes and this point. Window glass does not count.
func _is_open(point: Vector3) -> bool:
	return _senses.is_clear_through_glass(_senses.player_eyes(), point)


func _is_whole_open(place: Vector3) -> bool:
	return _is_open(place + Vector3.UP * POINTS[0]) and _is_open(place + Vector3.UP * POINTS[1])


func _side(place: Vector3) -> Vector3:
	return _flat(_senses.player_floor() - place).cross(Vector3.UP)


func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z).normalized()


func _angle_from_view(point: Vector3) -> float:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return 0.0
	return rad_to_deg((-camera.global_basis.z).angle_to(point - camera.global_position))


# Places to stand.

func _is_good_place(spot: Vector3, wanted: Kind) -> bool:
	var place: Vector3 = _ground(spot)
	if place == Vector3.INF or not _is_whole_open(place) or not _is_standable(place) or _is_in_view(place):
		return false
	var chest: Vector3 = place + Vector3.UP * 1.4
	match wanted:
		Kind.HALL:
			# Walls close by on both sides, seen from the player.
			for side: float in [-HALL_SIDE, HALL_SIDE]:
				var wall: Dictionary = _senses.first_hit(chest, chest + _side(place) * side, [])
				if wall.is_empty() or EntitySenses.is_furniture(wall["collider"] as Node):
					return false
		Kind.WINDOW:
			# In the rain, and not lost in the tall grass.
			if not _senses.first_hit(chest, chest + Vector3.UP * 30.0, []).is_empty() or _is_behind_grass(place):
				return false
	return _senses.lamps_on(place + Vector3.UP * 0.9).is_empty()


## The floor under a spot, or Vector3.INF when there is none or it is not level.
func _ground(spot: Vector3) -> Vector3:
	var hit: Dictionary = _senses.first_hit(spot + Vector3.UP * 0.8, spot + Vector3.DOWN * 0.6, [])
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.98:
		return Vector3.INF
	return hit["position"] as Vector3


## Level floor all round, headroom, and nothing in the way.
func _is_standable(place: Vector3) -> bool:
	for i: int in 4:
		var at: Vector3 = place + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 4.0) * RADIUS
		var hit: Dictionary = _senses.first_hit(at + Vector3.UP * 0.4, at + Vector3.DOWN * 0.3, [])
		if hit.is_empty() or absf((hit["position"] as Vector3).y - place.y) > 0.06:
			return false
	var shape := CylinderShape3D.new()
	shape.radius = RADIUS
	shape.height = HEIGHT - 0.1
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = place + Vector3.UP * (shape.height * 0.5 + 0.12)
	query.collision_mask = EntitySenses.WORLD_LAYER
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## In front of the wall that way, if it is as far off as the end of a hall.
func _far_end(angle: float) -> Vector3:
	var eyes: Vector3 = _senses.player_eyes()
	var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, angle)
	var hit: Dictionary = _senses.first_hit(eyes, eyes + way * (_entity.figure_farthest + 1.0), _pane_rids)
	if hit.is_empty() or eyes.distance_to(hit["position"]) < _entity.figure_nearest + 0.6:
		return Vector3.INF
	return (hit["position"] as Vector3) - way * randf_range(0.6, 1.5) + _senses.player_floor() - eyes


## In the opening of an open door, or right in front of a closed one.
func _doorways() -> PackedVector3Array:
	var spots: PackedVector3Array = []
	for door: Door in _navigation.doors:
		if not is_instance_valid(door):
			continue
		var middle: Vector3 = door.to_global(Vector3(door.width * 0.5, 0.0, 0.0))
		if not door.is_open:
			var front: Vector3 = door.global_basis.z.normalized()
			middle += front * (0.5 if front.dot(_senses.player_floor() - middle) > 0.0 else -0.5)
		spots.append(middle)
	return spots


## Level floor at the upper end of every flight of stairs, from the walkable area.
## A few pieces of it each time, so it costs no hitch.
func _find_stairs() -> void:
	var mesh: NavigationMesh = _navigation.navigation_mesh
	var end: int = mini(_polygons_done + 20, mesh.get_polygon_count())
	if _polygons_done >= end:
		return
	var points: PackedVector3Array = mesh.get_vertices()
	var first: int = _polygons_done
	_polygons_done = end
	for i: int in range(first, end):
		var corners: PackedInt32Array = mesh.get_polygon(i)
		var normal: Vector3 = Vector3.ZERO
		for c: int in range(1, corners.size() - 1):
			normal += (points[corners[c]] - points[corners[0]]).cross(points[corners[c + 1]] - points[corners[0]])
		normal = normal.normalized()
		if normal.y < 0.0:
			normal = -normal
		if normal.y > 0.985 or normal.y < 0.1:
			continue
		var top: Vector3 = points[corners[0]]
		for corner: int in corners:
			if points[corner].y > top.y:
				top = points[corner]
		_find_landing(top, -_flat(normal))


## On along the slope to where the floor is level.
func _find_landing(top: Vector3, uphill: Vector3) -> void:
	for step: int in 12:
		var place: Vector3 = _ground(_navigation.closest(top + uphill * (0.4 + step * 0.25)))
		if place == Vector3.INF or absf(place.y - top.y) > 0.8 or not _is_standable(place):
			continue
		# Real stairs, not one step: the floor behind it is well below.
		var behind: Vector3 = place - uphill * 6.0
		var below: Dictionary = _senses.first_hit(behind + Vector3.UP * 0.5, behind + Vector3.DOWN * 3.0, [])
		if below.is_empty() or place.y - (below["position"] as Vector3).y < 0.8:
			return
		for other: Vector3 in _stairs:
			if other.distance_to(place) < 0.7:
				return
		_stairs.append(place)
		return


## Some of the windows the player could look out of from where they are.
func _windows_near() -> Array[Node3D]:
	var near: Array[Node3D] = []
	var eyes: Vector3 = _senses.player_eyes()
	if _senses.first_hit(eyes, eyes + Vector3.UP * 12.0, []).is_empty():
		# The player is out in the open.
		return near
	for choice: Node3D in _windows:
		if not is_instance_valid(choice):
			continue
		var middle: Vector3 = _pane(choice).get_center()
		if middle.distance_to(eyes) < WINDOW_NEAR and _senses.is_clear_through_glass(eyes, middle):
			near.append(choice)
	near.shuffle()
	return near.slice(0, 5)


## Somewhere on the ground outside, on a line from the player's eyes through the glass.
func _spot_outside(choice: Node3D) -> Vector3:
	var pane: AABB = _pane(choice)
	var eyes: Vector3 = _senses.player_eyes()
	var through: Vector3 = pane.get_center() + pane.size * Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4))
	var to_window: float = Vector2(through.x - eyes.x, through.z - eyes.z).length()
	var nearest: float = maxf(_entity.figure_nearest, to_window + 2.0)
	if nearest >= _entity.figure_farthest:
		return Vector3.INF
	var spot: Vector3 = eyes + _flat(through - eyes) * randf_range(nearest, _entity.figure_farthest)
	var hit: Dictionary = _senses.first_hit(spot, spot + Vector3.DOWN * 12.0, [])
	if hit.is_empty():
		return Vector3.INF
	var ground: Vector3 = hit["position"]
	# On the ground itself, not on the roof of a porch.
	if not _senses.first_hit(ground + Vector3.DOWN * 0.35, ground + Vector3.DOWN * 12.0, []).is_empty():
		return Vector3.INF
	return ground


func _pane(choice: Node3D) -> AABB:
	var glass: VisualInstance3D = choice.get_node("Glass")
	return glass.global_transform * glass.get_aabb()


func _is_behind_grass(place: Vector3) -> bool:
	var eyes: Vector3 = _senses.player_eyes()
	for i: int in 11:
		var point: Vector3 = eyes.lerp(place + Vector3.UP * 1.2, i / 10.0)
		for tile: AABB in _grass:
			if tile.has_point(point):
				return true
	return false


func _distance_to_trees(place: Vector3) -> float:
	var nearest: float = 1000000.0
	for tree: Vector3 in _trees:
		nearest = minf(nearest, Vector2(tree.x - place.x, tree.z - place.z).length_squared())
	return sqrt(nearest)


## A few steps to the side, or also a bit back, where these eyes do not see it.
## Vector3.INF when there is no such place.
func _find_way_out(place: Vector3, eyes: Vector3, is_outside: bool) -> Vector3:
	var chest: Vector3 = place + Vector3.UP * 1.4
	var toward: Vector3 = _flat(eyes - place)
	var side: Vector3 = toward.cross(Vector3.UP)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = _senses.sight_query(_pane_rids)
	query.from = eyes
	for out: float in ([1.0, 2.0, 3.0, 4.5, 6.0] if is_outside else [0.8, 1.2, 1.6, 2.2, 3.0]):
		for turn: float in [1.0, -1.0]:
			for back: float in [0.0, 0.6, 1.2]:
				var spot: Vector3 = chest + side * out * turn - toward * back
				query.to = spot
				if space.intersect_ray(query).is_empty():
					continue
				query.to = spot + Vector3.UP * 0.5
				if space.intersect_ray(query).is_empty():
					continue
				var knee: Vector3 = Vector3.DOWN * 1.05
				if _senses.first_hit(chest, spot, []).is_empty() and _senses.first_hit(chest + knee, spot + knee, []).is_empty() \
						and _ground(spot + Vector3.DOWN * 1.4) != Vector3.INF:
					return spot + Vector3.DOWN * 1.4
	return Vector3.INF
