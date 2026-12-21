@tool
class_name Television
extends LightFixture
## A TV that shows static and throws restless light into the room.
## Scene: scenes/props/furniture/living/tv_stand.tscn. It works like any other
## light: set_on(true) makes it come on by itself.

## A picture came up in place of the static.
signal picture_shown

@export_group("Static")
## How much the static makes its light jump: 0 is steady, 1 is wild.
@export_range(0.0, 1.0, 0.05) var unrest: float = 0.45
## How many times a second the light jumps.
@export_range(1.0, 60.0, 1.0) var jumps_per_second: float = 14.0

@export_group("Parts")
## The mesh with the static on it. Its surface override uses tv_static.gdshader.
@export var screen: MeshInstance3D

## 0 is wild static. Toward 1 the snow fades and the light stops jumping.
var calm: float = 0.0:
	set(value):
		calm = clampf(value, 0.0, 1.0)
		_set_on_screen("calm", calm)
## While this is on, the switch only sends `switch_used`; whoever set it decides what happens.
var holds_switch: bool = false

var _has_picture: bool = false
var _jump_left: float = 0.0
var _jump_target: float = 1.0
var _jump: float = 1.0


func _update_flicker(delta: float) -> float:
	_jump_left -= delta
	if _jump_left <= 0.0:
		_jump_left = 1.0 / jumps_per_second
		_jump_target = randf_range(1.0 - unrest, 1.0)
	_jump = lerpf(_jump, _jump_target, 1.0 - exp(-40.0 * delta))
	return super(delta) * lerpf(_jump, 1.0, calm)


## No words over a picture, or in the hush before it.
func get_prompt() -> String:
	return "" if _has_picture or calm > 0.0 else super()


func interact(user: Node3D) -> void:
	if holds_switch and is_lit():
		switch_used.emit()
		return
	super(user)


## Shows a picture instead of the static for as long as the TV is on.
func show_picture(picture: Texture2D) -> void:
	_has_picture = true
	_set_on_screen("picture", picture)
	_set_on_screen("picture_amount", 1.0)
	picture_shown.emit()


func hide_picture() -> void:
	_has_picture = false
	_set_on_screen("picture_amount", 0.0)
	_set_on_screen("picture", null)


func _set_on_screen(what: StringName, value: Variant) -> void:
	var material: ShaderMaterial = screen.get_surface_override_material(0) as ShaderMaterial if screen != null else null
	if material != null:
		material.set_shader_parameter(what, value)


func _show(strength: float) -> void:
	super(strength)
	if screen == null:
		return
	var material: ShaderMaterial = screen.get_surface_override_material(0) as ShaderMaterial
	if material != null:
		material.set_shader_parameter("strength", glow * strength)
