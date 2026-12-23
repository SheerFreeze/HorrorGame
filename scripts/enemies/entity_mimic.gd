class_name EntityMimic
extends Node3D
## The entity as a copy of a piece of furniture that is already in the room. It never
## kills and never leaves its place. Out of the corner of the player's eye it has turned
## to face them; looked at, it stands as it should. Come too close and a hand grabs from
## underneath. Look for too long and roaches come out. It appears and goes only unseen.
## Numbers come from entity.gd.

signal appeared(place: Vector3)
## Off the middle of the screen it has turned to the player.
signal turned(place: Vector3)
signal hand_reached(place: Vector3)
signal hand_grabbed
signal hand_let_go
signal roaches_started(place: Vector3)
signal gone(place: Vector3)

## It snaps back to normal this much nearer the middle of the view than where it turns.
const TURN_BACK_MARGIN: float = 5.0
## Degrees from the middle of the view that count as seen when it comes or goes; a bit
## more than the corners of the screen.
const VIEW_ANGLE: float = 63.0
## Metres between the points on its sides that are checked for sight when it comes or
## goes.
const SEEN_STEP: float = 0.05
## Where a gap may be (a door's crack, the edge of a doorway) it looks this much closer:
## metres for each metre it is away, about one pixel of a 1080 screen, and never finer
## than the second number. A strip half that wide is always found.
const SEEN_FINEST: float = 0.0013
const SEEN_FINEST_NEAR: float = 0.002
## The most closer looks in one go; with more than that in the way it counts as seen.
const SEEN_CLOSER_MOST: int = 400
## Two looks end on the same flat face when the faces point the same way (this much, 1
## is exactly) and lie in one plane to within this many metres.
const SAME_FACE: float = 0.98
const SAME_FACE_DEPTH: float = 0.01
## Frames between two looks whether it can go.
const GO_EVERY: int = 4
## Places it tries beside one piece before it takes another.
const TRIES: int = 10
## How far the player must be when it appears.
const APPEAR_NEAREST: float = 2.5
const DOOR_CLEARANCE: float = 1.6
## Room to walk past it, in metres, on at least one side in every direction.
const WAY_PAST: float = 0.75
## Without light, the player has to be this close to see it.
const SEEN_IN_DARK: float = 3.0

## The copy that stands there now, or null.
var copy: Node3D
## The piece it is a copy of.
var original: Node3D
## False once it has only to wait for a moment to go unseen.
var is_active: bool = false
var is_turned: bool = false
## Seconds it has been on the player's screen.
var watched: float = 0.0
## How squarely the player looks at it while the roaches are out, 0 to 1.
var gaze: float = 0.0
var has_hand: bool = false
var has_roaches: bool = false

var _entity: Entity
var _senses: EntitySenses
var _navigation: EntityNavigation
var _pieces: Dictionary = {}
var _scenes: Dictionary[String, PackedScene] = {}
var _box: AABB = AABB()
## The next copy, made ahead and not in the level yet.
var _spare: Node3D
var _tries_left: int = 0
## Where it will stand, when there is a place and only the player's view is left to check.
var _there: Transform3D
var _place_found: bool = false
var _normal_yaw: float = 0.0
var _age: float = 0.0
var _unseen: float = 0.0
var _was_seen: bool = false
var _hand_used: bool = false
var _closer_looks: int = 0

@onready var hand: EntityHand = $Hand
@onready var roaches: EntityRoaches = $Roaches


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	hand.grabbed.connect(_on_grabbed)
	hand.let_go.connect(hand_let_go.emit)


func _notification(what: int) -> void:
	# The spare is not in the level, so nothing else frees it.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_spare):
		_spare.free()


func setup(entity: Entity, senses: EntitySenses, navigation: EntityNavigation) -> void:
	_entity = entity
	_senses = senses
	_navigation = navigation
	roaches.setup(senses)
	_find_pieces()


func _physics_process(_delta: float) -> void:
	# The entity has gone elsewhere: what is left is a plain piece of furniture.
	if copy == null or is_active or hand.is_out():
		return
	if Engine.get_physics_frames() % GO_EVERY == 0 and not is_in_view():
		_remove()
	elif is_turned and _angle_from_view(get_viewport().get_camera_3d()) < _entity.copy_turn_angle - TURN_BACK_MARGIN:
		is_turned = false
		_face(_normal_yaw)


## Called while the entity hides in it.
func update(delta: float) -> void:
	if copy == null or not is_active:
		return
	_age += delta
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var on_screen: bool = _is_on_screen(camera)
	var angle: float = _angle_from_view(camera)
	var noticed: bool = on_screen and _can_be_made_out()
	_was_seen = _was_seen or on_screen
	_turn(angle, on_screen)
	_reach()
	if noticed:
		watched += delta
	_let_roaches_out(noticed)
	gaze = clampf(remap(angle, 8.0, 40.0, 1.0, 0.25), 0.25, 1.0) if noticed and roaches.is_going else 0.0
	if hand.is_out():
		return
	_unseen = 0.0 if _is_open_to_player() else _unseen + delta
	var player_left: bool = _was_seen and _unseen > 3.0
	if (player_left or _age > _entity.copy_stay_seconds) and Engine.get_physics_frames() % GO_EVERY == 0 and not is_in_view():
		_remove()


## Turns up beside a piece near the player. To cost no hitch it does a little each time,
## first making the copy, then finding a place, then looking whether the player sees it.
## Call it again until it is true.
func appear() -> bool:
	if copy != null or _senses == null:
		return false
	if _spare != null and (_tries_left <= 0 or not is_instance_valid(original) or not _is_near_player(original)):
		_drop_spare()
	if _spare == null:
		_make_spare()
		return false
	if _place_found:
		_place_found = false
		if _would_be_seen(_there):
			return false
		_put()
		return true
	_tries_left -= 1
	_place_found = _find_place_beside(original)
	return false


## The entity goes elsewhere. The furniture stays until nobody sees it go.
func let_be() -> void:
	is_active = false
	gaze = 0.0
	roaches.stop()


## Gone this instant, even in plain view: the hand lets go and no roach is left.
func vanish() -> void:
	let_be()
	hand.vanish()
	roaches.clear()
	if copy != null:
		_remove()
	_drop_spare()


## Holds or is about to hold the player.
func is_grabbing() -> bool:
	return hand.is_grabbing()


func spot() -> Vector3:
	return copy.global_position if copy != null else global_position


## Could any part of it be on the player's screen, with a margin around the edges?
func is_in_view() -> bool:
	return copy != null and _would_be_seen(copy.global_transform)


func describe() -> String:
	if copy == null:
		return ""
	var parts: PackedStringArray = ["a copy of " + original.name if is_instance_valid(original) else "a copy"]
	parts.append("%.1f m away" % copy.global_position.distance_to(_senses.player_floor()))
	parts.append("turned to you" if is_turned else "standing normally")
	parts.append("on screen for %.1f s" % watched)
	parts.append(("hand used" if _hand_used else "hand waiting") if has_hand else "no hand")
	parts.append(("roaches out" if roaches.is_going else "roaches waiting") if has_roaches else "no roaches")
	return ", ".join(parts)


## Everything that could be copied: what is in the level now, and what comes in later.
func _find_pieces() -> void:
	var level: Node = _entity
	while level.get_parent() != null and level.get_parent() != get_tree().root:
		level = level.get_parent()
	for node: Node in level.find_children("*", "Node3D", true, false):
		_note_piece(node)
	if not get_tree().node_added.is_connected(_note_piece):
		get_tree().node_added.connect(_note_piece)


## Makes a copy of a piece near the player, not in the level yet.
func _make_spare() -> void:
	var near: Array[Node3D] = []
	for piece: Variant in _pieces.keys():
		if not is_instance_valid(piece):
			_pieces.erase(piece)
		elif _is_near_player(piece as Node3D):
			near.append(piece as Node3D)
	if near.is_empty():
		return
	original = near.pick_random()
	_tries_left = TRIES
	_place_found = false
	_box = _box_of(original)
	_spare = _scene_of(original.scene_file_path).instantiate()
	if _spare is LightFixture:
		# A lamp that is not a lamp: no switch, no light, and nothing counts it as one.
		_spare.set_script(null)
		for light: Node in _spare.find_children("*", "Light3D", true, false):
			light.free()
		# Its sounds belong to the real one, and need the script that is gone.
		for sound: Node in _spare.get_children():
			if sound.scene_file_path.begins_with("res://scenes/audio/"):
				sound.free()


## Kept once it is loaded: loading it again from the disk costs a hitch.
func _scene_of(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path)
	return _scenes[path]


func _drop_spare() -> void:
	if _spare != null:
		_let_go_of_materials(_spare)
		_spare.free()
		_spare = null
	original = null


func _note_piece(node: Node) -> void:
	if node is Node3D and node.scene_file_path.contains("/props/") \
			and not node.scene_file_path.contains("/nature/") and not is_ancestor_of(node):
		_pieces[node] = true
		if _entity.copied_pieces.has(node.scene_file_path.get_file().get_basename()):
			_scene_of(node.scene_file_path)


func _is_near_player(piece: Node3D) -> bool:
	if not piece.is_inside_tree() or not piece.is_visible_in_tree() \
			or not _entity.copied_pieces.has(piece.scene_file_path.get_file().get_basename()):
		return false
	var gap: Vector3 = piece.global_position - _senses.player_floor()
	return absf(gap.y) < 1.2 and gap.length() < _entity.haunt_distance


func _find_place_beside(piece: Node3D) -> bool:
	var radius: float = _radius()
	var offset: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * (radius * 2.0 + randf_range(0.15, 1.3))
	var place: Vector3 = piece.global_position + offset
	_normal_yaw = piece.global_rotation.y + deg_to_rad(randf_range(-9.0, 9.0))
	_there = Transform3D(Basis(Vector3.UP, _normal_yaw).scaled_local(piece.global_basis.get_scale()), place)
	return _is_good_place(place, piece, radius)


func _put() -> void:
	copy = _spare
	_spare = null
	copy.transform = _there
	add_child(copy)
	is_active = true
	is_turned = false
	watched = 0.0
	gaze = 0.0
	_age = 0.0
	_unseen = 0.0
	_was_seen = false
	_hand_used = false
	has_hand = randf() < _entity.hand_chance
	has_roaches = randf() < _entity.roach_chance
	appeared.emit(_there.origin)


func _remove() -> void:
	var place: Vector3 = copy.global_position
	roaches.stop()
	_let_go_of_materials(copy)
	copy.queue_free()
	copy = null
	original = null
	is_active = false
	gaze = 0.0
	gone.emit(place)


## Materials of its own go first, or the renderer still asks for them while it goes.
func _let_go_of_materials(piece: Node3D) -> void:
	for node: Node in piece.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		for surface: int in mesh.get_surface_override_material_count():
			mesh.set_surface_override_material(surface, null)


## Free floor beside the piece, in the same room, not at a door or in a passage.
func _is_good_place(place: Vector3, piece: Node3D, radius: float) -> bool:
	if place.distance_to(_senses.player_floor()) < APPEAR_NEAREST:
		return false
	for door: Door in _navigation.doors:
		if is_instance_valid(door) and door.to_global(Vector3(door.width * 0.5, 0.0, 0.0)).distance_to(place) < DOOR_CLEARANCE + radius:
			return false
	if not _senses.is_open_between(piece.global_position, place):
		return false
	# Level floor, and one ceiling over it: an opening in a wall has a lower one.
	var above: float = _ceiling_over(piece.global_position + Vector3.UP * 0.3)
	for i: int in 9:
		var at: Vector3 = place
		if i > 0:
			at += Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * (radius + 0.25)
		var ground: Dictionary = _senses.first_hit(at + Vector3.UP * 0.3, at + Vector3.DOWN * 0.3, [])
		if ground.is_empty() or absf((ground["position"] as Vector3).y - place.y) > 0.06:
			return false
		if absf(_ceiling_over(at + Vector3.UP * 0.3) - above) > 0.25:
			return false
	# Nothing stands there, however it turns.
	var shape := CylinderShape3D.new()
	shape.radius = radius + 0.06
	shape.height = maxf(_box.end.y, 0.4)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = place + Vector3.UP * (shape.height * 0.5 + 0.06)
	query.collision_mask = 3
	if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		return false
	# In every direction the player can get past it on one side or the other.
	for i: int in 4:
		var side: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, PI * i / 4.0) * (radius + WAY_PAST)
		if not _is_side_free(place, side) and not _is_side_free(place, -side):
			return false
	return true


func _is_side_free(place: Vector3, side: Vector3) -> bool:
	for height: float in [0.35, 1.1]:
		var from: Vector3 = place + Vector3.UP * height
		if not _senses.first_hit(from, from + side, []).is_empty():
			return false
	return true


## Furniture, and what stands on it, is no ceiling.
func _ceiling_over(from: Vector3) -> float:
	var skipped: Array[RID] = []
	for _i: int in 6:
		var hit: Dictionary = _senses.first_hit(from, from + Vector3.UP * 8.0, skipped)
		if hit.is_empty():
			break
		if not EntitySenses.is_furniture(hit["collider"] as Node):
			return (hit["position"] as Vector3).y
		skipped.append(hit["rid"] as RID)
	return 100.0


func _turn(angle: float, on_screen: bool) -> void:
	if hand.is_out() or copy.global_position.distance_to(_senses.player_floor()) < _radius() + 0.35:
		return
	var limit: float = _entity.copy_turn_angle - (TURN_BACK_MARGIN if is_turned else 0.0)
	if angle < limit:
		if is_turned:
			is_turned = false
			_face(_normal_yaw)
		return
	var toward: Vector3 = _senses.player_floor() - copy.global_position
	var yaw: float = atan2(toward.x, toward.z)
	if not is_turned:
		is_turned = true
		_face(yaw)
		if on_screen:
			turned.emit(copy.global_position)
	elif absf(angle_difference(copy.global_rotation.y, yaw)) > deg_to_rad(12.0):
		_face(yaw)


## In one go, never as a swing.
func _face(yaw: float) -> void:
	copy.global_rotation = Vector3(0.0, yaw, 0.0)


func _reach() -> void:
	if not has_hand or _hand_used:
		return
	var feet: Vector3 = _senses.player_floor()
	var gap: Vector3 = feet - copy.global_position
	if absf(gap.y) > 0.6 or Vector2(gap.x, gap.z).length() > _entity.hand_distance or not _is_open_to_player():
		return
	_hand_used = true
	hand.reach(copy.global_position + Vector3.UP * 0.06, _entity.player(), _entity.hand_distance + 0.5, _entity.hand_hold_seconds)
	hand_reached.emit(copy.global_position)


func _on_grabbed() -> void:
	hand_grabbed.emit()
	_entity.lose_sanity(_entity.sanity_lost_when_grabbed)


func _let_roaches_out(noticed: bool) -> void:
	if not has_roaches:
		return
	if not roaches.is_going and watched >= _entity.roach_look_seconds:
		roaches.most = _entity.roach_most
		roaches.start(copy.global_position, _radius(), _rids())
		roaches_started.emit(copy.global_position)
	# They only keep coming while someone is watching.
	roaches.is_pouring = noticed and roaches.is_going


## Light on it, or close enough to make it out in the dark.
func _can_be_made_out() -> bool:
	return _middle().distance_to(_senses.player_eyes()) < SEEN_IN_DARK \
			or _entity.is_seen_by_player(PackedVector3Array([_middle() + Vector3.UP * (_box.size.y * 0.5 + 0.08)])) \
			or _senses.is_light_on(_near_side(), _entity.form.light_reach, _entity.light_angle, _entity.light_weakest_charge)


## A point just in front of it, on the player's side.
func _near_side() -> Vector3:
	var toward: Vector3 = _senses.player_eyes() - _middle()
	toward.y = 0.0
	return _middle() + toward.normalized() * (_radius() + 0.08)


func _middle() -> Vector3:
	return copy.global_transform * _box.get_center()


func _angle_from_view(camera: Camera3D) -> float:
	return rad_to_deg((-camera.global_basis.z).angle_to(_middle() - camera.global_position))


func _is_on_screen(camera: Camera3D) -> bool:
	for point: Vector3 in _points(copy.global_transform):
		if camera.is_position_in_frustum(point) and _is_clear(point):
			return true
	return false


## Is any bit of it in view? A corner past the arm of a sofa is enough, so it looks
## along every edge that faces the player, and across the sides in between. Where two
## looks next to each other end on different things (a wall and a door, a wall and a
## sofa) there may be a gap between those, so it looks closer there: a strip of it
## through the crack round a shut door is still seen.
func _would_be_seen(there: Transform3D) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return true
	var eye: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_basis.z
	var toward: Vector3 = there * _box.get_center() - eye
	var size: float = _box.size.length() * 0.5
	if toward.length() > size and rad_to_deg(forward.angle_to(toward)) - rad_to_deg(asin(size / toward.length())) > VIEW_ANGLE:
		# All of it is off the screen.
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = _senses.sight_query(_rids())
	var least: float = cos(deg_to_rad(VIEW_ANGLE))
	for point: Vector3 in _points(there):
		if forward.dot((point - eye).normalized()) > least:
			query.to = point
			if space.intersect_ray(query).is_empty():
				return true
	# The sides that face the eye, a point every few centimetres.
	_closer_looks = 0
	var finest: float = maxf(toward.length() * SEEN_FINEST, SEEN_FINEST_NEAR)
	var from: Vector3 = there.affine_inverse() * eye
	for axis: int in 3:
		var side: float
		if from[axis] > _box.end[axis]:
			side = _box.end[axis]
		elif from[axis] < _box.position[axis]:
			side = _box.position[axis]
		else:
			continue
		var across: int = (axis + 1) % 3
		var along: int = (axis + 2) % 3
		var columns: int = maxi(ceili(_box.size[across] / SEEN_STEP), 1)
		var rows: int = maxi(ceili(_box.size[along] / SEEN_STEP), 1)
		# What each look ended on: which thing (0 where the point is off the screen), where,
		# and which way that face of it points.
		var points: PackedVector3Array = []
		var things: PackedInt64Array = []
		var places: PackedVector3Array = []
		var normals: PackedVector3Array = []
		for column: int in columns + 1:
			for row: int in rows + 1:
				var point := Vector3.ZERO
				point[axis] = side
				point[across] = _box.position[across] + _box.size[across] * column / columns
				point[along] = _box.position[along] + _box.size[along] * row / rows
				point = there * point
				points.append(point)
				if forward.dot((point - eye).normalized()) > least:
					query.to = point
					var end: Dictionary = space.intersect_ray(query)
					if end.is_empty():
						return true
					things.append(end["collider_id"])
					places.append(end["position"])
					normals.append(end["normal"])
				else:
					things.append(0)
					places.append(Vector3.ZERO)
					normals.append(Vector3.ZERO)
		for i: int in points.size():
			var thing: int = things[i]
			if thing == 0:
				continue
			# The point below it in the same column, then the one beside it in the next.
			for other: int in [i + 1 if i % (rows + 1) < rows else -1, i + rows + 1]:
				if other < 0 or other >= points.size() or things[other] == 0:
					continue
				if things[other] == thing and normals[i].dot(normals[other]) > SAME_FACE and absf(normals[i].dot(places[other] - places[i])) < SAME_FACE_DEPTH:
					continue
				if _shows_between(points[i], points[other], thing, places[i], normals[i], things[other], places[other], normals[other], finest, space, query):
					return true
	return false


## Two looks side by side that ended on different things, or on different faces of one:
## is there a gap between those that shows a strip of it? Halves the way until it is
## finer than a pixel. Nothing shows between two looks that end on one flat face.
func _shows_between(a: Vector3, b: Vector3, thing_a: int, place_a: Vector3, normal_a: Vector3,
		thing_b: int, place_b: Vector3, normal_b: Vector3, finest: float,
		space: PhysicsDirectSpaceState3D, query: PhysicsRayQueryParameters3D) -> bool:
	if a.distance_to(b) <= finest:
		return false
	if thing_a == thing_b and normal_a.dot(normal_b) > SAME_FACE and absf(normal_a.dot(place_b - place_a)) < SAME_FACE_DEPTH:
		return false
	_closer_looks += 1
	if _closer_looks > SEEN_CLOSER_MOST:
		# Too much in the way to be sure: as good as seen.
		return true
	var middle: Vector3 = (a + b) * 0.5
	query.to = middle
	var end: Dictionary = space.intersect_ray(query)
	if end.is_empty():
		return true
	var thing: int = end["collider_id"]
	var place: Vector3 = end["position"]
	var normal: Vector3 = end["normal"]
	return _shows_between(a, middle, thing_a, place_a, normal_a, thing, place, normal, finest, space, query) \
			or _shows_between(middle, b, thing, place, normal, thing_b, place_b, normal_b, finest, space, query)


## In the open for the player, whichever way they look.
func _is_open_to_player() -> bool:
	for point: Vector3 in _points(copy.global_transform):
		if _is_clear(point):
			return true
	return false


func _is_clear(point: Vector3) -> bool:
	return _senses.first_hit(_senses.player_eyes(), point, _rids()).is_empty()


func _rids() -> Array[RID]:
	var rids: Array[RID] = []
	if copy is CollisionObject3D:
		rids.append((copy as CollisionObject3D).get_rid())
	return rids


## Its corners, a little inside, and its middle.
func _points(there: Transform3D) -> PackedVector3Array:
	var points: PackedVector3Array = [there * _box.get_center()]
	var inner: AABB = _box.grow(-0.02)
	for i: int in 8:
		points.append(there * inner.get_endpoint(i))
	return points


func _radius() -> float:
	var x: float = maxf(absf(_box.position.x), absf(_box.end.x))
	var z: float = maxf(absf(_box.position.z), absf(_box.end.z))
	return Vector2(x, z).length()


## Everything that is drawn of a piece, in its own space.
func _box_of(piece: Node3D) -> AABB:
	var box := AABB()
	var first: bool = true
	for node: Node in piece.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		var part: AABB = (piece.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box
