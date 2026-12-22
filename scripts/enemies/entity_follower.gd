class_name EntityFollower
extends Node3D
## Footsteps behind the player that stop one step after theirs. Nothing is ever there to
## see: only steps, on the way the player really walked. Stopping without turning round is
## always safe, and after a while it is gone. Turning round to look is a gamble: mostly
## nobody is there, and now and then it is right in the player's face, and they are dead.
## Nothing in the game tells the player that. Scene: scenes/enemies/entity_follower.tscn,
## whose Body is what the player sees in the end. Numbers come from entity.gd.

## One step. `loudness` is 0 to 1. `surface` is the ground there, or null if not known.
signal stepped(place: Vector3, loudness: float, surface: FootstepSurface)
## The player went quiet, and a board creaks where it stands.
signal creaked(place: Vector3)
## It is not there any more, for whatever reason.
signal gone(place: Vector3)
## It is in the player's face. They die a moment later.
signal struck(place: Vector3)

enum Phase { GONE, FOLLOWING, STRIKING }

## The way the player walked is remembered in pieces this long, up to this far back.
const PIECE: float = 0.2
const TRAIL_METRES: float = 24.0
## Slower than this the player stands still, in metres per second.
const STILL_SPEED: float = 0.15
## Moving this many degrees off where they look, the player walks backwards.
const BACKWARDS: float = 110.0
## Metres walked until a new direction counts as the one they walk in.
const HEADING_METRES: float = 0.12
## Someone who turns bit by bit while walking has turned round when they look back at a
## place they came from this many metres ago or less.
const RETURN_METRES: float = 4.0
## It never comes nearer than this by its extra steps, in metres.
const CLOSEST: float = 1.0

var phase: Phase = Phase.GONE
## Seconds before it may come again.
var wait_left: float = 0.0
## How often it has come in this level. It walks closer each time.
var visits: int = 0
## It has made a step, so from now on turning round counts.
var is_there: bool = false

var _entity: Entity
var _player: PlayerController
var _senses: EntitySenses
var _footsteps: Footsteps
var _must_come: bool = false
var _must_kill: bool = false
var _look_left: float = 0.0

# Where the player walked: places, how far they had walked by then, and the ground.
var _trail: PackedVector3Array = []
var _trail_at: PackedFloat32Array = []
var _trail_ground: Array[FootstepSurface] = []
var _trail_heading: PackedVector3Array = []
var _walked: float = 0.0
var _last_feet: Vector3 = Vector3.INF
var _ground: FootstepSurface
## The direction the player walks in, level. Shorter than 1 while it is changing.
var _heading: Vector3 = Vector3.ZERO

## Where it is on that way.
var _at: float = 0.0
var _gap: float = 5.0
var _stay_left: float = 0.0
var _still: float = 0.0
var _quiet: float = 0.0
var _has_creaked: bool = false
var _outside: float = 0.0
var _since_step: float = 0.0
var _rhythm: float = 0.47
var _extra_steps: int = 0
var _step_left: float = -1.0
var _step_loudness: float = 0.0
var _strike_left: float = 0.0
var _is_for_another: bool = false

@onready var _body: Node3D = $Body
@onready var _light: OmniLight3D = $Body/Light
@onready var _light_energy: float = _light.light_energy


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_body.visible = false
	for hand: Node3D in [$Body/HandLeft, $Body/HandRight]:
		# Only posed.
		hand.set_physics_process(false)
		hand.top_level = false
		hand.visible = true
		(hand.get_node("Arm") as Node3D).visible = false
		for joint: Node in hand.find_children("Joint*", "Node3D"):
			(joint as Node3D).rotation.x = -0.3


func setup(entity: Entity, player: PlayerController, senses: EntitySenses) -> void:
	_entity = entity
	_player = player
	_senses = senses
	for child: Node in player.get_children():
		if child is Footsteps:
			_footsteps = child as Footsteps
	if _footsteps == null:
		push_warning("Entity: the Player has no Footsteps, so nothing follows them.")
	else:
		_ground = _footsteps.current_surface()
		_footsteps.stepped.connect(_on_player_stepped)
	start_afresh()


## The wait begins again, never shorter than what was left of it.
func start_afresh() -> void:
	wait_left = maxf(wait_left, randf_range(60.0, maxf(_entity.follow_shortest, 60.0)))


## Follows as soon as the player walks indoors, whatever their sanity.
func follow_soon(kills: bool) -> void:
	if phase == Phase.STRIKING:
		return
	_must_kill = _must_kill or kills
	if phase == Phase.GONE:
		_must_come = true
		_look_left = 0.0


## Asked for, and waiting for the player to walk. Other tricks make way.
func is_wanted() -> bool:
	return _must_come


func is_following() -> bool:
	return phase != Phase.GONE


## It has the player: nothing else may begin until it is over.
func is_striking() -> bool:
	return phase == Phase.STRIKING


## Gone this instant, and nothing asked for is still to come.
func vanish() -> void:
	_must_come = false
	_must_kill = false
	if phase == Phase.STRIKING:
		_player.let_go()
	_leave()


func describe() -> String:
	match phase:
		Phase.GONE:
			return "follower: " + ("coming when you walk" if _must_come else "free in %d s" % ceili(wait_left))
		Phase.STRIKING:
			return "follower: strikes"
	return "follower: %.1f m behind, %d s left%s%s, turned %d degrees" % [_walked - _at, ceili(_stay_left),
			", stopped" if _still > 0.0 else "", ", will kill" if _must_kill else "", roundi(_turned())]


## The way the player walks is always remembered, so it can start at any moment.
func _physics_process(delta: float) -> void:
	if _player == null:
		return
	_since_step += delta
	var feet: Vector3 = _player.global_position
	var moved: Vector3 = feet - _last_feet
	if _last_feet == Vector3.INF or moved.length() > 1.0:
		# The start, or put somewhere else.
		_trail.clear()
		_trail_at.clear()
		_trail_ground.clear()
		_trail_heading.clear()
		_heading = _look()
		_last_feet = feet
		_remember(feet)
		if phase == Phase.FOLLOWING:
			_leave()
		return
	var length: float = Vector2(moved.x, moved.z).length()
	if length < 0.0005 or not _player.is_on_floor():
		return
	_last_feet = feet
	_walked += length
	var way: Vector3 = Vector3(moved.x, 0.0, moved.z).normalized()
	if rad_to_deg(way.angle_to(_look())) < BACKWARDS:
		# Never made longer again, or it would hang on after turning right round.
		_heading = _heading.lerp(way, 1.0 - exp(-length / HEADING_METRES))
		if _heading.length() < 0.05:
			_heading = way
	if _walked - _trail_at[_trail_at.size() - 1] >= PIECE:
		_remember(feet)


func _process(_delta: float) -> void:
	if phase == Phase.STRIKING:
		_put_in_face()


## Called while the entity has no body.
func update(delta: float) -> void:
	wait_left = maxf(wait_left - delta, 0.0)
	match phase:
		Phase.GONE:
			_look_left -= delta
			if _look_left <= 0.0:
				_look_left = 0.25
				if _can_come():
					_come()
		Phase.FOLLOWING:
			_follow(delta)
		Phase.STRIKING:
			_strike_left -= delta
			if _strike_left <= 0.0:
				_leave()
				_entity.kill_player()


func _can_come() -> bool:
	if _footsteps == null or not _is_walking() or _entity.is_other_trick_on():
		return false
	if not _must_come and (not _entity.uses_follower or wait_left > 0.0 \
			or _entity.get_sanity() >= _entity.follow_sanity_below or _entity.get_sanity() <= _entity.follow_sanity_above):
		return false
	var gap: float = _next_gap()
	if _walked - _trail_at[0] < gap or _turned() > 60.0 or not _is_indoors():
		return false
	# It starts behind them, on a way that is still open.
	var place: Vector3 = _place_at(_walked - gap)
	return rad_to_deg(_look().angle_to(_flat(place - _player.global_position))) > 100.0 and _is_way_open(_walked - gap, _walked)


func _come() -> void:
	phase = Phase.FOLLOWING
	is_there = false
	_gap = _next_gap()
	_at = _walked - _gap
	visits += 1
	_must_come = false
	_stay_left = randf_range(_entity.follow_stay_shortest, maxf(_entity.follow_stay_longest, _entity.follow_stay_shortest))
	wait_left = randf_range(_entity.follow_shortest, maxf(_entity.follow_longest, _entity.follow_shortest))
	_still = 0.0
	_quiet = 0.0
	_outside = 0.0
	_has_creaked = false
	_extra_steps = 0
	_step_left = -1.0


func _next_gap() -> float:
	return maxf(_entity.follow_distance - _entity.follow_closer_metres * visits, _entity.follow_nearest)


func _follow(delta: float) -> void:
	if is_there and _turned() >= _entity.follow_turn_angle:
		_answer_turn()
		return
	_stay_left -= delta
	_outside = 0.0 if _is_indoors() else _outside + delta
	if _stay_left <= 0.0 or _outside > 1.0:
		_leave()
		return
	if _is_walking() or (_is_quiet() and _speed() >= STILL_SPEED):
		_still = 0.0
	else:
		_still += delta
		if _still >= _entity.follow_still_seconds:
			_leave()
			return
	if _is_quiet():
		# It stands still too, and one board gives it away.
		_step_left = -1.0
		_extra_steps = 0
		_quiet += delta
		if is_there and not _has_creaked and _quiet >= _entity.follow_creak_seconds:
			_has_creaked = true
			creaked.emit(_place_at(_at))
		return
	_quiet = 0.0
	if _step_left >= 0.0:
		_step_left -= delta
		if _step_left < 0.0:
			_step(_walked - _gap)
	elif is_there and _extra_steps > 0 and _still > 0.0 and _since_step >= _rhythm:
		_extra_steps -= 1
		_since_step = 0.0
		if _step(_at + _footsteps.walk_step):
			_entity.lose_sanity(_entity.sanity_lost_by_follow_step)


func _on_player_stepped(_point: Vector3, gait: PlayerController.Gait, _db: float) -> void:
	_ground = _footsteps.current_surface()
	if _since_step < 1.0:
		_rhythm = clampf(_since_step, 0.25, 0.8)
	_since_step = 0.0
	if phase != Phase.FOLLOWING or not _is_walking():
		return
	var runs: bool = gait == PlayerController.Gait.SPRINT
	_step_left = _entity.follow_step_delay + (randf_range(0.0, _entity.follow_run_unevenness) if runs else 0.0)
	var nearness: float = clampf(inverse_lerp(_entity.follow_distance, _entity.follow_nearest, _gap), 0.0, 1.0)
	_step_loudness = (_entity.follow_run_loudness if runs else _entity.follow_walk_loudness) * lerpf(0.75, 1.0, nearness)
	_extra_steps = 2 if visits >= _entity.follow_two_steps_from else 1
	_has_creaked = false


## One step along the way the player walked, up to this point of it. A door that was
## closed in between ends it: it does not walk through anything.
func _step(to: float) -> bool:
	to = clampf(to, _at, maxf(_at, _walked - CLOSEST))
	if not _is_way_open(_at, to):
		_leave()
		return false
	_at = to
	is_there = true
	stepped.emit(_place_at(_at), _step_loudness, _ground_at(_at))
	return true


## The first time the player turns round: nobody is there, or it is.
func _answer_turn() -> void:
	if not (_must_kill or randf() < _entity.follow_kill_chance):
		_leave()
		_entity.lose_sanity(_entity.sanity_lost_by_turning)
		return
	strike()
	_is_for_another = false
	struck.emit(_body.global_position)


## In the player's face this instant, and they die a moment later. Also for what reaches
## the player outside: then it is not the follower's doing, and it says nothing of its own.
func strike() -> void:
	if phase == Phase.STRIKING:
		return
	_is_for_another = true
	phase = Phase.STRIKING
	is_there = false
	_must_kill = false
	_must_come = false
	_step_left = -1.0
	_strike_left = _entity.follow_strike_seconds
	_player.hold_still(_entity.follow_strike_seconds + 0.2)
	_put_in_face()
	_body.visible = true


func _leave() -> void:
	var was_there: bool = is_there or (phase == Phase.STRIKING and not _is_for_another)
	_is_for_another = false
	phase = Phase.GONE
	is_there = false
	_must_kill = false
	_step_left = -1.0
	_body.visible = false
	if was_there:
		gone.emit(_place_at(_at))


## Straight in front of the eyes wherever they look, nearer where there is less room.
func _put_in_face() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_basis.z.normalized()
	var rush: float = 1.0 - pow(clampf(_strike_left / maxf(_entity.follow_strike_seconds, 0.01), 0.0, 1.0), 3.0)
	var distance: float = lerpf(0.95, 0.42, rush)
	for side: float in [-0.2, 0.0, 0.2]:
		var from: Vector3 = eye + camera.global_basis.x * side * 0.4
		var hit: Dictionary = _senses.first_hit(from, eye + forward * 1.2 + camera.global_basis.x * side, [])
		if not hit.is_empty():
			distance = minf(distance, (hit["position"] as Vector3 - eye).dot(forward) - 0.08)
	distance = maxf(distance, 0.14)
	# Closer and smaller looks the same, and fits.
	var size: float = minf(distance / 0.42, 1.0)
	# So near a wall, its light would turn the wall white.
	_light.light_energy = _light_energy * size * size
	_body.global_transform = Transform3D(camera.global_basis.orthonormalized().scaled(Vector3.ONE * size), eye + forward * distance)


# The player.

func _speed() -> float:
	var real: Vector3 = _player.get_real_velocity()
	return Vector2(real.x, real.z).length()


## On their feet and going forward or to the side.
func _is_walking() -> bool:
	return not _is_quiet() and _speed() >= STILL_SPEED and _player.is_on_floor() \
			and rad_to_deg(_flat(_player.get_real_velocity()).angle_to(_look())) < BACKWARDS


func _is_quiet() -> bool:
	var gait: PlayerController.Gait = _player.current_gait()
	return gait == PlayerController.Gait.CROUCH or gait == PlayerController.Gait.CRAWL


func _look() -> Vector3:
	return _flat(-_player.global_basis.z)


## Degrees between where the player looks and the direction they were walking in. A bend
## in the house is no turning: the direction goes round with them, and what is behind them
## is out of sight round the corner.
func _turned() -> float:
	var look: Vector3 = _look()
	var turned: float = rad_to_deg(look.angle_to(_heading))
	if phase != Phase.FOLLOWING or turned > 45.0:
		return turned
	# They go where they look: did they come round bit by bit, back the way they came? A
	# look aside just after a bend is not that.
	for metres: int in range(1, int(RETURN_METRES) + 1):
		var i: int = _trail_at.bsearch(_walked - metres)
		if i == 0 or i >= _trail.size():
			continue
		var back: float = rad_to_deg(_heading.angle_to(_trail_heading[i]))
		if back > turned and back >= _entity.follow_turn_angle and _senses.is_clear_to_eyes(_trail[i] + Vector3.UP * 1.3):
			turned = back
	return turned


## A roof overhead and walls round about: a porch is not indoors. Windows and open doors
## leave gaps, so not every way needs a wall.
func _is_indoors() -> bool:
	var from: Vector3 = _player.global_position + Vector3.UP * 1.3
	if _senses.first_hit(from, from + Vector3.UP * 12.0, []).is_empty():
		return false
	var walls: int = 0
	for i: int in 8:
		var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0)
		walls += int(not _senses.first_hit(from, from + way * 30.0, []).is_empty())
	return walls >= (6 if phase == Phase.GONE else 5)


# The way the player walked.

func _remember(feet: Vector3) -> void:
	_trail.append(feet)
	_trail_at.append(_walked)
	_trail_ground.append(_ground)
	_trail_heading.append(_heading)
	while _walked - _trail_at[0] > TRAIL_METRES:
		_trail.remove_at(0)
		_trail_at.remove_at(0)
		_trail_ground.remove_at(0)
		_trail_heading.remove_at(0)


func _place_at(at: float) -> Vector3:
	if _trail.is_empty():
		return _player.global_position
	var i: int = _trail_at.bsearch(at)
	if i >= _trail.size():
		var last: int = _trail.size() - 1
		var rest: float = _walked - _trail_at[last]
		return _trail[last].lerp(_player.global_position, clampf((at - _trail_at[last]) / rest, 0.0, 1.0)) if rest > 0.001 else _trail[last]
	if i == 0:
		return _trail[0]
	return _trail[i - 1].lerp(_trail[i], inverse_lerp(_trail_at[i - 1], _trail_at[i], at))


func _ground_at(at: float) -> FootstepSurface:
	return _trail_ground[clampi(_trail_at.bsearch(at), 0, _trail_ground.size() - 1)] if not _trail_ground.is_empty() else null


## Could it walk there without going through anything, such as a door closed since?
func _is_way_open(from: float, to: float) -> bool:
	var last: Vector3 = _place_at(from)
	var at: float = from
	while at < to:
		at = minf(at + PIECE, to)
		var next: Vector3 = _place_at(at)
		if not _senses.first_hit(last + Vector3.UP * 0.35, next + Vector3.UP * 0.35, []).is_empty():
			return false
		last = next
	return true


func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z).normalized()
