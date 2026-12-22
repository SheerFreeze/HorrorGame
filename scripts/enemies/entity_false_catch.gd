class_name EntityFalseCatch
extends Node
## Now and then a catch is not the end: the screen goes black as for a death, and the
## player wakes up alone somewhere else in the house, in a place they have been before.
## It remembers where they have walked, decides at the moment of a catch whether this one
## is false, and puts them down afterwards. The numbers are on the entity's root.

signal began(place: Vector3)
signal woke(place: Vector3)

## A piece of the story in this group anywhere in the level means: no false catch now.
const NO_GROUP: StringName = &"no_false_catch_here"
## What the game keeps, also after dying: how often the player was caught, when the
## last false catch was, and where they have been.
const CATCHES_KEY: StringName = &"entity_catches"
const LAST_KEY: StringName = &"entity_false_catch_at"
const VISITED_KEY: StringName = &"entity_visited"
## One place is kept for each piece of floor this size, in metres.
const CELL: float = 2.0
const MOST_PLACES: int = 400
const NOTE_EVERY: float = 0.5
## How many places it tries each time, so the look costs little.
const MOST_TRIED: int = 48
## How far it looks round a place for walls and furniture, in metres.
const ROOM_AROUND: float = 0.9
const FACE_FARTHEST: float = 6.0
## Another floor is at least this much higher or lower.
const FLOOR_APART: float = 2.0

## Where the player wakes if this catch is false.
var place: Vector3 = Vector3.INF
## Which way they look there, in radians.
var yaw: float = 0.0

var _entity: Entity
var _player: PlayerController
var _navigation: EntityNavigation
var _visited: Dictionary[Vector3i, Vector3] = {}
var _note_left: float = 0.0
var _quiet_left: float = 0.0


func setup(entity: Entity, player: PlayerController, navigation: EntityNavigation) -> void:
	_entity = entity
	_player = player
	_navigation = navigation
	_visited.clear()
	var kept: Variant = Progress.value_of(VISITED_KEY)
	if kept is PackedVector3Array:
		for point: Vector3 in kept as PackedVector3Array:
			_visited[_cell(point)] = point


func is_quiet() -> bool:
	return _quiet_left > 0.0


func describe() -> String:
	if place != Vector3.INF:
		return "false catch: wakes at %s" % place
	if _quiet_left > 0.0:
		return "after a false catch: quiet for %.0f s more" % _quiet_left
	return ""


func update(delta: float) -> void:
	_quiet_left = maxf(_quiet_left - delta, 0.0)
	_note_left -= delta
	if _note_left <= 0.0:
		_note_left = NOTE_EVERY
		_note()


## How often the player has been caught in this game, by anything.
func catches() -> int:
	var kept: Variant = Progress.value_of(CATCHES_KEY)
	return int(kept) if kept is int or kept is float else 0


func count_catch() -> void:
	Progress.remember_value(CATCHES_KEY, catches() + 1)


## Is the catch that happens now a false one? Finds the place to wake as well: without
## one it is a real catch.
func decide() -> bool:
	place = Vector3.INF
	if not _entity.uses_false_catch or not get_tree().get_nodes_in_group(NO_GROUP).is_empty():
		return false
	if not _entity.false_catch_next:
		if catches() < 1 or seconds_since_last() < _entity.false_catch_least_seconds or randf() >= _entity.false_catch_chance:
			return false
	if not _find_place():
		return false
	_entity.false_catch_next = false
	began.emit(_player.global_position)
	return true


## Puts the player down where they wake: alone, in the dark, the doors round them open.
func wake() -> void:
	if place == Vector3.INF:
		return
	_player.global_position = place + Vector3.UP * 0.05
	_player.velocity = Vector3.ZERO
	_player.set_view(yaw, 0.0)
	_player.let_go()
	var light: Node = _player.flashlight
	if light != null and light.get(&"is_on") == true and light.has_method(&"_set_on"):
		light.call(&"_set_on", false)
		light.emit_signal(&"toggled", false)
	for door: Door in _entity._house._free_doors():
		var gap: Vector3 = door.global_position - place
		if absf(gap.y) < FLOOR_APART and (gap * Vector3(1, 0, 1)).length() <= _entity.false_catch_door_distance and not door.is_open:
			# Away from where the player stands, as if someone had gone out through it.
			var side: float = float(door.swing_direction) if door.swing_direction != 0 else (1.0 if door.to_local(place).z > 0.0 else -1.0)
			door.place(door.open_angle * side, false)
	_entity._mind.sanity = minf(_entity._mind.sanity, _entity.false_catch_sanity)
	_quiet_left = _entity.false_catch_quiet_seconds
	Progress.remember_value(LAST_KEY, _now())
	var at: Vector3 = place
	place = Vector3.INF
	woke.emit(at)


## Forgets where the player has been.
func forget() -> void:
	_visited.clear()
	Progress.remember_value(VISITED_KEY, PackedVector3Array())


func seconds_since_last() -> float:
	var kept: Variant = Progress.value_of(LAST_KEY)
	if not (kept is float or kept is int):
		return INF
	var since: float = _now() - float(kept)
	# A clock that went backwards means another run of the game: long enough ago.
	return since if since >= 0.0 else INF


## Seconds since the game was started, over every start of the level.
func _now() -> float:
	return float(Time.get_ticks_msec()) / 1000.0


## Where the player stands now is somewhere they have been.
func _note() -> void:
	if _player == null or not _player.is_on_floor() or _entity.is_player_outdoors() or _entity.state == Entity.State.CAUGHT:
		return
	var at: Vector3 = _player.global_position
	var cell: Vector3i = _cell(at)
	if _visited.has(cell) or _visited.size() >= MOST_PLACES:
		return
	var on_floor: Vector3 = _navigation.closest(at)
	if on_floor.distance_to(at) > 0.6 or _navigation.is_on_outdoor_map(on_floor):
		return
	_visited[cell] = on_floor
	Progress.remember_value(VISITED_KEY, PackedVector3Array(_visited.values()))


func _cell(point: Vector3) -> Vector3i:
	return Vector3i(floori(point.x / CELL), roundi(point.y / FLOOR_APART), floori(point.z / CELL))


func _find_place() -> bool:
	var from: Vector3 = _navigation.closest(_player.global_position)
	var points: Array[Vector3] = []
	points.assign(_visited.values())
	points.shuffle()
	var best: float = -1.0
	for point: Vector3 in points.slice(0, MOST_TRIED):
		if _navigation.is_on_outdoor_map(point):
			continue
		var way: PackedVector3Array = _navigation.path(from, point)
		if way.is_empty() or way[way.size() - 1].distance_to(point) > 1.0:
			continue
		var metres: float = EntityNavigation.path_length(way)
		if metres < _entity.false_catch_least_metres or _passes_locked_door(way):
			continue
		var look: float = _room_at(point)
		if is_nan(look):
			continue
		# Another floor is better than the next room, and further is better than nearer.
		var score: float = metres + (30.0 if absf(point.y - from.y) > FLOOR_APART else 0.0) + randf() * 10.0
		if score > best:
			best = score
			place = point
			yaw = look
	return best >= 0.0


func _passes_locked_door(way: PackedVector3Array) -> bool:
	for door: Door in _navigation.doors:
		if not is_instance_valid(door) or not door.locked:
			continue
		for i: int in way.size() - 1:
			if EntityMover._crosses(door, way[i], way[i + 1]):
				return true
	return false


## Is there room to stand there? Gives the way to look, into the room, or NAN when it is
## inside or against something.
func _room_at(point: Vector3) -> float:
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = 1
	query.exclude = [_player.get_rid()]
	var chest: Vector3 = point + Vector3.UP * 1.0
	# Something solid right there, or nothing under the feet.
	query.from = point + Vector3.UP * 1.7
	query.to = point + Vector3.UP * 0.3
	if not space.intersect_ray(query).is_empty():
		return NAN
	query.from = point + Vector3.UP * 0.3
	query.to = point + Vector3.DOWN * 0.5
	if space.intersect_ray(query).is_empty():
		return NAN
	var free: int = 0
	var farthest: float = -1.0
	var look: float = 0.0
	for i: int in 8:
		var angle: float = TAU * i / 8.0
		var toward: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, angle)
		query.from = chest
		query.to = chest + toward * FACE_FARTHEST
		var hit: Dictionary = space.intersect_ray(query)
		var reach: float = FACE_FARTHEST if hit.is_empty() else chest.distance_to(hit["position"])
		if reach >= ROOM_AROUND:
			free += 1
		if reach > farthest:
			farthest = reach
			look = angle
	return look if free >= 6 else NAN
