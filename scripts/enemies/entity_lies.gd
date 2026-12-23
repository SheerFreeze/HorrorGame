class_name EntityLies
extends Node3D
## The flashlight lies. Below a certain sanity the beam now and then shows something on one
## pass that is not there on the next: a figure in a corner, a door that looks shut when it
## is open (or open when it is shut), a piece of furniture that is not there, a blank wall
## at the end of a hall. All of it is only a look: nothing solid, the real door never
## moves. It comes and goes outside the beam. A beam held still on it fails for a moment,
## and then it is gone. The numbers are on the Entity, in the group The flashlight lies.

## The beam shows it. `kind` is Corner, Door, Furniture or Wall.
signal lied(kind: StringName, place: Vector3)
## The player looks back and it is not there.
signal missed(kind: StringName, place: Vector3)

enum Phase { NONE, THERE, SHOWN, GONE }

const KINDS: Array[StringName] = [&"Corner", &"Door", &"Furniture", &"Wall"]
const FIGURE: PackedScene = preload("res://scenes/enemies/entity_figure.tscn")
const TRY_SECONDS: float = 0.25
## It looks this long for a place, then lets it be for a while.
const LOOK_SECONDS: float = 15.0
const AGAIN_SECONDS: float = 15.0
## Put somewhere and not come upon by the beam in this time: taken away again.
const THERE_SECONDS: float = 25.0
## How long it waits for the player to look back.
const MISS_SECONDS: float = 30.0
## It comes only this many degrees outside the beam, and goes this many outside it.
const COME_MARGIN: float = 10.0
const GO_MARGIN: float = 4.0
## A beam slower than this (degrees a second) for this long is held still.
const STILL_SPEED: float = 25.0
const STILL_SECONDS: float = 0.15
## The longest it is in the beam at all.
const SHOWN_SECONDS: float = 1.2
## How long the flashlight fails when it must go in the beam.
const BLINK_SECONDS: float = 0.14
const FLOOR_SLACK: float = 0.6
const HALL_WIDEST: float = 7.5
const HALL_LONGEST: float = 14.0

var phase: Phase = Phase.NONE
var kind: StringName = &""
## How far it is to the next one: 0 just after one, 1 it is due.
var due: float = 0.0
var look: Node3D
## The corners and middle points of what is shown.
var points: PackedVector3Array = []
var box: AABB

var _entity: Entity
var _player: PlayerController
var _senses: EntitySenses
var _navigation: EntityNavigation
var _house: EntityHouse
var _must: bool = false
var _must_kind: StringName = &""
var _looking: float = 0.0
var _try_left: float = 0.0
var _phase_time: float = 0.0
var _still: float = 0.0
var _seen_for: float = 0.0
var _beam_was: Vector3 = Vector3.ZERO
var _things: Array[Node3D] = []
var _door: Door
## The door the last lie was about, also while the player has yet to look back.
var _about: Door
var _door_was_open: bool = false
var _hidden: Array[GeometryInstance3D] = []

@onready var _wall: MeshInstance3D = $Wall


func setup(entity: Entity, player: PlayerController, senses: EntitySenses, navigation: EntityNavigation, house: EntityHouse) -> void:
	_entity = entity
	_player = player
	_senses = senses
	_navigation = navigation
	_house = house
	_wall.visible = false


func _exit_tree() -> void:
	_take_away()


## One comes as soon as there is a place for it, whatever the sanity and the time.
func ask(wanted: StringName = &"") -> void:
	if phase == Phase.THERE or phase == Phase.SHOWN:
		return
	phase = Phase.NONE
	_must = true
	_must_kind = wanted
	_looking = 0.0
	_try_left = 0.0


## Something that is not there stands about.
func is_on() -> bool:
	return phase == Phase.THERE or phase == Phase.SHOWN


## Gone at once: a hunt begins, or it is switched off.
func vanish() -> void:
	_must = false
	if is_on():
		if _is_in_beam(GO_MARGIN):
			_entity.cut_flashlight(BLINK_SECONDS)
		_take_away()
	phase = Phase.NONE


func describe() -> String:
	match phase:
		Phase.THERE:
			return "a lie waits for the beam: %s, %.1f m off" % [kind, _distance()]
		Phase.SHOWN:
			return "the flashlight lies: %s" % kind
		Phase.GONE:
			return "the lie is gone, not looked back yet"
	if not _entity.uses_flashlight_lies:
		return "no lies"
	return "looks for a place to lie" if _must or due >= 1.0 else "next lie %d%%" % roundi(due * 100.0)


## Seconds from one to the next at this sanity.
func wait_seconds(sanity: float) -> float:
	return lerpf(_entity.lie_shortest, _entity.lie_longest, clampf(sanity / maxf(_entity.lie_sanity_below, 0.01), 0.0, 1.0))


## Every step while it has no body. `may_begin`: nothing else of it is going on.
func update(delta: float, may_begin: bool) -> void:
	_phase_time += delta
	var beam: Vector3 = _beam()
	var turning: float = rad_to_deg(beam.angle_to(_beam_was)) / maxf(delta, 0.0001) if _beam_was != Vector3.ZERO else 0.0
	_beam_was = beam
	match phase:
		Phase.NONE:
			_wait(delta, may_begin)
		Phase.THERE:
			_stand(turning, delta, may_begin)
		Phase.SHOWN:
			_show(turning, delta)
		Phase.GONE:
			_miss(delta)


func _wait(delta: float, may_begin: bool) -> void:
	if not _must:
		var sanity: float = _entity.get_sanity()
		if not _entity.uses_flashlight_lies or sanity >= _entity.lie_sanity_below:
			return
		due = minf(due + delta / wait_seconds(sanity), 1.0)
		if due < 1.0:
			return
	if not may_begin or not _senses.is_flashlight_on() or _navigation.is_on_outdoor_map(_player.global_position):
		return
	_try_left -= delta
	if _try_left > 0.0:
		return
	if _looking <= 0.0:
		_find_things()
	_try_left = TRY_SECONDS
	_looking += TRY_SECONDS
	if _looking > LOOK_SECONDS and not _must:
		_looking = 0.0
		_try_left = AGAIN_SECONDS
		return
	var kinds: Array[StringName] = KINDS.duplicate()
	kinds.shuffle()
	if _must and _must_kind != &"":
		kinds = [_must_kind]
	# One kind a try: each looks along some twenty lines or so.
	if _place(kinds[0]):
		_must = false
		_looking = 0.0
		phase = Phase.THERE
		_phase_time = 0.0


func _stand(turning: float, delta: float, may_begin: bool) -> void:
	var is_spoilt: bool = _is_spoilt()
	if is_spoilt or not may_begin or _phase_time > THERE_SECONDS:
		var is_by_beam: bool = _is_in_beam(GO_MARGIN)
		if is_spoilt and is_by_beam and not _is_seen():
			# The beam is right beside it and may stay there: the light fails for a moment,
			# so that it never stands on next to the player.
			_entity.cut_flashlight(BLINK_SECONDS)
			is_by_beam = false
		if not is_by_beam:
			_take_away()
			phase = Phase.NONE
			# Nobody saw it: the next one is soon.
			_try_left = 2.0
			return
	if _is_seen():
		phase = Phase.SHOWN
		_phase_time = 0.0
		_still = 0.0
		_seen_for = 0.0
		due = 0.0
		lied.emit(kind, box.get_center())
		_show(turning, delta)


func _show(turning: float, delta: float) -> void:
	if not _is_in_beam(GO_MARGIN):
		_end()
		return
	_seen_for += delta
	_still = _still + delta if turning < STILL_SPEED else 0.0
	if _still >= STILL_SECONDS or _seen_for >= SHOWN_SECONDS or _is_spoilt():
		# Held still on it: the light fails for a moment, and there is nothing there.
		_entity.cut_flashlight(BLINK_SECONDS)
		_end()


func _end() -> void:
	_take_away()
	phase = Phase.GONE
	_phase_time = 0.0
	_seen_for = 0.0


## The next pass of the beam shows nothing: that is what costs.
func _miss(delta: float) -> void:
	if _phase_time > MISS_SECONDS:
		phase = Phase.NONE
		return
	var middle: Vector3 = box.get_center()
	if _is_seen():
		_seen_for += delta
		if _seen_for >= 0.08:
			phase = Phase.NONE
			_entity.lose_sanity(_entity.sanity_lost_by_lie)
			missed.emit(kind, middle)


func _take_away() -> void:
	if look != null and look != _wall:
		look.queue_free()
	look = null
	if _wall != null:
		_wall.visible = false
	for mesh: GeometryInstance3D in _hidden:
		if is_instance_valid(mesh):
			mesh.visible = true
	_hidden.clear()
	_door = null


# --- whether it may be there --------------------------------------------------------------

## The player comes too near, the door it lies about moves, a lamp comes on, or it stands
## before something real.
func _is_spoilt() -> bool:
	if _distance() < _entity.lie_nearest:
		return true
	if _door != null and (_door.is_open != _door_was_open or _door.degrees_left() > 0.5):
		return true
	if Engine.get_physics_frames() % 6 == 0 and (_hides_something() or not _senses.lamps_on(box.get_center()).is_empty()):
		return true
	return false


func _distance() -> float:
	var at: Vector3 = _player.global_position + Vector3.UP
	return at.distance_to(at.clamp(box.position, box.end))


func _angle_to(point: Vector3) -> float:
	return rad_to_deg(_beam().angle_to(point - _player.flashlight.global_position))


## Which way the light really shines. It lags behind the view, and its node turns with the
## player until its own next frame puts that right, so its own aim is asked for.
func _beam() -> Vector3:
	return (_player.flashlight.get("_aim") as Quaternion) * Vector3.FORWARD


## Any of it within the beam, walls or not.
func _is_in_beam(margin: float) -> bool:
	if not _senses.is_flashlight_on():
		return false
	for point: Vector3 in points:
		if _angle_to(point) <= _entity.light_angle + margin:
			return true
	return false


## The beam is on a part of it that the player can see.
func _is_seen() -> bool:
	if not _senses.is_flashlight_on():
		return false
	for point: Vector3 in points:
		if _angle_to(point) <= _entity.light_angle and _reaches(point):
			return true
	return false


## Nothing between the player's eyes and this point, but for what it is right in front of.
func _reaches(point: Vector3) -> bool:
	var hit: Dictionary = _senses.first_hit(_senses.player_eyes(), point, [])
	return hit.is_empty() or (hit["position"] as Vector3).distance_to(point) < 0.35 \
			or (is_instance_valid(_about) and _about.is_ancestor_of(hit["collider"] as Node))


## Everything of the level that can be used or shot, but for doors, drawers and lights.
func _find_things() -> void:
	_things.clear()
	for node: Node in Progress.level_of(self).find_children("*", "Node3D", true, false):
		if node.get_script() == null or not (node.has_method(&"get_prompt") or node.has_method(&"take_shot")):
			continue
		if node is Door or node is LightFixture or node.is_in_group(&"openables") or _entity.is_ancestor_of(node) or node == _entity:
			continue
		_things.append(node as Node3D)


## Something real is behind it, as the player sees it, or in it.
func _hides_something() -> bool:
	var eyes: Vector3 = _senses.player_eyes()
	var about: AABB = box.grow(0.15)
	for thing: Node3D in _things:
		if not is_instance_valid(thing) or not thing.is_inside_tree() or not thing.is_visible_in_tree():
			continue
		for up: float in [0.05, 0.9]:
			var at: Vector3 = thing.global_position + Vector3.UP * up
			if at.distance_to(eyes) < 25.0 and about.intersects_segment(eyes, at) != null:
				return true
	return false


# --- the four lies ------------------------------------------------------------------------

func _place(wanted: StringName) -> bool:
	kind = wanted
	_about = null
	match wanted:
		&"Corner":
			return _place_corner()
		&"Door":
			return _place_door()
		&"Furniture":
			return _place_furniture()
		&"Wall":
			return _place_wall()
	return false


## What is made is kept when it may stand there: outside the beam, far enough, in the dark,
## before nothing real, and where the beam can come upon it.
func _keep(made: Node3D, about: AABB) -> bool:
	box = about
	points = []
	for x: float in [0.05, 0.35, 0.65, 0.95]:
		for y: float in [0.05, 0.35, 0.65, 0.95]:
			for z: float in ([0.1, 0.9] if about.size.x > about.size.z else [0.05, 0.35, 0.65, 0.95]):
				points.append(about.position + about.size * Vector3(x, y, z))
	var is_open_to: bool = false
	for point: Vector3 in points:
		is_open_to = is_open_to or _reaches(point)
	var fits: bool = is_open_to and _distance() >= _entity.lie_nearest + 1.0 and not _is_in_beam(COME_MARGIN) \
			and _senses.lamps_on(about.get_center()).is_empty() and not _hides_something()
	if not fits:
		if made != _wall:
			made.free()
		_door = null
		return false
	look = made
	return true


func _spot(farthest: float) -> Vector3:
	var spot: Vector3 = _navigation.random_point_near(_player.global_position, farthest)
	if absf(spot.y - _player.global_position.y) > FLOOR_SLACK or _navigation.is_on_outdoor_map(spot) \
			or spot.distance_to(_player.global_position) < _entity.lie_nearest + 1.0 or not _reaches(spot + Vector3.UP * 1.2):
		return Vector3.INF
	return spot


func _place_corner() -> bool:
	for _try: int in 16:
		var spot: Vector3 = _spot(12.0)
		if spot == Vector3.INF:
			continue
		var at: Vector3 = spot + Vector3.UP * 1.2
		var side: Vector3 = [Vector3.RIGHT, Vector3.LEFT].pick_random()
		var back: Vector3 = [Vector3.FORWARD, Vector3.BACK].pick_random()
		var one: Dictionary = _wall_hit(at, side * 2.5)
		var two: Dictionary = _wall_hit(at, back * 2.5)
		if one.is_empty() or two.is_empty():
			continue
		var feet := Vector3((one["position"] as Vector3).x - side.x * 0.45, spot.y, (two["position"] as Vector3).z - back.z * 0.45)
		var floor_hit: Dictionary = _senses.first_hit(feet + Vector3.UP * 0.8, feet + Vector3.DOWN * 0.8, [])
		if floor_hit.is_empty() or EntitySenses.is_furniture(floor_hit["collider"] as Node):
			continue
		feet.y = (floor_hit["position"] as Vector3).y
		var figure: Node = FIGURE.instantiate()
		var shape: Node3D = figure.get_node("Shape")
		figure.remove_child(shape)
		shape.owner = null
		figure.free()
		# It stands with its face to the corner.
		var corner: Vector3 = side + back
		add_child(shape)
		shape.global_transform = Transform3D(Basis(Vector3.UP, atan2(-corner.x, -corner.z)), feet)
		for mesh: Node in shape.get_children():
			(mesh as GeometryInstance3D).set_instance_shader_parameter("solid", 1.0)
		if _keep(shape, AABB(feet + Vector3(-0.3, 0.0, -0.3), Vector3(0.6, EntityFigure.HEIGHT, 0.6))):
			return true
	return false


func _place_door() -> bool:
	var doors: Array[Door] = _navigation.doors.duplicate()
	doors.shuffle()
	for door: Door in doors:
		if not is_instance_valid(door) or door.locked or door.is_ajar() or door.degrees_left() > 0.5 or _house.is_left_alone(door):
			continue
		var middle: Vector3 = door.to_global(Vector3(door.width * 0.5, door.height * 0.5, 0.0))
		var far: float = middle.distance_to(_player.global_position)
		if far < _entity.lie_nearest + 1.0 or far > 14.0 or absf(door.global_position.y - _player.global_position.y) > FLOOR_SLACK:
			continue
		var hinge: Node3D = door.get_node("Hinge")
		var leaf: Node3D = _look_of(hinge)
		add_child(leaf)
		# Open it stands away from the player.
		var away: float = 1.0 if door.to_local(_player.global_position).z > 0.0 else -1.0
		var angle: float = 0.0 if door.is_open else deg_to_rad(door.open_angle) * away
		leaf.global_transform = door.global_transform * Transform3D(Basis(Vector3.UP, angle), hinge.position)
		var about: AABB = leaf.global_transform * AABB(Vector3(0.0, 0.0, -door.thickness), Vector3(door.width, door.height, door.thickness * 2.0))
		_door = door
		_about = door
		if not _keep(leaf, about):
			continue
		_door_was_open = door.is_open
		for mesh: Node in hinge.find_children("*", "GeometryInstance3D", true, false):
			if (mesh as GeometryInstance3D).visible:
				_hidden.append(mesh as GeometryInstance3D)
				(mesh as GeometryInstance3D).visible = false
		return true
	return false


func _place_furniture() -> bool:
	var pieces: Array[Node3D] = []
	var rooms: Node = Progress.level_of(self).get_node_or_null(EntityRooms.ROOMS_NODE)
	if rooms == null:
		return false
	for node: Node in rooms.find_children("*", "Node3D", true, false):
		if _entity.lie_pieces.has(node.scene_file_path.get_file().get_basename()) and (node as Node3D).is_visible_in_tree():
			pieces.append(node as Node3D)
	if pieces.is_empty():
		return false
	for _try: int in 6:
		var spot: Vector3 = _spot(11.0)
		if spot == Vector3.INF or not _is_clear_floor(spot):
			continue
		var piece: Node3D = _look_of(pieces.pick_random())
		add_child(piece)
		var ground: Dictionary = _senses.first_hit(spot + Vector3.UP * 0.5, spot + Vector3.DOWN * 0.8, [])
		if not ground.is_empty():
			spot.y = (ground["position"] as Vector3).y
		piece.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5 * randi_range(0, 3) + randf_range(-0.15, 0.15)), spot)
		var about := AABB(spot, Vector3.ZERO)
		for mesh: Node in piece.get_children():
			about = about.merge((mesh as Node3D).global_transform * (mesh as VisualInstance3D).get_aabb())
		if _keep(piece, about):
			return true
	return false


## Room all round, and no door that would swing through it.
func _is_clear_floor(spot: Vector3) -> bool:
	for turn: int in 8:
		var edge: Vector3 = spot + Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 8.0) * 0.8
		var there: Vector3 = _navigation.closest(edge)
		if Vector2(there.x - edge.x, there.z - edge.z).length() > 0.15:
			return false
	for door: Door in _navigation.doors:
		if is_instance_valid(door) and door.global_position.distance_to(spot) < door.width + 0.8:
			return false
	return true


## A wall across a hall, nearer than where the hall really ends.
func _place_wall() -> bool:
	var eyes: Vector3 = _senses.player_eyes()
	var ways: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]
	ways.shuffle()
	# Each way at a few distances: a doorway in the side walls spoils one, not the next.
	for way: Vector3 in ways + ways + ways + ways:
		var end: Dictionary = _senses.first_hit(eyes, eyes + way * (HALL_LONGEST + 3.0), [])
		var length: float = HALL_LONGEST + 3.0 if end.is_empty() else eyes.distance_to(end["position"] as Vector3)
		var nearest: float = _entity.lie_nearest + 2.0
		if length < nearest + 2.0:
			continue
		var far: float = randf_range(nearest, minf(length - 2.0, HALL_LONGEST))
		var side: Vector3 = way.cross(Vector3.UP)
		var at: Vector3 = eyes + way * far
		var left: Dictionary = {}
		var right: Dictionary = {}
		var is_hall: bool = true
		var width: float = 0.0
		# The walls run on to both sides of it, and there is no doorway beside it.
		for along: float in [-0.6, 0.6, 0.0]:
			left = _wall_hit(at + way * along, -side * HALL_WIDEST)
			right = _wall_hit(at + way * along, side * HALL_WIDEST)
			if left.is_empty() or right.is_empty():
				is_hall = false
				break
			var wide: float = (left["position"] as Vector3).distance_to(right["position"] as Vector3)
			if wide > HALL_WIDEST or wide < 1.0 or (width > 0.0 and absf(wide - width) > 0.15):
				is_hall = false
				break
			width = wide
		if not is_hall:
			continue
		var over: Dictionary = _senses.first_hit(at, at + Vector3.UP * 6.0, [])
		var under: Dictionary = _senses.first_hit(at, at + Vector3.DOWN * 3.0, [])
		if over.is_empty() or under.is_empty() or EntitySenses.is_furniture(over["collider"] as Node) or EntitySenses.is_furniture(under["collider"] as Node):
			continue
		var low: float = (under["position"] as Vector3).y
		var high: float = (over["position"] as Vector3).y
		if absf(low - _player.global_position.y) > FLOOR_SLACK:
			continue
		var middle: Vector3 = ((left["position"] as Vector3) + (right["position"] as Vector3)) * 0.5
		middle.y = (low + high) * 0.5
		var size: Vector3 = side.abs() * width + Vector3.UP * (high - low) + way.abs() * 0.1
		_wall.global_transform = Transform3D(Basis.from_scale(size), middle)
		if _keep(_wall, AABB(middle - size * 0.5, size)):
			_wall.visible = true
			return true
	return false


## A wall that way, not a door, a window or furniture.
func _wall_hit(from: Vector3, way: Vector3) -> Dictionary:
	var hit: Dictionary = _senses.first_hit(from, from + way, [])
	if hit.is_empty():
		return hit
	var node: Node = hit["collider"] as Node
	if EntitySenses.is_furniture(node) or EntitySenses.is_window(node) or node is AnimatableBody3D:
		return {}
	return hit


## Only what shows of a thing: its meshes, where they are now.
static func _look_of(source: Node3D) -> Node3D:
	var made := Node3D.new()
	var back: Transform3D = source.global_transform.affine_inverse()
	for node: Node in source.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if not mesh.is_visible_in_tree():
			continue
		var twin := MeshInstance3D.new()
		twin.mesh = mesh.mesh
		twin.material_override = mesh.material_override
		for surface: int in mesh.get_surface_override_material_count():
			twin.set_surface_override_material(surface, mesh.get_surface_override_material(surface))
		twin.layers = mesh.layers
		twin.cast_shadow = mesh.cast_shadow
		made.add_child(twin)
		twin.transform = back * mesh.global_transform
	return made
