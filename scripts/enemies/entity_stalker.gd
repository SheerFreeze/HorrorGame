class_name EntityStalker
extends Node3D
## What watches the player outside. It keeps to cover that is really there: behind tree
## trunks, low in the tall grass, round the corners of buildings. It comes nearer from
## cover to cover, and only ever moves where the player cannot see it. Now and then it
## lets itself be seen; looked at, it stays a moment, slips back, and starts again
## further off on another side. Each time it is not noticed it comes closer, and in the
## end it reaches a player in the open and kills them. In the grass or near a building
## it uses the short way to begin a hunt instead. Scene: scenes/enemies/entity_stalker.tscn.
## Numbers come from entity.gd, group Outside.

## It shows itself from cover. `cover` is Trees, Grass, Corner, Open or Decoy.
signal appeared(place: Vector3, cover: StringName)
## Unseen, it has reached the next cover.
signal moved(place: Vector3, cover: StringName)
## The player has looked at it. It stays for a moment.
signal spotted(place: Vector3)
## It is back out of sight after being looked at.
signal slipped_back(place: Vector3)
## It moves through the tall grass, about every 1.5 m.
signal grass_parted(place: Vector3)
## It reached the player. They die a moment later, with `caught`.
signal struck(place: Vector3)
## It is not out there any more, for whatever reason.
signal gone(place: Vector3)

enum Phase { AWAY, HIDING, SHOWING, MOVING, HELD, SLIPPING, DECOY, STRIKING }
enum Kind { OPEN, TREES, GRASS, CORNER, DECOY }

const KIND_NAMES: Array[StringName] = [&"Open", &"Trees", &"Grass", &"Corner", &"Decoy"]
## Half of what the player's screen shows from side to side, in degrees, and a bit over.
const VIEW_ANGLE: float = 63.0
const HEIGHT: float = 2.1
## Low in the grass. To show itself there it comes to the edge, if that is this near.
const LOW: float = 1.1
const GRASS_EDGE_FARTHEST: float = 14.0
## Half its width, turned sideways as it keeps behind things.
const HALF_WIDTH: float = 0.11
## Looking this far through tall grass shows nothing, in metres.
const GRASS_HIDES: float = 2.5
## Tall grass when its tiles cannot be measured, as in a run without a screen.
const GRASS_TILE: float = 25.0
const GRASS_TOP: float = 2.6
const PARTING_METRES: float = 1.5
const OUTDOORS_SECONDS: float = 1.0
const INDOORS_SECONDS: float = 1.0
const LEAN_SPEED: float = 1.2


## Something to keep behind.
class Cover:
	var kind: Kind = Kind.TREES
	## The middle of a trunk, the corner of a wall, or a place in the grass.
	var at: Vector3 = Vector3.ZERO
	var is_round: bool = false
	var radius: float = 0.3
	## A corner: out of the wall it stands against, and along that wall past the corner.
	var wall: Vector3 = Vector3.ZERO
	var past: Vector3 = Vector3.ZERO
	var height: float = 3.0


var phase: Phase = Phase.AWAY
## Seconds outside before it may come again.
var wait_left: float = 0.0
## How often in a row it came as near as it meant to without being looked at.
var unnoticed: int = 0
## How often it has been out there in this level, decoys too.
var visits: int = 0
var is_player_outdoors: bool = false
## Where it is, at ground level, and how tall it holds itself.
var place: Vector3 = Vector3.ZERO
var stance: float = HEIGHT
var kind: Kind = Kind.OPEN
## This time it comes no nearer than this to the player, in metres.
var reach: float = 0.0

var _entity: Entity
var _player: PlayerController
var _senses: EntitySenses
var _navigation: EntityNavigation
var _covers: Array[Cover] = []
var _grass: Array[Rect2] = []
var _grass_bounds: Rect2 = Rect2()
var _grass_top: float = GRASS_TOP
var _buildings: Array[Rect2] = []
var _tree_rids: Dictionary[RID, bool] = {}
var _cover: Cover
var _goal: Cover
var _must_come: bool = false
var _must_reach: bool = false
var _try_left: float = 0.0
var _outdoors_check_left: float = 0.0
var _outside: float = 0.0
var _inside: float = 0.0
var _pause_left: float = 0.0
var _show_left: float = 0.0
var _held_left: float = 0.0
var _looked: float = 0.0
var _has_shown_here: bool = false
var _is_leaving: bool = false
var _leaving_for: float = 0.0
var _went_unnoticed: bool = false
var _is_sinking: bool = false
var _sunk: float = 0.0
var _slip_to: Vector3 = Vector3.ZERO
var _side: float = 1.0
var _last_side: Vector3 = Vector3.ZERO
var _starts_far: bool = false
var _out_for: float = 0.0
var _parted: float = 0.0
var _decoy_seen: bool = false
var _is_visible_now: bool = false
var _is_looked_at: bool = false
var _stir: float = 0.0
var _stuck: float = 0.0
var _idle: int = 0

@onready var _shape: Node3D = $Shape
@onready var _decoy: Node3D = $Decoy
@onready var _grass_stir: Node3D = $Grass


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_hide_all()


func setup(entity: Entity, player: PlayerController, senses: EntitySenses, navigation: EntityNavigation) -> void:
	_entity = entity
	_player = player
	_senses = senses
	_navigation = navigation
	_find_cover()
	start_afresh()


## The wait begins again, never shorter than what was left of it.
func start_afresh() -> void:
	wait_left = maxf(wait_left, randf_range(_entity.stalk_shortest, maxf(_entity.stalk_longest, _entity.stalk_shortest)))


## Comes as soon as the player is outside, whatever else. `reaches`: this time it comes
## all the way.
func come_soon(reaches: bool) -> void:
	if phase == Phase.STRIKING:
		return
	_must_reach = _must_reach or reaches
	if phase == Phase.AWAY:
		_must_come = true
		_try_left = 0.0
	elif reaches:
		reach = 0.0


## Asked for, and waiting for the player to be outside.
func is_wanted() -> bool:
	return _must_come


## It is out there somewhere, or a decoy is.
func is_out() -> bool:
	return phase != Phase.AWAY


func is_striking() -> bool:
	return phase == Phase.STRIKING


## Gone this instant, and nothing asked for is still to come.
func vanish() -> void:
	_must_come = false
	_must_reach = false
	_end()


func describe() -> String:
	var where: String = "you are outside" if is_player_outdoors else "you are indoors"
	match phase:
		Phase.AWAY:
			return "stalker: " + ("coming when you are outside" if _must_come and not is_player_outdoors else "free in %d s outside" % ceili(wait_left)) + ", " + where
		Phase.DECOY:
			return "stalker: only a decoy, %.0f m away" % _distance()
		Phase.STRIKING:
			return "stalker: strikes"
	var doing: String = ["", "hides", "shows itself", "moves", "was spotted and stays", "slips back", "", ""][phase]
	return "stalker: %s (%s), %.0f m away, comes to %.0f m%s%s, unnoticed %d times" % [doing, String(KIND_NAMES[kind]).to_lower(), _distance(), reach,
			", you could see it" if _is_visible_now else "", ", leaving" if _is_leaving else "", unnoticed]


## Called while the entity has no body.
func update(delta: float) -> void:
	_watch_player(delta)
	if phase == Phase.AWAY:
		if is_player_outdoors:
			wait_left = maxf(wait_left - delta, 0.0)
		_try_left -= delta
		if _try_left <= 0.0:
			_try_left = 0.5
			if _can_come():
				_come()
		return
	if phase == Phase.STRIKING:
		return
	_out_for += delta
	_measure_sight(delta)
	if phase == Phase.DECOY:
		_stand_as_decoy()
		return
	if _inside >= INDOORS_SECONDS or _out_for > _entity.stalk_give_up_seconds:
		_is_leaving = true
	if _is_leaving and phase != Phase.HELD and phase != Phase.SLIPPING:
		_leaving_for += delta
		if not _is_seen(place, stance, _entity.stalk_view_margin):
			if _went_unnoticed:
				unnoticed += 1
			_end()
			return
		if _leaving_for > 15.0:
			_slip_away()
	match phase:
		Phase.HIDING:
			_hide(delta)
		Phase.SHOWING:
			_show_itself(delta)
		Phase.MOVING:
			_move(delta)
		Phase.HELD:
			_held_left -= delta
			if _held_left <= 0.0:
				_slip_away()
		Phase.SLIPPING:
			_slip(delta)
	_pose(delta)


# Coming and going.

func _can_come() -> bool:
	if not is_player_outdoors or _outside < OUTDOORS_SECONDS or _entity.is_other_trick_on():
		return false
	return _must_come or (_entity.uses_stalker and wait_left <= 0.0)


func _come() -> void:
	var eye: Vector3 = _senses.player_eyes()
	var feet: Vector3 = _player.global_position
	if not _must_come and randf() < _entity.stalk_decoy_chance:
		var spot: Vector3 = _find_open_place(feet, _entity.stalk_decoy_nearest, _entity.stalk_decoy_farthest)
		if spot != Vector3.INF and _is_in_grass(spot):
			spot = Vector3.INF
		if spot != Vector3.INF:
			_begin(Kind.DECOY, spot, HEIGHT)
			phase = Phase.DECOY
			_decoy_seen = false
			appeared.emit(place, KIND_NAMES[Kind.DECOY])
		return
	reach = 0.0 if _must_reach else maxf(_entity.stalk_first_reach - _entity.stalk_closer_metres * unnoticed, 0.0)
	var nearest: float = _entity.stalk_start_nearest
	var farthest: float = maxf(_entity.stalk_start_farthest, nearest)
	if _starts_far:
		nearest = lerpf(nearest, farthest, 0.6)
	var found: Cover = _pick_cover(feet, eye, nearest, farthest, Vector3.INF, true)
	if found != null:
		_cover = found
		_begin(found.kind, _hide_place(found, eye), _hide_stance(found))
	else:
		# Nothing to stand behind out there: it starts too far off to be made out.
		var spot: Vector3 = _find_open_place(feet, maxf(farthest, _entity.stalk_sight_distance + 2.0), maxf(farthest, _entity.stalk_sight_distance + 8.0), true)
		if spot == Vector3.INF:
			return
		_cover = null
		_begin(Kind.OPEN, spot, HEIGHT)
	phase = Phase.HIDING
	_pause_left = randf_range(_entity.stalk_pause_shortest, maxf(_entity.stalk_pause_longest, _entity.stalk_pause_shortest))
	_starts_far = false
	_last_side = _flat(place - feet)


func _begin(what: Kind, at: Vector3, tall: float) -> void:
	kind = what
	place = at
	stance = tall
	visits += 1
	_must_come = false
	_has_shown_here = false
	_is_leaving = false
	_leaving_for = 0.0
	_went_unnoticed = false
	_is_sinking = false
	_sunk = 0.0
	_looked = 0.0
	_out_for = 0.0
	_parted = 0.0
	_stuck = 0.0
	_idle = 0
	_goal = null
	_side = 1.0 if randf() < 0.5 else -1.0
	wait_left = randf_range(_entity.stalk_shortest, maxf(_entity.stalk_longest, _entity.stalk_shortest))
	_pose(0.0)


func _end() -> void:
	var was_out: bool = phase != Phase.AWAY
	phase = Phase.AWAY
	_cover = null
	_goal = null
	_is_leaving = false
	_is_visible_now = false
	_is_looked_at = false
	_must_reach = false
	_hide_all()
	if was_out:
		gone.emit(place)


func _hide_all() -> void:
	_shape.visible = false
	_decoy.visible = false
	_grass_stir.visible = false


## The post that is only a post. It goes once the player has looked at it and away again.
func _stand_as_decoy() -> void:
	if _is_looked_at:
		_decoy_seen = true
	_decoy.visible = true
	_decoy.global_position = place
	if (_decoy_seen or _out_for > _entity.stalk_decoy_seconds or _inside >= INDOORS_SECONDS) and not _is_seen(place, HEIGHT, _entity.stalk_view_margin):
		_end()


# In cover.

func _hide(delta: float) -> void:
	var eye: Vector3 = _senses.player_eyes()
	if _cover != null:
		# It keeps the cover between itself and the player as they walk.
		var wanted: Vector3 = _hide_place(_cover, eye)
		if _is_visible_now and not _cover.is_round and _cover.kind == Kind.CORNER:
			# They are coming round the corner: further back along the wall.
			for back: float in [1.6, 3.0, 5.0]:
				wanted = _cover.at + _cover.wall * 0.45 - _cover.past * back
				if not _is_in_sight(wanted, stance, eye, HALF_WIDTH + 0.03):
					break
		if wanted.distance_to(place) > 0.02:
			_step(wanted, _entity.stalk_slip_speed * 0.5, delta, _hide_stance(_cover))
	_pause_left -= delta
	if _pause_left > 0.0 or _is_leaving:
		return
	_pause_left = randf_range(_entity.stalk_pause_shortest, maxf(_entity.stalk_pause_longest, _entity.stalk_pause_shortest))
	var distance: float = _distance()
	var feet: Vector3 = _player.global_position
	var near_as: float = reach
	if _is_close_country(feet):
		if _wants_hunt(feet):
			near_as = minf(reach, _entity.stalk_hunt_distance * 0.5)
			if distance <= _entity.stalk_hunt_distance and not _is_visible_now:
				# Near enough, and they have not seen it: now it hunts.
				var from: Vector3 = place
				_end()
				_entity.take_form_at(from)
				return
	elif reach <= _entity.stalk_strike_distance and distance <= _entity.stalk_strike_distance:
		# Beside or behind them, the moment they do not see it.
		_pause_left = 0.0
		_strike()
		return
	if distance <= near_as + 1.0:
		# As near as it comes this time.
		if _can_show() and not _has_shown_here:
			_start_showing()
		else:
			_went_unnoticed = true
			_is_leaving = true
		return
	if _can_show() and not _has_shown_here and randf() < _entity.stalk_show_chance:
		_start_showing()
		return
	var closer: float = maxf(distance - _entity.stalk_step_least, 0.0)
	_goal = _pick_cover(feet, eye, near_as, closer, place, false, 1.0)
	if _goal == null:
		# Nothing near enough: a longer way, if there is one.
		_goal = _pick_cover(feet, eye, near_as, closer, place, false, 2.0)
	if _goal != null or not _is_close_country(feet):
		# With no cover on the way, it crosses the open while nobody looks.
		phase = Phase.MOVING
		_idle = 0
	else:
		# Among buildings with nothing nearer to keep behind: after a while it goes, and
		# comes again from somewhere else.
		_idle += 1
		if _idle >= 4:
			_is_leaving = true


## Where the player is now, it can begin a hunt from cover.
func _wants_hunt(feet: Vector3) -> bool:
	return _entity.stalk_hunts_from_cover and _entity.can_hunt and _navigation.is_on_outdoor_map(feet)


func _can_show() -> bool:
	return _cover != null and _can_lean_out(_cover, _senses.player_eyes()) and _distance() < _entity.stalk_sight_distance - 5.0


## Would something standing here be seen now? For a hunt that begins outside.
func would_be_seen(spot: Vector3) -> bool:
	return _is_seen(spot, 1.6, _entity.stalk_view_margin + 15.0)


func _start_showing() -> void:
	phase = Phase.SHOWING
	_has_shown_here = true
	_show_left = _entity.stalk_show_seconds
	appeared.emit(place, KIND_NAMES[kind])


## Leans out, stays, and goes back in. All of it may be seen: that is what it is for.
func _show_itself(delta: float) -> void:
	var eye: Vector3 = _senses.player_eyes()
	_show_left -= delta
	var out: bool = _show_left > 0.0 and not _is_leaving
	var wanted: Vector3 = _peek_place(_cover, eye) if out else _hide_place(_cover, eye)
	var tall: float = _peek_stance(_cover) if out else _hide_stance(_cover)
	if _cover.kind == Kind.GRASS:
		# Through the grass to its edge and back: the grass parts, and it rises only there.
		var before: Vector3 = place
		place = place.move_toward(wanted, _entity.stalk_speed * delta)
		_parted += before.distance_to(place)
		if _parted >= PARTING_METRES:
			_parted = 0.0
			grass_parted.emit(place)
		if place.distance_to(wanted) > 0.5:
			tall = LOW
	else:
		place = place.move_toward(wanted, LEAN_SPEED * delta)
	stance = move_toward(stance, tall, LEAN_SPEED * 1.5 * delta)
	if not out and place.distance_to(wanted) < 0.02 and is_equal_approx(stance, tall):
		phase = Phase.HIDING
		_pause_left = randf_range(_entity.stalk_pause_shortest, maxf(_entity.stalk_pause_longest, _entity.stalk_pause_shortest))


# From cover to cover.

func _move(delta: float) -> void:
	var eye: Vector3 = _senses.player_eyes()
	var feet: Vector3 = _player.global_position
	var target: Vector3
	var tall: float = HEIGHT
	if _goal != null:
		if not _is_usable(_goal, eye):
			_goal = null
			phase = Phase.HIDING
			_pause_left = 0.3
			return
		target = _hide_place(_goal, eye)
		tall = _hide_stance(_goal)
	else:
		if _is_close_country(feet) and _wants_hunt(feet):
			# They went in among things: from here on it wants cover again.
			_settle(null, Kind.GRASS if _is_in_grass(place) else Kind.OPEN)
			return
		var stop: float = maxf(reach, _entity.stalk_strike_distance * 0.8)
		var away: Vector3 = _flat(place - feet)
		target = feet + away * stop
		target.y = place.y
		if _flat_distance(place, feet) <= stop + 0.05:
			_settle(null, Kind.GRASS if _is_in_grass(place) else Kind.OPEN)
			_pause_left = 0.0
			return
	var in_grass: bool = _is_in_grass(place)
	if in_grass and (_goal == null or _goal.kind != Kind.GRASS or place.distance_to(target) > 1.0):
		tall = LOW
	var before: Vector3 = place
	if not _step(target, _entity.stalk_speed, delta, tall):
		# Watched for too long where it wants to go: it gives this time up, and the next
		# one comes from somewhere else.
		_stuck += delta
		if _stuck > _entity.stalk_stuck_seconds and not _is_visible_now:
			_is_leaving = true
	else:
		_stuck = 0.0
		if in_grass:
			_parted += before.distance_to(place)
			if _parted >= PARTING_METRES:
				_parted = 0.0
				grass_parted.emit(place)
		if _goal != null and place.distance_to(target) < 0.05:
			_settle(_goal, _goal.kind)


## It has arrived somewhere and stays a while.
func _settle(cover: Cover, what: Kind) -> void:
	_cover = cover
	_goal = null
	kind = what
	phase = Phase.HIDING
	_has_shown_here = false
	_pause_left = randf_range(_entity.stalk_pause_shortest, maxf(_entity.stalk_pause_longest, _entity.stalk_pause_shortest))
	moved.emit(place, KIND_NAMES[kind])


## One step, only if the player sees it neither where it is nor where it would be.
func _step(target: Vector3, speed: float, delta: float, tall: float) -> bool:
	var next: Vector3 = place.move_toward(target, speed * delta)
	var margin: float = _entity.stalk_view_margin
	if _is_seen(place, stance, margin) or _is_seen(next, tall, margin) or _is_seen(next, stance, margin):
		return false
	place = next
	stance = tall
	return true


# Looked at.

func _measure_sight(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	_is_visible_now = false
	_is_looked_at = false
	if camera == null or phase == Phase.SLIPPING and _is_sinking:
		return
	var eye: Vector3 = camera.global_position
	var middle: Vector3 = place + Vector3.UP * stance * 0.6
	_is_visible_now = eye.distance_to(middle) <= _entity.stalk_sight_distance and _is_in_sight(place, stance, eye, HALF_WIDTH)
	if _is_visible_now:
		_is_looked_at = rad_to_deg((-camera.global_basis.z).angle_to(middle - eye)) <= _entity.stalk_spot_angle
	if phase == Phase.DECOY:
		return
	if _is_visible_now:
		_entity.lose_sanity((_entity.sanity_lost_by_seeing_stalker if _is_looked_at else _entity.sanity_lost_by_stalker) * delta)
	if phase == Phase.HELD or phase == Phase.SLIPPING:
		return
	_looked = _looked + delta if _is_looked_at else maxf(_looked - delta * 2.0, 0.0)
	if _looked >= _entity.stalk_spot_seconds:
		phase = Phase.HELD
		_held_left = _entity.stalk_stay_seconds
		_looked = 0.0
		_goal = null
		spotted.emit(place)


## After being looked at: back behind what it stands at, or behind the next thing, or
## down into the ground where there is nothing.
func _slip_away() -> void:
	var eye: Vector3 = _senses.player_eyes()
	phase = Phase.SLIPPING
	_is_sinking = false
	if _cover != null and _flat_distance(place, _hide_place(_cover, eye)) > 2.5:
		# It left that long ago.
		_cover = null
	if _cover != null and _is_usable(_cover, eye) and not _is_in_sight(_hide_place(_cover, eye), _hide_stance(_cover), eye, HALF_WIDTH):
		_slip_to = _hide_place(_cover, eye)
		return
	var near: Cover = _pick_cover(place, eye, 0.0, _entity.stalk_slip_farthest, Vector3.INF, false)
	if near != null and near.kind != Kind.GRASS:
		_cover = near
		_slip_to = _hide_place(near, eye)
		return
	_is_sinking = true


func _slip(delta: float) -> void:
	if _is_sinking:
		_sunk = minf(_sunk + delta / maxf(_entity.stalk_sink_seconds, 0.05), 1.0)
		if _sunk < 1.0:
			return
	else:
		var tall: float = _hide_stance(_cover)
		place = place.move_toward(_slip_to, _entity.stalk_slip_speed * delta)
		stance = move_toward(stance, tall, _entity.stalk_slip_speed * delta)
		if place.distance_to(_slip_to) > 0.02:
			return
	# Out of sight. It begins again further off, from another side.
	var was_leaving: bool = _is_leaving
	slipped_back.emit(place)
	if not was_leaving:
		unnoticed = maxi(unnoticed - 1, 0)
	_starts_far = true
	_last_side = _flat(place - _player.global_position)
	_end()
	wait_left = randf_range(_entity.stalk_back_shortest, maxf(_entity.stalk_back_longest, _entity.stalk_back_shortest))


func _strike() -> void:
	if _is_seen(place, stance, 0.0):
		return
	var at: Vector3 = place
	_end()
	phase = Phase.STRIKING
	_entity.strike_player()
	struck.emit(at)


# How it looks.

func _pose(delta: float) -> void:
	_shape.visible = phase != Phase.AWAY and phase != Phase.DECOY and phase != Phase.STRIKING
	if not _shape.visible:
		_grass_stir.visible = false
		return
	var feet: Vector3 = _player.global_position
	var toward: Vector3 = _flat(feet - place)
	_shape.global_position = place + Vector3.DOWN * _sunk * (stance + 0.1)
	# Shown, it faces the player; keeping behind something, it stands sideways and thin.
	var is_facing: bool = phase == Phase.SHOWING or phase == Phase.HELD
	_shape.rotation.y = atan2(toward.x, toward.z) + (0.0 if is_facing else PI * 0.5)
	_shape.scale = Vector3(1.0, stance / HEIGHT, 1.0)
	# At a corner it leans out past it.
	var lean: float = 0.0
	if _cover != null and not _cover.is_round and _cover.kind == Kind.CORNER and phase == Phase.SHOWING:
		var right: Vector3 = Vector3(toward.z, 0.0, -toward.x)
		lean = -0.2 * signf(_cover.past.dot(right)) * clampf(1.0 - place.distance_to(_peek_place(_cover, feet)) / 0.8, 0.0, 1.0)
	_shape.rotation.z = lean
	# The grass stirs where it is in it.
	var in_grass: bool = _is_in_grass(place)
	_grass_stir.visible = in_grass
	if in_grass:
		_grass_stir.global_position = Vector3(place.x, place.y, place.z)
		var strength: float = 1.0 if phase == Phase.MOVING or phase == Phase.SHOWING or phase == Phase.SLIPPING else 0.25
		_stir += delta * lerpf(1.5, 7.0, strength)
		var i: int = 0
		for blade: Node in _grass_stir.get_children():
			var clump: Node3D = blade as Node3D
			clump.rotation.x = sin(_stir + i * 1.7) * 0.4 * strength
			clump.rotation.z = cos(_stir * 0.8 + i * 2.3) * 0.4 * strength
			i += 1


# The player.

func _watch_player(delta: float) -> void:
	_outdoors_check_left -= delta
	if _outdoors_check_left <= 0.0:
		_outdoors_check_left = 0.25
		is_player_outdoors = _is_open_sky(_senses.player_eyes())
	if is_player_outdoors:
		_outside += delta
		_inside = 0.0
	else:
		_inside += delta
		_outside = 0.0


## No roof overhead: not in the house, the cellar, the garage or the barn, and not on a porch.
func _is_open_sky(from: Vector3) -> bool:
	return _senses.first_hit(from, from + Vector3.UP * 40.0, []).is_empty()


func _distance() -> float:
	return _flat_distance(place, _player.global_position)


## In the tall grass, or close to a building: where it would rather hunt than creep up.
func _is_close_country(feet: Vector3) -> bool:
	if _is_in_grass(feet):
		return true
	var here := Vector2(feet.x, feet.z)
	for building: Rect2 in _buildings:
		if building.grow(_entity.stalk_close_cover).has_point(here):
			return true
	return false


# What the player can see.

## Would it be seen here? On the screen with `margin` degrees to spare, near enough to be
## made out, and nothing in the way.
func _is_seen(at: Vector3, tall: float, margin: float) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return true
	var eye: Vector3 = camera.global_position
	var toward: Vector3 = at + Vector3.UP * tall * 0.5 - eye
	var distance: float = toward.length()
	if distance > _entity.stalk_sight_distance:
		return false
	var size: float = tall * 0.5 + 0.25
	if distance > size and rad_to_deg((-camera.global_basis.z).angle_to(toward)) - rad_to_deg(asin(size / distance)) > VIEW_ANGLE + margin:
		return false
	return _is_in_sight(at, tall, eye, HALF_WIDTH + (0.03 if margin > 0.0 else 0.0))


## Nothing between this eye and some part of it: no wall, no trunk, no stretch of tall grass.
func _is_in_sight(at: Vector3, tall: float, eye: Vector3, half_width: float) -> bool:
	var top: Vector3 = at + Vector3.UP * (tall - 0.08)
	if _grass_between(eye, top) >= GRASS_HIDES:
		return false
	var toward: Vector3 = at - eye
	var aside: Vector3 = Vector3(-toward.z, 0.0, toward.x).normalized() * half_width
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = _senses.sight_query([])
	query.from = eye
	for up: float in [tall - 0.08, tall * 0.55, 0.2]:
		for side: float in [-1.0, 0.0, 1.0]:
			query.to = at + Vector3.UP * up + aside * side
			if space.intersect_ray(query).is_empty():
				return true
	return false


## Metres of tall grass a look from one point to another goes through.
func _grass_between(from: Vector3, to: Vector3) -> float:
	if _grass.is_empty():
		return 0.0
	var length: float = from.distance_to(to)
	var through: float = 0.0
	var step: float = 0.5
	var at: float = 0.25
	while at < length:
		var point: Vector3 = to.lerp(from, at / length)
		if point.y < _grass_top and _is_in_grass(point):
			through += step
			if through >= GRASS_HIDES:
				return through
		at += step
		if at > 6.0:
			step = 1.0
	return through


func _is_in_grass(point: Vector3) -> bool:
	var here := Vector2(point.x, point.z)
	if not _grass_bounds.has_point(here):
		return false
	for tile: Rect2 in _grass:
		if tile.has_point(here):
			return true
	return false


# Cover.

## Everything in the level it can keep behind: trunks, tall grass, and what stands on
## the ground and is big enough, such as a barn, a silo, a well or a car.
func _find_cover() -> void:
	var level: Node = _entity
	while level.get_parent() != null and level.get_parent() != get_tree().root:
		level = level.get_parent()
	for node: Node in level.find_children("*", "Node3D", true, false):
		if node.scene_file_path.contains("_tree.tscn"):
			var tree: Node3D = node as Node3D
			var cover := Cover.new()
			cover.kind = Kind.TREES
			cover.is_round = true
			cover.at = tree.global_position
			cover.radius = 0.3 * tree.global_basis.get_scale().x
			for body: Node in tree.find_children("*", "CollisionObject3D", true, false):
				_tree_rids[(body as CollisionObject3D).get_rid()] = true
				for shape: Node in body.find_children("*", "CollisionShape3D", true, false):
					if (shape as CollisionShape3D).shape is CylinderShape3D:
						cover.radius = ((shape as CollisionShape3D).shape as CylinderShape3D).radius * tree.global_basis.get_scale().x
			_covers.append(cover)
	for node: Node in level.find_children("*", "MultiMeshInstance3D", true, false):
		if node.get_parent().name == &"TallGrass":
			var tile: MultiMeshInstance3D = node as MultiMeshInstance3D
			var box: AABB = tile.global_transform * tile.get_aabb()
			if box.size.x < 1.0:
				# Not measurable without a screen: the tile's name says where it lies.
				var parts: PackedStringArray = tile.name.split("_")
				if parts.size() < 3:
					continue
				var corner: Vector3 = tile.global_position + Vector3(parts[1].to_float(), 0.0, parts[2].to_float())
				box = AABB(corner, Vector3(GRASS_TILE, GRASS_TOP + 0.2, GRASS_TILE))
			var rect := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
			_grass.append(rect)
			_grass_bounds = rect if _grass.size() == 1 else _grass_bounds.merge(rect)
			_grass_top = box.size.y - 0.2
	for node: Node in level.find_children("*", "CSGShape3D", true, false):
		var solid: CSGShape3D = node as CSGShape3D
		if not solid.is_root_shape() or not solid.use_collision or not solid.is_visible_in_tree():
			continue
		var meshes: Array = solid.get_meshes()
		if meshes.size() < 2 or meshes[1] == null:
			continue
		var box: AABB = solid.global_transform * (meshes[0] as Transform3D) * (meshes[1] as Mesh).get_aabb()
		if box.position.y > 1.0 or box.end.y < 0.7 or minf(box.size.x, box.size.z) < 1.2 or maxf(box.size.x, box.size.z) > 90.0:
			continue
		_add_building(solid, box)


func _add_building(solid: CSGShape3D, box: AABB) -> void:
	_buildings.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
	var widest: float = 0.0
	for child: Node in solid.find_children("*", "CSGCylinder3D", true, false):
		if (child as CSGCylinder3D).operation == CSGShape3D.OPERATION_UNION:
			widest = maxf(widest, (child as CSGCylinder3D).radius)
	if solid is CSGCylinder3D:
		widest = (solid as CSGCylinder3D).radius
	if widest * 2.0 >= maxf(box.size.x, box.size.z) * 0.8:
		var cover := Cover.new()
		cover.kind = Kind.CORNER
		cover.is_round = true
		cover.at = Vector3(box.get_center().x, maxf(box.position.y, 0.0), box.get_center().z)
		cover.radius = widest
		cover.height = box.end.y
		_covers.append(cover)
		return
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var corner := Vector3(box.get_center().x + x * box.size.x * 0.5, maxf(box.position.y, 0.0), box.get_center().z + z * box.size.z * 0.5)
			for along_x: bool in [true, false]:
				var cover := Cover.new()
				cover.kind = Kind.CORNER
				cover.at = corner
				cover.height = box.end.y
				cover.wall = Vector3(0.0, 0.0, z) if along_x else Vector3(x, 0.0, 0.0)
				cover.past = Vector3(x, 0.0, 0.0) if along_x else Vector3(0.0, 0.0, z)
				_covers.append(cover)


## Cover between `nearest` and `farthest` metres from the player that hides it from them.
## `from`: only what it can get to from there. `other_side`: not where it was last time.
func _pick_cover(feet: Vector3, eye: Vector3, nearest: float, farthest: float, from: Vector3, other_side: bool, hops: float = 1.0) -> Cover:
	var hop: float = _entity.stalk_hop_farthest * hops
	var found: Array[Cover] = []
	for cover: Cover in _covers:
		var distance: float = _flat_distance(cover.at, feet)
		if distance < nearest or distance > farthest or not _is_usable(cover, eye):
			continue
		if from != Vector3.INF and (cover == _cover or _flat_distance(cover.at, from) > hop):
			continue
		if other_side and _last_side != Vector3.ZERO and _last_side.dot(_flat(cover.at - feet)) > 0.35:
			continue
		found.append(cover)
	# Places in the grass, as many as it found other things at most.
	for _try: int in 6 if not _grass.is_empty() else 0:
		var middle: Vector3 = feet if from == Vector3.INF else from.lerp(feet, 0.5)
		var spread: float = farthest if from == Vector3.INF else hop * 0.5
		var spot: Vector3 = middle + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(0.0, spread)
		var distance: float = _flat_distance(spot, feet)
		if distance < nearest or distance > farthest or not _is_deep_in_grass(spot):
			continue
		if from != Vector3.INF and _flat_distance(spot, from) > hop:
			continue
		if other_side and _last_side != Vector3.ZERO and _last_side.dot(_flat(spot - feet)) > 0.35:
			continue
		var cover := Cover.new()
		cover.kind = Kind.GRASS
		cover.at = Vector3(spot.x, feet.y if absf(feet.y) < 0.5 else 0.0, spot.z)
		found.append(cover)
	found.shuffle()
	if from != Vector3.INF:
		# The nearest to the player first, but not always the very nearest.
		var order: Array[Array] = []
		for cover: Cover in found:
			order.append([_flat_distance(cover.at, feet) + randf() * 6.0, cover])
		order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		found.clear()
		for entry: Array in order:
			found.append(entry[1] as Cover)
	var tried: int = 0
	for cover: Cover in found:
		tried += 1
		if tried > 10:
			break
		var spot: Vector3 = _ground(_hide_place(cover, eye))
		if spot == Vector3.INF or not _is_open_sky(spot + Vector3.UP * 0.5) and cover.kind != Kind.CORNER:
			continue
		if _is_in_sight(spot, _hide_stance(cover), eye, HALF_WIDTH + 0.03) and _flat_distance(spot, feet) <= _entity.stalk_sight_distance:
			continue
		if from != Vector3.INF and not _is_way_free(from, spot):
			continue
		if cover.kind != Kind.GRASS:
			cover.at.y = spot.y
		return cover
	return null


## A corner only hides it from someone on the far side of its wall.
func _is_usable(cover: Cover, eye: Vector3) -> bool:
	if cover.kind == Kind.GRASS or cover.is_round:
		return true
	return cover.wall.dot(eye - cover.at) < -0.5


## Leaning out past a corner only shows it to someone on that side, and in the grass it
## has to come to the edge: nobody sees it from inside the grass, or deep in it.
func _can_lean_out(cover: Cover, eye: Vector3) -> bool:
	if cover.kind == Kind.GRASS:
		return not _is_in_grass(eye) and _grass_edge(cover.at, eye) != Vector3.INF
	return cover.is_round or cover.past.dot(eye - cover.at) > 1.0


## Where it stands just inside the grass on the way from a place in it to the eye, or
## Vector3.INF when that is too far.
func _grass_edge(from: Vector3, eye: Vector3) -> Vector3:
	var way: Vector3 = _flat(eye - from)
	var at: float = 0.0
	while at <= GRASS_EDGE_FARTHEST:
		if not _is_in_grass(from + way * (at + 0.9)):
			return from + way * at
		at += 0.3
	return Vector3.INF


func _hide_place(cover: Cover, eye: Vector3) -> Vector3:
	if cover.kind == Kind.GRASS:
		return cover.at
	if cover.is_round:
		return cover.at + _flat(cover.at - eye) * (cover.radius + 0.3)
	return cover.at + cover.wall * 0.45 - cover.past * 0.7


## Half out from behind it.
func _peek_place(cover: Cover, eye: Vector3) -> Vector3:
	if cover.kind == Kind.GRASS:
		var edge: Vector3 = _grass_edge(cover.at, eye)
		return cover.at if edge == Vector3.INF else edge
	if cover.is_round:
		var away: Vector3 = _flat(cover.at - eye)
		return cover.at + away * 0.15 + Vector3(-away.z, 0.0, away.x) * _side * (cover.radius + 0.16)
	return cover.at + cover.wall * 0.45 + cover.past * 0.12


func _hide_stance(cover: Cover) -> float:
	if cover == null:
		return HEIGHT
	if cover.kind == Kind.GRASS:
		return LOW
	return clampf(cover.height - 0.1, 0.7, HEIGHT)


func _peek_stance(cover: Cover) -> float:
	return HEIGHT if cover.kind == Kind.GRASS else _hide_stance(cover)


func _is_deep_in_grass(spot: Vector3) -> bool:
	for way: Vector3 in [Vector3.ZERO, Vector3(3, 0, 0), Vector3(-3, 0, 0), Vector3(0, 0, 3), Vector3(0, 0, -3)]:
		if not _is_in_grass(spot + way):
			return false
	return true


## A place in the open that the player does not see now, mostly behind them.
func _find_open_place(feet: Vector3, nearest: float, farthest: float, other_side: bool = false) -> Vector3:
	for _try: int in 8:
		var way: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
		if other_side and _last_side != Vector3.ZERO and _last_side.dot(way) > 0.35:
			continue
		var spot: Vector3 = _ground(feet + way * randf_range(nearest, maxf(farthest, nearest)))
		if spot == Vector3.INF or not _is_open_sky(spot + Vector3.UP * 0.5) or absf(spot.y - feet.y) > 1.5:
			continue
		if _is_seen(spot, HEIGHT, _entity.stalk_view_margin + 15.0) or not _is_standing_room(spot):
			continue
		return spot
	return Vector3.INF


## The ground under a point, or Vector3.INF where there is none.
func _ground(spot: Vector3) -> Vector3:
	var hit: Dictionary = _senses.first_hit(spot + Vector3.UP * 1.2, spot + Vector3.DOWN * 3.0, [])
	return Vector3.INF if hit.is_empty() else hit["position"] as Vector3


func _is_standing_room(spot: Vector3) -> bool:
	for way: Vector3 in [Vector3(0.4, 0, 0), Vector3(-0.4, 0, 0), Vector3(0, 0, 0.4), Vector3(0, 0, -0.4)]:
		if not _senses.first_hit(spot + Vector3.UP, spot + Vector3.UP + way, []).is_empty():
			return false
	return true


## Nothing but trunks between two places: it slips past trees, never through a wall.
func _is_way_free(from: Vector3, to: Vector3) -> bool:
	var skipped: Array[RID] = []
	for _try: int in 12:
		var hit: Dictionary = _senses.first_hit(from + Vector3.UP * 0.9, to + Vector3.UP * 0.9, skipped)
		if hit.is_empty():
			return true
		if not _tree_rids.has(hit["rid"] as RID):
			return false
		skipped.append(hit["rid"] as RID)
	return false


func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z).normalized()


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
