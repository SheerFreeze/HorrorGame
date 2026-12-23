class_name LaneScares
extends Node3D
## What keeps a lit lane from being safe: now and then something happens there that takes
## sanity, and how much depends on what the player does. Nothing here kills or starts a hunt.
## A child of a LaneLights; nothing happens while its lane is dark, or while a hunt is on.
## Pole: a light ahead goes dark for some seconds with a figure under it. Looking at it costs,
## walking into that dark costs more; waiting costs nothing.
## Steps: footsteps behind that keep his pace. Walking on costs nothing, standing still
## costs, and turning round only ends them. That must stay free: the steps indoors have a rule
## of their own about turning round, and nothing may hint at it.
## Edge: something stands just past the light (the entity's own, once it has it).
## And standing about in one place costs a little all the time.

signal scare_began(kind: StringName)
signal scare_ended(kind: StringName)
signal pole_went_dark(lamp: LightFixture)
signal pole_came_back(lamp: LightFixture)
## Heard by the FollowerSounds inside, which plays the player's own steps on this ground.
signal follower_stepped(place: Vector3, loudness: float, surface: FootstepSurface)
signal follower_creaked(place: Vector3)

const KINDS: Array[StringName] = [&"Pole", &"Steps", &"Edge"]

@export var is_on: bool = true
## The wait before the first and between one and the next.
@export_range(1.0, 300.0, 1.0, "suffix:s") var shortest_wait: float = 30.0
@export_range(1.0, 300.0, 1.0, "suffix:s") var longest_wait: float = 60.0
@export_group("Standing about")
## Free this long within a few steps of one place.
@export_range(0.0, 60.0, 0.5, "suffix:s") var linger_after: float = 8.0
@export_range(0.2, 10.0, 0.1, "suffix:m") var linger_distance: float = 2.5
## Sanity lost each second after that. 0.003 is what the dark takes.
@export_range(0.0, 0.1, 0.001) var linger_cost: float = 0.003
@export_group("Pole")
@export_range(1.0, 30.0, 0.5, "suffix:s") var pole_seconds: float = 6.0
@export_range(2.0, 60.0, 0.5, "suffix:m") var pole_nearest: float = 9.0
@export_range(2.0, 80.0, 0.5, "suffix:m") var pole_farthest: float = 32.0
## Each second of looking at what stands there.
@export_range(0.0, 0.5, 0.005) var pole_look_cost: float = 0.02
## Once, for walking into the dark under it. It is gone then.
@export_range(0.0, 1.0, 0.01) var pole_enter_cost: float = 0.12
@export_range(1.0, 10.0, 0.1, "suffix:m") var pole_enter_distance: float = 5.0
## The figure under it. Only its node `Shape` is used.
@export var figure_scene: PackedScene
@export_group("Steps")
@export_range(2.0, 60.0, 0.5, "suffix:s") var steps_seconds: float = 16.0
@export_range(1.0, 10.0, 0.1, "suffix:m") var steps_behind: float = 3.2
@export_range(0.3, 2.0, 0.05, "suffix:m") var step_length: float = 0.85
@export_range(0.0, 1.0, 0.05) var steps_loudness: float = 0.55
@export var steps_surface: FootstepSurface
## Each second of standing still with them behind.
@export_range(0.0, 0.5, 0.005) var steps_still_cost: float = 0.02
@export_range(45.0, 180.0, 5.0, "suffix:°") var steps_turn_angle: float = 110.0

## What goes on now. Empty: nothing.
var kind: StringName = &""

var _wait_left: float = 0.0
var _time: float = 0.0
var _last_kind: StringName = &""
var _player: PlayerController
var _entity: Entity
var _linger_place: Vector3 = Vector3.INF
var _lingered: float = 0.0
var _lamp: LightFixture
var _figure: Node3D
var _walked: float = 0.0
var _last_place: Vector3 = Vector3.ZERO
var _heading: float = 0.0
var _still: float = 0.0
var _late_steps: int = 0

@onready var _lights: LaneLights = get_parent() as LaneLights


func _ready() -> void:
	_wait_left = randf_range(shortest_wait, longest_wait)
	if figure_scene != null:
		var whole: Node = figure_scene.instantiate()
		_figure = whole.get_node("Shape") as Node3D
		_figure.owner = null
		whole.remove_child(_figure)
		whole.free()
		add_child(_figure)
		_figure.top_level = true
		_figure.hide()


func _physics_process(delta: float) -> void:
	if not _is_time():
		if kind != &"":
			_end()
		_linger_place = Vector3.INF
		return
	_linger(delta)
	if kind == &"":
		_wait_left -= delta
		if _wait_left <= 0.0 and not begin(_pick()):
			_wait_left = 3.0
		return
	_time += delta
	match kind:
		&"Pole":
			_update_pole(delta)
		&"Steps":
			_update_steps(delta)
		_:
			# The entity does the rest of it.
			if _time > 1.0:
				_end()


## Makes one happen now. False when there is no place for it.
func begin(wanted: StringName) -> bool:
	if kind != &"" or not _is_time():
		return false
	match wanted:
		&"Pole":
			if not _begin_pole():
				return false
		&"Steps":
			_begin_steps()
		&"Edge":
			if not _entity.has_method(&"stand_at_light_edge") or not _entity.call(&"stand_at_light_edge", _lights.lamps()):
				return false
		_:
			return false
	kind = wanted
	_last_kind = wanted
	_time = 0.0
	scare_began.emit(kind)
	return true


func _is_time() -> bool:
	if not is_on or _lights == null or not _lights.is_in_lane or not _lights.is_lit:
		return false
	if _player == null or not is_instance_valid(_player):
		_player = Progress.find_player(Progress.level_of(self))
	if _entity == null or not is_instance_valid(_entity):
		var found: Array[Node] = Progress.level_of(self).find_children("*", "Entity", true, false)
		_entity = null if found.is_empty() else found[0] as Entity
	return _player != null and _entity != null and not _entity.is_physical


## Not the same one twice in a row, as long as there is another.
func _pick() -> StringName:
	var free: Array[StringName] = KINDS.filter(func(which: StringName) -> bool:
		return which != _last_kind and (which != &"Edge" or _entity.has_method(&"stand_at_light_edge")))
	return free.pick_random()


func _end() -> void:
	if _lamp != null:
		_figure.hide()
		if _lamp.is_out:
			_lamp.come_back()
			_lamp.flicker(0.4)
			pole_came_back.emit(_lamp)
		_lamp = null
	var ended: StringName = kind
	kind = &""
	_wait_left = randf_range(shortest_wait, longest_wait)
	scare_ended.emit(ended)


func _linger(delta: float) -> void:
	var place: Vector3 = _player.global_position
	if place.distance_to(_linger_place) > linger_distance:
		_linger_place = place
		_lingered = 0.0
	_lingered += delta
	# Waiting for a dark pole to come back is what he should do.
	if _lingered > linger_after and kind != &"Pole":
		_entity.lose_sanity(linger_cost * delta)


func _begin_pole() -> bool:
	var eyes: Camera3D = _player.get_viewport().get_camera_3d()
	if eyes == null:
		return false
	var nearest: float = INF
	for lamp: LightFixture in _lights.lamps():
		var under: Vector3 = _under(lamp)
		var far: float = under.distance_to(_player.global_position)
		if lamp.is_lit() and far >= pole_nearest and far <= pole_farthest and far < nearest \
				and eyes.is_position_in_frustum(under + Vector3.UP):
			nearest = far
			_lamp = lamp
	if _lamp == null:
		return false
	_lamp.go_out()
	if _figure != null:
		_figure.global_position = _under(_lamp)
		var to_player: Vector3 = _player.global_position - _figure.global_position
		_figure.rotation = Vector3(0.0, atan2(to_player.x, to_player.z), 0.0)
		_figure.show()
	pole_went_dark.emit(_lamp)
	return true


func _under(lamp: LightFixture) -> Vector3:
	var place: Vector3 = lamp.light.global_position
	return Vector3(place.x, lamp.global_position.y, place.z)


func _update_pole(delta: float) -> void:
	var under: Vector3 = _under(_lamp)
	if Vector2(under.x - _player.global_position.x, under.z - _player.global_position.z).length() < pole_enter_distance:
		_entity.lose_sanity(pole_enter_cost)
		_end()
	elif _time >= pole_seconds:
		_end()
	elif _is_looked_at(under + Vector3.UP * 1.4):
		_entity.lose_sanity(pole_look_cost * delta)


func _is_looked_at(point: Vector3) -> bool:
	var eyes: Camera3D = _player.get_viewport().get_camera_3d()
	return eyes != null and (point - eyes.global_position).angle_to(-eyes.global_basis.z) < deg_to_rad(14.0)


func _begin_steps() -> void:
	_walked = 0.0
	_still = 0.0
	_late_steps = 0
	_last_place = _player.global_position
	_heading = _player.rotation.y


func _update_steps(delta: float) -> void:
	var place: Vector3 = _player.global_position
	var moved: float = Vector2(place.x - _last_place.x, place.z - _last_place.z).length()
	_last_place = place
	if absf(angle_difference(_heading, _player.rotation.y)) > deg_to_rad(steps_turn_angle):
		_end()
		return
	if moved > 0.2 * delta:
		_still = 0.0
		_late_steps = 0
		# The lane bends, so what counts as turning round goes along with the way he walks.
		_heading = lerp_angle(_heading, _player.rotation.y, clampf(delta * 0.6, 0.0, 1.0))
		_walked += moved
		if _walked >= step_length:
			_walked -= step_length
			_step(steps_behind)
	else:
		_still += delta
		# They stop a step or two after his.
		if _late_steps < 2 and _still > 0.35 * (_late_steps + 1):
			_late_steps += 1
			_step(steps_behind - 0.6 * _late_steps)
		if _still > 1.0:
			_entity.lose_sanity(steps_still_cost * delta)
	if _time >= steps_seconds:
		_end()


func _step(behind: float) -> void:
	var back: Vector3 = Vector3(sin(_heading), 0.0, cos(_heading))
	follower_stepped.emit(_player.global_position + back * behind, steps_loudness, steps_surface)
