class_name Drawer
extends StaticBody3D
## A drawer that slides out of a piece of furniture with E, and back in. It is a node inside the piece
## (for example `Drawer1` in scenes/props/furniture/bedroom/dresser.tscn), sliding along its own +Z.
## Things put under it in the scene tree ride with it, and can only be taken once it is open.

signal slide_started(is_opening: bool)
## It stopped. `is_shut` is true when it is fully in.
signal slide_ended(is_shut: bool)
## Someone pulled at it while it is locked.
signal rattled

const MESSAGE_TIME: float = 1.5

## Metres it comes out.
@export_range(0.05, 1.5, 0.01, "suffix:m") var pull_out: float = 0.4
@export_range(0.05, 3.0, 0.05, "suffix:s") var slide_seconds: float = 0.45
@export var starts_open: bool = false
## Locked until this has been taken or done (a name in Progress). Empty: never locked.
@export var key_id: StringName = &""
@export var locked_message: String = "Locked"

var is_open: bool = false

var _shut_position: Vector3 = Vector3.ZERO
var _message_left: float = 0.0
var _tween: Tween


func _ready() -> void:
	add_to_group(&"openables")
	_shut_position = position
	if starts_open:
		is_open = true
		position = _out_position()


func _process(delta: float) -> void:
	_message_left = maxf(_message_left - delta, 0.0)


func get_prompt() -> String:
	if _message_left > 0.0:
		return locked_message
	return "Close" if is_open else "Open"


func interact(_user: Node3D) -> void:
	if is_locked():
		_message_left = MESSAGE_TIME
		rattled.emit()
	elif is_open:
		close()
	else:
		open()


func is_locked() -> bool:
	return key_id != &"" and not Progress.has(key_id)


## Slides it out. `seconds` below zero uses Slide Seconds; a small number throws it open.
func open(seconds: float = -1.0) -> void:
	_slide(true, seconds)


func close(seconds: float = -1.0) -> void:
	_slide(false, seconds)


## Where it stands when fully out: along its own +Z, whichever way the piece has it facing.
func _out_position() -> Vector3:
	return _shut_position + transform.basis.z.normalized() * pull_out


func _slide(open_it: bool, seconds: float) -> void:
	if is_open == open_it:
		return
	is_open = open_it
	slide_started.emit(open_it)
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "position", _out_position() if open_it else _shut_position, slide_seconds if seconds < 0.0 else seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(func() -> void: slide_ended.emit(not is_open))
