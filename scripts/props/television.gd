@tool
class_name Television
extends LightFixture
## A TV that shows static and throws restless light into the room.
## Scene: scenes/props/furniture/living/tv_stand.tscn. It works like any other
## light: set_on(true) makes it come on by itself.

@export_group("Static")
## How much the static makes its light jump: 0 is steady, 1 is wild.
@export_range(0.0, 1.0, 0.05) var unrest: float = 0.45
## How many times a second the light jumps.
@export_range(1.0, 60.0, 1.0) var jumps_per_second: float = 14.0

@export_group("Parts")
## The mesh with the static on it. Its surface override uses tv_static.gdshader.
@export var screen: MeshInstance3D

var _jump_left: float = 0.0
var _jump_target: float = 1.0
var _jump: float = 1.0


func _update_flicker(delta: float) -> float:
	_jump_left -= delta
	if _jump_left <= 0.0:
		_jump_left = 1.0 / jumps_per_second
		_jump_target = randf_range(1.0 - unrest, 1.0)
	_jump = lerpf(_jump, _jump_target, 1.0 - exp(-40.0 * delta))
	return super(delta) * _jump


func _show(strength: float) -> void:
	super(strength)
	if screen == null:
		return
	var material: ShaderMaterial = screen.get_surface_override_material(0) as ShaderMaterial
	if material != null:
		material.set_shader_parameter("strength", glow * strength)
