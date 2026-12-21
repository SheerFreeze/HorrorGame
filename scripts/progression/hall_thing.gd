class_name HallThing
extends CharacterBody3D
## STAND-IN for the first enemy, the thing whose hand closed the bedroom door, until the entity
## session has made the real one. Same names, so it can be swapped: start(), take_shot(),
## `died`, `caught_player`. It waits out of sight. On start() heavy footsteps come around the
## corner (the marker `corner`), and without stopping it charges at the player, screaming.
## It follows them into rooms and through doors, so it has to be shot, and fast.
## Where it does not fit, such as the child's closet, it waits outside for a moment, goes back
## around the corner, and start() brings it out again.

## It sets off, still out of sight.
signal noticed_player
## A foot comes down.
signal stepped
signal screamed
## It starts to run.
signal rushed
signal was_hit(on_head: bool)
signal died
signal caught_player
## It is back out of sight, still alive.
signal gave_up

enum State { WAITING, WALKING, COMING, LEAVING, DEAD }

@export var dead_id: StringName = &"hall_thing_dead"
@export_range(1, 30) var health: int = 5
@export_range(1, 10) var head_damage: int = 3
## Higher than this above its feet counts as the head.
@export var head_height: float = 1.65
@export_range(0.3, 2.0, 0.05, "suffix:m") var catch_distance: float = 0.85
@export_group("Coming around the corner")
## It walks here first. Place it where the player can see it from the hall.
@export var corner: Marker3D
@export_range(0.2, 5.0, 0.1, "suffix:m/s") var walk_speed: float = 1.7
## It charges sooner when the player is this close.
@export_range(0.0, 20.0, 0.5, "suffix:m") var charge_sooner_distance: float = 5.0
@export_group("Running")
## The player sprints at 3.2.
@export_range(1.0, 15.0, 0.1, "suffix:m/s") var rush_speed: float = 7.0
@export_range(1.0, 60.0, 0.5, "suffix:m/s²") var rush_acceleration: float = 20.0
## How much speed a hit takes off. 1 stops it dead.
@export_range(0.0, 1.0, 0.05) var hit_slows: float = 0.5
## A shut door holds it up for this long.
@export_range(0.0, 5.0, 0.05, "suffix:s") var door_seconds: float = 0.4
## It waits this long outside a place it cannot get into.
@export_range(0.0, 30.0, 0.5, "suffix:s") var wait_outside_seconds: float = 3.0
@export_group("Footsteps")
@export_range(0.2, 3.0, 0.05, "suffix:m") var walk_step: float = 0.95
@export_range(0.2, 4.0, 0.05, "suffix:m") var run_step: float = 1.7

const REPATH_SECONDS: float = 0.15

var state: State = State.WAITING

var _player: PlayerController
var _navigation: EntityNavigation
var _path: PackedVector3Array = []
var _repath_left: float = 0.0
var _door_left: float = 0.0
var _speed: float = 0.0
var _walked: float = 0.0
var _layer: int = 0
var _home: Transform3D
## Where the way to the player ends. It can be short of them.
var _way_end: Vector3
var _outside: float = 0.0

@onready var _body: Node3D = $Body
@onready var _black: ColorRect = $Screen/Black
@onready var _steps: AudioStreamPlayer3D = $Steps
@onready var _scream: AudioStreamPlayer3D = $Scream


func _ready() -> void:
	_black.hide()
	_layer = collision_layer
	_home = global_transform
	if Progress.has(dead_id):
		_lie_down()
		global_transform = Progress.place_of(dead_id)
		return
	hide()
	collision_layer = 0


## The player is in the hall.
func start() -> void:
	if state != State.WAITING:
		return
	var level: Node = Progress.level_of(self)
	_player = Progress.find_player(level)
	var found: Array[Node] = level.find_children("*", "EntityNavigation", true, false)
	_navigation = found[0] as EntityNavigation if not found.is_empty() else null
	show()
	collision_layer = _layer
	state = State.WALKING
	_step()
	noticed_player.emit()


func take_shot(point: Vector3, _direction: Vector3) -> void:
	if state == State.DEAD:
		return
	if state == State.WAITING:
		start()
	# A hit never leaves it standing: it comes at once.
	if state != State.COMING:
		_rush()
	var on_head: bool = point.y - global_position.y > head_height
	health -= head_damage if on_head else 1
	_speed *= 1.0 - hit_slows
	was_hit.emit(on_head)
	if health <= 0:
		_die()


func _physics_process(delta: float) -> void:
	match state:
		State.WALKING:
			_walk(delta)
		State.COMING:
			_run(delta)
		State.LEAVING:
			_leave(delta)


func _walk(delta: float) -> void:
	var gap: Vector3 = _flat(corner.global_position - global_position)
	if gap.length() < 0.15 or _flat(_player.global_position - global_position).length() < charge_sooner_distance:
		_rush()
		return
	_go(gap.normalized(), walk_speed, delta)
	_count_steps(walk_step)


## It goes on from the speed it had, so it never stands still.
func _rush() -> void:
	if not _scream.playing:
		_scream.play()
		screamed.emit()
	_speed = _flat(velocity).length()
	state = State.COMING
	_outside = 0.0
	_repath_left = 0.0
	_body.rotation = Vector3(deg_to_rad(-14.0), 0.0, 0.0)
	rushed.emit()


func _run(delta: float) -> void:
	if _flat(_player.global_position - global_position).length() < catch_distance \
			and absf(_player.global_position.y - global_position.y) < 1.5:
		_catch()
		return
	_door_left = maxf(_door_left - delta, 0.0)
	if _door_left > 0.0:
		_speed = 0.0
		return
	_speed = move_toward(_speed, rush_speed, rush_acceleration * delta)
	var way: Vector3 = _way_to(_player.global_position, delta)
	if way.is_zero_approx():
		# As far as it fits. It still reaches for a player under a bed.
		_go(_flat(_player.global_position - global_position).normalized(), walk_speed, delta)
		_outside += delta
		if _outside >= wait_outside_seconds:
			state = State.LEAVING
			_repath_left = 0.0
			_body.rotation = Vector3.ZERO
			_speed = 0.0
		return
	_open_door(way)
	if _door_left > 0.0:
		return
	_go(way, _speed, delta)
	_count_steps(run_step)
	_body.rotation.z = sin(_walked / run_step * PI) * 0.12


## Back around the corner. It turns on the player as soon as it can get to them.
func _leave(delta: float) -> void:
	# Looked at just before each new path.
	if _repath_left <= delta and _can_reach_player():
		_rush()
		return
	var way: Vector3 = _way_to(_home.origin, delta)
	if way.is_zero_approx():
		state = State.WAITING
		global_transform = _home
		hide()
		collision_layer = 0
		gave_up.emit()
		return
	_go(way, walk_speed, delta)
	_count_steps(walk_step)


func _can_reach_player() -> bool:
	if _navigation == null:
		return false
	var points: PackedVector3Array = _navigation.path(global_position, _player.global_position)
	return not points.is_empty() and _flat(points[-1] - _player.global_position).length() < catch_distance


## Along the paths the entity uses, or straight there while there are none. Zero at the end.
func _way_to(target: Vector3, delta: float) -> Vector3:
	_repath_left -= delta
	if _repath_left <= 0.0:
		_repath_left = REPATH_SECONDS
		_path = _navigation.path(global_position, target) \
				if _navigation != null and _navigation.is_ready else PackedVector3Array()
		_way_end = target if _path.is_empty() else _path[-1]
	while not _path.is_empty() and _flat(_path[0] - global_position).length() < 0.25:
		_path.remove_at(0)
	var gap: Vector3 = _flat((_way_end if _path.is_empty() else _path[0]) - global_position)
	return Vector3.ZERO if gap.length() < 0.25 else gap.normalized()


func _go(way: Vector3, speed: float, delta: float) -> void:
	velocity = way * speed
	if not way.is_zero_approx():
		rotation.y = rotate_toward(rotation.y, atan2(-way.x, -way.z), 12.0 * delta)
	var from: Vector3 = global_position
	move_and_slide()
	_walked += global_position.distance_to(from)


## A shut door in its way flies open.
func _open_door(way: Vector3) -> void:
	var chest: Vector3 = global_position + Vector3.UP
	var ray := PhysicsRayQueryParameters3D.create(chest, chest + way * 1.4, 1, [get_rid(), _player.get_rid()])
	var found: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	if found.is_empty():
		return
	var door: Door = (found["collider"] as Node).get_parent() as Door
	if door == null or door.locked:
		return
	# The leaf never pins it to a wall.
	add_collision_exception_with(found["collider"] as Node)
	if not door.is_open or door.is_ajar():
		door.interact(self)
		_door_left = door_seconds


func _count_steps(length: float) -> void:
	if _walked >= length:
		_walked = 0.0
		_step()


func _step() -> void:
	_steps.play()
	stepped.emit()


func _die() -> void:
	state = State.DEAD
	_scream.stop()
	Progress.remember_place(dead_id, global_transform)
	Progress.add(dead_id)
	died.emit()
	collision_layer = 0
	var tween: Tween = create_tween()
	tween.tween_property(_body, "transform", _lying(), 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _lie_down() -> void:
	state = State.DEAD
	collision_layer = 0
	_body.transform = _lying()


func _lying() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(88.0)), Vector3(0.0, 0.16, -0.9))


func _catch() -> void:
	state = State.WAITING
	caught_player.emit()
	_black.show()
	_player.set_physics_process(false)
	await get_tree().create_timer(1.2).timeout
	get_tree().reload_current_scene()


func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z)
