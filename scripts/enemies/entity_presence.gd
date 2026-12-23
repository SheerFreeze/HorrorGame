class_name EntityPresence
extends Node3D
## The entity while it has no body. It jumps from place to place unseen, and hides
## in a lit lamp, which flickers slowly, as a pair of eyes far off in the dark, or now and then
## as a copy of a piece of furniture (entity_mimic.gd). Looking
## at it costs sanity. A lamp flickers faster the longer it is looked at, and in the
## end the bulb blows for good. Standing in that lamp's light does half as much as
## looking at it, and the two add up: it gives no sanity back, takes it, and blows. The eyes only last in real dark:
## any light on them and they are gone that instant. Numbers come from entity.gd.

## It is somewhere new. `in_lamp` is false when it is a pair of eyes.
signal jumped(place: Vector3, in_lamp: bool)
## The player started looking at it.
signal seen(place: Vector3)
## The eyes darted off after being looked at.
signal shuffled(place: Vector3)
signal lamp_blown(lamp: LightFixture)
## Light fell on the eyes (the flashlight's beam or a house light) and they were gone at once.
signal eyes_lit(place: Vector3)

enum Place { NOWHERE, LAMP, EYES, FURNITURE }

## Time between flicker changes in a lamp it hides in, at first and just before it blows.
const SLOW_FLICKER := Vector2(0.55, 1.3)
const FAST_FLICKER := Vector2(0.02, 0.07)
const DART_SECONDS: float = 0.35
## Further away than this the eyes grow, so they stay two points and not one speck:
## on screen they are always as big as real eyes seen from this far.
const EYES_FULL_SIZE_DISTANCE: float = 4.0
## Half the gap between the two eyes at full size, to see that both are in the open.
const EYES_HALF_GAP: float = 0.075
## Places tried each time it looks for somewhere dark and far to show them.
const EYES_TRIES: int = 16
## Seconds until it looks again for a lamp to turn red, when none was lit close by.
const LAMP_RETRY_SECONDS: float = 20.0

var place: Place = Place.NOWHERE
## How squarely the player looks at it, 0 to 1.
var gaze: float = 0.0
## Seconds it has been looked at in this place.
var looked: float = 0.0
## Seconds until the next lamp turns red.
var lamp_wait_left: float = 0.0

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
	_wait_for_lamp()


func update(delta: float) -> void:
	_copy_left -= delta
	lamp_wait_left = maxf(lamp_wait_left - delta, 0.0)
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
	if _are_eyes_lit():
		# Light on them: gone this instant, and this step costs nothing.
		return
	var before: float = gaze
	gaze = _measure_gaze()
	if place == Place.LAMP and _senses.player_is_in_reach_of(_lamp):
		# Standing where its lamp would steady them does part of what looking does, on top of it.
		gaze += _entity.lamp_stand_share
	if gaze > 0.0:
		looked += delta * gaze
		if before <= 0.0:
			seen.emit(spot())
	_stay_left -= delta
	if lamp_wait_left <= 0.0 and (place == Place.NOWHERE or place == Place.EYES) and _turn_lamp_red():
		return
	match place:
		Place.NOWHERE:
			if _stay_left <= 0.0:
				_jump()
		Place.LAMP:
			_update_lamp(delta)
		Place.EYES:
			_update_eyes(delta)


## Whatever else the entity is at, light on the eyes sends them away the same step.
func _physics_process(_delta: float) -> void:
	_are_eyes_lit()


## Sends the eyes away when light is on them. Returns true when it did.
func _are_eyes_lit() -> bool:
	if place != Place.EYES or is_dark_at(global_position):
		return false
	var lit_at: Vector3 = global_position
	leave()
	eyes_lit.emit(lit_at)
	return true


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
	if place == Place.LAMP:
		_wait_for_lamp()
		if is_instance_valid(_lamp):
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
	_wait_for_lamp()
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


func _wait_for_lamp() -> void:
	lamp_wait_left = randf_range(_entity.red_lamp_shortest, maxf(_entity.red_lamp_longest, _entity.red_lamp_shortest))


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
	jumped.emit(spot(), true)
	return true


func _jump() -> void:
	if not _show_eyes():
		# No good place yet; look again soon.
		_stay_left = 0.5


## A lit lamp close by turns red: one whose light the player stands in, if there is one.
## False when none is lit close by; then it looks again soon.
func _turn_lamp_red() -> bool:
	var lamps: Array[LightFixture] = _lamps_near_player()
	var theirs: Array[LightFixture] = lamps.filter(func(lamp: LightFixture) -> bool: return _senses.player_is_in_reach_of(lamp))
	if not theirs.is_empty():
		lamps = theirs
	if lamps.is_empty():
		lamp_wait_left = LAMP_RETRY_SECONDS
		return false
	return hide_in(lamps.pick_random())


## Only lights the player can switch off and on again, or there would be no saving them.
func _lamps_near_player() -> Array[LightFixture]:
	var lamps: Array[LightFixture] = []
	for node: Node in get_tree().get_nodes_in_group(LightFixture.GROUP):
		var lamp: LightFixture = node as LightFixture
		if lamp != null and lamp.is_lit() and not lamp is Television and not lamp is Fridge \
				and (lamp.can_switch or EntityLamps.switch_of(lamp) != null) \
				and _light_position(lamp).distance_to(_senses.player_eyes()) < _entity.red_lamp_distance \
				and _senses.is_on_floor_with(_light_position(lamp), _senses.player_floor().y):
			lamps.append(lamp)
	return lamps


func _update_lamp(delta: float) -> void:
	# It goes on by itself, looked at or not: only switching the lamp off drives it out.
	var alone: float = _entity.lamp_look_seconds / maxf(_entity.red_lamp_seconds, _entity.lamp_look_seconds)
	looked += delta * maxf(alone - gaze, 0.0)
	var tension: float = clampf(looked / maxf(_entity.lamp_look_seconds, 0.1), 0.0, 1.0)
	_lamp.flicker_step = SLOW_FLICKER.lerp(FAST_FLICKER, sqrt(tension))
	# Its light turns the entity's colour while it is in there.
	_tint = move_toward(_tint, 1.0, delta / maxf(_entity.lamp_tint_seconds, 0.01))
	_lamp.color = _lamp_color.lerp(_entity.lamp_tint, _entity.lamp_tint_amount * _tint)
	_lamp.flicker(0.2)
	if tension >= 1.0:
		var lamp: LightFixture = _lamp
		# Far from it and with their back to it, the player only loses the light.
		var was_noticed: bool = gaze > 0.0
		leave()
		lamp.pop()
		lamp_blown.emit(lamp)
		if was_noticed:
			_entity.lose_sanity(_entity.sanity_lost_when_lamp_blows)


## Two points far off in the dark, in the open from where the player stands but not where
## they look right now. Returns false when it found no such place this time.
func _show_eyes() -> bool:
	for _try: int in EYES_TRIES:
		var at: Vector3 = _far_dark_spot()
		if at == Vector3.INF:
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


## One try at a place for the eyes: some way off level with the player's eyes in any
## direction, over ground it could stand on, nothing in between but perhaps a window,
## out of view right now and in no light. Vector3.INF when this try was no good.
func _far_dark_spot() -> Vector3:
	var from: Vector3 = _senses.player_eyes()
	var least: float = maxf(_entity.eyes_least_distance, 0.5)
	var most: float = maxf(_entity.eyes_most_distance, least)
	var toward: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	var distance: float = randf_range(least, most)
	var over: Vector3 = from + toward * distance
	var ground: Vector3 = _navigation.closest(over)
	if Vector2(ground.x - over.x, ground.z - over.z).length() > 0.8 or ground.y > from.y or from.y - ground.y > 3.0:
		return Vector3.INF
	var at: Vector3 = ground + Vector3.UP * randf_range(0.4, 1.9)
	if at.distance_to(from) < least or _measure_gaze_at(at, true) > 0.0:
		return Vector3.INF
	# Both eyes in the open, at the size they have from there.
	var half_gap: Vector3 = toward.cross(Vector3.UP) * EYES_HALF_GAP * maxf(distance / EYES_FULL_SIZE_DISTANCE, 1.0)
	for eye: Vector3 in [at, at - half_gap, at + half_gap]:
		if not _senses.is_clear_through_glass(from, eye):
			return Vector3.INF
	return at if is_dark_at(at) else Vector3.INF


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
	# Walked up to, they do not wait to be reached.
	var too_near: bool = global_position.distance_to(_senses.player_eyes()) < _entity.eyes_least_distance * 0.5
	if looked >= _entity.eyes_look_seconds or too_near:
		# It shuffles off into the dark. From far off it has to go further to be seen going.
		_eyes.visible = true
		_dart_left = DART_SECONDS
		_dart = (global_basis.x * (3.5 if randf() < 0.5 else -3.5) + Vector3.DOWN * 0.6) * _eyes.scale.x
		shuffled.emit(global_position)
	elif gaze <= 0.0 and _stay_left <= 0.0:
		leave()


func _face_player() -> void:
	look_at(_senses.player_eyes())
	var distance: float = global_position.distance_to(_senses.player_eyes())
	_eyes.scale = Vector3.ONE * maxf(distance / EYES_FULL_SIZE_DISTANCE, 1.0)


## Real dark: the flashlight's beam is not on this point (a window does not stop it, a dying
## flashlight does not count) and no lit house light reaches it with nothing in between.
## A TV and an open fridge are house lights too, in front of them.
func is_dark_at(point: Vector3) -> bool:
	if _senses.is_light_on_as_seen(point, _entity.eyes_beam_reach, _entity.light_angle, _entity.light_weakest_charge, true):
		return false
	for node: Node in get_tree().get_nodes_in_group(LightFixture.GROUP):
		var lamp: LightFixture = node as LightFixture
		if lamp == null or lamp.light == null or not lamp.is_lit():
			continue
		var lamp_at: Vector3 = lamp.light.global_position
		if lamp_at.distance_to(point) >= lamp.reach:
			continue
		# A light that shines one way only (a TV, a fridge) reaches what is in front of it.
		var spot: SpotLight3D = lamp.light as SpotLight3D
		if spot != null and rad_to_deg((-spot.global_basis.z).angle_to(point - lamp_at)) > spot.spot_angle:
			continue
		if _senses.lamp_reaches(lamp_at, point + Vector3.DOWN * 0.9):
			return false
	return true


func _measure_gaze() -> float:
	if place == Place.NOWHERE or _dart_left > 0.0:
		return 0.0
	if place == Place.EYES and not _eyes.visible:
		return gaze
	return _measure_gaze_at(spot(), place == Place.EYES)


## 1 when it is in the middle of the screen, less toward the edges, 0 when out of view.
## `through_glass`: a window in between does not hide it.
func _measure_gaze_at(point: Vector3, through_glass: bool = false) -> float:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or not camera.is_position_in_frustum(point):
		return 0.0
	if not (_senses.is_clear_through_glass(_senses.player_eyes(), point) if through_glass else _senses.is_clear_to_eyes(point)):
		return 0.0
	var angle: float = rad_to_deg((-camera.global_basis.z).angle_to(point - camera.global_position))
	return clampf(remap(angle, 8.0, 40.0, 1.0, 0.25), 0.25, 1.0)


func _light_position(lamp: LightFixture) -> Vector3:
	return lamp.light.global_position if lamp.light != null else lamp.global_position
