@tool
class_name Door
extends Node3D
## A hinged door the player can open and close with the interact key.
## The hinge sits at this node's origin; the closed panel runs along local +X,
## from the hinge to the latch side. It always swings away from the player.

@export var width: float = 0.9
@export var height: float = 2.1
@export var thickness: float = 0.045
@export var open_angle: float = 100.0
## Degrees per second.
@export var swing_speed: float = 150.0
@export var locked: bool = false
@export var locked_message: String = "Locked"
@export var color: Color = Color(0.36, 0.27, 0.2)

var is_open: bool = false

var _hinge: AnimatableBody3D
var _angle: float = 0.0
var _target_angle: float = 0.0


func _ready() -> void:
	_build()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _hinge == null:
		return
	_angle = move_toward(_angle, _target_angle, swing_speed * delta)
	_hinge.rotation.y = deg_to_rad(_angle)


func get_prompt() -> String:
	if locked:
		return locked_message
	return "Close" if is_open else "Open"


func interact(user: Node3D) -> void:
	if locked:
		# A short rattle against the frame.
		_angle = 2.0
		return
	if is_open:
		_target_angle = 0.0
		is_open = false
	else:
		# Positive angles swing the latch side toward local -Z, so open away from the user.
		var side: float = 1.0 if to_local(user.global_position).z > 0.0 else -1.0
		_target_angle = open_angle * side
		is_open = true


func _build() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_hinge = AnimatableBody3D.new()
	_hinge.name = "Hinge"
	add_child(_hinge)

	var panel_size := Vector3(maxf(width - 0.02, 0.05), maxf(height - 0.01, 0.05), thickness)
	var panel_centre := Vector3(width * 0.5, height * 0.5, 0.0)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = panel_size
	collision.shape = shape
	collision.position = panel_centre
	_hinge.add_child(collision)

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.position = panel_centre
	var mesh := BoxMesh.new()
	mesh.size = panel_size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	mesh.material = material
	mesh_instance.mesh = mesh
	_hinge.add_child(mesh_instance)
