class_name EntityTallBody
extends EntityBody
## The placeholder look of the Tall One: 3.5 m of thin bones that folds up to fit
## under doorways and low ceilings, with arms that nearly reach the floor.
## Only looks; the behaviour is in entity_tall_one.gd.

const SPINE: float = 1.0
const HEAD_RADIUS: float = 0.17
## Room it keeps between its head and the ceiling.
const HEADROOM: float = 0.12

@export_group("Tall shape")
@export var full_height: float = 3.5
## It cannot fold up lower than this.
@export var folded_height: float = 1.9
## How fast it folds and unfolds, in metres per second.
@export var fold_speed: float = 3.0
## Seconds one step takes.
@export var stride_seconds: float = 0.45

## Metres between the floor and the lowest thing it is about to walk under.
var room_above: float = 10.0
## 1 while it looks under something. Set by the form.
var bow: float = 0.0
var is_reaching: bool = false
var reach_at: Vector3 = Vector3.ZERO

var _height: float = 3.5
var _time: float = 0.0
var _next_foot: int = 0
var _feet_from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _feet_to: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _feet_left: Array[float] = [0.0, 0.0]
var _palms: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]

@onready var _spine: Node3D = $Spine
@onready var _neck: Node3D = $Neck


func _process(delta: float) -> void:
	_solid = move_toward(_solid, _wanted_solid, delta / maxf(change_seconds, 0.01))
	_apply_solid()
	if not visible:
		return
	_time += delta
	_update_head_snap(delta)
	_height = move_toward(_height, _wanted_height(), fold_speed * delta)
	_pose(delta)


## One foot swings past the other.
func take_step() -> void:
	var foot: int = _next_foot
	_next_foot = 1 - foot
	_feet_from[foot] = _foot(foot)
	_feet_to[foot] = _foot_home(foot) - global_basis.z * 0.5
	_feet_left[foot] = stride_seconds


## The middle of its hips, shoulders and head, for the checks.
func key_points() -> PackedVector3Array:
	return [_spine_from(), _shoulders(), _head.global_position]


func _build() -> void:
	_height = _wanted_height()
	for foot: int in 2:
		_feet_from[foot] = _foot_home(foot)
		_feet_to[foot] = _foot_home(foot)
		_feet_left[foot] = 0.0
		_palms[foot] = _foot_home(foot) + Vector3.UP * 0.6


## How tall it stands right now, in metres: less than its full height under a low ceiling.
func height_now() -> float:
	return _height


func _wanted_height() -> float:
	return clampf(room_above - HEADROOM, folded_height, full_height)


## 0 folded up as far as it goes, 1 standing straight.
func _straight() -> float:
	return clampf((_height - folded_height) / maxf(full_height - folded_height, 0.1), 0.0, 1.0)


func _spine_from() -> Vector3:
	var hips: float = lerpf(1.2, full_height - 1.55, _straight())
	return global_transform * Vector3(0.0, hips, _lean() * 0.5)


func _shoulders() -> Vector3:
	var hips: float = lerpf(1.2, full_height - 1.55, _straight())
	var up: float = minf(hips + SPINE * 0.98, _height - 0.22 - 0.33 * _straight())
	return global_transform * Vector3(0.0, lerpf(up, 0.95, bow), -_lean() * lerpf(0.5, 0.75, bow))


func _lean() -> float:
	return lerpf(lerpf(0.85, 0.2, _straight()), 0.85, bow)


func _pose(delta: float) -> void:
	var hips: Vector3 = _spine_from()
	var shoulders: Vector3 = _shoulders()
	# Folded up, its head hangs in front of its chest. Bowed, it is down by the floor.
	var head_offset := Vector3(0.0, lerpf(-0.12, 0.38, _straight()), lerpf(-0.34, -0.16, _straight()))
	head_offset = head_offset.lerp(Vector3(0.0, -0.65, -0.35), bow)
	head_offset.x += sin(_time * 0.7) * 0.04
	_torso.global_position = shoulders
	_torso.global_basis = global_basis.orthonormalized()
	_head.position = head_offset
	_head.rotation = _head_turn * (1.0 - bow)
	_stretch(_spine, hips, shoulders, 1.9)
	_stretch(_neck, shoulders, _head.global_position, 0.75)
	for side: int in 2:
		var out: Vector3 = global_basis.x * (-1.0 if side == 0 else 1.0)
		_feet_left[side] = maxf(_feet_left[side] - delta, 0.0)
		_pose_joint(_limbs[side], hips + out * 0.11, _foot(side), out * 0.12 - global_basis.z * 0.38 + Vector3.UP * 0.2, 1.0)
		var wanted: Vector3 = shoulders + out * 0.32 - global_basis.z * 0.12
		wanted.y = maxf(global_position.y + 0.12, shoulders.y - 2.15) + sin(_time * 0.9 + side * 2.0) * 0.05
		if is_reaching:
			wanted = shoulders + (reach_at + out * 0.15 - shoulders).limit_length(2.0)
		_palms[side] = _palms[side].lerp(wanted, 1.0 - exp(-5.0 * delta))
		_pose_joint(_limbs[side + 2], shoulders + out * 0.16, _palms[side], out * 0.22 + global_basis.z * 0.22, 0.75)


func _pose_joint(limb: Node3D, from: Vector3, to: Vector3, bend: Vector3, thickness: float) -> void:
	# The shorter the way, the further the joint sticks out.
	var slack: float = clampf(1.6 - from.distance_to(to) * 0.5, 0.25, 1.2)
	var joint: Vector3 = from.lerp(to, 0.5) + bend * slack
	_stretch(limb.get_node("Upper") as Node3D, from, joint, thickness)
	_stretch(limb.get_node("Lower") as Node3D, joint, to, thickness * 0.75)


func _foot_home(foot: int) -> Vector3:
	return global_transform * Vector3(-0.14 if foot == 0 else 0.14, 0.03, 0.05)


func _foot(foot: int) -> Vector3:
	var done: float = 1.0 - _feet_left[foot] / maxf(stride_seconds, 0.01)
	return _feet_from[foot].lerp(_feet_to[foot], smoothstep(0.0, 1.0, done)) + Vector3.UP * sin(done * PI) * 0.12


## Mostly still. Now and then its head is suddenly somewhere else.
func _update_head_snap(delta: float) -> void:
	_twitch_left -= delta
	if _twitch_left > 0.0:
		return
	_twitch_left = randf_range(0.6, 3.5)
	var snap: float = deg_to_rad(head_snap)
	_head_turn = Vector3(randf_range(-0.3, 0.3), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * snap
