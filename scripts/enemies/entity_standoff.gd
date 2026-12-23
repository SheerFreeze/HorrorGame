class_name EntityStandoff
extends Node
## The stand-off at a lit lamp while it hunts. A player who stands in the light of a lit
## house light is safe for a moment: the hunting body does not come into that light but
## draws back into the dark beyond it and waits there, the lamp flickers faster and faster,
## and in the end the bulb blows and it comes on. While it waits the player's sanity comes
## back (looking at it takes it away instead); once enough is back it backs away into the
## dark and is gone. One lamp is not enough for that. The numbers are on the entity's root.

signal began(lamp: LightFixture)
## The bulb went: it comes on.
signal broke(lamp: LightFixture)
## The player won: it starts to back away from here.
signal backed_away(place: Vector3)

enum Phase { NONE, WAITING, LEAVING }

## Time between flicker changes of the lamp, at first and just before it blows.
const SLOW_FLICKER := Vector2(0.3, 0.8)
const FAST_FLICKER := Vector2(0.02, 0.07)
## It begins this far outside the light's reach, in metres, as the body comes up to it.
const BEGIN_MARGIN: float = 0.5
const SPOT_DIRECTIONS: int = 16
const LONGEST_WAY: float = 30.0

var phase: Phase = Phase.NONE
## The lamp the player stands at, or null.
var lamp: LightFixture
## Seconds it has waited at lamps in this hunt, all of them together.
var waited: float = 0.0
## How squarely the player looks at it while it waits, 0 to 1.
var gaze: float = 0.0

var _entity: Entity
var _player: PlayerController
var _senses: EntitySenses
var _navigation: EntityNavigation
var _mover: EntityMover
var _lamps: EntityLamps
var _spot: Vector3 = Vector3.INF
var _repick_left: float = 0.0
var _leave_left: float = 0.0
var _flicker_was: Vector2 = Vector2.ZERO


func setup(entity: Entity, player: PlayerController, senses: EntitySenses, navigation: EntityNavigation, mover: EntityMover, lamps: EntityLamps) -> void:
	_entity = entity
	_player = player
	_senses = senses
	_navigation = navigation
	_mover = mover
	_lamps = lamps


## It waits in the dark, or is backing away: it catches nobody.
func is_on() -> bool:
	return phase != Phase.NONE


func is_waiting() -> bool:
	return phase == Phase.WAITING


func is_leaving() -> bool:
	return phase == Phase.LEAVING


## The hunt is over, or begins: nothing is left of the last one.
func stop() -> void:
	_let_lamp_be()
	phase = Phase.NONE
	waited = 0.0
	gaze = 0.0
	_spot = Vector3.INF


## Seconds this lamp still has before its bulb blows.
func seconds_left() -> float:
	if lamp == null:
		return 0.0
	return (1.0 - _lamps.wear_of(lamp)) * _entity.standoff_lamp_seconds


func describe() -> String:
	match phase:
		Phase.WAITING:
			return "waits in the dark at a lamp: bulb %.1f s, waited %.1f of %.1f s, sanity %d of %d%%" % [
					seconds_left(), waited, _needed(), roundi(_entity.get_sanity() * 100.0), roundi(_entity.standoff_threshold * 100.0)]
		Phase.LEAVING:
			return "backing away, gone in %.1f s" % _leave_left
	return ""


## Every physics step of a hunt. `hunting`: it is after the player and nothing of its own
## keeps it from being held (see Entity._disturb_lamps).
func update(delta: float, hunting: bool) -> void:
	match phase:
		Phase.NONE:
			if hunting and _entity.uses_lamp_standoff and _entity.standoff_lamp_seconds > 0.0:
				var found: LightFixture = _lamp_to_wait_at()
				if found != null:
					_begin(found)
		Phase.WAITING:
			_wait(delta)
		Phase.LEAVING:
			_leave_left -= delta
			if _leave_left <= 0.0:
				phase = Phase.NONE
				_entity.finish_backing_away()


## Where it goes while this is on. Called instead of going for the player.
func steer(delta: float) -> void:
	_repick_left -= delta
	if phase == Phase.WAITING:
		var is_bad: bool = _spot == Vector3.INF or (_mover.has_arrived() and _is_in_light(_entity.global_position))
		if is_bad and _repick_left <= 0.0:
			_repick_left = 1.0
			_spot = _pick_waiting_spot()
	elif _spot == Vector3.INF or (_mover.has_arrived() and _repick_left <= 0.0):
		_repick_left = 1.0
		_spot = _pick_leaving_spot()
	if _spot != Vector3.INF:
		_mover.go_to(_spot)


## How fast it moves while this is on.
func speed() -> float:
	return _entity.form.retreat_speed if phase == Phase.WAITING else _entity.form.investigate_speed


## The player has won: it backs away into the dark and is gone. Also for story moments.
func back_away() -> void:
	if phase == Phase.LEAVING:
		return
	_let_lamp_be()
	phase = Phase.LEAVING
	gaze = 0.0
	_leave_left = _entity.standoff_leave_seconds
	_spot = Vector3.INF
	_repick_left = 0.0
	_mover.stop()
	backed_away.emit(_entity.global_position)


func _begin(found: LightFixture) -> void:
	lamp = found
	_flicker_was = lamp.flicker_step
	phase = Phase.WAITING
	_spot = Vector3.INF
	_repick_left = 0.0
	_mover.stop()
	began.emit(lamp)


func _wait(delta: float) -> void:
	if not _is_still_good(lamp):
		# Switched off, or the player has left its light: it comes at once.
		_end()
		return
	_lamps.add_wear(lamp, delta / _entity.standoff_lamp_seconds)
	var wear: float = _lamps.wear_of(lamp)
	if wear >= 1.0:
		var blown: LightFixture = lamp
		_end()
		_lamps.blow(blown)
		broke.emit(blown)
		return
	lamp.flicker_step = SLOW_FLICKER.lerp(FAST_FLICKER, sqrt(wear))
	lamp.flicker(0.3)
	waited += delta
	gaze = _measure_gaze()
	if gaze > 0.0:
		_entity.lose_sanity(_entity.sanity_lost_looking * gaze * delta)
	else:
		_entity.lose_sanity(-_entity.standoff_regain * delta)
	if _entity.get_sanity() >= _entity.standoff_threshold and waited >= _needed():
		back_away()


## Seconds of waiting it takes, whatever sanity the hunt began with: as long as it takes
## to get from nothing to the threshold.
func _needed() -> float:
	return _entity.standoff_threshold / maxf(_entity.standoff_regain, 0.0001) - 0.01


func _end() -> void:
	_let_lamp_be()
	phase = Phase.NONE
	gaze = 0.0
	_spot = Vector3.INF
	_mover.stop()


func _let_lamp_be() -> void:
	if lamp != null and is_instance_valid(lamp):
		lamp.flicker_step = _flicker_was
	lamp = null


## A lit lamp whose light the player stands in, and into whose light the body is coming.
func _lamp_to_wait_at() -> LightFixture:
	var at: Vector3 = _entity.global_position
	for node: Node in get_tree().get_nodes_in_group(LightFixture.GROUP):
		var found: LightFixture = node as LightFixture
		if found == null or not _is_still_good(found):
			continue
		var light: Vector3 = found.light.global_position
		if Vector2(light.x - at.x, light.z - at.z).length() < found.reach + BEGIN_MARGIN \
				and _senses.is_on_floor_with(light, at.y) and _senses.lamp_reaches(light, at):
			return found
	return null


## On (a moment in which it is put out does not count as off), not a TV, and the player in its light.
func _is_still_good(found: LightFixture) -> bool:
	return is_instance_valid(found) and found.is_on and not found.is_broken and found.light != null \
			and not found is Television and _senses.player_is_in_reach_of(found)


func _is_in_light(spot: Vector3) -> bool:
	if lamp != null and _is_lit_by(lamp, spot):
		return true
	return not _senses.lamps_on(spot + Vector3.UP * 0.9).is_empty()


func _is_lit_by(found: LightFixture, spot: Vector3) -> bool:
	var light: Vector3 = found.light.global_position
	return Vector2(light.x - spot.x, light.z - spot.z).length() < found.reach + 0.3 and _senses.lamp_reaches(light, spot)


## The nearest dark outside the lamp's reach, where it can still see the player if it can.
func _pick_waiting_spot() -> Vector3:
	var at: Vector3 = _entity.global_position
	var light: Vector3 = lamp.light.global_position
	var best: Vector3 = Vector3.INF
	var best_score: float = INF
	# Inside its reach too: behind a wall the light does not fall.
	for ring: float in [lamp.reach * 0.5, lamp.reach + _entity.standoff_distance, lamp.reach + _entity.standoff_distance + 2.5]:
		for i: int in SPOT_DIRECTIONS:
			var direction: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / SPOT_DIRECTIONS)
			var spot: Vector3 = _navigation.closest(Vector3(light.x, at.y, light.z) + direction * ring)
			if absf(spot.y - at.y) > 1.2 or _is_in_light(spot):
				continue
			var way: PackedVector3Array = _navigation.path(at, spot)
			if way.size() < 2 or way[way.size() - 1].distance_to(spot) > 0.6:
				continue
			var score: float = EntityNavigation.path_length(way)
			if score > LONGEST_WAY:
				continue
			if not _senses.is_clear_to_eyes(spot + Vector3.UP * _entity.form.eye_height):
				score += 10.0
			if score < best_score:
				best_score = score
				best = spot
	if best == Vector3.INF and not _is_in_light(at):
		return at
	return best


## Somewhere further into the dark, away from the player and out of their sight if it can.
func _pick_leaving_spot() -> Vector3:
	var at: Vector3 = _entity.global_position
	var player_at: Vector3 = _player.global_position
	var best: Vector3 = Vector3.INF
	var best_score: float = -INF
	for _try: int in 32:
		var spot: Vector3 = _navigation.random_point_near(at, 14.0)
		if absf(spot.y - at.y) > 1.2 or _is_in_light(spot):
			continue
		if spot.distance_to(player_at) < at.distance_to(player_at) + 1.5:
			# Only places further from the player than where it is.
			continue
		var way: PackedVector3Array = _navigation.path(at, spot)
		if way.size() < 2 or way[way.size() - 1].distance_to(spot) > 0.6 or EntityNavigation.path_length(way) > LONGEST_WAY:
			continue
		var nearest: float = INF
		for i: int in range(1, way.size()):
			nearest = minf(nearest, Geometry3D.get_closest_point_to_segment(player_at, way[i - 1], way[i]).distance_to(player_at))
		if nearest < at.distance_to(player_at) - 0.2:
			# Never toward the player. With no way that leads away it stays where it is.
			continue
		var score: float = spot.distance_to(player_at)
		if not _senses.player_could_see(spot):
			score += 6.0
		if score > best_score:
			best_score = score
			best = spot
	return best


## 1 when it is in the middle of the screen, less toward the edges, 0 when out of view
## or behind something. It needs no light on it: a shape in the dark is enough.
func _measure_gaze() -> float:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var point: Vector3 = _entity.global_position + Vector3.UP * minf(_entity.form.eye_height, 1.2)
	if camera == null or not camera.is_position_in_frustum(point) or not _senses.is_clear_to_eyes(point):
		return 0.0
	var angle: float = rad_to_deg((-camera.global_basis.z).angle_to(point - camera.global_position))
	return clampf(remap(angle, 8.0, 40.0, 1.0, 0.25), 0.25, 1.0)
