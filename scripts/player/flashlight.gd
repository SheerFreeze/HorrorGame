class_name Flashlight
extends Node3D
## Hand-held flashlight with a battery. Scene: scenes/player/flashlight.tscn,
## placed under the player's camera. The beam trails the view a little, like a
## light held in the hand. It dims and flickers as the battery runs down, and an
## empty battery leaves a faint glow instead of total darkness.

signal toggled(is_on: bool)
signal battery_emptied
## A battery was put in.
signal charged

@export var starts_on: bool = false
@export_group("Battery")
## Minutes of light from a full battery.
@export var battery_minutes: float = 8.0
## Charge from 0 (empty) to 1 (full).
@export_range(0.0, 1.0) var charge: float = 1.0
## Below this charge the beam starts to dim and flicker.
@export_range(0.0, 1.0) var low_charge: float = 0.25
## Beam strength left when the battery is empty.
@export_range(0.0, 1.0) var empty_strength: float = 0.06
@export_group("Flicker")
## Flicker all the time, even with a full battery. Off: only when the battery is low.
@export var flicker_always: bool = false
## How often it flickers. 0 never, 1 normal, 5 very often.
@export_range(0.0, 5.0, 0.05) var flicker_rate: float = 1.0
## How dark the deepest flickers get. 0 goes fully black, 1 does not dim at all.
@export_range(0.0, 1.0, 0.01) var flicker_darkest: float = 0.1
@export_group("Hand")
## How quickly the beam catches up with the view. Lower trails more.
@export var follow_speed: float = 14.0

var is_on: bool = false

## The beam's strength with a good battery, read from the Beam light.
var full_energy: float = 0.0
var _aim: Quaternion = Quaternion.IDENTITY
var _flicker_time: float = 0.0
var _flicker_strength: float = 1.0
var _black_out_left: float = 0.0

@onready var _beam: SpotLight3D = $Beam


func _ready() -> void:
	full_energy = _beam.light_energy
	_aim = _view_rotation()
	_set_on(starts_on)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("flashlight"):
		_set_on(not is_on)
		toggled.emit(is_on)


func _process(delta: float) -> void:
	_aim = _aim.slerp(_view_rotation(), 1.0 - exp(-follow_speed * delta))
	global_basis = Basis(_aim)
	_black_out_left = maxf(_black_out_left - delta, 0.0)
	if not is_on:
		return
	if charge > 0.0:
		charge = maxf(charge - delta / (battery_minutes * 60.0), 0.0)
		if charge == 0.0:
			battery_emptied.emit()
	_beam.light_energy = full_energy * _battery_strength() * _update_flicker(delta)
	if is_blacked_out():
		_beam.light_energy = 0.0


## Adds charge, for example from a found battery (1 = a full one).
func add_charge(amount: float) -> void:
	charge = clampf(charge + amount, 0.0, 1.0)
	# The entity drains it with negative amounts.
	if amount > 0.0:
		charged.emit()


## The beam fails for this many seconds, then shines again as before. The switch and
## the battery work as usual meanwhile.
func black_out(seconds: float) -> void:
	_black_out_left = maxf(_black_out_left, seconds)
	_beam.light_energy = 0.0


func is_blacked_out() -> bool:
	return _black_out_left > 0.0


## For the story: the player grabs it by themself.
func turn_on() -> void:
	if not is_on:
		_set_on(true)
		toggled.emit(true)


func _set_on(value: bool) -> void:
	is_on = value
	_beam.visible = value


func _view_rotation() -> Quaternion:
	return (get_parent() as Node3D).global_basis.get_rotation_quaternion()


func _battery_strength() -> float:
	if charge >= low_charge:
		return 1.0
	return lerpf(empty_strength, 1.0, charge / low_charge)


## Short random dips that come more often as the battery runs low.
func _update_flicker(delta: float) -> float:
	var is_low: bool = charge < low_charge
	if flicker_rate <= 0.0 or not (is_low or flicker_always):
		_flicker_time = 0.0
		_flicker_strength = 1.0
		return 1.0
	_flicker_time -= delta
	if _flicker_time <= 0.0:
		var weakness: float = 1.0 - charge / low_charge if is_low else 0.0
		if _flicker_strength < 1.0:
			_flicker_strength = 1.0
			_flicker_time = randf_range(0.1, lerpf(4.0, 0.8, weakness)) / flicker_rate
		else:
			_flicker_strength = randf_range(flicker_darkest, maxf(flicker_darkest, 0.6))
			_flicker_time = randf_range(0.03, 0.12)
	return _flicker_strength
