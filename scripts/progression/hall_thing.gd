class_name HallThing
extends CharacterBody3D
## STAND-IN for the first enemy, the thing whose hand closed the bedroom door, until the entity
## session has made the real one. Same names, so it can be swapped: start(), take_shot(),
## `died`, `caught_player`. It stands in the left hall, turns, walks, then rushes.

signal noticed_player
signal rushed
signal was_hit(on_head: bool)
signal died
signal caught_player

enum State { WAITING, TURNING, COMING, DEAD }

@export var dead_id: StringName = &"hall_thing_dead"
@export_range(1, 30) var health: int = 5
@export_range(1, 10) var head_damage: int = 3
@export_range(0.0, 10.0, 0.1, "suffix:s") var turn_seconds: float = 2.2
@export var walk_speed: float = 0.9
@export var rush_speed: float = 3.9
@export_range(0.5, 20.0, 0.1, "suffix:m") var rush_distance: float = 5.0
@export_range(0.3, 2.0, 0.05, "suffix:m") var catch_distance: float = 0.85
## Higher than this above its feet counts as the head.
@export var head_height: float = 1.65
## The doorway between the hall and the child's room.
@export var doorway: Marker3D

var state: State = State.WAITING

var _player: PlayerController
var _is_rushing: bool = false
var _stagger_left: float = 0.0

@onready var _body: Node3D = $Body
@onready var _black: ColorRect = $Screen/Black


func _ready() -> void:
	_black.hide()
	if Progress.has(dead_id):
		_lie_down()
		global_transform = Progress.place_of(dead_id)


## It has heard the player.
func start() -> void:
	if state != State.WAITING:
		return
	_player = Progress.find_player(Progress.level_of(self))
	state = State.TURNING
	noticed_player.emit()
	var tween: Tween = create_tween()
	tween.tween_property(self, "rotation:y", rotation.y + PI, turn_seconds).set_trans(Tween.TRANS_SINE)
	await tween.finished
	if state == State.TURNING:
		state = State.COMING


func take_shot(point: Vector3, _direction: Vector3) -> void:
	if state == State.DEAD:
		return
	start()
	var on_head: bool = point.y - global_position.y > head_height
	health -= head_damage if on_head else 1
	_stagger_left = 0.35
	was_hit.emit(on_head)
	if health <= 0:
		_die()


func _physics_process(delta: float) -> void:
	if state != State.COMING:
		return
	_stagger_left = maxf(_stagger_left - delta, 0.0)
	var gap: Vector3 = _player.global_position - global_position
	gap.y = 0.0
	if gap.length() < catch_distance:
		_catch()
		return
	if gap.length() < rush_distance and not _is_rushing:
		_is_rushing = true
		rushed.emit()
	var goal: Vector3 = gap
	if doorway != null and (_player.global_position.z < doorway.global_position.z) != (global_position.z < doorway.global_position.z):
		var to_door: Vector3 = doorway.global_position - global_position
		to_door.y = 0.0
		if to_door.length() > 0.3:
			goal = to_door
	var speed: float = 0.0 if _stagger_left > 0.0 else (rush_speed if _is_rushing else walk_speed)
	velocity = goal.normalized() * speed
	if goal.length() > 0.05:
		rotation.y = rotate_toward(rotation.y, atan2(-goal.x, -goal.z), 6.0 * delta)
	move_and_slide()


func _die() -> void:
	state = State.DEAD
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
