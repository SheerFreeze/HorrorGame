class_name EntityBulbs
extends Node
## Every now and then a bulb bursts somewhere in the house, whatever the player does and
## whatever their sanity. Mostly where they cannot see it; now and then in the light they
## stand in. Never during a hunt, never the last working bulb on a floor of the house,
## never the lamp it hides in, never a TV or a fridge. The bulb is blown for good until
## the player fits a new one (the light's own doing; scripts/enemies/bulb_keeper.gd remembers it). Numbers come from entity.gd.

## A bulb burst by itself. `seen`: the player stood in its light or had it on screen.
signal burst(lamp: LightFixture, seen: bool)

## Seconds until the next try when nothing could burst.
const RETRY_SECONDS: float = 5.0

## Seconds until the next one.
var wait_left: float = 0.0

var _entity: Entity
var _senses: EntitySenses
var _presence: EntityPresence
var _must: bool = false
var _must_lamp: LightFixture


func setup(entity: Entity, senses: EntitySenses, presence: EntityPresence) -> void:
	_entity = entity
	_senses = senses
	_presence = presence
	wait_left = next_wait()


func next_wait() -> float:
	return randf_range(_entity.bulb_burst_least_seconds, maxf(_entity.bulb_burst_most_seconds, _entity.bulb_burst_least_seconds))


func describe() -> String:
	if _entity == null or not _entity.uses_bulb_bursts:
		return "bulbs: off"
	if _must:
		return "bulbs: one bursts now"
	return "bulbs: next in %d s" % ceili(wait_left)


## One bursts as soon as it may: this one, or any when none is given.
func ask(lamp: LightFixture = null) -> void:
	_must = true
	_must_lamp = lamp


## Nothing asked for is still to come.
func forget() -> void:
	_must = false
	_must_lamp = null


## Called while it has no body and may haunt. `may_burst` is off while something else of
## it must not be disturbed: the time still goes by, but the bulb waits.
func update(delta: float, may_burst: bool) -> void:
	if not _entity.uses_bulb_bursts and not _must:
		return
	wait_left = maxf(wait_left - delta, 0.0)
	if not may_burst or (wait_left > 0.0 and not _must):
		return
	var lamp: LightFixture = _must_lamp if is_instance_valid(_must_lamp) else pick()
	if lamp == null or lamp.is_broken:
		forget()
		wait_left = maxf(wait_left, RETRY_SECONDS)
		return
	forget()
	wait_left = next_wait()
	var seen: bool = is_near(lamp) or _is_on_screen(lamp)
	lamp.pop()
	burst.emit(lamp, seen)


## The bulb that bursts next, or null when none may.
func pick() -> LightFixture:
	var near: Array[LightFixture] = []
	var far: Array[LightFixture] = []
	for lamp: LightFixture in free_bulbs():
		if is_near(lamp):
			near.append(lamp)
		elif not _is_on_screen(lamp):
			far.append(lamp)
	var wants_near: bool = randf() < _entity.bulb_burst_near_chance
	var first: Array[LightFixture] = near if wants_near else far
	var second: Array[LightFixture] = far if wants_near else near
	if not first.is_empty():
		return first.pick_random()
	return null if second.is_empty() else second.pick_random()


## Every bulb that may burst by itself.
func free_bulbs() -> Array[LightFixture]:
	var working: Dictionary[int, int] = {}
	var all: Array[LightFixture] = []
	for node: Node in get_tree().get_nodes_in_group(LightFixture.GROUP):
		var lamp: LightFixture = node as LightFixture
		if lamp == null or lamp.is_broken or not BulbKeeper.takes_bulb(lamp):
			continue
		working[floor_of(lamp)] = working.get(floor_of(lamp), 0) + 1
		all.append(lamp)
	var free: Array[LightFixture] = []
	for lamp: LightFixture in all:
		# The last working one on its floor stays.
		if working[floor_of(lamp)] > 1 and not is_left_alone(lamp):
			free.append(lamp)
	return free


## Never these: the lamp it hides in, and what the house leaves alone.
func is_left_alone(lamp: LightFixture) -> bool:
	return lamp == _presence.hiding_lamp() or lamp.is_in_group(EntityHouse.LEFT_ALONE_GROUP) \
			or _entity.house_leaves_alone.has(String(lamp.name))


## Which floor of the house a light is on: 0 the lowest. Floors are told apart by height
## (Bulb Floor Tops on the entity): the light itself, not what it stands or hangs on.
func floor_of(lamp: LightFixture) -> int:
	var height: float = lamp.light.global_position.y
	var floor_number: int = 0
	for top: float in _entity.bulb_floor_tops:
		if height > top:
			floor_number += 1
	return floor_number


## Does the player stand in this light's reach, nothing in between? As good as the room
## they are in.
func is_near(lamp: LightFixture) -> bool:
	return _senses.player_is_in_reach_of(lamp)


func _is_on_screen(lamp: LightFixture) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return false
	for point: Vector3 in [lamp.light.global_position, lamp.global_position]:
		if camera.is_position_in_frustum(point) and _senses.is_clear_to_eyes(point):
			return true
	return false
