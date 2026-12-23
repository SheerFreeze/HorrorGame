class_name WallSwitch
extends StaticBody3D
## A light switch on the wall. Scene: scenes/props/lights/wall_switch.tscn, with
## its back on the wall and its front facing +Z.
## It works the ceiling lights and fans under the same room node by itself, and the lamps there
## that have On Wall Switch ticked, or
## the ones picked in Lights. With nothing to work it is a dead switch.

## The switch was flipped, also when nothing came on.
signal flipped(lights_came_on: bool)

const MESSAGE_TIME: float = 1.5
## How far the lever tips up or down, in degrees.
const LEVER_TILT: float = 22.0

## The lights this works. Leave empty to use the ceiling lights and fans in the same room.
@export var lights: Array[LightFixture] = []
@export var use_room_lights: bool = true
## Chance that a flip does nothing at all: 0 always works, 1 never does.
@export_range(0.0, 1.0, 0.05) var fail_chance: float = 0.0
@export var dead_message: String = "Nothing happens"

var _is_up: bool = false
var _message_left: float = 0.0

@onready var _lever: Node3D = $Lever


func _ready() -> void:
	_tilt_lever()
	# Lights that start on need the lever up. They are ready one frame from now.
	await get_tree().process_frame
	_is_up = is_room_on()
	_tilt_lever()


func _process(delta: float) -> void:
	_message_left = maxf(_message_left - delta, 0.0)


func get_prompt() -> String:
	if _message_left > 0.0:
		return dead_message
	return "Turn off" if is_room_on() else "Turn on"


func interact(_user: Node3D) -> void:
	_is_up = not _is_up
	_tilt_lever()
	_message_left = 0.0
	if randf() < fail_chance:
		_message_left = MESSAGE_TIME
		flipped.emit(false)
		return
	# By what is switched on, not by what gives light: blown bulbs can still be switched off.
	var turn_on: bool = not is_room_on()
	for light: LightFixture in _worked_lights():
		light.switch_used.emit()
		if light is CeilingFan:
			(light as CeilingFan).is_fan_on = turn_on
		light.set_on(turn_on)
	var came_on: bool = turn_on and _is_any_lit()
	if turn_on and not came_on:
		_message_left = MESSAGE_TIME
	flipped.emit(came_on)


## True while what this works is switched on, whether or not a bulb still gives light.
func is_room_on() -> bool:
	return _worked_lights().any(func(light: LightFixture) -> bool: return light.is_on)


## True while at least one of the lights this works really gives light.
func is_room_lit() -> bool:
	return _is_any_lit()


func _worked_lights() -> Array[LightFixture]:
	var found: Array[LightFixture] = []
	for light: LightFixture in lights:
		if is_instance_valid(light):
			found.append(light)
	if not found.is_empty() or not use_room_lights:
		return found
	for node: Node in get_parent().get_children():
		var light: LightFixture = node as LightFixture
		if light != null and (light is CeilingFan or not light.can_switch or light.on_wall_switch):
			found.append(light)
	return found


func _is_any_lit() -> bool:
	return _worked_lights().any(func(light: LightFixture) -> bool: return light.is_lit())


func _tilt_lever() -> void:
	_lever.rotation.x = deg_to_rad(-LEVER_TILT if _is_up else LEVER_TILT)
