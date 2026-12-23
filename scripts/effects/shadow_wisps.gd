class_name ShadowWisps
extends Node3D
## Dark wisps left behind a monster as it moves. Put it under any monster node,
## with its origin on the floor at the monster's feet: it watches how fast that
## node moves by itself and needs nothing from its script. Standing still leaves
## nothing; the faster it goes, the thicker the trail. The wisps stay where they
## were left and thin away. Like the swirl, it gives off no light.
## The settings are read when the game runs, and can be changed while it runs.

## How dark and thick the wisps are: 0 nothing, 1 the most.
@export_range(0.0, 1.0, 0.01) var strength: float = 0.8:
	set(value):
		strength = value
		_apply()
## Metres from the middle within which wisps are left. About the half width of the body.
@export_range(0.05, 3.0, 0.05) var width: float = 0.35:
	set(value):
		width = value
		_apply()
## Metres from the floor to the highest wisp.
@export_range(0.1, 6.0, 0.05) var height: float = 1.5:
	set(value):
		height = value
		_apply()
## Width of one wisp in metres when it is left.
@export_range(0.1, 4.0, 0.05) var puff_size: float = 0.6:
	set(value):
		puff_size = value
		_apply()
## How many times wider a wisp is by the time it has thinned away.
@export_range(1.0, 5.0, 0.1) var growth: float = 2.2:
	set(value):
		growth = value
		_apply()
## Metres per second the wisps climb.
@export_range(-1.0, 2.0, 0.01) var rise: float = 0.12:
	set(value):
		rise = value
		_apply()
## Metres per second the wisps drift sideways at first.
@export_range(0.0, 2.0, 0.01) var drift: float = 0.25:
	set(value):
		drift = value
		_apply()
## Colour of the wisps where light falls on them. Keep it very dark.
@export var colour: Color = Color(0.006, 0.006, 0.008):
	set(value):
		colour = value
		_apply()
@export_group("Moving")
## Leaves wisps when the level starts. Off: nothing until start_trailing() is called.
@export var starts_trailing: bool = true
## Below this speed, in metres per second, it leaves nothing.
@export var still_speed: float = 0.3
## At this speed and above the trail is at its thickest.
@export var full_speed: float = 3.0
## A move longer than this in one frame is a jump to another place, and leaves no trail.
@export var jump_metres: float = 2.0

var _trailing: bool = true
var _last_position: Vector3 = Vector3.ZERO
var _amount: float = 0.0
var _puff: ShaderMaterial
var _motion: ShaderMaterial

@onready var _smoke: GPUParticles3D = $Smoke


func _ready() -> void:
	# Its own copies, so two trails in one level can differ.
	_motion = _smoke.process_material.duplicate() as ShaderMaterial
	_smoke.process_material = _motion
	var mesh: QuadMesh = _smoke.draw_pass_1.duplicate() as QuadMesh
	_puff = mesh.material.duplicate() as ShaderMaterial
	mesh.material = _puff
	_smoke.draw_pass_1 = mesh
	_trailing = starts_trailing
	_last_position = global_position
	_smoke.amount_ratio = 0.0
	_apply()


func _process(delta: float) -> void:
	var moved: float = global_position.distance_to(_last_position)
	_last_position = global_position
	var wanted: float = 0.0
	if _trailing and is_visible_in_tree() and delta > 0.0 and moved <= jump_metres:
		wanted = clampf(inverse_lerp(still_speed, full_speed, moved / delta), 0.0, 1.0)
	# Thickens quickly and thins a little slower, so one stutter makes no gap.
	_amount = move_toward(_amount, wanted, delta * (6.0 if wanted > _amount else 3.0))
	_smoke.amount_ratio = _amount


## Leaves wisps again whenever it moves.
func start_trailing() -> void:
	_trailing = true


## Leaves no more wisps. The ones already there thin away by themselves.
func stop_trailing() -> void:
	_trailing = false


func is_trailing() -> bool:
	return _trailing


## How thick the trail is now: 0 nothing is being left, 1 the most.
func get_amount() -> float:
	return _amount


## Seconds a wisp lasts. Change it with Lifetime on Smoke.
func get_seconds() -> float:
	return _smoke.lifetime


func _apply() -> void:
	if _motion == null:
		return
	_motion.set_shader_parameter(&"width", width)
	_motion.set_shader_parameter(&"height", height)
	_motion.set_shader_parameter(&"puff_size", puff_size)
	_motion.set_shader_parameter(&"growth", growth)
	_motion.set_shader_parameter(&"rise", rise)
	_motion.set_shader_parameter(&"drift", drift)
	_puff.set_shader_parameter(&"smoke_color", Vector3(colour.r, colour.g, colour.b))
	_puff.set_shader_parameter(&"strength", strength)
	# The trail lies behind it, so the part that counts as on screen must reach back that far.
	var reach: float = maxf(full_speed, 6.0) * _smoke.lifetime + width + puff_size * growth
	_smoke.visibility_aabb = AABB(Vector3(-reach, -1.0, -reach), Vector3(reach * 2.0, height + 3.0, reach * 2.0))
