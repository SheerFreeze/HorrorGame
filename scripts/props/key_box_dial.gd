class_name KeyBoxDial
extends StaticBody3D
## One number wheel of a key box. E turns it one number on.

## It was turned by hand.
signal turned

## Seconds one step takes.
const STEP_TIME: float = 0.12
const STEP_DEGREES: float = 36.0

var digit: int = 0
## Stuck wheels do not turn any more: the box is open.
var is_stuck: bool = false

var _steps: int = 0
var _tween: Tween

@onready var _wheel: Node3D = $Wheel


func get_prompt() -> String:
	return "" if is_stuck else "Turn"


func interact(_user: Node3D) -> void:
	if is_stuck:
		return
	set_digit((digit + 1) % 10, true)
	turned.emit()


## Shows a number. Rolling there always goes forward, as a real wheel pushed with a thumb.
func set_digit(value: int, is_rolling: bool = false) -> void:
	var forward: int = posmod(value - digit, 10)
	digit = posmod(value, 10)
	_steps += forward
	var target: float = deg_to_rad(_steps * STEP_DEGREES)
	if _tween != null:
		_tween.kill()
	if not is_rolling or not is_inside_tree():
		_wheel.rotation.x = target
		return
	_tween = create_tween()
	_tween.tween_property(_wheel, "rotation:x", target, STEP_TIME * maxi(forward, 1))
