class_name AtticThing
extends CharacterBody3D
## Something that lies hidden under a dust sheet (`Cover`) until it is called out or the player walks
## up to it. It crawls out, then comes after the player from behind, round the walls: slowly, at half
## their sprint, but it takes many shots and hardly stops for one. The flashlight on it makes it stand
## still and stare for a moment, then it comes on. Reaching the player kills; enough shots drop it. When the player is gone it goes back under its sheet.
## Scene: scenes/enemies/attic_thing.tscn (origin on the floor where its feet lie, front -Z: the way
## it crawls out, so point that at open floor). It finds its own way round whatever is solid.

## The sheet moved: it is about to come out.
signal stirred
## It is out and on its feet.
signal came_out
## It stopped sneaking and comes fast.
signal rushed
signal was_hit(hits_left: int)
signal died
signal caught_player
signal gave_up
## It is back under its sheet.
signal hid_again

enum State { HIDDEN, CRAWLING_OUT, SNEAKING, RUSHING, RETURNING, DEAD, DONE }

## Remembered under this name once dead, so it stays down after dying. Empty: it is back each time.
@export var dead_id: StringName = &""
@export_range(1, 20) var health: int = 10
@export_group("Coming out")
## It comes out by itself when the player is this near and nothing stands between them.
## 0: only when something calls `come_out()` (an `attic_ambush.tscn`).
@export_range(0.0, 20.0, 0.1, "suffix:m") var wake_distance: float = 3.5
## How long it takes from the sheet moving to standing.
@export_range(0.2, 6.0, 0.1, "suffix:s") var crawl_seconds: float = 1.8
## How far it crawls forward while it gets up.
@export_range(0.0, 4.0, 0.1, "suffix:m") var crawl_distance: float = 1.4
@export_group("Sneaking")
## The player walks at 1.8 and sprints at 3.2.
@export_range(0.2, 10.0, 0.1, "suffix:m/s") var sneak_speed: float = 1.6
## It rushes once the flashlight's beam has been on it for this long.
@export_range(0.0, 5.0, 0.05, "suffix:s") var light_seconds: float = 0.25
## The beam only counts from this near.
@export_range(0.5, 45.0, 0.5, "suffix:m") var light_distance: float = 14.0
## It rushes when it is this near with nothing in between, lit or not.
@export_range(0.5, 20.0, 0.1, "suffix:m") var rush_distance: float = 4.0
## The light found it: it stands still this long, facing the player, before it comes on.
@export_range(0.0, 5.0, 0.05, "suffix:s") var stare_seconds: float = 0.7
@export_group("Rushing")
@export_range(0.2, 10.0, 0.1, "suffix:m/s") var rush_speed: float = 1.6
@export_range(0.3, 2.0, 0.05, "suffix:m") var catch_distance: float = 0.85
## A hit stops it for this long.
@export_range(0.0, 3.0, 0.05, "suffix:s") var hit_stops_seconds: float = 0.12
## A blow by hand stops it for this long: time to step back before the next swing.
@export_range(0.0, 3.0, 0.05, "suffix:s") var blow_stops_seconds: float = 1.2
## How many bullets a blow of strength 1 is worth. The bat's strength is 0.5: six blows drop it.
@export_range(0.1, 20.0, 0.01) var blow_worth: float = 3.34
## A blow knocks it back until it is this far from the player, unless a wall is in the way.
## Always the same distance, so a swing that comes a little late does not make the next one harder.
@export_range(0.0, 6.0, 0.1, "suffix:m") var blow_pushes_to: float = 2.9
## Out of its sight for this long, it sneaks again.
@export_range(0.5, 60.0, 0.5, "suffix:s") var lose_seconds: float = 4.0
@export_group("Giving up")
## It goes back when the player is further than this from where it hides,
@export_range(2.0, 200.0, 1.0, "suffix:m") var reach: float = 70.0
## or this far below its floor (gone down the hatch), for this long.
@export_range(0.5, 10.0, 0.1, "suffix:m") var below: float = 1.5
@export_range(0.0, 60.0, 0.5, "suffix:s") var give_up_seconds: float = 6.0
## When it catches the player and nothing else takes over, the level starts again.
@export var restart_when_caught: bool = true

const EYE: Vector3 = Vector3(0.0, 1.45, 0.0)
## The grid it finds its way on, and how much room it needs round it.
const GRID: float = 0.5
const ROOM: float = 0.34
## How long being knocked back takes.
const PUSH_SECONDS: float = 0.3
const PLAN_EVERY: float = 0.6
const PLAN_MOST: int = 9000

var state: State = State.HIDDEN

var _player: PlayerController
var _flashlight: Flashlight
var _beam: SpotLight3D
var _look_again_at: int = 0
var _home: Transform3D
var _layer: int = 0
var _mask: int = 0
var _lit: float = 0.0
var _crawl: float = 0.0
var _stopped: float = 0.0
## Part of a hit that does not make a whole one yet.
var _hurt: float = 0.0
var _push: Vector3 = Vector3.ZERO
var _push_left: float = 0.0
var _unseen: float = 0.0
var _gone: float = 0.0
var _plan_in: float = 0.0
var _path: PackedVector3Array = []
var _cover_rest: Transform3D
## Which grid points have room to stand, kept for as long as the level lasts.
var _room: Dictionary[Vector2i, bool] = {}
var _probe: SphereShape3D = SphereShape3D.new()

@onready var _body: Node3D = $Body
@onready var _cover: Node3D = get_node_or_null("Cover")


func _ready() -> void:
	_home = global_transform
	_layer = collision_layer
	_mask = collision_mask
	_probe.radius = ROOM
	if _cover != null:
		_cover_rest = _cover.global_transform
		_cover.top_level = true
		_cover.global_transform = _cover_rest
	if dead_id != &"" and Progress.has(dead_id):
		global_transform = Progress.place_of(dead_id)
		_lie_dead()
		return
	_hide()


func take_shot(_point: Vector3, _direction: Vector3) -> void:
	_take_hit(1.0, hit_stops_seconds)


## Something swung at it by hand landed: it is knocked back from the player. Parts of a hit add up.
func take_blow(_point: Vector3, strength: float) -> void:
	_take_hit(strength * blow_worth, blow_stops_seconds)
	if (state == State.SNEAKING or state == State.RUSHING) and _find_player():
		var away: Vector3 = _flat(global_position - _player.global_position)
		_push = away.normalized() * (maxf(blow_pushes_to - away.length(), 0.0) / PUSH_SECONDS)
		_push_left = PUSH_SECONDS


func _take_hit(strength: float, stops: float) -> void:
	if state == State.DEAD or state == State.DONE or state == State.HIDDEN:
		return
	_hurt += strength
	while _hurt >= 0.999:
		_hurt -= 1.0
		health -= 1
	_stopped = maxf(_stopped, stops)
	was_hit.emit(health)
	if health <= 0:
		_die()
		return
	if state == State.SNEAKING or state == State.RETURNING:
		_rush()
	var flinch: Tween = create_tween()
	flinch.tween_property(_body, "rotation:x", _body.rotation.x + 0.3, 0.08)
	flinch.tween_property(_body, "rotation:x", 0.0 if state != State.CRAWLING_OUT else _body.rotation.x, 0.25)


## Makes it crawl out from under its sheet and come after the player.
func come_out() -> void:
	if state != State.HIDDEN or not _find_player():
		return
	state = State.CRAWLING_OUT
	_crawl = 0.0
	_body.visible = true
	collision_layer = _layer
	collision_mask = _mask
	stirred.emit()
	if _cover != null:
		var slide: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
		slide.tween_property(_cover, "scale:y", 0.3, crawl_seconds * 0.5)
		slide.tween_property(_cover, "global_position", _cover_rest.origin + _home.basis.x * 0.7, crawl_seconds * 0.6)


## Kept for what called the old one: the same as `come_out()`.
func wake() -> void:
	come_out()


func _physics_process(delta: float) -> void:
	match state:
		State.HIDDEN:
			_wait_hidden()
		State.CRAWLING_OUT:
			_crawl_out(delta)
		State.SNEAKING, State.RUSHING:
			_come(delta)
		State.RETURNING:
			_return(delta)


func _wait_hidden() -> void:
	if wake_distance <= 0.0 or not _find_player():
		return
	var gap: Vector3 = _player.global_position - global_position
	if gap.length() <= wake_distance and absf(gap.y) < 1.5 and _clear(global_position + Vector3(0.0, 0.5, 0.0), _player.global_position + EYE):
		come_out()


func _crawl_out(delta: float) -> void:
	_crawl += delta / maxf(crawl_seconds, 0.05)
	var done: float = clampf(_crawl, 0.0, 1.0)
	# Flat on the floor for the first half, then up onto its feet.
	var up: float = smoothstep(0.45, 1.0, done)
	_body.rotation.x = lerpf(-PI / 2.0, 0.0, up)
	_body.position.y = lerpf(0.18, 0.0, up)
	velocity = -_home.basis.z * (crawl_distance / maxf(crawl_seconds, 0.05))
	velocity.y = -0.5
	move_and_slide()
	if _crawl >= 1.0:
		_body.rotation.x = 0.0
		_body.position.y = 0.0
		state = State.SNEAKING
		_unseen = 0.0
		_gone = 0.0
		_lit = 0.0
		_plan_in = 0.0
		came_out.emit()


func _come(delta: float) -> void:
	var player_at: Vector3 = _player.global_position
	var gap: Vector3 = player_at - global_position
	var sees: bool = _clear(global_position + EYE, player_at + EYE)
	# Gone for good?
	var is_away: bool = player_at.distance_to(_home.origin) > reach or player_at.y < _home.origin.y - below
	_gone = _gone + delta if is_away else 0.0
	if _gone > give_up_seconds:
		state = State.RETURNING
		_path = PackedVector3Array()
		_plan_in = 0.0
		gave_up.emit()
		return
	if state == State.SNEAKING:
		_lit = _lit + delta if _is_lit() else 0.0
		if _lit > light_seconds:
			_stopped = stare_seconds
			_rush()
		elif sees and gap.length() < rush_distance:
			_rush()
	else:
		_unseen = 0.0 if sees else _unseen + delta
		if _unseen > lose_seconds:
			state = State.SNEAKING
			_lit = 0.0
	_stopped -= delta
	if _stopped > 0.0:
		if _push_left > 0.0:
			_push_left -= delta
			velocity = Vector3(_push.x, -0.5, _push.z)
			move_and_slide()
		else:
			_go(Vector3.ZERO, 0.0, delta)
		_face(gap, delta * 8.0)
		return
	var speed: float = rush_speed if state == State.RUSHING else sneak_speed
	if sees:
		_path = PackedVector3Array()
		_plan_in = 0.0
		_go(gap, speed, delta)
	else:
		_follow(player_at, speed, delta)
	if _flat(gap).length() < catch_distance and absf(gap.y) < 1.5 and sees:
		_catch()


func _rush() -> void:
	if state == State.RUSHING:
		return
	state = State.RUSHING
	_unseen = 0.0
	rushed.emit()


func _return(delta: float) -> void:
	if _flat(_home.origin - global_position).length() < 0.4:
		_hide()
		hid_again.emit()
		return
	_follow(_home.origin, sneak_speed, delta)
	# The player came back while it was on its way.
	if _find_player():
		var gap: Vector3 = _player.global_position - global_position
		if gap.length() < rush_distance and absf(gap.y) < 1.5 and _clear(global_position + EYE, _player.global_position + EYE):
			state = State.SNEAKING
			_gone = 0.0
			_rush()


## Walks toward a place it cannot see, round whatever is solid.
func _follow(to: Vector3, speed: float, delta: float) -> void:
	_plan_in -= delta
	if _plan_in <= 0.0 or _path.is_empty():
		_plan_in = PLAN_EVERY
		_path = _find_path(global_position, to)
	while _path.size() > 1 and (_flat(_path[0] - global_position).length() < 0.3 or _clear(global_position + EYE, _path[1] + EYE) and _has_room_between(global_position, _path[1])):
		_path.remove_at(0)
	if _path.is_empty():
		_go(to - global_position, speed, delta)
		return
	_go(_path[0] - global_position, speed, delta)


func _go(way: Vector3, speed: float, delta: float) -> void:
	var flat: Vector3 = _flat(way)
	var move: Vector3 = flat.normalized() * speed if flat.length() > 0.05 else Vector3.ZERO
	velocity = Vector3(move.x, velocity.y - 9.8 * delta if not is_on_floor() else -0.5, move.z)
	move_and_slide()
	_face(flat, delta * 8.0)


func _face(way: Vector3, amount: float) -> void:
	var flat: Vector3 = _flat(way)
	if flat.length() < 0.05:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-flat.x, -flat.z), clampf(amount, 0.0, 1.0))


func _is_lit() -> bool:
	if _flashlight == null or _beam == null or not _flashlight.is_on or _flashlight.is_blacked_out():
		return false
	var chest: Vector3 = global_position + Vector3(0.0, 1.1, 0.0)
	var from: Vector3 = _beam.global_position
	var way: Vector3 = chest - from
	if way.length() > light_distance:
		return false
	if way.normalized().dot(-_beam.global_basis.z.normalized()) < cos(deg_to_rad(_beam.spot_angle * 0.75)):
		return false
	return _clear(from, chest)


## Whether nothing solid stands between two points.
func _clear(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.exclude = [get_rid(), _player.get_rid()] if is_instance_valid(_player) else [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## The way from one place to another on its floor, as points to walk to. Empty: there is none.
func _find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var start: Vector2i = _nearest_with_room(from)
	var goal: Vector2i = _nearest_with_room(to)
	var came: Dictionary[Vector2i, Vector2i] = {start: start}
	var queue: Array[Vector2i] = [start]
	var at: int = 0
	var found: bool = start == goal
	while at < queue.size() and not found and queue.size() < PLAN_MOST:
		var cell: Vector2i = queue[at]
		at += 1
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next: Vector2i = cell + step
			if came.has(next) or not _has_room(next):
				continue
			came[next] = cell
			if next == goal:
				found = true
				break
			queue.append(next)
	var path: PackedVector3Array = []
	if not found:
		return path
	var back: Vector2i = goal
	while back != start:
		path.append(_point(back))
		back = came[back]
	path.reverse()
	path.append(Vector3(to.x, _home.origin.y, to.z))
	return path


func _nearest_with_room(place: Vector3) -> Vector2i:
	var middle := Vector2i(roundi(place.x / GRID), roundi(place.z / GRID))
	if _has_room(middle):
		return middle
	for ring: int in range(1, 4):
		for x: int in range(-ring, ring + 1):
			for z: int in range(-ring, ring + 1):
				if maxi(absi(x), absi(z)) == ring and _has_room(middle + Vector2i(x, z)):
					return middle + Vector2i(x, z)
	return middle


func _point(cell: Vector2i) -> Vector3:
	return Vector3(cell.x * GRID, _home.origin.y, cell.y * GRID)


## Whether it could stand on that grid point: floor under it and nothing solid round it.
func _has_room(cell: Vector2i) -> bool:
	if _room.has(cell):
		return _room[cell]
	var at: Vector3 = _point(cell)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var down := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 0.5, 0.0), at + Vector3(0.0, -0.5, 0.0), 1)
	var good: bool = not space.intersect_ray(down).is_empty()
	if good:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = _probe
		query.collision_mask = 1
		query.transform = Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.9, 0.0))
		query.exclude = [get_rid(), _player.get_rid()] if is_instance_valid(_player) else [get_rid()]
		good = space.intersect_shape(query, 1).is_empty()
	_room[cell] = good
	return good


## Whether it could walk straight from one place to another.
func _has_room_between(from: Vector3, to: Vector3) -> bool:
	var steps: int = maxi(int(_flat(to - from).length() / (GRID * 0.5)), 1)
	for i: int in range(1, steps + 1):
		var at: Vector3 = from.lerp(to, float(i) / steps)
		if not _has_room(Vector2i(roundi(at.x / GRID), roundi(at.z / GRID))):
			return false
	return true


func _find_player() -> bool:
	if is_instance_valid(_player):
		return true
	# The main menu shows the house without a player: looking through it all on every step took most of the frame.
	if Time.get_ticks_msec() < _look_again_at:
		return false
	_player = Progress.find_player(Progress.level_of(self))
	if _player == null:
		_look_again_at = Time.get_ticks_msec() + 1000 + randi() % 500
		return false
	var found: Array[Node] = _player.find_children("*", "Flashlight", true, false)
	_flashlight = found[0] as Flashlight if not found.is_empty() else null
	_beam = _flashlight.get_node_or_null("Beam") as SpotLight3D if _flashlight != null else null
	return true


## Back under the sheet, out of sight and out of reach.
func _hide() -> void:
	state = State.HIDDEN
	global_transform = _home
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	_body.visible = false
	_body.rotation.x = -PI / 2.0
	_body.position.y = 0.18
	_path = PackedVector3Array()
	if _cover != null:
		_cover.global_transform = _cover_rest


func _die() -> void:
	state = State.DEAD
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	if dead_id != &"":
		Progress.remember_place(dead_id, global_transform)
		Progress.add(dead_id)
	died.emit()
	var fall: Tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(_body, "rotation:x", -PI / 2.0, 0.55)
	fall.parallel().tween_property(_body, "position:y", 0.18, 0.55)


func _lie_dead() -> void:
	state = State.DEAD
	collision_layer = 0
	collision_mask = 0
	_body.visible = true
	_body.rotation.x = -PI / 2.0
	_body.position.y = 0.18
	if _cover != null:
		_cover.global_transform = _cover_rest.translated(_home.basis.x * 0.7)
		_cover.scale.y = 0.3


func _catch() -> void:
	state = State.DONE
	velocity = Vector3.ZERO
	caught_player.emit()
	if not restart_when_caught:
		return
	_player.set_physics_process(false)
	await get_tree().create_timer(1.2).timeout
	get_tree().reload_current_scene()


func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z)
