@tool
class_name CeilingFan
extends LightFixture
## A ceiling fan with a light under it. One pull chain switches both.
## Scene: scenes/props/lights/ceiling_fan.tscn, with its origin on the ceiling.
## Whatever disturbs lights can also call disturb_fan() and calm_fan().

## The fan was pushed off its normal speed, or let go again.
signal fan_disturbed(is_disturbed: bool)

@export_group("Fan")
## Turning at the start, even if the light starts off.
@export var fan_starts_on: bool = false
## Normal speed, in turns per minute.
@export_range(1.0, 300.0, 1.0) var turns_per_minute: float = 40.0
## Seconds to get up to speed or to coast to a stop.
@export_range(0.1, 20.0, 0.1) var spin_up_time: float = 5.0
## Length of the rod in metres. 1.25 suits the 4.5 m rooms downstairs, 0.35 upstairs.
@export_range(0.1, 6.0, 0.05) var rod_length: float = 1.25:
	set(value):
		rod_length = value
		_apply_rod()

var is_fan_on: bool = false

## Turns per minute right now. Below 0 it turns backwards.
var _speed: float = 0.0
var _disturbed: bool = false
var _disturbed_factor: float = 1.0
var _disturbed_left: float = 0.0

@onready var _blades: Node3D = $Hanging/Blades


func _ready() -> void:
	super()
	_apply_rod()
	is_fan_on = starts_on or fan_starts_on
	if is_fan_on:
		_speed = turns_per_minute


func _process(delta: float) -> void:
	super(delta)
	if _disturbed and _disturbed_left > 0.0:
		_disturbed_left -= delta
		if _disturbed_left <= 0.0:
			calm_fan()
	_speed = move_toward(_speed, _wanted_speed(), turns_per_minute / spin_up_time * _pull() * delta)
	_blades.rotate_y(-_speed / 60.0 * TAU * delta)


func get_prompt() -> String:
	if _message_left > 0.0:
		return dead_message
	return "Turn off" if _is_switched_on() else "Turn on"


## The chain still works the fan when the bulb is blown.
func interact(_user: Node3D) -> void:
	if not can_switch:
		return
	switch_used.emit()
	used_by_hand.emit()
	if is_out:
		_message_left = MESSAGE_TIME
		return
	var value: bool = not _is_switched_on()
	is_fan_on = value
	set_on(value)


## Pushes the fan to a multiple of its normal speed, also when it is switched off:
## 0 stops it, 4 makes it race, -1 turns it backwards. Lasts `seconds`, or until
## calm_fan() if that is 0.
func disturb_fan(factor: float, seconds: float = 0.0) -> void:
	_disturbed_factor = factor
	_disturbed_left = seconds
	if not _disturbed:
		_disturbed = true
		fan_disturbed.emit(true)


func calm_fan() -> void:
	if not _disturbed:
		return
	_disturbed = false
	_disturbed_left = 0.0
	fan_disturbed.emit(false)


## With the bulb blown the switch only shows in the fan.
func _is_switched_on() -> bool:
	return is_fan_on if is_broken else is_on


func _wanted_speed() -> float:
	if _disturbed:
		return turns_per_minute * _disturbed_factor
	return turns_per_minute if is_fan_on and not is_out else 0.0


## Bigger changes of speed are pushed harder, so racing doesn't take minutes.
func _pull() -> float:
	return maxf(1.0, absf(_disturbed_factor)) if _disturbed else maxf(1.0, absf(_speed) / turns_per_minute)


func _apply_rod() -> void:
	var rod: Node3D = get_node_or_null("Rod")
	var hanging: Node3D = get_node_or_null("Hanging")
	if rod == null or hanging == null:
		return
	rod.scale.y = rod_length
	rod.position.y = -rod_length * 0.5
	hanging.position.y = -rod_length
