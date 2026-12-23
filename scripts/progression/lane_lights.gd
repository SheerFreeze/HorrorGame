class_name LaneLights
extends Node3D
## One lane outside with its lights: the lever turns them on one after another, and they stay
## on until the power goes out. In the lit lane nothing begins a hunt. In the dark lane he is
## warned, and then the hunt comes that cannot be survived.
## Its children: `Lever` (light_lever.tscn), `Poles` (one pole_light.tscn each, in the order
## they come on) and `Lane` (an Area3D whose shapes cover the lane, not the lever).

signal hum_started
signal lamp_came_on(lamp: LightFixture)
signal all_on
## The power is out: they go one after another, the last one first.
signal lamp_died(lamp: LightFixture)
## He stepped into the lane while it is dark.
signal warned
## He turned back in time.
signal turned_back
signal hunt_sent

## Remembered once the lever was pulled. Give each lane its own.
@export var id: StringName = &"lane_lit"
## From here on there is no power, and nothing here hunts by itself any more: the run home does.
@export var power_out_id: StringName = &"cellar_key_well"
@export_group("Lights")
## From the lever to the first light.
@export_range(0.0, 20.0, 0.1, "suffix:s") var hum_seconds: float = 2.5
## From one light to the next.
@export_range(0.0, 10.0, 0.05, "suffix:s") var step_seconds: float = 0.8
@export_range(0.0, 10.0, 0.05, "suffix:s") var dies_step_seconds: float = 0.6
@export_group("In the dark")
@export var is_deadly: bool = true
## How long he has to turn back.
@export_range(0.0, 60.0, 0.5, "suffix:s") var warning_seconds: float = 6.0
## What he says when he steps into the dark lane.
@export var dark_message: String = ""
## Only while the entity has no hunt of its own for this: it is sent again this often.
@export_range(1.0, 60.0, 0.5, "suffix:s") var hunt_every: float = 8.0

var is_lit: bool = false
var is_in_lane: bool = false
var is_hunted: bool = false

var _dark_left: float = 0.0
var _message_wait: float = 0.0
var _is_holding: bool = false
var _held: Array[Entity] = []
var _player: PlayerController

@onready var _lever: LightLever = $Lever
@onready var _lane: Area3D = $Lane


func _ready() -> void:
	_lever.pulled.connect(_turn_on)
	Progress.added.connect(func(what: StringName) -> void:
		if what == power_out_id:
			_lose_power())
	if Progress.has(power_out_id):
		_lever.has_power = false
	elif Progress.has(id):
		is_lit = true
		_lever.put_down(true)
		for lamp: LightFixture in lamps():
			lamp.set_on(true)


func lamps() -> Array[LightFixture]:
	var found: Array[LightFixture] = []
	for node: Node in $Poles.get_children():
		if node is LightFixture:
			found.append(node as LightFixture)
	return found


func _physics_process(delta: float) -> void:
	_message_wait = maxf(_message_wait - delta, 0.0)
	if _player == null or not is_instance_valid(_player):
		_player = Progress.find_player(Progress.level_of(self))
		return
	var was_in: bool = is_in_lane
	is_in_lane = _lever.has_power and _lane.overlaps_body(_player)
	_hold_hunts(is_in_lane and is_lit)
	if not is_deadly or is_lit or not is_in_lane:
		if was_in and not is_in_lane and not is_hunted and not is_lit:
			_call_off()
			turned_back.emit()
		if not is_in_lane:
			is_hunted = false
		return
	if not was_in:
		_warn()
	_dark_left -= delta
	if _dark_left <= 0.0:
		is_hunted = true
		_dark_left = hunt_every
		_send_hunt()


## The lights count from the pull of the lever on, so nobody dies while they come on.
func _turn_on() -> void:
	is_lit = true
	Progress.add(id)
	_call_off()
	hum_started.emit()
	await get_tree().create_timer(hum_seconds, false).timeout
	for lamp: LightFixture in lamps():
		if not is_lit:
			return
		lamp.set_on(true)
		lamp.flicker(0.5)
		lamp_came_on.emit(lamp)
		await get_tree().create_timer(step_seconds, false).timeout
	if is_lit:
		all_on.emit()


func _lose_power() -> void:
	_lever.has_power = false
	is_lit = false
	_hold_hunts(false)
	var dying: Array[LightFixture] = lamps()
	dying.reverse()
	for lamp: LightFixture in dying:
		if lamp.is_lit():
			lamp.set_on(false)
			lamp_died.emit(lamp)
			await get_tree().create_timer(dies_step_seconds, false).timeout


func _warn() -> void:
	_dark_left = warning_seconds
	is_hunted = false
	for entity: Entity in _entities():
		if entity.has_method(&"start_sure_hunt"):
			entity.call(&"start_sure_hunt", warning_seconds)
	if dark_message != "" and _message_wait <= 0.0:
		_message_wait = 12.0
		Progress.message_shown.emit(dark_message)
	warned.emit()


func _call_off() -> void:
	for entity: Entity in _entities():
		if entity.has_method(&"call_off_sure_hunt"):
			entity.call(&"call_off_sure_hunt")


func _send_hunt() -> void:
	for entity: Entity in _entities():
		if not entity.has_method(&"start_sure_hunt"):
			entity.take_form()
			entity.hear(_player.global_position, 80.0)
	hunt_sent.emit()


## In the light no hunt begins. One that is already on goes on, so running into the light
## shakes nothing off. An entity without keep_hunts_off() has its Can Hunt turned off instead,
## which does end a hunt.
func _hold_hunts(value: bool) -> void:
	if value == _is_holding:
		return
	_is_holding = value
	for entity: Entity in _entities():
		if entity.has_method(&"keep_hunts_off"):
			entity.call(&"keep_hunts_off", id, value)
		elif value and entity.can_hunt:
			entity.can_hunt = false
			_held.append(entity)
		elif not value and _held.has(entity):
			entity.can_hunt = true
	if not value:
		_held.clear()


func _entities() -> Array[Entity]:
	var found: Array[Entity] = []
	for node: Node in Progress.level_of(self).find_children("*", "Entity", true, false):
		found.append(node as Entity)
	return found
