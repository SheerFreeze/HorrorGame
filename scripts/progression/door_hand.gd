class_name DoorHand
extends Node3D
## STAND-IN for the hand that pulls the bedroom door shut, until the entity session has made
## the real one. It borrows the rough hand the entity already has. It comes around the
## latch edge from the far side of the door, holds on, and lets go just before the door shuts.

signal touched
signal let_go

@export_range(0.1, 5.0, 0.1, "suffix:s") var reach_seconds: float = 1.3
@export var height: float = 1.5
@export var size: float = 1.35
@export var arm_length: float = 1.4
## How far each finger joint bends around the edge, in degrees.
@export var grip_degrees: float = 27.0
## It lets go when the door is open less than this.
@export_range(0.0, 45.0, 0.5, "suffix:°") var lets_go_at: float = 5.0

var _door: Door
var _reach: float = 0.0
var _joints: Array[Node3D] = []

@onready var _look: EntityHand = $Look
@onready var _wrist: Node3D = $Look/Wrist
@onready var _arm: Node3D = $Look/Arm


func _ready() -> void:
	set_physics_process(false)
	_look.set_physics_process(false)
	for finger: Node in $Look/Wrist/Fingers.get_children():
		_joints.append(finger as Node3D)
		for joint: Node in finger.find_children("Joint*", "Node3D"):
			_joints.append(joint as Node3D)


## Returns once it holds the door.
func reach_in(door: Door) -> void:
	_door = door
	_look.show()
	set_physics_process(true)
	var tween: Tween = create_tween()
	tween.tween_property(self, "_reach", 1.0, reach_seconds).set_trans(Tween.TRANS_SINE)
	await tween.finished
	touched.emit()


func _physics_process(_delta: float) -> void:
	_pose()
	if not _door.is_open and _door.degrees_left() < lets_go_at and _reach == 1.0:
		set_physics_process(false)
		_look.hide()
		let_go.emit()


## First it comes around the edge, then the fingers close one after the other.
func _pose() -> void:
	var hinge: Node3D = _door.get_node("Hinge")
	var comes: float = clampf(_reach / 0.6, 0.0, 1.0)
	var closes: float = clampf((_reach - 0.6) / 0.4, 0.0, 1.0)
	# Fingers point past the panel (-Z), their inside faces the hinge (-X), thumb up.
	var turned := Basis(Vector3.UP * -1.0, Vector3.RIGHT, Vector3.BACK)
	var at := Vector3(_door.width + 0.03 * size + 0.05 * (1.0 - closes), height, 0.05 * size + 0.55 * (1.0 - comes))
	var place: Transform3D = hinge.global_transform * Transform3D(turned, at)
	_wrist.global_transform = Transform3D(place.basis.scaled_local(Vector3.ONE * size), place.origin)
	for joint: Node3D in _joints:
		joint.rotation.x = -deg_to_rad(grip_degrees) * lerpf(0.12, 1.0, closes)
	var elbow: Vector3 = place.origin + place.basis.z * arm_length - Vector3.UP * 0.25
	var along: Vector3 = place.origin - elbow
	_arm.global_transform = Transform3D(Basis.looking_at(along.normalized()).scaled_local(Vector3(size, size, along.length())),
			(elbow + place.origin) * 0.5)
