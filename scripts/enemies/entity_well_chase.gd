class_name EntityWellChase
extends Node
## A story moment: it climbs out of the well and chases the player to the house. It keeps
## a set distance behind someone who runs, and catches someone who does not. When a door
## is shut between them it hits that door, bangs on it for a while and goes.
## The entity starts it with `chase_from_well()`; the numbers are on the entity's root.

signal started(well_place: Vector3)
signal came_out(place: Vector3)
## A door is being shut in its face: it goes for that door.
signal reached_door(door: Door)
signal door_hit(door: Door)
signal door_banged(door: Door, strength: float)
signal over

enum Phase { OFF, PENDING, CLIMB, RUN, RUSH, BANG, QUIET }

## How far the door gives when it is hit, and at the hardest bang, in degrees.
const HIT_DEGREES: float = 6.0
const BANG_DEGREES: float = 3.5
## How fast the door falls back into its frame after a blow, in degrees per second.
const FALL_BACK: float = 24.0
## Where it stands to bang, in metres from the door.
const STAND_OFF: float = 0.6
## How quickly it makes up a distance that is not the one it wants, per second.
const GAIN: float = 1.5
## Seconds over which it closes in for good once the player has been outside too long.
const CLOSE_IN_SECONDS: float = 10.0
## How often it works out the ways again, in seconds.
const THINK_EVERY: float = 0.3

var phase: Phase = Phase.OFF
## The door the player makes for, went through or shut.
var door: Door
## How far it was from the door when that began to shut, in metres. -1 until then.
var gap_when_shut: float = -1.0
## How far behind the player it is, along the way it has to go.
var gap: float = 0.0

var _entity: Entity
var _player: PlayerController
var _senses: EntitySenses
var _navigation: EntityNavigation
var _mover: EntityMover
var _well_place: Vector3 = Vector3.ZERO
var _rim_top: float = 0.85
var _rim_radius: float = 1.2
var _shaft_radius: float = 0.85
var _out: Vector3 = Vector3.BACK
var _ground: Vector3 = Vector3.ZERO
var _climbed: float = 0.0
var _waited: float = 0.0
var _asked_door: Door
var _doors: Array[Door] = []
var _inside_sign: Dictionary[Door, float] = {}
var _was_inside: Dictionary[Door, bool] = {}
## The outside door the player is in the house through, or null while they are outside.
var _through: Door
var _arrive_left: float = INF
var _door_way: float = 0.0
var _first_door_way: float = 1.0
var _think_left: float = 0.0
var _player_was: Vector3 = Vector3.ZERO
var _player_speed: float = 0.0
var _bang_left: float = 0.0
var _next_bang: float = 0.0
var _quiet_left: float = 0.0
var _give: float = 0.0
var _outside_time: float = 0.0
var _give_side: float = 1.0


func setup(entity: Entity, player: PlayerController, senses: EntitySenses, navigation: EntityNavigation, mover: EntityMover) -> void:
	_entity = entity
	_player = player
	_senses = senses
	_navigation = navigation
	_mover = mover


func is_on() -> bool:
	return phase != Phase.OFF


## True from the call until it has gone from the door: the chase itself.
func is_chasing() -> bool:
	return phase != Phase.OFF and phase != Phase.QUIET


func describe() -> String:
	match phase:
		Phase.PENDING:
			return "well chase: waiting for the land outside"
		Phase.CLIMB:
			return "well chase: climbing out, %.1f s to go" % maxf(_entity.well_chase_climb_seconds - _climbed, 0.0)
		Phase.RUN:
			var where: String = "player outside, %.0f m from the door" % _door_way if _through == null \
					else ("player inside, it is at the door in %.1f s" % _arrive_left if _arrive_left > 0.0 else "player inside, the door is open")
			return "well chase: %.1f m behind, %s" % [gap, where]
		Phase.RUSH:
			return "well chase: the door is shutting, it was %.1f m off" % gap_when_shut
		Phase.BANG:
			return "well chase: banging on the door for %.1f s more" % _bang_left
		Phase.QUIET:
			return "well chase: over, quiet for %.0f s more" % _quiet_left
	return ""


## Begins it. False when there is no well, or no body can be made.
func begin(well: Node3D, asked_door: Door) -> bool:
	if _entity == null or _player == null:
		return false
	if well == null:
		well = _find_well()
	if well == null:
		push_warning("Entity: there is no well in this level for the chase from the well.")
		return false
	_measure(well)
	_asked_door = asked_door
	_find_doors()
	door = null
	_through = null
	_arrive_left = INF
	gap_when_shut = -1.0
	_outside_time = 0.0
	_climbed = 0.0
	_waited = 0.0
	_think_left = 0.0
	_player_was = _player.global_position
	_player_speed = 0.0
	phase = Phase.PENDING
	started.emit(_well_place)
	return true


## Called off without a sound: the body is the entity's to take away.
func cancel() -> void:
	if phase == Phase.OFF:
		return
	var was_chasing: bool = is_chasing()
	phase = Phase.OFF
	if was_chasing:
		over.emit()


func update(delta: float) -> void:
	var moved: Vector3 = (_player.global_position - _player_was) * Vector3(1, 0, 1)
	_player_was = _player.global_position
	_player_speed = lerpf(_player_speed, moved.length() / maxf(delta, 0.001), 0.15)
	match phase:
		Phase.PENDING:
			_wait_for_land(delta)
		Phase.CLIMB:
			_climb(delta)
		Phase.RUN:
			_run(delta)
		Phase.RUSH:
			_rush(delta)
		Phase.BANG:
			_bang(delta)
		Phase.QUIET:
			_quiet_left -= delta
			if _quiet_left <= 0.0:
				phase = Phase.OFF


func _find_well() -> Node3D:
	var level: Node = get_tree().current_scene
	if level == null:
		return null
	return level.find_child("Well", true, false) as Node3D


## The rim and the shaft of the well as it stands.
func _measure(well: Node3D) -> void:
	_well_place = well.global_position
	_rim_top = 0.85
	_rim_radius = 1.2
	_shaft_radius = 0.85
	var ring: CSGCylinder3D = well.get_node_or_null("Ring") as CSGCylinder3D
	if ring != null:
		_rim_radius = ring.radius * well.global_basis.get_scale().x
		_rim_top = (ring.position.y + ring.height * 0.5) * well.global_basis.get_scale().y
	var shaft: CSGCylinder3D = well.get_node_or_null("Shaft") as CSGCylinder3D
	_shaft_radius = shaft.radius * well.global_basis.get_scale().x if shaft != null else _rim_radius * 0.7
	# Out toward the player, but never through a post of the well.
	var toward: Vector3 = (_player.global_position - _well_place) * Vector3(1, 0, 1)
	_out = toward.normalized() if toward.length() > 0.3 else Vector3.BACK
	for child: Node in well.get_children():
		var post: CSGBox3D = child as CSGBox3D
		if post == null or post.size.y < 1.0:
			continue
		var side: Vector3 = (post.global_position - _well_place) * Vector3(1, 0, 1)
		if side.length() < 0.3 or side.length() > _rim_radius + 0.5:
			continue
		var angle: float = _out.signed_angle_to(side.normalized(), Vector3.UP)
		if absf(angle) < deg_to_rad(35.0):
			_out = side.normalized().rotated(Vector3.UP, -signf(angle if angle != 0.0 else 1.0) * deg_to_rad(35.0))


## The doors of the house that lead outside, and which side of each is indoors.
func _find_doors() -> void:
	_doors.clear()
	_inside_sign.clear()
	_was_inside.clear()
	var middle: Vector3 = Vector3.ZERO
	var count: int = 0
	for one: Door in _navigation.doors:
		if is_instance_valid(one):
			middle += one.global_position
			count += 1
	if count == 0:
		return
	middle /= count
	for one: Door in _navigation.doors:
		if not is_instance_valid(one):
			continue
		var is_named: bool = _entity.well_chase_doors.has(StringName(one.name))
		var is_outside: bool = String(one.name).contains("Outside") and absf(one.global_position.y - _well_place.y) < 1.5
		if (_entity.well_chase_doors.is_empty() and is_outside) or is_named or one == _asked_door:
			_doors.append(one)
			_inside_sign[one] = 1.0 if one.to_local(middle).z > 0.0 else -1.0
			_was_inside[one] = false


func _wait_for_land(delta: float) -> void:
	_waited += delta
	if not _navigation.is_outdoors_ready and _waited < 10.0:
		return
	if not _entity._begin_story_body(_entity.well_chase_form):
		phase = Phase.OFF
		over.emit()
		return
	_ground = _navigation.closest(_well_place + _out * (_rim_radius + 0.7))
	_entity.global_position = _well_place + Vector3.UP * (_rim_top - 1.8)
	_entity.rotation.y = atan2(-_out.x, -_out.z)
	_entity._body.position.y = 0.0
	_mover.stop()
	phase = Phase.CLIMB


## The stand-in climb: up the shaft, over the rim and down onto the grass.
func _climb(delta: float) -> void:
	_climbed += delta
	var part: float = clampf(_climbed / maxf(_entity.well_chase_climb_seconds, 0.05), 0.0, 1.0)
	var top: Vector3 = _well_place + _out * _shaft_radius * 0.9 + Vector3.UP * (_rim_top - 0.25)
	var place: Vector3
	if part < 0.6:
		place = (_well_place + Vector3.UP * (_rim_top - 1.8)).lerp(top, smoothstep(0.0, 0.6, part))
	else:
		var over_rim: float = smoothstep(0.6, 1.0, part)
		place = top.lerp(_ground, over_rim)
		place.y += sin(over_rim * PI) * 0.45
	_entity.global_position = place
	_entity.rotation.y = atan2(-_out.x, -_out.z)
	_entity._body.frenzy = 1.0
	_entity._body.position.y = 0.0
	if part < 1.0:
		return
	_entity.global_position = _ground
	_think()
	_first_door_way = maxf(_door_way, 1.0)
	phase = Phase.RUN
	came_out.emit(_ground)
	_entity.chasing.emit()


func _run(delta: float) -> void:
	_watch_doors()
	if _through != null:
		_arrive_left -= delta
	else:
		_outside_time += delta
	_think_left -= delta
	if _think_left <= 0.0:
		_think()
	if _entity._stagger_left > 0.0:
		_entity._stay_staggered(true, delta)
		return
	# A door shut in its face, the one the player went through or any other in its way.
	if _through != null and not _through.is_open and _is_outside_of(_through):
		_go_for(_through)
		return
	if _mover.is_at_door and _mover.door_ahead != null and not _mover.door_ahead.is_open:
		_go_for(_mover.door_ahead)
		return
	var speed: float
	if _through != null and _arrive_left > 0.0 and _is_outside_of(_through):
		# The player is in: it is at the door when their time to shut it is up.
		speed = clampf(_flat_distance(_stand_point(_through)) / _arrive_left, 1.0, _entity.well_chase_fastest)
	else:
		var wanted: float = 0.0
		if _through == null:
			wanted = lerpf(_entity.well_chase_gap_at_door, _entity.well_chase_gap_at_start, clampf(_door_way / _first_door_way, 0.0, 1.0))
			# Nobody outruns it for ever: past its patience it closes in whatever they do.
			wanted *= clampf(1.0 - (_outside_time - _patience()) / CLOSE_IN_SECONDS, 0.0, 1.0)
		speed = clampf(_player_speed + (gap - wanted) * GAIN, _entity.well_chase_slowest, _entity.well_chase_fastest)
	if _entity._flinch_left > 0.0:
		speed *= _entity.shot_flinch_slowdown
	_walk(delta, speed, _navigation.closest(_player.global_position))
	var reach: float = _entity.form.catch_distance
	if not _mover.is_at_door and _senses.can_grab(reach):
		phase = Phase.OFF
		_entity._catch()


func _rush(delta: float) -> void:
	if door.is_open:
		# Opened again: the player let it in.
		phase = Phase.RUN
		return
	if _entity._stagger_left > 0.0:
		_entity._stay_staggered(true, delta)
		return
	var stand: Vector3 = _stand_point(door)
	var left: float = _flat_distance(stand)
	var shut_in: float = door.degrees_left() / maxf(door.swing_speed, 1.0)
	if left > 0.15:
		# It gets there just as the door meets its frame.
		var speed: float = minf(left / (shut_in + 0.15), _entity.well_chase_rush_speed)
		_walk(delta, speed, _navigation.closest(stand))
		if _flat_distance(stand) > 0.15 and not _mover.is_at_door:
			return
	if shut_in > 0.0:
		return
	_face(_door_middle(door))
	_shake(HIT_DEGREES)
	_entity._body.scrabble()
	_bang_left = _entity.well_chase_bang_seconds
	_next_bang = _entity.well_chase_bang_gap
	phase = Phase.BANG
	door_hit.emit(door)


func _bang(delta: float) -> void:
	if door.is_open:
		phase = Phase.RUN
		_arrive_left = 0.0
		return
	_face(_door_middle(door))
	_entity._body.frenzy = 1.0
	_settle(delta)
	_bang_left -= delta
	_next_bang -= delta
	if _bang_left <= 0.0:
		_leave()
		return
	if _next_bang <= 0.0:
		var part: float = 1.0 - _bang_left / maxf(_entity.well_chase_bang_seconds, 0.1)
		var strength: float = lerpf(_entity.well_chase_bang_first, _entity.well_chase_bang_last, part)
		_next_bang = _entity.well_chase_bang_gap * randf_range(0.7, 1.3)
		_shake(BANG_DEGREES * strength)
		_entity._body.scrabble()
		door_banged.emit(door, strength)


## It goes where it stands, behind the shut door, and nothing of it comes for a while.
func _leave() -> void:
	_give = 0.0
	if "_angle" in door and not door.is_open:
		door.set("_angle", 0.0)
	_entity._end_story_body()
	_quiet_left = _entity.well_chase_quiet_seconds
	phase = Phase.QUIET if _quiet_left > 0.0 else Phase.OFF
	over.emit()


func _go_for(shut_door: Door) -> void:
	door = shut_door
	gap_when_shut = _flat_distance(_door_middle(door))
	phase = Phase.RUSH
	reached_door.emit(door)


## Which outside door the player has gone in through, or come out of again.
func _watch_doors() -> void:
	for one: Door in _doors:
		if not is_instance_valid(one):
			continue
		var at: Vector3 = one.to_local(_player.global_position)
		var depth: float = at.z * _inside_sign[one]
		var in_frame: bool = at.x > -0.4 and at.x < one.width + 0.4 and absf(at.y) < 1.5 and absf(at.z) < 3.0
		if in_frame and absf(depth) > 0.3:
			var is_inside: bool = depth > 0.0
			if is_inside and not _was_inside[one]:
				_through = one
				door = one
				if _arrive_left == INF:
					_arrive_left = _entity.well_chase_door_seconds
			elif not is_inside and _was_inside[one] and _through == one:
				_through = null
			_was_inside[one] = is_inside


## How far behind it is, and how far the player still has to the nearest door they can use.
func _think() -> void:
	_think_left = THINK_EVERY
	var player_at: Vector3 = _navigation.closest(_player.global_position)
	var way: PackedVector3Array = _navigation.path(_entity.global_position, player_at)
	gap = EntityNavigation.path_length(way) if way.size() > 1 else _entity.global_position.distance_to(_player.global_position)
	if _through != null:
		_door_way = 0.0
		return
	var best: float = INF
	var best_door: Door = null
	for one: Door in _doors:
		if not is_instance_valid(one) or (_asked_door != null and one != _asked_door):
			continue
		var points: PackedVector3Array = _navigation.path(player_at, _navigation.closest(_stand_point(one, true)))
		var length: float = EntityNavigation.path_length(points) if points.size() > 1 else player_at.distance_to(_door_middle(one))
		# A door the player cannot open counts as far away.
		if one.locked and not (one.key_id != &"" and Progress.has(one.key_id)):
			length += 1000.0
		if length < best:
			best = length
			best_door = one
	if best_door != null:
		door = best_door
		_door_way = fmod(best, 1000.0)



## Seconds outside before it closes in: what is set, or longer when the well is so far off
## that even a sprint to the door takes more than that.
func _patience() -> float:
	var sprint: float = maxf(float(_player.get("sprint_speed")) if _player.get("sprint_speed") != null else 3.2, 0.1)
	return maxf(_entity.well_chase_longest_seconds, _first_door_way / sprint * _entity.well_chase_longest_times)

func _walk(delta: float, speed: float, to: Vector3) -> void:
	# It never opens a door in this chase.
	_mover.door_seconds = 1000000.0
	_mover.go_to(to)
	_mover.advance(delta, speed)
	_entity._body.frenzy = 1.0
	_entity._body.position.y = lerpf(_entity._body.position.y, _senses.floor_offset(), 1.0 - exp(-20.0 * delta))
	_face(_player.global_position if phase == Phase.RUN else _door_middle(door))


func _face(point: Vector3) -> void:
	var direction: Vector3 = (point - _entity.global_position) * Vector3(1, 0, 1)
	if direction.length() > 0.01:
		_entity.rotation.y = lerp_angle(_entity.rotation.y, atan2(-direction.x, -direction.z), 0.2)


func _door_middle(one: Door) -> Vector3:
	return one.to_global(Vector3(one.width * 0.5, 0.0, 0.0))


## Where it stands at a door: on its own side, or on the outside of the house.
func _stand_point(one: Door, outside: bool = false) -> Vector3:
	var side: float = signf(one.to_local(_entity.global_position).z)
	if outside or side == 0.0:
		side = -_inside_sign.get(one, 1.0)
	return one.to_global(Vector3(one.width * 0.5, 0.0, side * STAND_OFF))


func _is_outside_of(one: Door) -> bool:
	return one.to_local(_entity.global_position).z * _inside_sign.get(one, 1.0) < 0.0


func _flat_distance(point: Vector3) -> float:
	return ((point - _entity.global_position) * Vector3(1, 0, 1)).length()


## The door gives under the blow and falls back into its frame.
func _shake(degrees: float) -> void:
	_give = degrees
	_give_side = 1.0 if door.to_local(_entity.global_position).z > 0.0 else -1.0
	_settle(0.0)


## The door has no way of its own to be struck, so this holds its angle while it settles.
func _settle(delta: float) -> void:
	if _give <= 0.0 or not "_angle" in door:
		return
	_give = maxf(_give - FALL_BACK * delta, 0.0)
	door.set("_angle", _give * _give_side)
