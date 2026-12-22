class_name EntityHand
extends Node3D
## A hand that comes out from under something, takes hold of the player's ankle, and
## slides back. Scene: scenes/enemies/entity_hand.tscn, a rough stand-in: a human hand,
## but its fingers have a joint too many and its arm goes on for too long.
## The player lets themself go after the time is up, so nobody can stay stuck.

signal grabbed
## It opened again, only after a grab.
signal let_go

enum Phase { AWAY, REACH, HOLD, BACK }

@export var reach_seconds: float = 0.28
@export var back_seconds: float = 0.55
## How far each finger joint bends when it holds on, in degrees.
@export var grip_degrees: float = 27.0

var phase: Phase = Phase.AWAY

var _player: PlayerController
var _from: Vector3 = Vector3.ZERO
var _tip: Vector3 = Vector3.ZERO
var _farthest: float = 1.7
var _hold_seconds: float = 1.0
var _time: float = 0.0
var _joints: Array[Node3D] = []

@onready var _wrist: Node3D = $Wrist
@onready var _arm: Node3D = $Arm


func _ready() -> void:
	top_level = true
	visible = false
	for finger: Node in $Wrist/Fingers.get_children():
		_joints.append(finger as Node3D)
		for joint: Node in finger.find_children("Joint*", "Node3D"):
			_joints.append(joint as Node3D)


## Shoots out from a point on the floor to the player's ankle. It misses a player who
## is further than `farthest` by then.
func reach(from: Vector3, player: PlayerController, farthest: float, hold_seconds: float) -> void:
	if phase != Phase.AWAY:
		return
	_from = from
	_tip = from
	_player = player
	_farthest = farthest
	_hold_seconds = hold_seconds
	_set_phase(Phase.REACH)
	visible = true


## Gone this instant. A player it holds is free.
func vanish() -> void:
	var held: bool = phase == Phase.HOLD
	_set_phase(Phase.AWAY)
	visible = false
	if held:
		_player.let_go()
		let_go.emit()


func is_out() -> bool:
	return phase != Phase.AWAY


func is_grabbing() -> bool:
	return phase == Phase.REACH or phase == Phase.HOLD


func _physics_process(delta: float) -> void:
	if phase == Phase.AWAY:
		return
	_time += delta
	match phase:
		Phase.REACH:
			var done: float = clampf(_time / reach_seconds, 0.0, 1.0)
			_tip = _from.lerp(_ankle(), done)
			_pose(lerpf(-0.3, 0.0, done))
			if done >= 1.0:
				_close()
		Phase.HOLD:
			_tip = _ankle()
			_pose(minf(_time / 0.08, 1.0) + randf_range(-0.06, 0.06))
			if _time >= _hold_seconds:
				_player.let_go()
				_set_phase(Phase.BACK)
				let_go.emit()
		Phase.BACK:
			var done: float = clampf(_time / back_seconds, 0.0, 1.0)
			_pose(0.4 * (1.0 - done), _tip.lerp(_from, done * done))
			if done >= 1.0:
				_set_phase(Phase.AWAY)
				visible = false


func _close() -> void:
	if _player.global_position.distance_to(_from) > _farthest:
		_set_phase(Phase.BACK)
		return
	_player.hold_still(_hold_seconds)
	_set_phase(Phase.HOLD)
	grabbed.emit()


func _set_phase(new_phase: Phase) -> void:
	phase = new_phase
	_time = 0.0


func _ankle() -> Vector3:
	var back: Vector3 = _from - _player.global_position
	back.y = 0.0
	return _player.global_position + back.normalized() * 0.2 + Vector3.UP * 0.1


func _pose(grip: float, at: Vector3 = _tip) -> void:
	var along: Vector3 = at - _from
	if along.length() < 0.02:
		along = (_player.global_position - _from) * 0.02
	along.y = clampf(along.y, -0.2, 0.2)
	var forward: Vector3 = along.normalized()
	_wrist.global_transform = Transform3D(Basis.looking_at(forward), at - forward * 0.12)
	for joint: Node3D in _joints:
		joint.rotation.x = -deg_to_rad(grip_degrees) * grip
	var length: float = maxf(_from.distance_to(_wrist.global_position), 0.02)
	_arm.global_transform = Transform3D(Basis.looking_at(forward).scaled_local(Vector3(1.0, 1.0, length)),
			(_from + _wrist.global_position) * 0.5)
