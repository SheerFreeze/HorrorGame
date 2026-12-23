class_name EntityLightsOut
extends Node
## It wants the player in the dark: now and then it switches a light off by itself, or
## bursts its bulb. The more rooms are lit, the longer the player stays in the light of one
## room and the less sanity they have, the sooner it does. The light works: the player can
## switch it on again. Never during a hunt, never the lamp it hides in, a TV or a fridge.
## A bulb it bursts goes by the rules of entity_bulbs.gd, so never the last one on a floor.
## Numbers come from entity.gd.

## It switched this light off. `near`: the player stood in its light.
signal switched_off(lamp: LightFixture, near: bool)

## Seconds between two looks at which lights are lit.
const LOOK_SECONDS: float = 0.5

## How near it is to the next one: it acts at 1.
var pressure: float = 0.0
## Seconds the player has been in the light of the same room.
var stayed: float = 0.0
var lit_rooms: int = 0

var _entity: Entity
var _bulbs: EntityBulbs
var _look_left: float = 0.0
var _stay_room: Node
var _must: bool = false


func setup(entity: Entity, bulbs: EntityBulbs) -> void:
	_entity = entity
	_bulbs = bulbs


func describe() -> String:
	if _entity == null or not _entity.uses_lights_out:
		return "lights out: off"
	return "lights out: %d%%, %d rooms lit, %d s in one" % [roundi(pressure * 100.0), lit_rooms, roundi(stayed)]


## It puts one out as soon as it may.
func ask() -> void:
	_must = true


func forget() -> void:
	_must = false


## Seconds from one to the next as things are now.
func seconds_between() -> float:
	var haste: float = 1.0 + _entity.lights_out_per_room * maxi(lit_rooms - 1, 0) \
			+ clampf(stayed / maxf(_entity.lights_out_stay_seconds, 1.0), 0.0, 1.0)
	haste *= lerpf(maxf(_entity.lights_out_sanity_haste, 1.0), 1.0, _entity.get_sanity())
	return maxf(_entity.lights_out_seconds / haste, _entity.lights_out_fastest)


## Called while it has no body and may haunt. `may_act` is off while something else of it
## must not be disturbed: it waits for that.
func update(delta: float, may_act: bool) -> void:
	if not _entity.uses_lights_out and not _must:
		return
	_look_left -= delta
	if _look_left <= 0.0:
		_look(LOOK_SECONDS - _look_left)
		_look_left = LOOK_SECONDS
	if lit_rooms > 0:
		pressure = minf(pressure + delta / seconds_between(), 1.0)
	if not may_act or (pressure < 1.0 and not _must):
		return
	var lamp: LightFixture = pick()
	if lamp == null:
		return
	pressure = 0.0
	_must = false
	if randf() < _entity.lights_out_burst_chance and _bulbs.free_bulbs().has(lamp):
		_entity.burst_bulb(lamp)
		return
	_switch_off(lamp)


## The light that goes next, or null when none may. The longer the player has stayed in
## one room, the more often it is theirs.
func pick() -> LightFixture:
	var near: Array[LightFixture] = []
	var far: Array[LightFixture] = []
	for lamp: LightFixture in _lit_lights():
		if _bulbs.is_left_alone(lamp) or EntityLamps.counts_for_safe(lamp):
			continue
		if _bulbs.is_near(lamp):
			near.append(lamp)
		else:
			far.append(lamp)
	var share: float = clampf(stayed / maxf(_entity.lights_out_stay_seconds, 1.0), 0.0, 1.0) * _entity.lights_out_near_chance
	if far.is_empty() or (not near.is_empty() and randf() < share):
		return null if near.is_empty() else near.pick_random()
	return far.pick_random()


func _switch_off(lamp: LightFixture) -> void:
	var near: bool = _bulbs.is_near(lamp)
	var wall: WallSwitch = EntityLamps.switch_of(lamp)
	if wall != null and wall.is_room_on() and not lamp.can_switch:
		# The switch on the wall clicks, and everything it works goes dark.
		wall.interact(null)
	else:
		# The lamp's own click.
		lamp.used_by_hand.emit()
	lamp.set_on(false)
	switched_off.emit(lamp, near)


func _look(passed: float) -> void:
	var rooms: Dictionary[Node, bool] = {}
	var room_of_player: Node
	for lamp: LightFixture in _lit_lights():
		rooms[lamp.get_parent()] = true
		if room_of_player == null or lamp.get_parent() == _stay_room:
			if _bulbs.is_near(lamp):
				room_of_player = lamp.get_parent()
	lit_rooms = rooms.size()
	if room_of_player == null:
		stayed = maxf(stayed - passed * 2.0, 0.0)
	elif room_of_player == _stay_room:
		stayed += passed
	else:
		_stay_room = room_of_player
		stayed = 0.0


func _lit_lights() -> Array[LightFixture]:
	var lit: Array[LightFixture] = []
	for node: Node in get_tree().get_nodes_in_group(LightFixture.GROUP):
		var lamp: LightFixture = node as LightFixture
		if lamp != null and lamp.light != null and lamp.is_lit() and not lamp is Television and not lamp is Fridge:
			lit.append(lamp)
	return lit
