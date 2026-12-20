class_name PlayerController
extends CharacterBody3D
## Simple first-person walker for exploring the gray-box.
## Stand, crouch (fits the 0.9 m crawl space) and crawl flat (fits the 0.5 m hole
## between the bedroom closets). No sprint stamina or footsteps yet.

enum Stance { STAND, CROUCH, CRAWL }

@export var walk_speed: float = 1.8
@export var sprint_speed: float = 3.2
@export var crouch_speed: float = 0.9
@export var crawl_speed: float = 0.5
@export var acceleration: float = 10.0
@export var mouse_sensitivity: float = 0.0025

@export_group("Body heights (metres)")
@export var stand_height: float = 1.8
@export var crouch_height: float = 0.8
@export var crawl_height: float = 0.42
## How far the eyes sit below the top of the body.
@export var eye_offset: float = 0.15
@export var stance_change_speed: float = 4.0

@onready var _head: Node3D = $Head
@onready var _collision: CollisionShape3D = $Collision

var _capsule: CapsuleShape3D
var _pitch: float = 0.0
var _current_height: float = 1.8
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	# Own copy of the shape so changing its height never touches a shared resource.
	_capsule = (_collision.shape as CapsuleShape3D).duplicate()
	_collision.shape = _capsule
	_current_height = stand_height
	_apply_height(_current_height)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event
		rotate_y(-motion.relative.x * mouse_sensitivity)
		_pitch = clampf(_pitch - motion.relative.y * mouse_sensitivity, deg_to_rad(-85.0), deg_to_rad(85.0))
		_head.rotation.x = _pitch
	elif event.is_action_pressed("pause"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseButton and event.is_pressed() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	var target_height: float = _height_for(_wanted_stance())
	# Never grow into a ceiling: only rise as far as there is room.
	if target_height > _current_height:
		target_height = minf(target_height, _current_height + _headroom(target_height - _current_height))
	_current_height = move_toward(_current_height, target_height, stance_change_speed * delta)
	_apply_height(_current_height)

	if not is_on_floor():
		velocity.y -= _gravity * delta

	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction: Vector3 = (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var target_velocity: Vector3 = direction * _speed_for_height()
	velocity.x = move_toward(velocity.x, target_velocity.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, acceleration * delta)
	move_and_slide()


func _wanted_stance() -> Stance:
	if Input.is_action_pressed("crawl"):
		return Stance.CRAWL
	if Input.is_action_pressed("crouch"):
		return Stance.CROUCH
	return Stance.STAND


func _height_for(stance: Stance) -> float:
	match stance:
		Stance.CRAWL:
			return crawl_height
		Stance.CROUCH:
			return crouch_height
	return stand_height


func _speed_for_height() -> float:
	if _current_height <= crawl_height + 0.05:
		return crawl_speed
	if _current_height < stand_height - 0.1:
		return crouch_speed
	if Input.is_action_pressed("sprint"):
		return sprint_speed
	return walk_speed


## How much the body can grow upward before hitting something (up to `wanted`).
func _headroom(wanted: float) -> float:
	var collision := KinematicCollision3D.new()
	if test_move(global_transform, Vector3.UP * wanted, collision, 0.001):
		return maxf(collision.get_travel().length() - 0.01, 0.0)
	return wanted


func _apply_height(height: float) -> void:
	_capsule.height = maxf(height, _capsule.radius * 2.0)
	_collision.position.y = _capsule.height * 0.5
	_head.position.y = height - eye_offset
