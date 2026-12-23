class_name EntityCeiling
extends Node3D
## The Crawler on the ceiling. When it has lost the player it now and then goes up a wall
## out of their sight and searches from the ceiling. A player who walks beneath without
## having found it with the flashlight has it land behind them; the beam makes it scuttle
## off across the ceiling and come down somewhere else. Three hits bring it down.
##
## Its place on the floor (the entity's own) goes on along the paths it always walks, and
## the body hangs from the ceiling above that place. So it stays on the floor of the house
## it is on, in the house, and off the stairs; at a doorway it comes down the wall to the
## lintel, passes beneath that and goes up again. A shut door it does not pass.
## The numbers are on Forms/Crawler, in the group Ceiling.

## It let go and landed here, behind the player.
signal dropped(place: Vector3)
## Its nails on the ceiling as it moves, now and then.
signal scratched(place: Vector3)
signal climbed(place: Vector3)

enum Phase { NONE, SEEKING, CLIMBING, HANGING, HUNTING, FLEEING, DESCENDING, DROPPING, FALLING, GATHERING }

const CLIMB_SECONDS: float = 0.8
const DROP_SECONDS: float = 0.5
const FALL_SECONDS: float = 0.35
## How far behind the player it lands.
const BEHIND: float = 2.0
## How fast the body goes up and down a wall where the ceiling changes, in m/s.
const WALL_SPEED: float = 4.0
## The lowest lintel it can pass beneath.
const LOWEST_LINTEL: float = 1.9
## It passes no steps: its way stays within this of the height it went up at.
const FLOOR_SLACK: float = 0.35
## It goes up beside a wall, and no nearer to the player than this.
const WALL_WITHIN: float = 1.1
const CLIMB_KEEP_AWAY: float = 3.0
const TRY_SECONDS: float = 0.25
const SEEK_SECONDS: float = 12.0
const LONGEST_WAY_TO_WALL: float = 16.0
## Seen by the player, it comes for them along the ceiling this long before it comes down.
const HUNT_SECONDS: float = 4.0
## It gets this long to find a place out of sight to come down.
const HIDE_SECONDS: float = 10.0

var phase: Phase = Phase.NONE

var _entity: Entity
var _player: PlayerController
var _senses: EntitySenses
var _navigation: EntityNavigation
var _mover: EntityMover
## This loss of the player has been rolled for.
var _has_rolled: bool = false
## Asked for: it does not give up looking for a place to go up.
var _must: bool = false
var _phase_time: float = 0.0
var _try_left: float = 0.0
var _rest_left: float = 0.0
var _up_left: float = 0.0
var _scratch_left: float = 0.0
## How high the body is above the place on the floor, when the phase began and now.
var _from_height: float = 0.0
var _height: float = 0.0
var _from_place: Vector3 = Vector3.ZERO
var _land_place: Vector3 = Vector3.ZERO
var _trail: PackedVector3Array = []
## The beam found it: after coming down it goes to where that came from.
var _has_fled: bool = false
## Its body goes where it hangs, and is put back on the floor once it no longer shows.
var _dissolving: EntityBody

@onready var _dust: CPUParticles3D = $Dust


func setup(entity: Entity, player: PlayerController, senses: EntitySenses, navigation: EntityNavigation, mover: EntityMover) -> void:
	_entity = entity
	_player = player
	_senses = senses
	_navigation = navigation
	_mover = mover


## It is off the floor, or just landed: this moves it, nothing else does.
func is_on() -> bool:
	return phase > Phase.SEEKING


func is_up() -> bool:
	return is_on() and phase != Phase.GATHERING


func is_fleeing() -> bool:
	return phase == Phase.FLEEING


func describe() -> String:
	if phase == Phase.NONE:
		return ""
	return ["", "looks for a wall to go up", "going up a wall", "on the ceiling", "coming along the ceiling", "fleeing over the ceiling", "coming down", "dropping", "falling", "gathering itself"][phase]


## It sees or saw the player: losing them again is rolled for again.
func saw_player() -> void:
	_has_rolled = false


## It has lost the player and begins to search: one roll for each time.
func lost_player() -> void:
	var crawler: EntityCrawler = _entity.form as EntityCrawler
	if crawler == null or not crawler.climbs_ceiling or _has_rolled or phase != Phase.NONE:
		return
	_has_rolled = true
	if randf() < crawler.ceiling_chance:
		_go(Phase.SEEKING)


## It goes up as soon as it can out of sight, whatever the chance. For testing and story.
func ask() -> void:
	if _entity.form is EntityCrawler and phase <= Phase.SEEKING:
		_must = true
		if phase == Phase.NONE:
			_go(Phase.SEEKING)


## While it searches on the floor: heads for a place to go up. False: it has none in mind.
func drive_search(delta: float) -> bool:
	if phase != Phase.SEEKING:
		return false
	_phase_time += delta
	_try_left -= delta
	if _phase_time > SEEK_SECONDS and not _must:
		_go(Phase.NONE)
		return false
	if not _mover.has_arrived() or _try_left > 0.0:
		return true
	_try_left = TRY_SECONDS
	if _can_go_up_at(_entity.global_position):
		_mover.stop()
		_from_height = _entity.body_height()
		_has_fled = false
		_go(Phase.CLIMBING)
		climbed.emit(_entity.global_position)
		return true
	for _try: int in 8:
		var spot: Vector3 = _place_by_wall()
		if spot == Vector3.INF or not _can_go_up_at(spot):
			continue
		var way: PackedVector3Array = _navigation.path(_entity.global_position, spot)
		if way.is_empty() or way[way.size() - 1].distance_to(spot) > 0.4 or EntityNavigation.path_length(way) > LONGEST_WAY_TO_WALL or _has_shut_door(way):
			continue
		_mover.stop()
		_mover.go_to(spot)
		break
	return true


## Nothing holds it any more: it falls where it hangs. Staggered, or sent off.
func fall() -> void:
	if not is_up() or phase == Phase.FALLING:
		return
	_mover.stop()
	_from_height = _height
	_go(Phase.FALLING)


## At once as if it had never been up.
func reset() -> void:
	if phase == Phase.NONE and _dissolving == null:
		return
	var body: EntityBody = _dissolving if _dissolving != null else _entity.form.body
	_dissolving = null
	_must = false
	_finish(body)


func _process(_delta: float) -> void:
	if _entity == null:
		return
	if phase != Phase.NONE and not _entity.is_physical:
		if is_on():
			_dissolving = _entity.form.body
		phase = Phase.NONE
		_must = false
	if _dissolving != null and not _dissolving.visible:
		reset()
	if phase == Phase.SEEKING and not _entity.is_searching():
		_go(Phase.NONE)
		_must = false


## Every physics step while it is on, in place of its walking.
func update(delta: float, sees: bool) -> void:
	_phase_time += delta
	_try_left -= delta
	_senses.eye_height = maxf(_height - 0.5, 0.5) if is_up() else _entity.form.eye_height
	match phase:
		Phase.CLIMBING, Phase.DESCENDING:
			_climb()
		Phase.DROPPING:
			_drop()
		Phase.FALLING:
			var part: float = clampf(_phase_time / FALL_SECONDS, 0.0, 1.0)
			_pose(lerpf(_from_height, _senses.floor_offset(), part * part), 1.0 - part)
			if part >= 1.0:
				_finish(_entity.form.body)
		Phase.GATHERING:
			_gather(delta)
		Phase.HANGING, Phase.HUNTING, Phase.FLEEING:
			_crawl(delta, sees)


func _crawl(delta: float, sees: bool) -> void:
	var crawler: EntityCrawler = _entity.form as EntityCrawler
	_entity.is_lit = _is_lit(crawler)
	crawler.body.shake = 0.35 if _entity.is_lit else 0.0
	_up_left -= delta
	var speed: float = crawler.investigate_speed
	if _entity.is_lit and phase != Phase.FLEEING:
		_has_fled = true
		_go(Phase.FLEEING)
		_mover.stop()
	elif phase == Phase.HANGING and _entity.state == Entity.State.CHASE:
		_go(Phase.HUNTING)
		_mover.stop()
	if phase != Phase.FLEEING and not _entity.is_held_by_lamp and _is_player_beneath(crawler):
		var place: Vector3 = _place_behind()
		if place != Vector3.INF:
			_land_place = place
			_from_place = _entity.global_position
			_from_height = _height
			_mover.stop()
			_go(Phase.DROPPING)
			return
	match phase:
		Phase.HANGING:
			if _up_left <= 0.0 and _try_left <= 0.0:
				_try_left = TRY_SECONDS
				if _is_hidden_at(_entity.global_position, _height):
					_come_down()
					return
				if _up_left < -HIDE_SECONDS:
					_entity.give_up_hunt()
					return
			if _mover.has_arrived() or _mover.is_at_door:
				_rest_left -= delta
				if _rest_left <= 0.0:
					_rest_left = randf_range(0.8, 2.5)
					_pick(_entity.last_seen_place(), _entity.search_distance)
		Phase.HUNTING:
			speed = crawler.chase_speed
			if sees:
				_entity.remember_player_place()
			if _try_left <= 0.0:
				_try_left = TRY_SECONDS
				if _is_hidden_at(_entity.global_position, _height) or _phase_time > HUNT_SECONDS:
					_come_down()
					return
				_pick_toward(_entity.last_seen_place())
		Phase.FLEEING:
			speed = crawler.chase_speed
			if _entity.is_lit:
				_entity.remember_player_place()
			if _try_left <= 0.0:
				_try_left = TRY_SECONDS
				var is_hidden: bool = not _entity.is_lit and _is_hidden_at(_entity.global_position, _height)
				if (_phase_time > crawler.ceiling_flee_seconds and is_hidden) or (_phase_time > HIDE_SECONDS and not _entity.is_lit):
					_come_down()
					return
				if _mover.has_arrived() or _mover.is_at_door or (_entity.is_lit and _is_place_lit(_mover_goal(), crawler)):
					_pick_away(crawler)
	_walk(delta, speed)


## Along its way over the ceiling: down to a lintel before it, up again behind it.
func _walk(delta: float, speed: float) -> void:
	# It never opens a door from up there.
	_mover.door_seconds = INF
	var here: Vector3 = _entity.global_position
	var wanted: float = _ceiling_over(here)
	for point: Vector3 in _mover.points_ahead(0.8):
		wanted = minf(wanted, _ceiling_over(point) + point.y - here.y)
	for point: Vector3 in _trail:
		if Vector2(point.x - here.x, point.z - here.z).length() < 0.7:
			wanted = minf(wanted, _ceiling_over(point) + point.y - here.y)
	if wanted < INF:
		_height = move_toward(_height, wanted, WALL_SPEED * delta)
	if _entity.is_held_by_lamp:
		speed = 0.0
	elif wanted < INF and _height > wanted + 0.1:
		# Down the wall first.
		speed = 0.0
	speed *= _entity.flinch_factor()
	var direction: Vector3 = _mover.advance(delta, speed) if speed > 0.0 else Vector3.ZERO
	if direction != Vector3.ZERO:
		if _trail.is_empty() or _trail[_trail.size() - 1].distance_to(_entity.global_position) > 0.2:
			_trail.append(_entity.global_position)
			if _trail.size() > 6:
				_trail.remove_at(0)
		_scratch_left -= delta
		if _scratch_left <= 0.0:
			_scratch_left = randf_range(1.5, 4.0)
			var place: Vector3 = _entity.global_position + Vector3.UP * _height
			_dust.global_position = place + Vector3.DOWN * 0.05
			_dust.restart()
			scratched.emit(place)
	_entity.turn_to(direction, delta)
	_pose(_height, 1.0)


func _climb() -> void:
	var part: float = clampf(_phase_time / CLIMB_SECONDS, 0.0, 1.0)
	if phase == Phase.CLIMBING:
		_height = lerpf(_from_height, _ceiling_over(_entity.global_position), part)
		_pose(_height, part)
		if part >= 1.0:
			_must = false
			_up_left = (_entity.form as EntityCrawler).ceiling_seconds
			_scratch_left = randf_range(1.5, 4.0)
			_rest_left = 0.0
			_trail.clear()
			_go(Phase.HANGING)
		return
	_height = lerpf(_from_height, _senses.floor_offset(), part)
	_pose(_height, 1.0 - part)
	if part >= 1.0:
		_finish(_entity.form.body)
		if _has_fled:
			_entity.go_where_it_saw_them()


func _come_down() -> void:
	_mover.stop()
	_from_height = _height
	_go(Phase.DESCENDING)


func _drop() -> void:
	var part: float = clampf(_phase_time / DROP_SECONDS, 0.0, 1.0)
	_entity.global_position = _from_place.lerp(_land_place, part)
	_height = lerpf(_from_height + _from_place.y, _land_place.y + _senses.floor_offset(), part * part) - _entity.global_position.y
	_pose(_height, 1.0 - minf(part * 1.4, 1.0))
	if part < 1.0:
		return
	_mover.stop()
	_go(Phase.GATHERING)
	_entity.begin_chase()
	dropped.emit(_land_place)


func _gather(delta: float) -> void:
	_entity.face_player(delta)
	_entity.form.body.shake = 0.6
	_pose(_senses.floor_offset(), 0.0)
	if _phase_time >= (_entity.form as EntityCrawler).ceiling_gather_seconds:
		_finish(_entity.form.body)


func _go(next: Phase) -> void:
	phase = next
	_phase_time = 0.0
	_try_left = 0.0


## Back on the floor, the right way up.
func _finish(body: EntityBody) -> void:
	phase = Phase.NONE
	_height = 0.0
	_trail.clear()
	body.hang = 0.0
	body.shake = 0.0
	body.position.y = _senses.floor_offset()
	_senses.eye_height = _entity.form.eye_height


func _pose(height: float, hang: float) -> void:
	_height = height
	var body: EntityBody = _entity.form.body
	body.position.y = height
	body.hang = hang


## Metres from a place on its paths to what is overhead, or INF. Lights do not count.
func _ceiling_over(point: Vector3) -> float:
	var skipped: Array[RID] = []
	for _try: int in 4:
		var hit: Dictionary = _senses.first_hit(point + Vector3.UP * 0.4, point + Vector3.UP * 7.0, skipped)
		if hit.is_empty():
			return INF
		if not hit["collider"] is LightFixture:
			return (hit["position"] as Vector3).y - point.y
		skipped.append(hit["rid"] as RID)
	return INF


func _is_ceiling_right(point: Vector3) -> bool:
	var crawler: EntityCrawler = _entity.form as EntityCrawler
	var height: float = _ceiling_over(point)
	return height >= crawler.ceiling_least_height and height <= crawler.ceiling_most_height \
			and not _navigation.is_up(point) and not _navigation.is_on_outdoor_map(point)


## A place to stand by one of the walls around it, through an open doorway perhaps, or INF.
func _place_by_wall() -> Vector3:
	var from: Vector3 = _entity.global_position + Vector3.UP * 1.2
	var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	var hit: Dictionary = _senses.first_hit(from, from + way * LONGEST_WAY_TO_WALL, [])
	if hit.is_empty():
		return Vector3.INF
	return _navigation.closest((hit["position"] as Vector3) + (hit["normal"] as Vector3) * 0.55 + Vector3.DOWN * 1.2)


func _can_go_up_at(spot: Vector3) -> bool:
	if spot.distance_to(_player.global_position) < CLIMB_KEEP_AWAY or not _is_ceiling_right(spot):
		return false
	var is_by_wall: bool = false
	for turn: int in 8:
		var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 8.0)
		var hit: Dictionary = _senses.first_hit(spot + Vector3.UP * 2.0, spot + Vector3.UP * 2.0 + way * WALL_WITHIN, [])
		if not hit.is_empty() and not EntitySenses.is_furniture(hit["collider"] as Node):
			is_by_wall = true
			break
	return is_by_wall and _is_hidden_at(spot, _ceiling_over(spot))


## No part of a body between the floor here and this height can be seen, even by turning round.
func _is_hidden_at(spot: Vector3, height: float) -> bool:
	var up: float = 0.2
	while up < height + 0.5:
		var at: Vector3 = spot + Vector3.UP * minf(up, height - 0.1)
		for side: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			if _senses.is_clear_to_eyes(at + side * 0.7):
				return false
		up += 0.5
	return true


func _is_lit(crawler: EntityCrawler) -> bool:
	var at: Vector3 = _entity.global_position + Vector3.UP * _height
	var ahead: Vector3 = -_entity.global_basis.z * 0.45
	for point: Vector3 in [at + Vector3.DOWN * 0.15, at + Vector3.DOWN * 0.6, at + ahead + Vector3.DOWN * 0.3, at - ahead + Vector3.DOWN * 0.3]:
		if _senses.is_light_on(point, crawler.light_reach, _entity.light_angle, _entity.light_weakest_charge):
			return true
	return false


func _is_place_lit(place: Vector3, crawler: EntityCrawler) -> bool:
	var height: float = _ceiling_over(place)
	return height < INF and _senses.is_light_on(place + Vector3.UP * (height - 0.3), crawler.light_reach, _entity.light_angle, _entity.light_weakest_charge)


func _is_player_beneath(crawler: EntityCrawler) -> bool:
	var gap: Vector3 = _player.global_position - _entity.global_position
	return Vector2(gap.x, gap.z).length() < crawler.ceiling_drop_radius and absf(gap.y) < 1.0 \
			and _senses.is_clear_to_eyes(_entity.global_position + Vector3.UP * (_height - 0.3))


## A place on the floor behind the player to land, or Vector3.INF.
func _place_behind() -> Vector3:
	var look: Vector3 = _player.get_node("Head").global_basis.z * Vector3(1, 0, 1)
	if look.length() < 0.05:
		return Vector3.INF
	look = look.normalized()
	var feet: Vector3 = _navigation.closest(_player.global_position)
	for far: float in [BEHIND, BEHIND * 0.8]:
		for turn: float in [0.0, 25.0, -25.0, 50.0, -50.0, 75.0, -75.0]:
			var wanted: Vector3 = _player.global_position + look.rotated(Vector3.UP, deg_to_rad(turn)) * far
			var place: Vector3 = _navigation.closest(wanted)
			var off: Vector3 = place - wanted
			if Vector2(off.x, off.z).length() > 0.25 or absf(place.y - feet.y) > FLOOR_SLACK or not _senses.is_clear_to_eyes(place + Vector3.UP * 0.6):
				continue
			if EntityNavigation.path_length(_navigation.path(place, feet)) < far * 1.5:
				return place
	return Vector3.INF


func _mover_goal() -> Vector3:
	var ahead: PackedVector3Array = _mover.points_ahead(12.0)
	return _entity.global_position if ahead.is_empty() else ahead[ahead.size() - 1]


func _pick(around: Vector3, reach: float) -> void:
	for _try: int in 8:
		var spot: Vector3 = _navigation.random_point_near(around, reach)
		if _is_way_right(spot, reach * 2.5):
			_mover.stop()
			_mover.go_to(spot)
			return


func _pick_toward(place: Vector3) -> void:
	var spot: Vector3 = _navigation.closest(place)
	if _is_way_right(spot, 20.0):
		_mover.go_to(spot)


## Out of the beam and as far off as it can, out of sight for choice.
func _pick_away(crawler: EntityCrawler) -> void:
	var best: Vector3 = Vector3.INF
	var best_score: float = -INF
	for _try: int in 10:
		var spot: Vector3 = _navigation.random_point_near(_entity.global_position, 11.0)
		if spot.distance_to(_entity.global_position) < 3.0 or not _is_way_right(spot, 18.0) or _is_place_lit(spot, crawler):
			continue
		var score: float = spot.distance_to(_player.global_position)
		if _is_hidden_at(spot, _ceiling_over(spot)):
			score += 12.0
		if score > best_score:
			best_score = score
			best = spot
	if best != Vector3.INF:
		_mover.stop()
		_mover.go_to(best)


## It can get there without the floor: a ceiling all the way, no steps, no shut door.
func _is_way_right(spot: Vector3, longest: float) -> bool:
	if not _is_ceiling_right(spot):
		return false
	var here: Vector3 = _entity.global_position
	var way: PackedVector3Array = _navigation.path(here, spot)
	if way.size() < 2 or way[way.size() - 1].distance_to(spot) > 0.4 or EntityNavigation.path_length(way) > longest or _has_shut_door(way):
		return false
	var most: float = (_entity.form as EntityCrawler).ceiling_most_height
	for index: int in range(1, way.size()):
		var steps: int = maxi(ceili(way[index - 1].distance_to(way[index]) / 0.4), 1)
		for step: int in range(1, steps + 1):
			var point: Vector3 = way[index - 1].lerp(way[index], float(step) / steps)
			var height: float = _ceiling_over(point)
			if absf(point.y - here.y) > FLOOR_SLACK or height < LOWEST_LINTEL or height > most or _navigation.is_on_outdoor_map(point):
				return false
	return true


func _has_shut_door(way: PackedVector3Array) -> bool:
	for door: Door in _navigation.doors:
		if not is_instance_valid(door) or door.is_open:
			continue
		for index: int in range(1, way.size()):
			if EntityMover._crosses(door, way[index - 1], way[index]):
				return true
	return false
