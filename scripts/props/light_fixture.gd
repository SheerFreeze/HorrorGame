@tool
class_name LightFixture
extends Node3D
## A lamp or other house light the player can switch with the interact key.
## Used by the scenes in scenes/props/lights/. Every light is in the group
## "light_fixtures", so anything that wants to disturb one can find it there and
## call flicker(), go_out(), come_back(), pop() or repair().

## The light started or stopped shining, for whatever reason.
signal lit_changed(is_lit: bool)
## The player used the switch, also when nothing came on.
signal switch_used
## Someone used the switch on the light itself, not one on the wall.
signal used_by_hand
signal flicker_started
## The bulb blew. It stays dead until repair().
signal popped
## Somebody put in a new bulb.
signal repaired
## The player put a spare bulb in by hand.
signal bulb_put_in

const GROUP: StringName = &"light_fixtures"
## Seconds a message stays up after a switch does nothing.
const MESSAGE_TIME: float = 1.5
## Seconds the bright flash lasts when a bulb blows.
const POP_FLASH_TIME: float = 0.07

@export var starts_on: bool = false:
	set(value):
		starts_on = value
		_refresh_in_editor()
## Off for lights with no switch of their own.
@export var can_switch: bool = true
## On for a lamp plugged into an outlet that the wall switch of its room works.
## Its own switch still works too.
@export var on_wall_switch: bool = false
@export_range(0.0, 20.0, 0.1) var brightness: float = 2.0:
	set(value):
		brightness = value
		_refresh_in_editor()
## How far the light reaches, in metres.
@export_range(0.5, 30.0, 0.1) var reach: float = 7.0:
	set(value):
		reach = value
		_refresh_in_editor()
@export var color: Color = Color(1.0, 0.72, 0.42):
	set(value):
		color = value
		_refresh_in_editor()
## How brightly the shade and bulb themselves glow.
@export_range(0.0, 10.0, 0.1) var glow: float = 1.0:
	set(value):
		glow = value
		_refresh_in_editor()

@export_group("When disturbed")
## Darkest a flicker gets: 0 is fully off, 1 is no flicker at all.
@export_range(0.0, 1.0, 0.05) var flicker_darkest: float = 0.05
## Shortest and longest time between flicker changes, in seconds.
@export var flicker_step: Vector2 = Vector2(0.03, 0.16)
## How much brighter than normal the flash is when the bulb blows.
@export_range(1.0, 10.0, 0.1) var pop_flash: float = 3.0

@export_group("Messages")
@export var dead_message: String = "Nothing happens"
@export var broken_message: String = "The bulb is blown"
@export_group("Spare bulbs")
## A blown one is mended with the use key by a player who carries a spare bulb, which is used up.
@export var takes_bulb: bool = true
## The item that mends it (resources/items/light_bulb.tres).
@export var bulb_id: StringName = &"light_bulb"
@export var bulb_prompt: String = "Put in a new bulb"

@export_group("Parts")
@export var light: Light3D
## Meshes that glow. Each needs its own material as a surface override.
@export var glow_meshes: Array[MeshInstance3D] = []

## Where the switch is. The light can still be dark if it is out or broken.
var is_on: bool = false
var is_out: bool = false
var is_broken: bool = false

var _was_lit: bool = false
var _out_left: float = 0.0
var _flicker_left: float = 0.0
var _flicker_step_left: float = 0.0
var _flicker_strength: float = 1.0
var _flash_left: float = 0.0
var _message_left: float = 0.0


func _ready() -> void:
	is_on = starts_on
	_was_lit = is_lit()
	_show(1.0 if is_lit() else 0.0)
	if Engine.is_editor_hint():
		set_process(false)
		return
	add_to_group(GROUP)


func _process(delta: float) -> void:
	_message_left = maxf(_message_left - delta, 0.0)
	if is_out and _out_left > 0.0:
		_out_left -= delta
		if _out_left <= 0.0:
			come_back()
	if _flash_left > 0.0:
		_flash_left -= delta
		_show(pop_flash if _flash_left > 0.0 else 0.0)
	elif is_lit():
		_show(_update_flicker(delta))


## True while it really gives light.
func is_lit() -> bool:
	return is_on and not is_out and not is_broken


func get_prompt() -> String:
	if is_broken:
		return bulb_prompt if _has_spare_bulb() else broken_message
	if _message_left > 0.0:
		return dead_message
	return "Turn off" if is_lit() else "Turn on"


func interact(_user: Node3D) -> void:
	if is_broken and _has_spare_bulb() and Inventory.bag.take(bulb_id):
		repair()
		bulb_put_in.emit()
		return
	if not can_switch or is_broken:
		return
	switch_used.emit()
	used_by_hand.emit()
	if is_out:
		_message_left = MESSAGE_TIME
		return
	set_on(not is_on)


func set_on(value: bool) -> void:
	is_on = value
	_update_lit()


## Flickers for this many seconds. Does nothing to a light that is dark.
func flicker(seconds: float) -> void:
	if not is_lit():
		return
	if _flicker_left <= 0.0:
		flicker_started.emit()
	_flicker_left = maxf(_flicker_left, seconds)


## Goes dark and ignores its switch. Comes back by itself after `seconds`,
## or only when come_back() is called if that is 0.
func go_out(seconds: float = 0.0) -> void:
	is_out = true
	_out_left = seconds
	_update_lit()


func come_back() -> void:
	is_out = false
	_out_left = 0.0
	_message_left = 0.0
	_update_lit()


## Blows the bulb: a flash if it was lit, then dead for good.
func pop() -> void:
	if is_broken:
		return
	var flash: bool = is_lit()
	is_broken = true
	_update_lit()
	if flash:
		_flash_left = POP_FLASH_TIME
		_show(pop_flash)
	popped.emit()


func _has_spare_bulb() -> bool:
	return takes_bulb and bulb_id != &"" and Inventory.bag.count_of(bulb_id) > 0


## Puts in a working bulb. The switch stays where it was.
func repair() -> void:
	is_broken = false
	_flash_left = 0.0
	_update_lit()
	repaired.emit()


func _update_lit() -> void:
	var now_lit: bool = is_lit()
	if not now_lit:
		_flicker_left = 0.0
	_show(1.0 if now_lit else 0.0)
	if now_lit != _was_lit:
		_was_lit = now_lit
		lit_changed.emit(now_lit)


func _update_flicker(delta: float) -> float:
	if _flicker_left <= 0.0:
		return 1.0
	_flicker_left -= delta
	_flicker_step_left -= delta
	if _flicker_step_left <= 0.0:
		_flicker_step_left = randf_range(flicker_step.x, flicker_step.y)
		_flicker_strength = randf_range(flicker_darkest, 1.0)
	return _flicker_strength


## Sets how strongly it shines: 0 is dark, 1 is normal.
func _show(strength: float) -> void:
	if light != null:
		light.visible = strength > 0.0
		light.light_color = color
		light.light_energy = brightness * strength
		if light is OmniLight3D:
			(light as OmniLight3D).omni_range = reach
		elif light is SpotLight3D:
			(light as SpotLight3D).spot_range = reach
	for mesh: MeshInstance3D in glow_meshes:
		if mesh == null:
			continue
		var material: StandardMaterial3D = mesh.get_surface_override_material(0) as StandardMaterial3D
		if material != null:
			material.emission_energy_multiplier = glow * strength


func _refresh_in_editor() -> void:
	if Engine.is_editor_hint() and is_node_ready():
		is_on = starts_on
		_show(1.0 if starts_on else 0.0)
