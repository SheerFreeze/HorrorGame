class_name CabinetDoor
extends StaticBody3D
## A small furniture door that swings open with E, and shut again. It is a node inside the piece
## (for example `DoorLeft` in scenes/props/furniture/kitchen/counter.tscn) with its origin on the hinge.
## What is behind it can only be taken once it is open.

signal swing_started(is_opening: bool)
## It stopped. `is_shut` is true when it is fully shut.
signal swing_ended(is_shut: bool)
## Someone pulled at it while it is locked.
signal rattled

const MESSAGE_TIME: float = 1.5

## Degrees it swings open. Below zero swings the other way, for a hinge on the right.
@export_range(-170.0, 170.0, 1.0, "suffix:°") var open_angle: float = 110.0
@export_range(0.05, 3.0, 0.05, "suffix:s") var swing_seconds: float = 0.5
@export var starts_open: bool = false
## Locked until this has been taken or done (a name in Progress). Empty: never locked.
@export var key_id: StringName = &""
@export var locked_message: String = "Locked"

var is_open: bool = false

var _shut_turn: float = 0.0
var _message_left: float = 0.0
var _tween: Tween


func _ready() -> void:
	add_to_group(&"openables")
	_shut_turn = rotation.y
	if starts_open:
		is_open = true
		rotation.y = _shut_turn - deg_to_rad(open_angle)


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


## Swings it open. `seconds` below zero uses Swing Seconds; a small number throws it open.
func open(seconds: float = -1.0) -> void:
	_swing(true, seconds)


func close(seconds: float = -1.0) -> void:
	_swing(false, seconds)


func _swing(open_it: bool, seconds: float) -> void:
	if is_open == open_it:
		return
	is_open = open_it
	swing_started.emit(open_it)
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "rotation:y", _shut_turn - (deg_to_rad(open_angle) if open_it else 0.0), swing_seconds if seconds < 0.0 else seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(func() -> void: swing_ended.emit(not is_open))
