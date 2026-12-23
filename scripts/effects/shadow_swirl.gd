class_name ShadowSwirl
extends Node3D
## Dark smoke that swirls around a body. Put it under any monster node, with its
## origin on the floor at the monster's feet: it follows that node and needs
## nothing from its script. It gives off no light: in the dark it cannot be seen,
## and in the flashlight it is a darker shape that hides what is behind it.
## Call gather() to make it come, come_apart() to make it go.
## The settings are read when the game runs, and can be changed while it runs.

## Sent when it has fully gathered, and when it has fully come apart.
signal gathered
signal came_apart

## How dark and thick the smoke is: 0 nothing, 1 the most.
@export_range(0.0, 1.0, 0.01) var strength: float = 0.85:
	set(value):
		strength = value
		_apply()
## Metres from the middle to the smoke. About the half width of the body, and a bit.
@export_range(0.1, 5.0, 0.05) var radius: float = 0.7:
	set(value):
		radius = value
		_apply()
## Metres from the floor to the top of the smoke.
@export_range(0.1, 6.0, 0.05) var height: float = 1.6:
	set(value):
		height = value
		_apply()
## Width of one puff of smoke in metres.
@export_range(0.1, 4.0, 0.05) var puff_size: float = 0.9:
	set(value):
		puff_size = value
		_apply()
## Turns per second around the body. Below zero it turns the other way.
@export_range(-2.0, 2.0, 0.01) var swirl_speed: float = 0.25:
	set(value):
		swirl_speed = value
		_apply()
## How far the smoke climbs as it turns: 0 flat rings, 1 from the floor to the top.
@export_range(0.0, 1.0, 0.01) var rise: float = 0.35:
	set(value):
		rise = value
		_apply()
## Colour of the smoke where light falls on it. Keep it very dark, or it shows as a grey cloud.
@export var colour: Color = Color(0.006, 0.006, 0.008):
	set(value):
		colour = value
		_apply()
## How many puffs of smoke there are around a body up to 1.6 m tall. A taller body gets
## more by itself, so it is as thick at the top as at the knees, up to Most Puffs.
@export_range(4, 200, 1) var puffs: int = 40:
	set(value):
		puffs = value
		_apply()
## The most puffs it ever draws, however tall. Read once, when the level starts.
@export_range(4, 400, 1) var most_puffs: int = 110
@export_group("Coming and going")
## There when the level starts. Off: nothing shows until gather() is called.
@export var starts_gathered: bool = true
## Seconds gather() and come_apart() take when they are called without a time.
@export var change_seconds: float = 1.2
## How many times wider the smoke is while it gathers or comes apart.
@export_range(1.0, 5.0, 0.1) var apart_width: float = 2.4:
	set(value):
		apart_width = value
		_apply()

var _shown: float = 0.0
var _wanted: float = 0.0
var _seconds: float = 1.0
var _motion: ShaderMaterial
var _puff: ShaderMaterial

@onready var _smoke: GPUParticles3D = $Smoke


func _ready() -> void:
	# Its own copies, so two swirls in one level can differ.
	_motion = _smoke.process_material.duplicate() as ShaderMaterial
	_smoke.process_material = _motion
	var mesh: QuadMesh = _smoke.draw_pass_1.duplicate() as QuadMesh
	_puff = mesh.material.duplicate() as ShaderMaterial
	mesh.material = _puff
	_smoke.draw_pass_1 = mesh
	_smoke.amount = maxi(most_puffs, puffs)
	_shown = 1.0 if starts_gathered else 0.0
	_wanted = _shown
	_apply()
	set_process(false)


func _process(delta: float) -> void:
	_shown = move_toward(_shown, _wanted, delta / maxf(_seconds, 0.001))
	_apply()
	if is_equal_approx(_shown, _wanted):
		_shown = _wanted
		_apply()
		set_process(false)
		if _wanted > 0.5:
			gathered.emit()
		else:
			came_apart.emit()


## The smoke draws in from wide around and thickens. Without a time it takes Change Seconds.
func gather(seconds: float = -1.0) -> void:
	_change(1.0, seconds)


## The smoke spreads out and thins away to nothing. Without a time it takes Change Seconds.
func come_apart(seconds: float = -1.0) -> void:
	_change(0.0, seconds)


## True while it is there or on its way in.
func is_gathered() -> bool:
	return _wanted > 0.5


## 0 nothing to see, 1 fully there.
func get_shown() -> float:
	return _shown


## How many puffs it draws at the height it has now.
func get_puffs_now() -> int:
	if _smoke == null:
		return puffs
	return mini(roundi(puffs * maxf(height / 1.6, 1.0)), _smoke.amount)


func _change(wanted: float, seconds: float) -> void:
	_wanted = wanted
	_seconds = change_seconds if seconds < 0.0 else seconds
	if _seconds <= 0.0:
		_shown = wanted
	set_process(true)


func _apply() -> void:
	if _motion == null:
		return
	var eased: float = smoothstep(0.0, 1.0, _shown)
	_motion.set_shader_parameter(&"radius", radius)
	_motion.set_shader_parameter(&"height", height)
	_motion.set_shader_parameter(&"swirl_speed", swirl_speed)
	_motion.set_shader_parameter(&"rise", rise)
	_motion.set_shader_parameter(&"puff_size", puff_size)
	_motion.set_shader_parameter(&"spread", lerpf(apart_width, 1.0, eased))
	_puff.set_shader_parameter(&"smoke_color", Vector3(colour.r, colour.g, colour.b))
	_puff.set_shader_parameter(&"strength", strength * eased)
	_smoke.amount_ratio = clampf(get_puffs_now() / float(_smoke.amount), 0.0, 1.0)
	# Nothing is drawn or worked out while there is nothing to see.
	_smoke.visible = _shown > 0.0
	var reach: float = radius * apart_width * 1.3 + puff_size
	_smoke.visibility_aabb = AABB(Vector3(-reach, -puff_size, -reach), Vector3(reach * 2.0, height * 1.3 + puff_size * 2.0, reach * 2.0))
