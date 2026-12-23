class_name PlayerController
extends CharacterBody3D
## Simple first-person walker for exploring the gray-box.
## Stand, crouch (fits the 0.9 m crawl space) and crawl flat (fits the 0.5 m hole
## between the bedroom closets). No sprint stamina or footsteps yet.

enum Stance { STAND, CROUCH, CRAWL }
## How the player moves right now, for footsteps and for whatever listens to them.
enum Gait { CRAWL, CROUCH, WALK, SPRINT }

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

## The hand-held light. Batteries refill it.
@onready var flashlight: Flashlight = $Head/Camera/Flashlight
## The gun in the hand. It only shows and works while the Inventory's weapon is a pistol.
@onready var pistol: Pistol = $Head/Camera/Pistol
## The same for the bat.
@onready var bat: Bat = $Head/Camera/Bat
## Drinks a beer from the bag.
@onready var drink: Drink = $Head/Camera/Drink
## Off for a moment after a swing of the bat.
var can_sprint: bool = true

@onready var _head: Node3D = $Head
@onready var _collision: CollisionShape3D = $Collision
@onready var _interact_ray: RayCast3D = $Head/Camera/InteractRay
@onready var _prompt: Label = $HUD/Prompt

var _capsule: CapsuleShape3D
var _pitch: float = 0.0
var _held_left: float = 0.0
var _current_height: float = 1.8
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	# Own copy of the shape so changing its height never touches a shared resource.
	_capsule = (_collision.shape as CapsuleShape3D).duplicate()
	_collision.shape = _capsule
	_current_height = stand_height
	_apply_height(_current_height)
	_interact_ray.add_exception(self)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(_delta: float) -> void:
	var target: Node = _interact_target()
	var message: String = String(target.call("get_prompt")) if target != null else ""
	_prompt.text = Settings.key_name("interact") + "   " + message if message != "" else ""


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event
		rotate_y(-motion.screen_relative.x * mouse_sensitivity * Settings.mouse_scale)
		_pitch = clampf(_pitch - motion.screen_relative.y * mouse_sensitivity * Settings.mouse_scale, deg_to_rad(-85.0), deg_to_rad(85.0))
		_head.rotation.x = _pitch
	elif event.is_action_pressed("interact"):
		var target: Node = _interact_target()
		if target != null:
			target.call("interact", self)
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
	if _held_left > 0.0:
		_held_left -= delta
		target_velocity = Vector3.ZERO
		velocity.x = 0.0
		velocity.z = 0.0
	velocity.x = move_toward(velocity.x, target_velocity.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, acceleration * delta)
	move_and_slide()


## Something has hold of the player: they can look around but not walk. It always ends
## by itself after this many seconds.
func hold_still(seconds: float) -> void:
	_held_left = maxf(_held_left, seconds)


func let_go() -> void:
	_held_left = 0.0


func is_held() -> bool:
	return _held_left > 0.0


## Turns the view, for a moment the story takes over. Angles in radians.
func set_view(yaw: float, pitch: float) -> void:
	rotation.y = yaw
	_pitch = clampf(pitch, deg_to_rad(-85.0), deg_to_rad(85.0))
	_head.rotation.x = _pitch


## The yaw (x) and pitch (y) that look at a point from where the eyes are now.
func view_toward(point: Vector3) -> Vector2:
	var gap: Vector3 = point - _head.global_position
	return Vector2(atan2(-gap.x, -gap.z), atan2(gap.y, Vector2(gap.x, gap.z).length()))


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


## Goes by the body's real height, so it is right while standing up or ducking too.
func current_gait() -> Gait:
	if _current_height <= crawl_height + 0.05:
		return Gait.CRAWL
	if _current_height < stand_height - 0.1:
		return Gait.CROUCH
	if can_sprint and Input.is_action_pressed("sprint"):
		return Gait.SPRINT
	return Gait.WALK


func _speed_for_height() -> float:
	match current_gait():
		Gait.CRAWL:
			return crawl_speed
		Gait.CROUCH:
			return crouch_speed
		Gait.SPRINT:
			return sprint_speed
	return walk_speed


## The thing in front of the camera that can be used (a door, later a switch or
## a note): the first node up from what the ray hits that has an interact method.
func _interact_target() -> Node:
	if not _interact_ray.is_colliding():
		return null
	var node: Node = _interact_ray.get_collider() as Node
	while node != null and not node.has_method("interact"):
		node = node.get_parent()
	return node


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
