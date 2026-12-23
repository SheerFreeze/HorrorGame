class_name LightLever
extends StaticBody3D
## The lever on a post that turns on the lights of a lane. `LaneLights`, its parent, does the rest.
## Scene: scenes/progression/light_lever.tscn, origin on the ground, front +Z.

signal pulled
## Pulled with the power out: nothing comes on.
signal pulled_dead

@export var prompt: String = "Pull the lever"
## What he says when nothing comes on any more.
@export var dead_message: String = ""
@export_range(0.05, 3.0, 0.05, "suffix:s") var seconds: float = 0.35

var is_down: bool = false
var has_power: bool = true

@onready var _handle: Node3D = $Handle


func get_prompt() -> String:
	return "" if is_down and has_power else prompt


func interact(_user: Node3D) -> void:
	if not has_power:
		pulled_dead.emit()
		if dead_message != "":
			Progress.message_shown.emit(dead_message)
		return
	if is_down:
		return
	put_down(false)
	pulled.emit()


func put_down(at_once: bool) -> void:
	is_down = true
	if at_once:
		_handle.rotation_degrees.x = 130.0
	else:
		create_tween().tween_property(_handle, ^"rotation_degrees:x", 130.0, seconds).set_trans(Tween.TRANS_QUAD)
