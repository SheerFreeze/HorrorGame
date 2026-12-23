class_name EntityMover
extends Node
## Walks the entity along paths: rooms, stairs and doors. It stops at a closed
## door for a while, then opens it and goes on.

signal door_reached(door: Door)
signal door_opened(door: Door)
## It stands under (or over) a shut attic hatch that is in its way, and has pulled it down.
signal hatch_reached(hatch: AtticHatch)
signal hatch_opened(hatch: AtticHatch)

## How far ahead on its path it looks for a closed door.
const DOOR_LOOKAHEAD: float = 0.8
## How long it waits for an opened door to swing out of the way.
const DOOR_SWING_TIME: float = 0.5
const REPATH_TIME: float = 0.25

## Seconds a closed door holds it. Set by the entity.
var door_seconds: float = 3.0
var is_at_door: bool = false
## The closed door it is waiting at, or null.
var door_ahead: Door
## The shut attic hatch it is waiting at, or null.
var hatch_ahead: AtticHatch

var _body: Node3D
var _navigation: EntityNavigation
var _path: PackedVector3Array = []
var _next: int = 0
var _destination: Vector3 = Vector3.INF
var _repath_left: float = 0.0
var _stale_left: float = 0.0
var _door_left: float = 0.0
var _swing_left: float = 0.0
var _door_states: Dictionary[Door, bool] = {}


func setup(body: Node3D, navigation: EntityNavigation) -> void:
	_body = body
	_navigation = navigation


func stop() -> void:
	_path = []
	_next = 0
	_destination = Vector3.INF
	door_ahead = null
	hatch_ahead = null
	is_at_door = false


## Where it can walk has changed: it looks for its way again, also to the same place.
## The map takes a change in over some frames, so it keeps looking for a moment.
func look_again() -> void:
	_stale_left = 1.0


func has_arrived() -> bool:
	return _next >= _path.size() and not is_at_door


## Heads for a point. Fine to call every frame with a moving target.
func go_to(point: Vector3) -> void:
	if _destination.distance_squared_to(point) < 0.01 and _stale_left <= 0.0:
		return
	if _repath_left > 0.0 and _next < _path.size():
		return
	_destination = point
	_path = _navigation.path(_body.global_position, point)
	_next = 1
	_repath_left = REPATH_TIME


## Moves one step. Returns the direction walked, or zero when standing still.
func advance(delta: float, speed: float) -> Vector3:
	_repath_left -= delta
	_stale_left -= delta
	_swing_left -= delta
	if _swing_left > 0.0 or _wait_at_door(delta) or _next >= _path.size():
		return Vector3.ZERO
	var start: Vector3 = _body.global_position
	var left: float = speed * delta
	var here: Vector3 = start
	while left > 0.0 and _next < _path.size():
		var gap: float = here.distance_to(_path[_next])
		if gap > left:
			here = here.move_toward(_path[_next], left)
			break
		here = _path[_next]
		left -= gap
		_next += 1
	_body.global_position = here
	return start.direction_to(here)


## Points on the way it is going, every 0.2 m, up to this far ahead.
func points_ahead(distance: float) -> PackedVector3Array:
	var points: PackedVector3Array = []
	var here: Vector3 = _body.global_position
	var next: int = _next
	while next < _path.size() and points.size() * 0.2 < distance:
		if here.distance_to(_path[next]) < 0.2:
			here = _path[next]
			next += 1
		else:
			here = here.move_toward(_path[next], 0.2)
		points.append(here)
	return points


## Doors opened or closed by someone else since the last call.
func doors_moved_by_others() -> Array[Door]:
	var moved: Array[Door] = []
	for door: Door in _navigation.doors:
		if not is_instance_valid(door):
			continue
		if _door_states.get(door, door.is_open) != door.is_open:
			moved.append(door)
		_door_states[door] = door.is_open
	return moved


func _wait_at_door(delta: float) -> bool:
	var ahead: Door = _closed_door_ahead()
	if ahead == null:
		door_ahead = null
		if _wait_at_hatch(delta):
			return true
		is_at_door = false
		return false
	hatch_ahead = null
	if ahead != door_ahead:
		door_ahead = ahead
		_door_left = door_seconds
		is_at_door = true
		door_reached.emit(ahead)
	_door_left -= delta
	if _door_left <= 0.0 and not ahead.locked:
		ahead.interact(_body)
		_door_states[ahead] = ahead.is_open
		_swing_left = DOOR_SWING_TIME
		door_opened.emit(ahead)
	return true


## A shut hatch holds it as long as a door, then it pulls it down and waits for the ladder.
func _wait_at_hatch(delta: float) -> bool:
	var ahead: AtticHatch = _shut_hatch_ahead()
	if ahead == null:
		hatch_ahead = null
		return false
	if ahead != hatch_ahead:
		hatch_ahead = ahead
		_door_left = door_seconds
		is_at_door = true
		hatch_reached.emit(ahead)
	_door_left -= delta
	# A locked hatch is the story's gate: it only pulls that one down for a player who is
	# already above it, which cannot be before they have its key.
	if _door_left <= 0.0 and not ahead.is_moving and (not ahead.is_locked() or _navigation.is_visitor_in_attic()):
		ahead.open()
		hatch_opened.emit(ahead)
	return true


func _shut_hatch_ahead() -> AtticHatch:
	if _next >= _path.size() or _navigation.hatches.is_empty():
		return null
	for point: Vector3 in points_ahead(DOOR_LOOKAHEAD):
		var hatch: AtticHatch = _navigation.hatch_at(point)
		if hatch != null and not (hatch.is_open and not hatch.is_moving):
			return hatch
	return null


func _closed_door_ahead() -> Door:
	if _next >= _path.size():
		return null
	var points: PackedVector3Array = [_body.global_position]
	var left: float = DOOR_LOOKAHEAD
	for i: int in range(_next, _path.size()):
		var last: Vector3 = points[points.size() - 1]
		var gap: float = last.distance_to(_path[i])
		points.append(last.move_toward(_path[i], left))
		left -= gap
		if left <= 0.0:
			break
	for door: Door in _navigation.doors:
		if not is_instance_valid(door) or door.is_open:
			continue
		if door.global_position.distance_squared_to(_body.global_position) > 25.0:
			continue
		for i: int in range(1, points.size()):
			if _crosses(door, points[i - 1], points[i]):
				return door
	return null


static func _crosses(door: Door, from: Vector3, to: Vector3) -> bool:
	var a: Vector3 = door.to_local(from)
	var b: Vector3 = door.to_local(to)
	if a.z * b.z > 0.0 or is_equal_approx(a.z, b.z):
		return false
	var at: Vector3 = a.lerp(b, a.z / (a.z - b.z))
	return at.x > -0.1 and at.x < door.width + 0.1 and at.y > -0.5 and at.y < door.height
