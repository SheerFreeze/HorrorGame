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

var is_open: bool = false

var _angle: float = 0.0
var _target_angle: float = 0.0
var _is_swinging: bool = false

@onready var _hinge: AnimatableBody3D = $Hinge


func _ready() -> void:
	_apply_size()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_angle = move_toward(_angle, _target_angle, swing_speed * delta)
	_hinge.rotation.y = deg_to_rad(_angle)
	if _is_swinging and is_equal_approx(_angle, _target_angle):
		_is_swinging = false
		swing_ended.emit(not is_open)


func get_prompt() -> String:
	if locked:
		return locked_message
	return "Close" if is_open else "Open"


func interact(user: Node3D) -> void:
	if locked:
		# A short rattle against the frame.
		_angle = 2.0
		rattled.emit()
		return
	var from_shut: bool = is_zero_approx(_angle)
	if is_open:
		_target_angle = 0.0
		is_open = false
	else:
		# Positive angles swing the latch side toward local -Z, so open away from the user.
		var side: float = float(swing_direction)
		if swing_direction == 0:
			side = 1.0 if to_local(user.global_position).z > 0.0 else -1.0
		_target_angle = open_angle * side
		is_open = true
	_is_swinging = true
	swing_started.emit(from_shut)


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
