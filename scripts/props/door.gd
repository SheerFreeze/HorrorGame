@tool
class_name Door
extends Node3D
## A hinged door the player can open and close with the interact key.
## Scene: scenes/props/door.tscn. The hinge sits at this node's origin; the
## closed panel runs along local +X, from the hinge to the latch side. It always
## swings away from the player. Width, height and thickness resize the panel in
## the editor too.

## Someone starts to open or close it. `from_shut` is true when the latch had to be turned.
signal swing_started(from_shut: bool)
## It stopped moving. `is_shut` is true when it met its frame.
signal swing_ended(is_shut: bool)
## Someone tried it while it was locked.
signal rattled
## The story moves it slowly. Comes instead of swing_started; swing_ended follows as usual.
signal creaking(degrees_per_second: float)
## The lock turned, by the story or by a key.
signal locked_shut
signal unlocked

@export var width: float = 0.9:
	set(value):
		width = value
		_apply_size()
@export var height: float = 2.2:
	set(value):
		height = value
		_apply_size()
@export var thickness: float = 0.045:
	set(value):
		thickness = value
		_apply_size()
@export var open_angle: float = 100.0
## Which way the door opens: 1 swings the latch toward local -Z, -1 toward local +Z,
## 0 always away from whoever opens it. Real doors open into rooms, not halls.
@export_enum("Toward +Z:-1", "Away from user:0", "Toward -Z:1") var swing_direction: int = 0
## Degrees per second.
@export var swing_speed: float = 150.0
@export var locked: bool = false
## A solid outside door: it closes with a heavier sound.
@export var heavy: bool = false
@export var locked_message: String = "Locked"
## Said in place of the locked message, for a lock nobody knows of yet. The story clears it.
var untried_prompt: String = ""
## The item that unlocks it, for example cellar_key. Empty: no key fits.
@export var key_id: StringName = &""
## The side where the lock turns without a key, for example because the key is in it.
@export_enum("+Z side:1", "None:0", "-Z side:-1") var free_side: int = 0

var is_open: bool = false

var _angle: float = 0.0
var _target_angle: float = 0.0
var _is_swinging: bool = false
## Degrees per second for this swing only. 0 uses swing_speed.
var _story_speed: float = 0.0
## Asked to lock while it was still open: it locks when it meets its frame.
var _lock_when_shut: bool = false

@onready var _hinge: AnimatableBody3D = $Hinge


func _ready() -> void:
	_apply_size()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var speed: float = _story_speed if _story_speed > 0.0 else swing_speed
	_angle = move_toward(_angle, _target_angle, speed * delta)
	_hinge.rotation.y = deg_to_rad(_angle)
	if _is_swinging and is_equal_approx(_angle, _target_angle):
		_is_swinging = false
		_story_speed = 0.0
		swing_ended.emit(not is_open)
		if _lock_when_shut and not is_open:
			lock_door()


func get_prompt() -> String:
	if locked:
		if _can_unlock():
			return "Unlock"
		return untried_prompt if untried_prompt != "" else locked_message
	return "Close" if is_open and not is_ajar() else "Open"


func interact(user: Node3D) -> void:
	if locked and _can_unlock(user):
		unlock_door()
		return
	if locked:
		rattle()
		return
	if is_ajar():
		open_wide(user)
		return
	_story_speed = 0.0
	_lock_when_shut = false
	var from_shut: bool = is_zero_approx(_angle)
	if is_open:
		_target_angle = 0.0
		is_open = false
	else:
		_target_angle = open_angle * _side_for(user)
		is_open = true
	_is_swinging = true
	swing_started.emit(from_shut)


## A short rattle against the frame.
func rattle() -> void:
	_angle = 2.0
	rattled.emit()


## Pushes a door that is open a crack all the way open. Anyone can: the player or the entity.
func open_wide(user: Node3D) -> void:
	if locked or not is_ajar():
		return
	_story_speed = 0.0
	# It goes on the way it already stands.
	var side: float = _side_for(user) if is_zero_approx(_angle) else signf(_angle)
	_target_angle = open_angle * side
	_is_swinging = true
	swing_started.emit(false)


## Open, but only a crack.
func is_ajar() -> bool:
	return is_open and absf(_target_angle) < open_angle - 1.0


## The story closes it, at its own pace. Does nothing to a door that is shut.
func shut(degrees_per_second: float) -> void:
	if not is_open:
		return
	_story_speed = degrees_per_second
	_target_angle = 0.0
	is_open = false
	_is_swinging = true
	creaking.emit(degrees_per_second)


## The story opens it, all the way or just a crack, at its own pace.
func open_to(degrees: float, degrees_per_second: float) -> void:
	_story_speed = degrees_per_second
	_lock_when_shut = false
	_target_angle = degrees * _story_side()
	is_open = true
	_is_swinging = true
	creaking.emit(degrees_per_second)


## Puts it somewhere at once, without a sound: how a scene starts, or a checkpoint.
func place(degrees: float, is_locked: bool) -> void:
	_angle = degrees
	_target_angle = degrees
	_is_swinging = false
	_story_speed = 0.0
	_lock_when_shut = false
	is_open = not is_zero_approx(degrees)
	locked = is_locked


## Locks at once when it is shut, or as soon as it meets its frame.
func lock_door() -> void:
	if locked:
		return
	_lock_when_shut = is_open or not is_zero_approx(_angle)
	if _lock_when_shut:
		return
	locked = true
	locked_shut.emit()


func unlock_door() -> void:
	_lock_when_shut = false
	if not locked:
		return
	locked = false
	unlocked.emit()


## Where it stands or is going, in degrees.
func target_degrees() -> float:
	return _target_angle


## How far it still has to swing.
func degrees_left() -> float:
	return absf(_target_angle - _angle)


## Positive angles swing the latch side toward local -Z, so doors open away from the user.
func _side_for(user: Node3D) -> float:
	if swing_direction != 0:
		return float(swing_direction)
	return 1.0 if to_local(user.global_position).z > 0.0 else -1.0


func _story_side() -> float:
	return 1.0 if swing_direction == 0 else float(swing_direction)


func _can_unlock(user: Node3D = null) -> bool:
	if key_id != &"" and Progress.has(key_id):
		return true
	if free_side == 0:
		return false
	var person: Node3D = user if user != null else get_viewport().get_camera_3d()
	return person != null and signf(to_local(person.global_position).z) == float(free_side)


func _apply_size() -> void:
	var collision: CollisionShape3D = get_node_or_null("Hinge/Collision")
	var mesh_instance: MeshInstance3D = get_node_or_null("Hinge/Mesh")
	if collision == null or mesh_instance == null:
		return
	var panel_size := Vector3(maxf(width - 0.02, 0.05), maxf(height - 0.01, 0.05), thickness)
	var centre := Vector3(width * 0.5, height * 0.5, 0.0)
	(collision.shape as BoxShape3D).size = panel_size
	collision.position = centre
	(mesh_instance.mesh as BoxMesh).size = panel_size
	mesh_instance.position = centre
