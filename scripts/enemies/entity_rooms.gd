class_name EntityRooms
extends Node
## The rooms that have changed while nobody looked. Every few minutes something crashes in
## a room the player is not in and cannot see into; a few seconds later, still unseen, what
## stands in that room is put differently, all at once. Neat, nothing broken: a picture
## hangs crooked, a drawer stands open, a chair is turned; later every drawer is open and
## the chairs stand in a row against a wall; at the worst everything that can be moved
## stands along the walls and every chair faces the door the player comes in by, and turns
## to them while they are not looking.
##
## A room is a child of the level's node `Rooms`, and what stands in it are that node's
## children. A level without `Rooms` has none of this. The numbers are on the Entity, in
## the group Changed rooms.
##
## What it never does: move a bed, a wardrobe, a lamp or anything not named in Room Chairs
## and Room Movables; move a piece that something stands on; touch what the house leaves
## alone or a locked drawer; put a piece in a doorway, in another piece or through a wall.
## After a change the entity works out again where it can walk, and if any room of the
## house can no longer be reached, the change is taken back.

## Something crashed in that room: the change follows in a few seconds. For a sound.
signal crashed(room: Node3D, place: Vector3)
signal changed(room: Node3D, stage: int)
## The player has come into a room that has changed.
signal entered_changed(room: Node3D, stage: int)
## The player is well inside a changed room: 3 m past where they came in, or at its middle.
signal went_deep(room: Node3D, stage: int)
## A change shut a way off and was taken back.
signal taken_back(room: Node3D)

const KEPT_KEY: StringName = &"entity_changed_rooms"
const ROOMS_NODE: String = "Rooms"
const OPENABLES: StringName = &"openables"
## How long it keeps trying to change a room it has crashed in, if the player came to look.
const GIVE_UP_SECONDS: float = 20.0
const TRY_SECONDS: float = 0.5
## How soon it looks for a room again when none could be changed.
const NO_ROOM_SECONDS: float = 20.0
## Space left between a piece and the wall it is put against.
const WALL_GAP: float = 0.04
## How far apart it tries places along a wall.
const WALL_STEP: float = 0.25
## Free floor a piece against a wall must leave across the room.
const WAY_PAST: float = 1.0
## A wall counts as one flat wall up to this much in and out: a window sits a little back.
const FLAT: float = 0.12
const WORLD: int = 1
const THINGS: int = 2
## How many rooms it works a change out for in one go.
const ROOMS_A_LOOK: int = 2

enum Kind { NONE, CHAIR, MOVABLE, PICTURE }


class Room:
	var node: Node3D
	## From wall to wall and floor to ceiling.
	var box: AABB
	var floor_y: float = 0.0
	## On the floor, in the middle.
	var centre: Vector3
	## The walls round the middle: lowest and highest X and Z.
	var low: Vector2
	var high: Vector2
	## The height the walls are looked for at: above the furniture.
	var look_y: float = 0.0
	## Where each of the four walls really stands, worked out when first needed.
	var profiles: Dictionary[int, PackedFloat32Array] = {}


class Plan:
	## Where each piece goes.
	var moves: Dictionary[Node3D, Transform3D] = {}
	## Drawers and small doors to open.
	var opens: Array[Node3D] = []

	func is_empty() -> bool:
		return moves.is_empty() and opens.is_empty()


## Seconds until the next room changes. The time does not go by during a hunt.
var wait_left: float = 0.0
## How many changes were taken back because they shut a way off.
var times_taken_back: int = 0

var _entity: Entity
var _senses: EntitySenses
var _navigation: EntityNavigation
var _player: PlayerController
var _rooms_node: Node3D
var _rooms: Array[Room] = []
var _openings: Array[CSGBox3D] = []
## How far each room has changed, by its name: 1, 2 or 3.
var _stages: Dictionary = {}
## Which way the pictures of a room hang crooked: 1 or -1.
var _tilts: Dictionary = {}
## Where every changed piece stands now, by its path under Rooms.
var _moved: Dictionary = {}
## The drawers and small doors it opened, by their path under Rooms.
var _opened: Dictionary = {}
## Where a piece stood in the level as it was made.
var _homes: Dictionary[Node3D, Transform3D] = {}
var _visited: Dictionary[Node3D, bool] = {}
## The room it has crashed in and is about to change.
var _target: Room
var _target_stage: int = 0
var _crash_left: float = 0.0
var _give_up_left: float = 0.0
var _try_left: float = 0.0
## Asked for from outside: change a room as soon as one is unseen. -1: not asked.
var _asked_stage: int = -1
var _asked_room: StringName = &""
## The changed room the player is in.
var _inside: Room
var _entry: Vector3
var _is_deep: bool = false
var _turn_left: float = 0.0
## After a change: what to put back if a way turns out shut.
var _undo: Dictionary = {}
var _check_frames: int = -1
var _check_late: float = 0.0
## The working-out of the walkable area that has the change in it.
var _check_build: int = 0
var _anchors: PackedVector3Array = []
## How many of them, from the start, are places in rooms; the rest are beside doors.
var _room_anchors: int = 0
## The rooms still to be looked at for the next change.
var _queue: Array[Room] = []


func _ready() -> void:
	# After everything in the level is ready, and before the entity works out where it can
	# walk: what was changed before a death or a Continue stands changed again.
	_restore.call_deferred()


func setup(entity: Entity, senses: EntitySenses, navigation: EntityNavigation, player: PlayerController) -> void:
	_entity = entity
	_senses = senses
	_navigation = navigation
	_player = player
	wait_left = next_wait()


func next_wait() -> float:
	return randf_range(_entity.room_change_least_seconds, maxf(_entity.room_change_least_seconds, _entity.room_change_most_seconds))


## 0 for a player steady enough that nothing changes, else 1, 2 or 3.
func stage_for(sanity: float) -> int:
	if sanity <= _entity.room_third_sanity:
		return 3
	if sanity <= _entity.room_second_sanity:
		return 2
	if sanity <= _entity.room_first_sanity:
		return 1
	return 0


func stage_of(room: Node3D) -> int:
	return int(_stages.get(String(room.name), 0)) if room != null else 0


## A room is changed as soon as one can be, whatever the time and the player's sanity.
## `stage` 0 takes the stage their sanity gives (at least 1); `room_name` empty takes any.
func ask(stage: int = 0, room_name: StringName = &"") -> void:
	_asked_stage = clampi(stage, 0, 3)
	_asked_room = room_name


func forget() -> void:
	_asked_stage = -1
	_asked_room = &""
	_target = null


## The changed room the player stands in, or null.
func room_of_player() -> Node3D:
	return _inside.node if _inside != null else null


## The walls of a room of the level, for the things that happen in a changed room.
func box_of(room: Node3D) -> AABB:
	for known: Room in _rooms:
		if known.node == room:
			return known.box
	return AABB()


func is_checking() -> bool:
	return not _undo.is_empty()


func describe() -> String:
	if not _entity.uses_changed_rooms:
		return "no changed rooms"
	var text: String = "%d rooms changed" % _stages.size()
	if _target != null:
		text += ", %s about to change" % _target.node.name
	elif _asked_stage >= 0:
		text += ", a room changes as soon as one is unseen"
	else:
		text += ", next in %.0f s" % maxf(wait_left, 0.0)
	if _inside != null:
		text += ", player in %s (stage %d)" % [_inside.node.name, stage_of(_inside.node)]
	return text


## `may_change` is false while something else of the entity is going on.
func update(delta: float, may_change: bool) -> void:
	if not _entity.uses_changed_rooms or not _find_rooms():
		return
	_watch_player(delta)
	if not may_change:
		return
	if _target != null:
		_crash_left -= delta
		if _crash_left > 0.0:
			return
		_give_up_left -= delta
		_try_left -= delta
		if _give_up_left <= 0.0:
			# The player came to look: another time.
			_target = null
			wait_left = NO_ROOM_SECONDS
		elif _try_left <= 0.0:
			_try_left = TRY_SECONDS
			_change_target()
		return
	if is_checking():
		return
	var wanted: int = stage_for(_entity.get_sanity())
	if _asked_stage >= 0:
		wanted = _asked_stage if _asked_stage > 0 else maxi(wanted, 1)
	else:
		wait_left -= delta
		if wait_left > 0.0 or wanted == 0:
			wait_left = maxf(wait_left, 0.0)
			return
	_try_left -= delta
	if _try_left > 0.0:
		return
	_try_left = TRY_SECONDS
	var room: Room = _pick_room(wanted)
	if room == null:
		if _queue.is_empty():
			_try_left = NO_ROOM_SECONDS if _asked_stage < 0 else 2.0
		return
	_target = room
	_target_stage = wanted
	_crash_left = _entity.room_crash_seconds
	_give_up_left = GIVE_UP_SECONDS
	_try_left = 0.0
	_asked_stage = -1
	_asked_room = &""
	wait_left = next_wait()
	crashed.emit(room.node, room.centre + Vector3.UP)


func _physics_process(delta: float) -> void:
	if _undo.is_empty():
		return
	# Looked over a few frames after the new ways are in; if that is never told, anyway.
	_check_late -= delta
	if _navigation.builds_in >= _check_build:
		_check_frames -= 1
	if _check_frames <= 0 or _check_late <= 0.0:
		_check_ways()


# --- The level's rooms ---


func _find_rooms() -> bool:
	if is_instance_valid(_rooms_node) and _rooms_node.is_inside_tree():
		return not _rooms.is_empty()
	_rooms.clear()
	_queue.clear()
	_inside = null
	_target = null
	_rooms_node = Progress.level_of(self).get_node_or_null(ROOMS_NODE) as Node3D
	if _rooms_node == null:
		return false
	_openings.clear()
	for node: Node in Progress.level_of(self).find_children("Opening_*", "CSGBox3D", true, false):
		# What leads outside is a window, or has a door that is kept clear anyway.
		if not String(node.name).ends_with("_to_Outside"):
			_openings.append(node as CSGBox3D)
	for child: Node in _rooms_node.get_children():
		var node: Node3D = child as Node3D
		if node == null or _pieces(node).is_empty():
			continue
		_rooms.append(_measure(node))
	return not _rooms.is_empty()


func _pieces(room: Node3D) -> Array[Node3D]:
	var pieces: Array[Node3D] = []
	for child: Node in room.get_children():
		if child is Node3D:
			pieces.append(child as Node3D)
	return pieces


func _measure(node: Node3D) -> Room:
	var room := Room.new()
	room.node = node
	var around: AABB
	var first: bool = true
	var floor_y: float = INF
	for piece: Node3D in _pieces(node):
		var bounds: AABB = _bounds(piece)
		around = bounds if first else around.merge(bounds)
		first = false
		# Furniture has its origin on the floor.
		if piece.scene_file_path.contains("/props/furniture/"):
			floor_y = minf(floor_y, piece.global_position.y)
	if floor_y == INF:
		floor_y = around.position.y
	room.floor_y = floor_y
	room.centre = Vector3(around.get_center().x, floor_y, around.get_center().z)
	# From above whatever stands in the middle.
	var up: Dictionary = _ray(room.centre + Vector3.UP * 1.9, room.centre + Vector3.UP * 6.0, [])
	var ceiling: float = (up["position"] as Vector3).y if not up.is_empty() else floor_y + 3.0
	var from: Vector3 = room.centre + Vector3.UP * clampf(ceiling - floor_y - 0.3, 1.9, 2.6)
	room.look_y = from.y
	# The walls, looked for above the furniture and no further than a little past what
	# stands in the room: a hall is open to other rooms.
	var reach: float = 1.5
	room.low = Vector2(around.position.x - reach, around.position.z - reach)
	room.high = Vector2(around.end.x + reach, around.end.z + reach)
	var hit: Dictionary = _ray(from, Vector3(room.low.x, from.y, from.z), [])
	if not hit.is_empty():
		room.low.x = (hit["position"] as Vector3).x
	hit = _ray(from, Vector3(room.high.x, from.y, from.z), [])
	if not hit.is_empty():
		room.high.x = (hit["position"] as Vector3).x
	hit = _ray(from, Vector3(from.x, from.y, room.low.y), [])
	if not hit.is_empty():
		room.low.y = (hit["position"] as Vector3).z
	hit = _ray(from, Vector3(from.x, from.y, room.high.y), [])
	if not hit.is_empty():
		room.high.y = (hit["position"] as Vector3).z
	var low := Vector3(minf(room.low.x, around.position.x), floor_y - 0.1, minf(room.low.y, around.position.z))
	var high := Vector3(maxf(room.high.x, around.end.x), ceiling, maxf(room.high.y, around.end.z))
	room.box = AABB(low, high - low)
	return room


func _room_at(point: Vector3) -> Room:
	var found: Room = null
	for room: Room in _rooms:
		if room.box.has_point(point) and (found == null or room.box.get_volume() < found.box.get_volume()):
			found = room
	return found


func _is_left_alone(piece: Node) -> bool:
	return piece.is_in_group(EntityHouse.LEFT_ALONE_GROUP) or _entity.house_leaves_alone.has(String(piece.name))


func _kind(piece: Node3D) -> Kind:
	var scene: String = piece.scene_file_path.get_file().get_basename()
	if scene == "":
		return Kind.NONE
	if _entity.room_pictures.has(scene):
		return Kind.PICTURE
	if _entity.room_chairs.has(scene):
		return Kind.CHAIR
	if _entity.room_movables.has(scene):
		return Kind.MOVABLE
	return Kind.NONE


func _of_kind(room: Room, kind: Kind) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for piece: Node3D in _pieces(room.node):
		if _kind(piece) == kind and not _is_left_alone(piece):
			found.append(piece)
	return found


## The drawers and small doors of a room that it may open.
func _openables(room: Room) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for node: Node in get_tree().get_nodes_in_group(OPENABLES):
		if not (node is Drawer or node is CabinetDoor) or not room.node.is_ancestor_of(node):
			continue
		if node.get(&"is_open") == true or node.call(&"is_locked") == true:
			continue
		var piece: Node = node
		while piece.get_parent() != room.node:
			piece = piece.get_parent()
		if not _is_left_alone(piece) and not _is_left_alone(node):
			found.append(node as Node3D)
	return found


# --- Shapes ---


## The box round a piece, in the level.
func _bounds(piece: Node3D) -> AABB:
	return _box_in(piece, Transform3D.IDENTITY)


## The box round a piece as seen from itself.
func _local_bounds(piece: Node3D) -> AABB:
	return _box_in(piece, piece.global_transform.affine_inverse())


func _box_in(piece: Node3D, frame: Transform3D) -> AABB:
	var box: AABB
	var first: bool = true
	var meshes: Array[Node] = piece.find_children("*", "MeshInstance3D", true, false)
	if piece is MeshInstance3D:
		meshes.append(piece)
	for node: Node in meshes:
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh.mesh == null:
			continue
		var part: AABB = (frame * mesh.global_transform) * mesh.mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	if first:
		return AABB(frame * piece.global_position - Vector3.ONE * 0.05, Vector3.ONE * 0.1)
	return box


func _rids(piece: Node3D) -> Array[RID]:
	var rids: Array[RID] = []
	if piece is CollisionObject3D:
		rids.append((piece as CollisionObject3D).get_rid())
	for node: Node in piece.find_children("*", "CollisionObject3D", true, false):
		rids.append((node as CollisionObject3D).get_rid())
	return rids


func _ray(from: Vector3, to: Vector3, skipped: Array[RID]) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, WORLD)
	query.exclude = skipped
	return _entity.get_world_3d().direct_space_state.intersect_ray(query)


## Could the player see this point by turning to it? What is in `skipped` is looked through,
## and so are lamps and windows.
func _is_in_sight(point: Vector3, skipped: Array[RID]) -> bool:
	var through: Array[RID] = skipped.duplicate()
	through.append(_player.get_rid())
	var eyes: Vector3 = _senses.player_eyes()
	for _try: int in 6:
		var hit: Dictionary = _ray(eyes, point, through)
		if hit.is_empty():
			return true
		var collider: Node = hit["collider"] as Node
		if not collider is LightFixture and not EntitySenses.is_window(collider):
			return false
		through.append(hit["rid"] as RID)
	return true


## The middle and the corners of a box, a little inside it.
func _corners(box: AABB) -> PackedVector3Array:
	var inner: AABB = box.grow(-minf(0.03, minf(box.size.x, minf(box.size.y, box.size.z)) * 0.25))
	var points: PackedVector3Array = [inner.get_center()]
	for index: int in 8:
		points.append(inner.get_endpoint(index))
	return points


func _is_box_in_sight(box: AABB, skipped: Array[RID]) -> bool:
	for point: Vector3 in _corners(box):
		if _is_in_sight(point, skipped):
			return true
	return false


func _is_player_near(room: Room) -> bool:
	return room.box.grow(_entity.room_keep_away).has_point(_player.global_position + Vector3.UP * 0.5)


## Nothing of the plan, where it stands now or where it will stand, could be seen.
func _is_unseen(room: Room, plan: Plan) -> bool:
	if _is_player_near(room):
		return false
	var skipped: Array[RID] = []
	for piece: Node3D in plan.moves:
		skipped.append_array(_rids(piece))
	for piece: Node3D in plan.moves:
		if _is_box_in_sight(_bounds(piece), skipped):
			return false
		var there: Transform3D = plan.moves[piece]
		if _is_box_in_sight(there * _local_bounds(piece), skipped):
			return false
	for openable: Node3D in plan.opens:
		var piece: Node3D = openable
		while piece.get_parent() != room.node:
			piece = piece.get_parent() as Node3D
		# Out in front of the piece it is part of, where it will stand open.
		if _is_box_in_sight(_bounds(openable).grow(0.4), _rids(piece)):
			return false
	return true


## Something stands on it, or lies in it: it stays where it is.
func _carries_something(room: Room, piece: Node3D) -> bool:
	var bounds: AABB = _bounds(piece)
	var over: AABB = bounds.grow(0.05)
	for other_room: Room in _rooms:
		for other: Node3D in _pieces(other_room.node):
			if other == piece or _kind(other) == Kind.PICTURE:
				continue
			var at: Vector3 = other.global_position
			if at.x > over.position.x and at.x < over.end.x and at.z > over.position.z and at.z < over.end.z \
					and at.y > room.floor_y + 0.15 and at.y < bounds.end.y + 0.6:
				return true
	# What the story has put there is not under Rooms: anything solid or to be taken.
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(bounds.size.x - 0.1, 0.05), 0.5, maxf(bounds.size.z - 0.1, 0.05))
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, Vector3(bounds.get_center().x, bounds.end.y + 0.27, bounds.get_center().z))
	query.collision_mask = WORLD | THINGS
	query.exclude = _rids(piece)
	if not _entity.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		return true
	query.collision_mask = THINGS
	query.collide_with_areas = true
	query.collide_with_bodies = false
	# Inside it as well: a thing in a basket rides nowhere.
	shape.size = Vector3(maxf(bounds.size.x - 0.1, 0.05), bounds.size.y + 0.5, maxf(bounds.size.z - 0.1, 0.05))
	query.transform = Transform3D(Basis.IDENTITY, bounds.get_center() + Vector3.UP * 0.25)
	return not _entity.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Is there room for the piece there: nothing solid in its box but what is in `skipped`,
## and none of the boxes in `taken`.
func _is_free(piece: Node3D, there: Transform3D, skipped: Array[RID], taken: Array[AABB]) -> bool:
	var local: AABB = _local_bounds(piece)
	var box: AABB = there * local
	for other: AABB in taken:
		if box.grow(-0.02).intersects(other):
			return false
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(local.size.x - 0.06, 0.05), maxf(local.size.y - 0.14, 0.05), maxf(local.size.z - 0.06, 0.05))
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = there * Transform3D(Basis.IDENTITY, local.get_center() + Vector3.UP * 0.05)
	query.collision_mask = WORLD | THINGS
	query.exclude = skipped
	return _entity.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## The piece turned on the spot to face a point, round the middle of its own box.
func _turned_to(piece: Node3D, from: Transform3D, point: Vector3) -> Transform3D:
	var local: AABB = _local_bounds(piece)
	var middle: Vector3 = from * local.get_center()
	var way: Vector3 = (point - middle) * Vector3(1, 0, 1)
	if way.length() < 0.05:
		return from
	return _standing(piece, middle, atan2(way.x, way.z), from.origin.y)


## Standing with the middle of its box over a point of the floor, its front turned `yaw`.
func _standing(piece: Node3D, middle: Vector3, yaw: float, floor_y: float) -> Transform3D:
	var local: AABB = _local_bounds(piece)
	var basis: Basis = Basis(Vector3.UP, yaw) * Basis.from_scale(piece.global_basis.get_scale())
	var offset: Vector3 = basis * (local.get_center() * Vector3(1, 0, 1))
	return Transform3D(basis, Vector3(middle.x - offset.x, floor_y, middle.z - offset.z))


# --- Places along the walls ---


## The four walls: the way into the room from each, and the line they are looked for along.
func _wall(room: Room, index: int) -> Dictionary:
	match index:
		0:
			return {"inward": Vector3.RIGHT, "edge": room.low.x, "far": room.high.x, "from": room.low.y, "to": room.high.y}
		1:
			return {"inward": Vector3.LEFT, "edge": room.high.x, "far": room.low.x, "from": room.low.y, "to": room.high.y}
		2:
			return {"inward": Vector3.BACK, "edge": room.low.y, "far": room.high.y, "from": room.low.x, "to": room.high.x}
	return {"inward": Vector3.FORWARD, "edge": room.high.y, "far": room.low.y, "from": room.low.x, "to": room.high.x}


## Where one wall really stands, every WALL_STEP along it: looked for from the middle of
## the room outward, above the furniture. NAN where there is none within the room.
func _profile(room: Room, index: int) -> PackedFloat32Array:
	if room.profiles.has(index):
		return room.profiles[index]
	var wall: Dictionary = _wall(room, index)
	var inward: Vector3 = wall["inward"]
	var axis: Vector3 = inward.abs()
	var along: Vector3 = Vector3.BACK if axis.x > 0.5 else Vector3.RIGHT
	var middle: float = room.centre.dot(axis)
	var profile: PackedFloat32Array = []
	var at: float = float(wall["from"])
	while at <= float(wall["to"]):
		var from: Vector3 = along * at + axis * middle + Vector3.UP * room.look_y
		var to: Vector3 = along * at + axis * (float(wall["edge"]) - inward.dot(axis) * 0.3) + Vector3.UP * room.look_y
		var hit: Dictionary = _ray(from, to, [])
		profile.append((hit["position"] as Vector3).dot(axis) if not hit.is_empty() else NAN)
		at += WALL_STEP
	room.profiles[index] = profile
	return profile


## The wall behind a stretch of it, if it is one flat wall all along that stretch.
func _wall_behind(room: Room, index: int, from: float, to: float) -> float:
	var profile: PackedFloat32Array = _profile(room, index)
	var start: float = float(_wall(room, index)["from"])
	var first: int = floori((from - start) / WALL_STEP)
	var last: int = ceili((to - start) / WALL_STEP)
	if first < 0 or last >= profile.size():
		return NAN
	var found: float = profile[first]
	# The nearest of it counts: a piece stands clear of what sticks out furthest.
	var inward: Vector3 = _wall(room, index)["inward"]
	var sign: float = inward.x + inward.z
	for sample: int in range(first, last + 1):
		if not is_nan(profile[sample]) and (profile[sample] - found) * sign > 0.0:
			found = profile[sample]
	for sample: int in range(first, last + 1):
		if is_nan(profile[sample]) or absf(profile[sample] - found) > FLAT:
			return NAN
	return found


## The part of a wall that sticks out furthest among all of it that is level with `behind`.
func _row_line(room: Room, index: int, behind: float) -> float:
	var inward: Vector3 = _wall(room, index)["inward"]
	var sign: float = inward.x + inward.z
	var line: float = behind
	for sample: float in _profile(room, index):
		if not is_nan(sample) and absf(sample - behind) <= FLAT and (sample - line) * sign > 0.0:
			line = sample
	return line


## Puts the pieces side by side against one wall, fronts to the room, as many as fit. They
## are written into `plan` and `taken`. With `turning` each chair gets a space it can turn
## round in.
func _line_up(room: Room, wall_index: int, pieces: Array[Node3D], skipped: Array[RID], taken: Array[AABB], plan: Plan, turning: bool = false) -> void:
	var wall: Dictionary = _wall(room, wall_index)
	var inward: Vector3 = wall["inward"]
	var axis: Vector3 = inward.abs()
	var along: Vector3 = Vector3.BACK if axis.x > 0.5 else Vector3.RIGHT
	var cursor: float = float(wall["from"]) + 0.2
	var end: float = float(wall["to"]) - 0.2
	var yaw: float = atan2(inward.x, inward.z)
	# A row stands along one flat stretch of wall: the first piece says which.
	var row_wall: float = NAN
	for piece: Node3D in pieces:
		if plan.moves.has(piece):
			continue
		var local: AABB = _local_bounds(piece)
		var size: Vector3 = local.size * piece.global_basis.get_scale()
		var turns: bool = turning and _kind(piece) == Kind.CHAIR
		if turns:
			var across: float = Vector2(size.x, size.z).length()
			size = Vector3(across, size.y, across)
		var at: float = cursor + size.x * 0.5
		while at + size.x * 0.5 <= end:
			var behind: float = _wall_behind(room, wall_index, at - size.x * 0.5, at + size.x * 0.5)
			if not turning and not is_nan(behind):
				# A row is straight: all of it stands off what sticks out furthest.
				behind = _row_line(room, wall_index, behind)
			# A wall there, and floor enough left to walk past the piece.
			if is_nan(behind) or absf(float(wall["far"]) - behind) < size.z + WAY_PAST \
					or (not turning and not is_nan(row_wall) and absf(behind - row_wall) > FLAT):
				at += WALL_STEP
				continue
			var middle: Vector3 = along * at + axis * behind + inward * (size.z * 0.5 + WALL_GAP)
			middle.y = room.floor_y
			var there: Transform3D = _standing(piece, middle, yaw, room.floor_y)
			var space := AABB(Vector3(middle.x - size.x * 0.5, room.floor_y, middle.z - size.z * 0.5), size) if turns else there * local
			if _is_good_place(room, piece, there, middle, inward, size, skipped, taken, space):
				plan.moves[piece] = there
				taken.append(space)
				row_wall = behind
				cursor = at + size.x * 0.5 + _entity.room_chair_gap
				break
			at += WALL_STEP


## Places for as many of the pieces as fit along these walls. A piece that finds none
## stays where it stands; if something has been put there, it goes back to where it stood
## when the level was made.
func _arrange(room: Room, pieces: Array[Node3D], walls: Array[int], turning: bool, kept_clear: Array[AABB]) -> Plan:
	var skipped: Array[RID] = []
	for piece: Node3D in pieces:
		skipped.append_array(_rids(piece))
	var taken: Array[AABB] = kept_clear.duplicate()
	var tried := Plan.new()
	for wall: int in walls:
		_line_up(room, wall, pieces, skipped, taken, tried, turning)
	# The ones without a place.
	var left: Array[Node3D] = []
	for piece: Node3D in pieces:
		if not tried.moves.has(piece):
			left.append(piece)
	for piece: Node3D in left:
		var stays: AABB = _bounds(piece)
		var in_the_way: bool = false
		for other: AABB in taken:
			in_the_way = in_the_way or stays.grow(-0.02).intersects(other)
		if not in_the_way or not _homes.has(piece):
			continue
		var around: Array[AABB] = taken.duplicate()
		for other: Node3D in left:
			if other != piece:
				around.append(tried.moves[other] * _local_bounds(other) if tried.moves.has(other) else _bounds(other))
		if _is_free(piece, _homes[piece], skipped, around):
			tried.moves[piece] = _homes[piece]
	_settle(tried, pieces)
	return tried


func _is_good_place(room: Room, piece: Node3D, there: Transform3D, middle: Vector3, inward: Vector3, size: Vector3, skipped: Array[RID], taken: Array[AABB], space: AABB) -> bool:
	var radius: float = maxf(size.x, size.z) * 0.5
	for other: AABB in taken:
		if space.grow(-0.02).intersects(other):
			return false
	# Clear of every door, where it hangs and where it swings.
	for door: Door in _navigation.doors:
		if not is_instance_valid(door) or absf(door.global_position.y - room.floor_y) > 1.5:
			continue
		var hinge: Vector3 = door.global_position
		var leaf: Vector3 = hinge + door.global_basis.x.normalized() * door.width * 0.5
		if _flat(middle - hinge) < door.width + radius + 0.25 or _flat(middle - leaf) < _entity.room_door_clearance + radius:
			return false
	# And of every opening without a door.
	for opening: CSGBox3D in _openings:
		if not is_instance_valid(opening):
			continue
		var gap: Vector3 = opening.global_position
		if absf(gap.y - opening.size.y * 0.5 - room.floor_y) > 1.5:
			continue
		# How far from the gap in the wall, which may be many metres wide.
		var from_gap: Vector3 = opening.global_transform.affine_inverse() * middle
		var beside: Vector2 = Vector2(maxf(absf(from_gap.x) - opening.size.x * 0.5, 0.0), maxf(absf(from_gap.z) - opening.size.z * 0.5, 0.0))
		if beside.length() < radius + _entity.room_door_clearance * 0.5:
			return false
	# A wall behind it down here too, and not a door.
	var low: Vector3 = middle + Vector3.UP * 0.45
	var behind: Dictionary = _ray(low, low - inward * (size.z * 0.5 + 0.45), skipped)
	if behind.is_empty() or _door_of(behind["collider"] as Node) != null:
		return false
	# A floor under it, the room's own.
	var under: Dictionary = _ray(middle + Vector3.UP * 0.4, middle + Vector3.DOWN * 0.4, skipped)
	if under.is_empty() or absf((under["position"] as Vector3).y - room.floor_y) > 0.08:
		return false
	return _is_free(piece, there, skipped, [])



func _door_of(node: Node) -> Door:
	while node != null:
		if node is Door:
			return node as Door
		node = node.get_parent()
	return null


func _flat(way: Vector3) -> float:
	return Vector2(way.x, way.z).length()


# --- What changes ---


## Looks at a few rooms each time it is called, so that no frame is long. Null with
## `_queue` empty means every room has been looked at and none will do.
func _pick_room(wanted: int) -> Room:
	if _queue.is_empty():
		_queue = _rooms.duplicate()
		_queue.shuffle()
		# A room the player has been in first: they know how it looked.
		_queue.sort_custom(func(a: Room, b: Room) -> bool: return _visited.has(a.node) and not _visited.has(b.node))
	var planned: int = 0
	while not _queue.is_empty() and planned < ROOMS_A_LOOK:
		var room: Room = _queue.pop_front()
		if not is_instance_valid(room.node) or (_asked_room != &"" and room.node.name != _asked_room):
			continue
		if stage_of(room.node) >= wanted or _is_left_alone(room.node) or _is_player_near(room):
			continue
		planned += 1
		var plan: Plan = _plan(room, wanted)
		if not plan.is_empty() and _is_unseen(room, plan):
			_queue.clear()
			return room
	return null


func _plan(room: Room, stage: int) -> Plan:
	var plan := Plan.new()
	match stage:
		1:
			_plan_one_thing(room, plan)
		2:
			_plan_pictures(room, plan)
			plan.opens = _openables(room)
			_plan_row(room, plan)
		3:
			_plan_pictures(room, plan)
			plan.opens = _openables(room)
			_plan_walls(room, plan)
	_drop_blocked_opens(room, plan)
	# What already stands as planned is no change.
	for piece: Node3D in plan.moves.keys():
		if piece.global_transform.is_equal_approx(plan.moves[piece]):
			plan.moves.erase(piece)
	return plan


## One thing: a picture crooked, a drawer open or a chair turned round.
func _plan_one_thing(room: Room, plan: Plan) -> void:
	var kinds: Array[int] = [0, 1, 2]
	kinds.shuffle()
	for kind: int in kinds:
		match kind:
			0:
				var pictures: Array[Node3D] = _of_kind(room, Kind.PICTURE)
				pictures.shuffle()
				for picture: Node3D in pictures:
					if not _homes.has(picture):
						plan.moves[picture] = _crooked(room, picture)
						return
			1:
				var openables: Array[Node3D] = _openables(room)
				if not openables.is_empty():
					plan.opens.append(openables.pick_random() as Node3D)
					return
			2:
				var chairs: Array[Node3D] = _of_kind(room, Kind.CHAIR)
				chairs.shuffle()
				for chair: Node3D in chairs:
					if _homes.has(chair) or not _stands_on_floor(room, chair) or _carries_something(room, chair):
						continue
					var now: Transform3D = chair.global_transform
					var middle: Vector3 = now * _local_bounds(chair).get_center()
					var there: Transform3D = _turned_to(chair, now, middle - now.basis.z * Vector3(1, 0, 1))
					if _is_free(chair, there, _rids(chair), []):
						plan.moves[chair] = there
						return


func _crooked(room: Room, picture: Node3D) -> Transform3D:
	var key: String = String(room.node.name)
	if not _tilts.has(key):
		_tilts[key] = 1 if randf() < 0.5 else -1
	var home: Transform3D = _homes.get(picture, picture.global_transform)
	var tilt: float = deg_to_rad(_entity.room_picture_tilt) * float(_tilts[key])
	return Transform3D(home.basis * Basis(Vector3.BACK, tilt), home.origin)


## Every picture crooked, all the same way.
func _plan_pictures(room: Room, plan: Plan) -> void:
	for picture: Node3D in _of_kind(room, Kind.PICTURE):
		plan.moves[picture] = _crooked(room, picture)


func _free_to_move(room: Room, kinds: Array[Kind]) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for kind: Kind in kinds:
		for piece: Node3D in _of_kind(room, kind):
			if _stands_on_floor(room, piece) and not _has_openables(piece) and not _carries_something(room, piece):
				found.append(piece)
	return found


## A piece with a drawer, a lid or a small door of its own is not moved: where that opens
## is worked out for where the piece stands.
func _has_openables(piece: Node3D) -> bool:
	for node: Node in get_tree().get_nodes_in_group(OPENABLES):
		if piece.is_ancestor_of(node):
			return true
	return false


## A piece stacked on another stays where it is.
func _stands_on_floor(room: Room, piece: Node3D) -> bool:
	return absf(piece.global_position.y - room.floor_y) < 0.05


## A piece that found no place stays where it is, and nothing may be put into it: such
## moves are dropped, until all that is left fits together.
func _settle(plan: Plan, pieces: Array[Node3D]) -> void:
	var dropped: bool = true
	while dropped:
		dropped = false
		for piece: Node3D in pieces:
			if plan.moves.has(piece):
				continue
			var stays: AABB = _bounds(piece).grow(-0.02)
			for other: Node3D in pieces:
				if plan.moves.has(other) and stays.intersects((plan.moves[other] as Transform3D) * _local_bounds(other)):
					plan.moves.erase(other)
					dropped = true


## The space the drawers and small doors that are about to open will stand in.
func _swing_room(plan: Plan) -> Array[AABB]:
	var boxes: Array[AABB] = []
	for openable: Node3D in plan.opens:
		boxes.append(_open_box(openable).merge(_bounds(openable)).grow(0.05))
	return boxes


## The box round a drawer or small door once it stands open.
func _open_box(openable: Node3D) -> AABB:
	var local: AABB = _local_bounds(openable)
	var parent: Node3D = openable.get_parent() as Node3D
	var frame: Transform3D = parent.global_transform if parent != null else Transform3D.IDENTITY
	var open: Transform3D = openable.transform
	if openable is Drawer:
		open.origin += openable.transform.basis.z.normalized() * (openable as Drawer).pull_out
	elif openable is CabinetDoor:
		open.basis = Basis(Vector3.UP, -deg_to_rad((openable as CabinetDoor).open_angle)) * open.basis
	return (frame * open) * local


## Drawers and small doors that would open into something that stays where it is are
## left shut.
func _drop_blocked_opens(room: Room, plan: Plan) -> void:
	var moving: Array[RID] = []
	for piece: Node3D in plan.moves:
		moving.append_array(_rids(piece))
	for openable: Node3D in plan.opens.duplicate():
		var piece: Node3D = openable
		while piece.get_parent() != room.node:
			piece = piece.get_parent() as Node3D
		var box: AABB = _open_box(openable)
		var shape := BoxShape3D.new()
		shape.size = (box.size - Vector3.ONE * 0.04).max(Vector3.ONE * 0.02)
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.transform = Transform3D(Basis.IDENTITY, box.get_center())
		query.collision_mask = WORLD | THINGS
		query.exclude = moving + _rids(piece)
		if not _entity.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			plan.opens.erase(openable)


## The chairs in a row against the wall that takes the most of them.
func _plan_row(room: Room, plan: Plan) -> void:
	var chairs: Array[Node3D] = _free_to_move(room, [Kind.CHAIR])
	if chairs.is_empty():
		return
	var best: Plan = null
	var walls: Array[int] = [0, 1, 2, 3]
	walls.shuffle()
	for wall: int in walls:
		var tried: Plan = _arrange(room, chairs, [wall], false, _swing_room(plan))
		if best == null or tried.moves.size() > best.moves.size():
			best = tried
	# One chair alone against a wall is stage one's business: a row is two or more.
	if best != null and best.moves.size() >= mini(2, chairs.size()):
		plan.moves.merge(best.moves, true)


## Everything that can be moved along the walls, the middle bare, the chairs facing the way
## the player comes in.
func _plan_walls(room: Room, plan: Plan) -> void:
	var pieces: Array[Node3D] = _free_to_move(room, [Kind.CHAIR, Kind.MOVABLE])
	if pieces.is_empty():
		return
	var walls: Array[int] = [0, 1, 2, 3]
	walls.shuffle()
	var moves: Plan = _arrange(room, pieces, walls, true, _swing_room(plan))
	# Each chair stands in a space it can turn round in: they face the way in.
	var skipped: Array[RID] = []
	for piece: Node3D in moves.moves:
		skipped.append_array(_rids(piece))
	var door: Vector3 = _way_in(room)
	for piece: Node3D in pieces:
		if not moves.moves.has(piece) or _kind(piece) != Kind.CHAIR:
			continue
		var facing: Transform3D = _turned_to(piece, moves.moves[piece], door)
		if _is_free(piece, facing, skipped, []):
			moves.moves[piece] = facing
	plan.moves.merge(moves.moves, true)



## Where the player's way to the middle of the room comes into it.
func _way_in(room: Room) -> Vector3:
	var points: PackedVector3Array = _navigation.path(_navigation.closest(_player.global_position), _navigation.closest(room.centre))
	var inner: AABB = room.box.grow(-0.1)
	for index: int in points.size():
		if inner.has_point(points[index] + Vector3.UP * 0.3):
			if index == 0:
				return points[0]
			# Where that step crosses the wall.
			var from: Vector3 = points[index - 1]
			var cut: Vector3 = from
			for step: int in 21:
				cut = from.lerp(points[index], step / 20.0)
				if inner.has_point(cut + Vector3.UP * 0.3):
					break
			return cut
	return room.centre


func _change_target() -> void:
	var room: Room = _target
	if not is_instance_valid(room.node) or _navigation.is_working():
		return
	var plan: Plan = _plan(room, _target_stage)
	if plan.is_empty():
		_target = null
		return
	if not _is_unseen(room, plan):
		return
	_target = null
	_apply(room, _target_stage, plan)


func _apply(room: Room, stage: int, plan: Plan) -> void:
	_anchors = _reachable_anchors()
	_undo = {"room": room, "stage": stage_of(room.node), "moves": {}, "opens": plan.opens.duplicate()}
	for piece: Node3D in plan.moves:
		(_undo["moves"] as Dictionary)[piece] = piece.global_transform
		if not _homes.has(piece):
			_homes[piece] = piece.global_transform
		piece.global_transform = plan.moves[piece]
		_moved[String(_rooms_node.get_path_to(piece))] = plan.moves[piece]
	for openable: Node3D in plan.opens:
		openable.call(&"open", 0.0)
		_opened[String(_rooms_node.get_path_to(openable))] = true
	_stages[String(room.node.name)] = stage
	_keep()
	changed.emit(room.node, stage)
	# Where it can walk is worked out again, in the background, and then looked over.
	_navigation.rebuild()
	_check_build = _navigation.builds_asked()
	_check_frames = 8
	_check_late = 30.0


## The places that can be walked to now: one in every room and the two sides of every
## door that is not locked.
func _reachable_anchors() -> PackedVector3Array:
	var anchors: PackedVector3Array = []
	var from: Vector3 = _navigation.closest(_player.global_position)
	var spots: PackedVector3Array = []
	for room: Room in _rooms:
		var spot: Vector3 = _navigation.closest(room.centre + Vector3.UP * 0.1)
		if _flat(spot - room.centre) < 3.0 and absf(spot.y - room.floor_y) < 0.6:
			spots.append(spot)
	var in_rooms: int = spots.size()
	_room_anchors = 0
	for door: Door in _navigation.doors:
		if not is_instance_valid(door) or door.locked:
			continue
		var leaf: Vector3 = door.global_position + door.global_basis.x.normalized() * door.width * 0.5
		for side: float in [-0.8, 0.8]:
			var spot: Vector3 = _navigation.closest(leaf + door.global_basis.z.normalized() * side)
			if spot.distance_to(leaf) < 1.6:
				spots.append(spot)
	for index: int in spots.size():
		if _reaches(from, spots[index]):
			anchors.append(spots[index])
			if index < in_rooms:
				_room_anchors += 1
	return anchors


func _reaches(from: Vector3, to: Vector3) -> bool:
	var points: PackedVector3Array = _navigation.path(from, to)
	return not points.is_empty() and points[points.size() - 1].distance_to(to) < 0.6


## After a change: every room that could be walked to still can. If not, it is taken back.
func _check_ways() -> void:
	if _undo.is_empty():
		return
	var from: Vector3 = _navigation.closest(_player.global_position)
	var shut: bool = false
	for index: int in _anchors.size():
		var anchor: Vector3 = _anchors[index]
		# In a room the spot itself may now be under a piece: somewhere within a step of
		# it will do. Beside a door nothing may stand at all.
		var spot: Vector3 = _navigation.closest(anchor)
		if spot.distance_to(anchor) > (1.5 if index < _room_anchors else 0.4) or not _reaches(from, spot):
			shut = true
			break
	var undo: Dictionary = _undo
	_undo = {}
	if not shut:
		return
	var room: Room = undo["room"] as Room
	if not is_instance_valid(room.node):
		return
	var moves: Dictionary = undo["moves"]
	for piece: Node3D in moves:
		if is_instance_valid(piece):
			piece.global_transform = moves[piece]
			_moved[String(_rooms_node.get_path_to(piece))] = moves[piece]
	for openable: Node3D in undo["opens"]:
		if is_instance_valid(openable):
			openable.call(&"close", 0.0)
			_opened.erase(String(_rooms_node.get_path_to(openable)))
	if int(undo["stage"]) > 0:
		_stages[String(room.node.name)] = int(undo["stage"])
	else:
		_stages.erase(String(room.node.name))
	times_taken_back += 1
	_keep()
	_navigation.rebuild()
	taken_back.emit(room.node)


# --- The player in a changed room ---


func _watch_player(delta: float) -> void:
	var at: Vector3 = _player.global_position + Vector3.UP * 0.5
	var room: Room = _room_at(at)
	if room != null:
		_visited[room.node] = true
	if room != null and stage_of(room.node) == 0:
		room = null
	if room != _inside:
		_inside = room
		_is_deep = false
		_entry = _player.global_position
		_turn_left = _entity.room_chair_turn_seconds
		if room != null:
			entered_changed.emit(room.node, stage_of(room.node))
	if _inside == null:
		return
	if not _is_deep:
		var far: float = minf(_entity.room_deep_distance, _flat(_inside.centre - _entry))
		if _flat(_player.global_position - _entry) >= far:
			_is_deep = true
			went_deep.emit(_inside.node, stage_of(_inside.node))
	if stage_of(_inside.node) >= 3:
		_turn_left -= delta
		if _turn_left <= 0.0:
			_turn_left = _entity.room_chair_turn_seconds
			_turn_chairs(_inside)


## The chairs the player is not looking at turn to where they stand.
func _turn_chairs(room: Room) -> void:
	var turned: bool = false
	for chair: Node3D in _of_kind(room, Kind.CHAIR):
		var now: Transform3D = chair.global_transform
		var middle: Vector3 = now * _local_bounds(chair).get_center()
		if _senses.angle_from_view(Vector3(middle.x, room.floor_y, middle.z)) < _entity.room_chair_turn_angle:
			continue
		var there: Transform3D = _turned_to(chair, now, _player.global_position)
		if now.basis.z.angle_to(there.basis.z) < deg_to_rad(8.0) or _carries_something(room, chair):
			continue
		# Clear of its neighbours as they look, not only of what is solid in them.
		var beside: Array[AABB] = []
		for other: Node3D in _pieces(room.node):
			if other != chair and _kind(other) in [Kind.CHAIR, Kind.MOVABLE]:
				beside.append(_bounds(other))
		if not _is_free(chair, there, _rids(chair), beside):
			continue
		if not _homes.has(chair):
			_homes[chair] = now
		chair.global_transform = there
		_moved[String(_rooms_node.get_path_to(chair))] = there
		turned = true
	if turned:
		_keep()


# --- Kept through a death and a Continue ---


func _keep() -> void:
	Progress.remember_value(KEPT_KEY, {"stages": _stages.duplicate(), "tilts": _tilts.duplicate(), "moved": _moved.duplicate(), "opened": _opened.keys()})


func _restore() -> void:
	var kept: Variant = Progress.value_of(KEPT_KEY)
	if not kept is Dictionary or not is_inside_tree():
		return
	var rooms: Node3D = Progress.level_of(self).get_node_or_null(ROOMS_NODE) as Node3D
	if rooms == null:
		return
	var data: Dictionary = kept
	_stages = (data.get("stages", {}) as Dictionary).duplicate()
	_tilts = (data.get("tilts", {}) as Dictionary).duplicate()
	var moved: Dictionary = data.get("moved", {})
	for path: Variant in moved:
		var piece: Node3D = rooms.get_node_or_null(NodePath(String(path))) as Node3D
		if piece == null or not moved[path] is Transform3D:
			continue
		_homes[piece] = piece.global_transform
		piece.global_transform = moved[path]
		_moved[String(path)] = moved[path]
	for path: Variant in data.get("opened", []):
		var openable: Node = rooms.get_node_or_null(NodePath(String(path)))
		if openable != null and openable.has_method(&"open") and openable.call(&"is_locked") != true:
			openable.call(&"open", 0.0)
			_opened[String(path)] = true
