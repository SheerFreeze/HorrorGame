class_name AtticThing
extends CharacterBody3D
## Something that stands at a dead end with its back to the way in. It wakes when the flashlight
## lands on it or the player comes near in its sight, then comes after them the way they went.
## A few shots drop it; reaching the player kills. When it loses them it walks back and stands again.
## Scene: scenes/enemies/attic_thing.tscn (origin on the floor, front -Z: point that at the wall).
## It needs no navigation: it goes straight at a player it can see, and otherwise follows where they walked.

signal woke
signal was_hit(hits_left: int)
signal died
signal caught_player
signal gave_up
signal stood_again

enum State { ASLEEP, TURNING, CHASING, RETURNING, DEAD, DONE }

## Remembered under this name once dead, so it stays down after dying. Empty: it is back each time.
@export var dead_id: StringName = &""
@export_range(1, 20) var health: int = 3
@export_group("Waking")
## It wakes when the player is this near and nothing stands between them.
@export_range(0.5, 20.0, 0.1, "suffix:m") var wake_distance: float = 4.0
## It wakes when the flashlight's beam is on it from this near.
@export_range(0.5, 45.0, 0.5, "suffix:m") var light_wake_distance: float = 14.0
## How long the light must stay on it.
@export_range(0.0, 5.0, 0.05, "suffix:s") var light_seconds: float = 0.35
## How long it takes to turn round before it comes.
@export_range(0.0, 5.0, 0.05, "suffix:s") var turn_seconds: float = 0.9
@export_group("Coming")
## The player walks at 1.8 and sprints at 3.2.
@export_range(0.2, 10.0, 0.1, "suffix:m/s") var speed: float = 2.6
@export_range(0.3, 2.0, 0.05, "suffix:m") var catch_distance: float = 0.85
## A hit stops it for this long.
@export_range(0.0, 3.0, 0.05, "suffix:s") var hit_stops_seconds: float = 0.45
## Without sight of the player for this long, it goes back.
@export_range(1.0, 60.0, 0.5, "suffix:s") var give_up_seconds: float = 10.0
## It never goes further than this from where it stands.
@export_range(2.0, 200.0, 1.0, "suffix:m") var reach: float = 40.0
## When it catches the player and nothing else takes over, the level starts again.
@export var restart_when_caught: bool = true

const EYE: Vector3 = Vector3(0.0, 1.45, 0.0)
const CRUMB_GAP: float = 0.5

var state: State = State.ASLEEP

var _player: PlayerController
var _flashlight: Flashlight
var _beam: SpotLight3D
var _home: Transform3D
var _layer: int = 0
var _lit: float = 0.0
var _turn_left: float = 0.0
var _stopped: float = 0.0
var _unseen: float = 0.0
## Where the player walked since it last saw them.
var _crumbs: PackedVector3Array = []
## Where it walked itself, to find the way back.
var _own_way: PackedVector3Array = []

@onready var _body: Node3D = $Body


func _ready() -> void:
	_home = global_transform
	_layer = collision_layer
	if dead_id != &"" and Progress.has(dead_id):
		global_transform = Progress.place_of(dead_id)
		_lie_down()


func take_shot(_point: Vector3, _direction: Vector3) -> void:
	if state == State.DEAD or state == State.DONE:
		return
	if state == State.ASLEEP or state == State.RETURNING:
		wake()
		_turn_left = minf(_turn_left, 0.3)
	health -= 1
	_stopped = hit_stops_seconds
	was_hit.emit(health)
	if health <= 0:
		_die()
		return
	var flinch: Tween = create_tween()
	flinch.tween_property(_body, "rotation:x", 0.3, 0.08)
	flinch.tween_property(_body, "rotation:x", 0.0, 0.25)


## Makes it turn round and come, from wherever it stands.
func wake() -> void:
	if state != State.ASLEEP and state != State.RETURNING:
		return
	if not _find_player():
		return
	if state == State.ASLEEP:
		_own_way = PackedVector3Array([global_position])
	state = State.TURNING
	_turn_left = turn_seconds
	_unseen = 0.0
	_crumbs = PackedVector3Array([_player.global_position])
	woke.emit()


func _physics_process(delta: float) -> void:
	match state:
		State.ASLEEP:
			_watch(delta)
		State.TURNING:
			_leave_crumbs()
			_face(_player.global_position - global_position, delta * 4.0)
			_turn_left -= delta
			if _turn_left <= 0.0:
				state = State.CHASING
		State.CHASING:
			_chase(delta)
		State.RETURNING:
			_return(delta)
			_watch(delta)


func _watch(delta: float) -> void:
	if not _find_player():
		return
	var distance: float = global_position.distance_to(_player.global_position)
	if distance > maxf(wake_distance, light_wake_distance) + 2.0:
		_lit = 0.0
		return
	if distance <= wake_distance and _sees(_player.global_position + EYE):
		wake()
		return
	_lit = _lit + delta if _is_lit() else 0.0
	if _lit > light_seconds:
		wake()


func _is_lit() -> bool:
	if _flashlight == null or _beam == null or not _flashlight.is_on or _flashlight.is_blacked_out():
		return false
	var chest: Vector3 = global_position + Vector3(0.0, 1.1, 0.0)
	var from: Vector3 = _beam.global_position
	var way: Vector3 = chest - from
	if way.length() > light_wake_distance:
		return false
	if way.normalized().dot(-_beam.global_basis.z.normalized()) < cos(deg_to_rad(_beam.spot_angle * 0.75)):
		return false
	return _clear(from, chest)


func _chase(delta: float) -> void:
	_leave_crumbs()
	var player_at: Vector3 = _player.global_position
	var target: Vector3 = player_at
	if _sees(player_at + EYE):
		_unseen = 0.0
		_crumbs = PackedVector3Array([player_at])
	else:
		_unseen += delta
		while _crumbs.size() > 1 and (_flat(_crumbs[0] - global_position).length() < 0.35 or _clear(global_position + EYE, _crumbs[1] + EYE)):
			_crumbs.remove_at(0)
		target = _crumbs[0]
	if _unseen > give_up_seconds or global_position.distance_to(_home.origin) > reach:
		state = State.RETURNING
		gave_up.emit()
		return
	_stopped -= delta
	if _stopped > 0.0:
		_go(Vector3.ZERO, delta)
		return
	_go(target - global_position, delta)
	if _own_way.is_empty() or _own_way[-1].distance_to(global_position) > CRUMB_GAP:
		_own_way.append(global_position)
	var gap: Vector3 = player_at - global_position
	if _flat(gap).length() < catch_distance and absf(gap.y) < 1.5 and _unseen == 0.0:
		_catch()


func _return(delta: float) -> void:
	while _own_way.size() > 1 and _flat(_own_way[-1] - global_position).length() < 0.35:
		_own_way.remove_at(_own_way.size() - 1)
	var target: Vector3 = _own_way[-1] if not _own_way.is_empty() else _home.origin
	if _own_way.size() <= 1 and _flat(_home.origin - global_position).length() < 0.35:
		velocity = Vector3.ZERO
		_face(-_home.basis.z, 1.0)
		if state == State.RETURNING:
			state = State.ASLEEP
			_lit = 0.0
			stood_again.emit()
		return
	_go(target - global_position, delta)


func _go(way: Vector3, delta: float) -> void:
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


func _leave_crumbs() -> void:
	if _crumbs.is_empty() or _crumbs[-1].distance_to(_player.global_position) > CRUMB_GAP:
		_crumbs.append(_player.global_position)


func _sees(point: Vector3) -> bool:
	return _clear(global_position + EYE, point)


## Whether nothing solid stands between two points.
func _clear(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.exclude = [get_rid(), _player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _find_player() -> bool:
	if is_instance_valid(_player):
		return true
	_player = Progress.find_player(Progress.level_of(self))
	if _player == null:
		return false
	var found: Array[Node] = _player.find_children("*", "Flashlight", true, false)
	_flashlight = found[0] as Flashlight if not found.is_empty() else null
	_beam = _flashlight.get_node_or_null("Beam") as SpotLight3D if _flashlight != null else null
	return true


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


func _lie_down() -> void:
	state = State.DEAD
	collision_layer = 0
	collision_mask = 0
	_body.rotation.x = -PI / 2.0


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
