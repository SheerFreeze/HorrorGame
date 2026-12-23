class_name EntityPresence
extends Node3D
## The entity while it has no body. It jumps from place to place unseen, and hides
## in a lit lamp, which flickers slowly, as a pair of eyes in the dark, or now and then
## as a copy of a piece of furniture (entity_mimic.gd). Looking
## at it costs sanity. A lamp flickers faster the longer it is looked at, and in the
## end the bulb blows for good. Standing in that lamp's light counts as looking straight
## at it: it gives no sanity back, takes it, and blows. Numbers come from entity.gd.

## It is somewhere new. `in_lamp` is false when it is a pair of eyes.
signal jumped(place: Vector3, in_lamp: bool)
## The player started looking at it.
signal seen(place: Vector3)
## The eyes darted off after being looked at.
signal shuffled(place: Vector3)
signal lamp_blown(lamp: LightFixture)

enum Place { NOWHERE, LAMP, EYES, FURNITURE }

## Time between flicker changes in a lamp it hides in, at first and just before it blows.
const SLOW_FLICKER := Vector2(0.55, 1.3)
const FAST_FLICKER := Vector2(0.02, 0.07)
const DART_SECONDS: float = 0.35
## Further away than this the eyes grow, so they stay two points and not one speck.
const EYES_FULL_SIZE_DISTANCE: float = 4.0

var place: Place = Place.NOWHERE
## How squarely the player looks at it, 0 to 1.
var gaze: float = 0.0
## Seconds it has been looked at in this place.
var looked: float = 0.0

var _entity: Entity
var _senses: EntitySenses
var _navigation: EntityNavigation
var _lamp: LightFixture
var _lamp_flicker: Vector2 = Vector2.ZERO
var _lamp_color: Color = Color.WHITE
var _tint: float = 0.0
var _stay_left: float = 3.0
var _blink_left: float = 2.0
var _dart_left: float = 0.0
var _dart: Vector3 = Vector3.ZERO
var _copy_left: float = 0.0
var _must_copy: bool = false

@onready var mimic: EntityMimic = $Mimic
@onready var _eyes: Node3D = $Eyes


func _ready() -> void:
	top_level = true
	_eyes.visible = false


func setup(entity: Entity, senses: EntitySenses, navigation: EntityNavigation) -> void:
	_entity = entity
	_senses = senses
	_navigation = navigation
	mimic.setup(entity, senses, navigation)
	_wait_to_copy()


func update(delta: float) -> void:
	_copy_left -= delta
	if place == Place.FURNITURE:
		mimic.update(delta)
		gaze = mimic.gaze
		looked = mimic.watched
		if not mimic.is_active:
			leave()
		return
	if place == Place.NOWHERE and _wants_to_copy():
		if mimic.appear():
			_must_copy = false
			_wait_to_copy()
			place = Place.FURNITURE
			return
		# Not made yet, no good place, or the player might see it. Soon again.
		_copy_left = 0.05
	if place == Place.LAMP and (not is_instance_valid(_lamp) or not _lamp.is_lit()):
		# Somebody switched its lamp off.
		leave()
	var before: float = gaze
	gaze = _measure_gaze()
	if place == Place.LAMP and _senses.player_is_in_reach_of(_lamp):
		# Standing where its lamp would steady them counts as looking straight at it.
		gaze = 1.0
	if gaze > 0.0:
		looked += delta * gaze
		if before <= 0.0:
			seen.emit(spot())
	_stay_left -= delta
	match place:
		Place.NOWHERE:
			if _stay_left <= 0.0:
				_jump()
		Place.LAMP:
			_update_lamp(delta)
		Place.EYES:
			_update_eyes(delta)


## The lamp it hides in now, or null.
func hiding_lamp() -> LightFixture:
	return _lamp if place == Place.LAMP and is_instance_valid(_lamp) else null


## Where it is now.
func spot() -> Vector3:
	if place == Place.FURNITURE:
		return mimic.spot()
	return _light_position(_lamp) if place == Place.LAMP and is_instance_valid(_lamp) else global_position


## Slips away. It turns up somewhere else after a while.
func leave() -> void:
	if place == Place.LAMP and is_instance_valid(_lamp):
		_lamp.flicker_step = _lamp_flicker
		_lamp.color = _lamp_color
	_lamp = null
	mimic.let_be()
	place = Place.NOWHERE
	gaze = 0.0
	looked = 0.0
	_dart_left = 0.0
	_eyes.visible = false
	_stay_left = randf_range(_entity.jump_shortest, _entity.jump_longest)


## Gone this instant with everything that belongs to it, seen or not.
func vanish() -> void:
	_must_copy = false
	leave()
	mimic.vanish()


## All the waits begin again.
func start_afresh() -> void:
	_stay_left = randf_range(_entity.jump_shortest, _entity.jump_longest)
	_wait_to_copy()


## Turns up as a copy of furniture as soon as it can do so unseen. For testing.
func copy_furniture() -> void:
	_must_copy = true
	_copy_left = 0.0
	if place == Place.LAMP or place == Place.EYES:
		leave()


## The hand is on the player, or on its way.
func is_grabbing() -> bool:
	return mimic.is_grabbing()


func _wants_to_copy() -> bool:
	if _copy_left > 0.0:
		return false
	return _must_copy or (_entity.copies_furniture and _entity.get_sanity() < _entity.copy_sanity_below)


func _wait_to_copy() -> void:
	_copy_left = randf_range(_entity.copy_shortest, _entity.copy_longest)


## Goes into a lit lamp. Returns false when it cannot.
func hide_in(lamp: LightFixture) -> bool:
	if lamp == null or not lamp.is_lit():
		return false
	if place != Place.NOWHERE:
		leave()
	_lamp = lamp
	_lamp_flicker = lamp.flicker_step
	_lamp_color = lamp.color
	_tint = 0.0
	place = Place.LAMP
	looked = 0.0
	_stay_left = _entity.lamp_stay_seconds
	jumped.emit(spot(), true)
	return true


func _jump() -> void:
	var lamps: Array[LightFixture] = _lamps_near_player()
	if not lamps.is_empty() and randf() < _entity.lamp_chance:
		hide_in(lamps.pick_random())
	elif not _show_eyes():
		# No good place yet; look again soon.
		_stay_left = 0.5


func _lamps_near_player() -> Array[LightFixture]:
	var lamps: Array[LightFixture] = []
	for node: Node in get_tree().get_nodes_in_group(LightFixture.GROUP):
		var lamp: LightFixture = node as LightFixture
		if lamp != null and lamp.is_lit() and not lamp is Television \
				and _light_position(lamp).distance_to(_senses.player_eyes()) < _entity.haunt_distance \
				and _senses.is_on_floor_with(_light_position(lamp), _senses.player_floor().y):
			lamps.append(lamp)
	return lamps


func _update_lamp(delta: float) -> void:
	var tension: float = clampf(looked / maxf(_entity.lamp_look_seconds, 0.1), 0.0, 1.0)
	_lamp.flicker_step = SLOW_FLICKER.lerp(FAST_FLICKER, sqrt(tension))
	# Its light turns the entity's colour while it is in there.
	_tint = move_toward(_tint, 1.0, delta / maxf(_entity.lamp_tint_seconds, 0.01))
	_lamp.color = _lamp_color.lerp(_entity.lamp_tint, _entity.lamp_tint_amount * _tint)
	_lamp.flicker(0.2)
	if tension >= 1.0:
		var lamp: LightFixture = _lamp
		leave()
		lamp.pop()
		lamp_blown.emit(lamp)
		_entity.lose_sanity(_entity.sanity_lost_when_lamp_blows)
		return
	if gaze <= 0.0:
		# Out of sight it calms down again, and moves on when it is bored.
		looked = maxf(looked - delta * 0.3, 0.0)
		if _stay_left <= 0.0:
			leave()


## Two points in the dark, in view of the player but not where they look right now.
func _show_eyes() -> bool:
	var player_at: Vector3 = _senses.player_floor()
	for _try: int in 10:
		var place_on_floor: Vector3 = _navigation.random_point()
		var distance: float = place_on_floor.distance_to(player_at)
		if distance < 4.5 or distance > _entity.haunt_distance or absf(place_on_floor.y - player_at.y) > 1.0:
			continue
		var at: Vector3 = place_on_floor + Vector3.UP * randf_range(0.25, 1.9)
		if not _senses.is_clear_to_eyes(at) or _measure_gaze_at(at) > 0.0 or _is_lit_there(at):
			continue
		global_position = at
		_face_player()
		_eyes.visible = true
		place = Place.EYES
		looked = 0.0
		_stay_left = _entity.eyes_stay_seconds
		_blink_left = randf_range(0.5, 3.0)
		jumped.emit(at, false)
		return true
	return false


func _update_eyes(delta: float) -> void:
	_face_player()
	if _dart_left > 0.0:
		_dart_left -= delta
		global_position += _dart * delta
		if _dart_left <= 0.0:
			leave()
		return
	_blink_left -= delta
	if _blink_left <= 0.0:
		_blink_left = randf_range(1.5, 5.0) if not _eyes.visible else randf_range(0.06, 0.2)
		_eyes.visible = not _eyes.visible
	var too_near: bool = global_position.distance_to(_senses.player_eyes()) < 3.0
	if looked >= _entity.eyes_look_seconds or too_near or _is_lit_there(global_position):
		# It shuffles off into the dark.
		_eyes.visible = true
		_dart_left = DART_SECONDS
		_dart = global_basis.x * (3.5 if randf() < 0.5 else -3.5) + Vector3.DOWN * 0.6
		shuffled.emit(global_position)
	elif gaze <= 0.0 and _stay_left <= 0.0:
		leave()


func _face_player() -> void:
	look_at(_senses.player_eyes())
	var distance: float = global_position.distance_to(_senses.player_eyes())
	_eyes.scale = Vector3.ONE * maxf(distance / EYES_FULL_SIZE_DISTANCE, 1.0)


func _is_lit_there(point: Vector3) -> bool:
	if _senses.is_light_on(point, _entity.form.light_reach, _entity.light_angle, _entity.light_weakest_charge):
		return true
	for lamp: LightFixture in _lamps_near_player():
		if _light_position(lamp).distance_to(point) < lamp.reach * 0.7:
			return true
	return false


func _measure_gaze() -> float:
	if place == Place.NOWHERE or _dart_left > 0.0:
		return 0.0
	if place == Place.EYES and not _eyes.visible:
		return gaze
	return _measure_gaze_at(spot())


## 1 when it is in the middle of the screen, less toward the edges, 0 when out of view.
func _measure_gaze_at(point: Vector3) -> float:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or not camera.is_position_in_frustum(point) or not _senses.is_clear_to_eyes(point):
		return 0.0
	var angle: float = rad_to_deg((-camera.global_basis.z).angle_to(point - camera.global_position))
	return clampf(remap(angle, 8.0, 40.0, 1.0, 0.25), 0.25, 1.0)


func _light_position(lamp: LightFixture) -> Vector3:
	return lamp.light.global_position if lamp.light != null else lamp.global_position
