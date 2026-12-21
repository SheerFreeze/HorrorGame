@tool
class_name Fridge
extends LightFixture
## A fridge with a door that opens and a cold light inside, lit while the door is
## open. Scene: scenes/props/furniture/kitchen/fridge.tscn. Starts On means it
## starts open. It is a light like the others, so what disturbs lamps disturbs it.
## For story moments: open_door() and close_door().

signal swing_started(is_opening: bool)
## The door stopped. `is_shut` is true when it met the fridge.
signal swing_ended(is_shut: bool)

## The light comes on when the door is this far open, in degrees.
const LIGHT_ANGLE: float = 4.0

@export_group("Door")
@export_range(10.0, 170.0, 1.0, "suffix:°") var open_angle: float = 105.0
## Degrees per second.
@export_range(5.0, 400.0, 1.0) var swing_speed: float = 130.0

var is_open: bool = false

var _angle: float = 0.0
var _is_swinging: bool = false

@onready var _hinge: AnimatableBody3D = $Hinge


func _ready() -> void:
	super()
	is_open = starts_on
	_angle = open_angle if is_open else 0.0
	_turn_door()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not _is_swinging:
		return
	var target: float = open_angle if is_open else 0.0
	_angle = move_toward(_angle, target, swing_speed * delta)
	_turn_door()
	var should_shine: bool = _angle > LIGHT_ANGLE
	if should_shine != is_on:
		set_on(should_shine)
	if is_equal_approx(_angle, target):
		_is_swinging = false
		swing_ended.emit(not is_open)


func get_prompt() -> String:
	return "Close" if is_open else "Open"


func interact(_user: Node3D) -> void:
	if is_open:
		close_door()
	else:
		open_door()


func open_door() -> void:
	_swing(true)


func close_door() -> void:
	_swing(false)


func _swing(open: bool) -> void:
	if is_open == open:
		return
	is_open = open
	_is_swinging = true
	swing_started.emit(open)


func _turn_door() -> void:
	_hinge.rotation.y = -deg_to_rad(_angle)


func _refresh_in_editor() -> void:
	super()
	if Engine.is_editor_hint() and is_node_ready():
		_angle = open_angle if starts_on else 0.0
		_turn_door()
