class_name EntityHouse
extends Node
## The house joins in: while the entity has no body, things in the house act by
## themselves. A door opens a crack, a door the player shut stands open again, a door
## shuts somewhere, a fan stops and turns back, the cellar bulb swings, the fridge
## stands open, the clock strikes thirteen, the lamps go out one by one. It uses what is
## placed in the level and leaves out what is not there. It never touches a lock, a door
## of the story or a door near the player, and never anything during a hunt.
## Numbers come from entity.gd.

## A closed door opens slowly, by itself.
signal door_opened(door: Door)
## A door the player shut stands open again. Nobody saw it and it made no sound.
signal door_found_open(door: Door)
## An open door shuts somewhere out of sight.
signal door_shut(door: Door)
signal fan_stopped(fan: CeilingFan)
signal fan_turned_back(fan: CeilingFan)
signal bulb_swung(bulb: HangingBulb)
signal fridge_opened(fridge: Fridge)
signal clock_struck_thirteen(clock: GrandfatherClock)
signal lamp_went_out(lamp: LightFixture)
signal lamps_came_back
## The player saw it happen. `kind` is the name of the event.
signal seen(kind: StringName, place: Vector3)

enum Kind { DOOR_OPENS, DOOR_FOUND_OPEN, DOOR_SHUTS, FAN, BULB, FRIDGE, CLOCK, LAMPS }
enum Phase { IDLE, DOOR, FAN_WAITS, FAN_STOPS, FAN_BACK, LAMPS_GO, LAMPS_DARK }

const KIND_NAMES: Array[StringName] = [&"DoorOpens", &"DoorFoundOpen", &"DoorShuts", &"Fan", &"Bulb", &"Fridge", &"Clock", &"Lamps"]
## Anything in this group is left alone: doors, lamps, fans, fridges and clocks.
const LEFT_ALONE_GROUP: StringName = &"house_leaves_alone"
## No door is ever moved with the player nearer than this, in metres.
const DOOR_NEVER_NEARER: float = 3.0
## The player is under a fan when they are this near its middle, in metres.
const UNDER_FAN: float = 2.0
## It waits this long for the player to walk under a fan, in seconds.
const FAN_WAIT_SECONDS: float = 45.0
## A fan this near on the player's floor is worth waiting under, in metres.
const FAN_NEAR: float = 14.0
const RETRY_SECONDS: float = 2.0
const FLOOR_HEIGHT: float = 1.5

var phase: Phase = Phase.IDLE
## Seconds before the next thing may happen.
var wait_left: float = 0.0
## The kind that happened last, or -1.
var last_kind: int = -1
## Seconds in which it was time for something and nothing else was there to do.
var dry_time: float = 0.0

var _entity: Entity
var _senses: EntitySenses
var _navigation: EntityNavigation
var _must: bool = false
var _must_kind: int = -1
var _retry_left: float = 0.0
var _time: float = 0.0
var _door: Door
var _fan: CeilingFan
## The lamps it put out, the nearest to the player last.
var _lamps: Array[LightFixture] = []
var _lamps_out: int = 0
## Doors the player shut by hand, and that are still as they left them.
var _shut_by_player: Array[Door] = []
var _moved_by_hand: Dictionary[Door, bool] = {}
## Names of the doors that a part of the story names in its `door_name`.
var _story_doors: Dictionary[String, bool] = {}
var _lamps_seen: bool = false
## The door or other thing it used last.
var _last_thing: Node
## Things the player may see happen: [kind, node, seconds left].
var _watches: Array[Array] = []


func setup(entity: Entity, senses: EntitySenses, navigation: EntityNavigation) -> void:
	_entity = entity
	_senses = senses
	_navigation = navigation
	for door: Door in _navigation.doors:
		door.swing_started.connect(func(_from_shut: bool) -> void: _moved_by_hand[door] = true)
		door.creaking.connect(func(_speed: float) -> void: _moved_by_hand[door] = false)
		door.swing_ended.connect(_on_door_stopped.bind(door))
	find_story_doors()
	start_afresh()


## Looks through the level for what the story names as its own doors: anything with a
## `door_name`, such as its locks and triggers. Call it again if such a thing is added later.
func find_story_doors() -> void:
	_story_doors.clear()
	for node: Node in _level().find_children("*", "Node", true, false):
		if node.get_script() != null and "door_name" in node:
			_story_doors[String(node.get("door_name"))] = true


func _exit_tree() -> void:
	# Never leaves lamps dark or a fan held.
	stop()


## The wait begins again, never shorter than what was left of it.
func start_afresh() -> void:
	wait_left = maxf(wait_left, _next_wait())


## Lets go of everything this instant, and nothing asked for is still to come.
func vanish() -> void:
	_must = false
	_must_kind = -1
	stop()


## Ends what is going on: lamps work again, a fan is let go. A door keeps swinging to
## where it was going. For a hunt that starts, or another scare.
func stop() -> void:
	if phase == Phase.LAMPS_GO or phase == Phase.LAMPS_DARK:
		_bring_lamps_back()
	if (phase == Phase.FAN_STOPS or phase == Phase.FAN_BACK) and is_instance_valid(_fan):
		_fan.calm_fan()
	_fan = null
	_door = null
	_watches.clear()
	phase = Phase.IDLE


## In the middle of something that takes a while: nothing else of the entity starts now.
func is_busy() -> bool:
	return phase != Phase.IDLE and phase != Phase.FAN_WAITS


## The next thing happens as soon as it can, whatever the player's sanity. `kind` is one
## of KIND_NAMES, or empty for any.
func stir(kind: StringName = &"") -> void:
	_must = true
	_must_kind = KIND_NAMES.find(kind)
	_retry_left = 0.0


func describe() -> String:
	if _entity == null:
		return "house: not started"
	match phase:
		Phase.DOOR:
			return "house: a door opens"
		Phase.FAN_WAITS:
			return "house: waits at a fan"
		Phase.FAN_STOPS:
			return "house: a fan stops"
		Phase.FAN_BACK:
			return "house: a fan turns back"
		Phase.LAMPS_GO, Phase.LAMPS_DARK:
			return "house: %d lamps out" % _lamps_out
	if _must:
		return "house: wants %s" % (KIND_NAMES[_must_kind] if _must_kind >= 0 else &"anything")
	if not _entity.uses_house:
		return "house: off"
	if _entity.get_sanity() >= _entity.house_sanity_below:
		return "house: quiet"
	return "house: free in %d s" % ceili(wait_left)


## Called while the entity has no body and no other scare of its own is on.
func update(delta: float) -> void:
	_update_watches(delta)
	_time += delta
	match phase:
		Phase.IDLE:
			_update_idle(delta)
		Phase.DOOR:
			if not is_instance_valid(_door) or is_zero_approx(_door.degrees_left()):
				_finish()
		Phase.FAN_WAITS:
			_update_fan_waiting()
		Phase.FAN_STOPS:
			if not is_instance_valid(_fan):
				_finish()
			elif _time >= _fan.spin_up_time + 1.0:
				_fan.disturb_fan(-1.0, _entity.house_fan_back_seconds)
				fan_turned_back.emit(_fan)
				phase = Phase.FAN_BACK
				_time = 0.0
		Phase.FAN_BACK:
			# The fan lets go by itself.
			if not is_instance_valid(_fan) or _time >= _entity.house_fan_back_seconds:
				_finish()
		Phase.LAMPS_GO:
			_update_lamps_going()
		Phase.LAMPS_DARK:
			if _time >= _entity.house_lamps_dark_seconds:
				_bring_lamps_back()
				_finish()


func _update_idle(delta: float) -> void:
	var sanity: float = _entity.get_sanity()
	var wanted: bool = _entity.uses_house and sanity < _entity.house_sanity_below
	if wanted:
		# The less sanity, the faster the time goes by.
		wait_left = maxf(wait_left - delta / _pace(sanity), 0.0)
	if not _must and not (wanted and wait_left <= 0.0):
		return
	_retry_left -= delta
	if _retry_left > 0.0:
		return
	var waited: float = RETRY_SECONDS if not _must else 0.25
	_retry_left = waited
	if _entity.is_other_trick_on() or _entity.is_player_grabbed():
		return
	var kinds: Array[int] = []
	if _must and _must_kind >= 0:
		kinds.append(_must_kind)
	else:
		# Never the same kind twice in a row, unless the level has had nothing else to
		# offer for as long as the shortest wait; then the same kind, with another thing.
		var may_repeat: bool = dry_time >= _entity.house_shortest
		for kind: int in Kind.size():
			if kind == last_kind and not may_repeat:
				continue
			if (kind == Kind.CLOCK or kind == Kind.LAMPS) and not _must and sanity >= _entity.house_big_sanity_below:
				continue
			kinds.append(kind)
		kinds.shuffle()
	for kind: int in kinds:
		if _begin(kind):
			if phase != Phase.FAN_WAITS:
				_happened(kind)
			return
	if not _must:
		dry_time += waited


func _happened(kind: int) -> void:
	last_kind = kind
	_must = false
	_must_kind = -1
	dry_time = 0.0
	wait_left = _next_wait()


func _finish() -> void:
	phase = Phase.IDLE
	_door = null
	_fan = null


func _next_wait() -> float:
	return randf_range(_entity.house_shortest, maxf(_entity.house_longest, _entity.house_shortest))


## How long the waits are for this much sanity: 1 at the start, House Fastest at none.
func _pace(sanity: float) -> float:
	var gone: float = 1.0 - clampf(sanity / maxf(_entity.house_sanity_below, 0.01), 0.0, 1.0)
	return maxf(lerpf(1.0, _entity.house_fastest, gone), 0.05)


func _begin(kind: int) -> bool:
	match kind:
		Kind.DOOR_OPENS:
			return _open_a_door()
		Kind.DOOR_FOUND_OPEN:
			return _leave_a_door_open()
		Kind.DOOR_SHUTS:
			return _shut_a_door()
		Kind.FAN:
			return _wait_at_a_fan()
		Kind.BULB:
			return _swing_a_bulb()
		Kind.FRIDGE:
			return _open_a_fridge()
		Kind.CLOCK:
			return _strike_thirteen()
		Kind.LAMPS:
			return _put_lamps_out()
	return false


# Doors


func _open_a_door() -> bool:
	var doors: Array[Door] = []
	for door: Door in _free_doors():
		var distance: float = _distance_to(_middle(door))
		if not door.is_open and is_zero_approx(door.degrees_left()) and _is_on_player_floor(door.global_position) \
				and distance >= _door_nearest() and distance <= _entity.house_door_farthest:
			doors.append(door)
	if doors.is_empty():
		return false
	_door = doors.pick_random()
	_last_thing = _door
	_door.open_to(_entity.house_door_ajar_degrees, _entity.house_door_slow_speed)
	phase = Phase.DOOR
	_watch(Kind.DOOR_OPENS, _door, _entity.house_door_ajar_degrees / maxf(_entity.house_door_slow_speed, 0.1) + 0.5)
	door_opened.emit(_door)
	return true


func _leave_a_door_open() -> bool:
	var doors: Array[Door] = []
	for door: Door in _free_doors():
		if _shut_by_player.has(door) and not door.is_open and is_zero_approx(door.degrees_left()) \
				and _distance_to(_middle(door)) >= _door_nearest() and not _could_player_see(door):
			doors.append(door)
	if doors.is_empty():
		return false
	var door: Door = doors.pick_random()
	_last_thing = door
	var side: float = 1.0 if door.swing_direction == 0 else float(door.swing_direction)
	door.place(_entity.house_found_open_degrees * side, door.locked)
	_shut_by_player.erase(door)
	door_found_open.emit(door)
	return true


func _shut_a_door() -> bool:
	if _entity.is_player_hidden():
		return false
	var doors: Array[Door] = []
	for door: Door in _free_doors():
		var distance: float = _distance_to(_middle(door))
		if door.is_open and is_zero_approx(door.degrees_left()) and distance >= _door_nearest() \
				and distance <= _entity.house_shut_farthest and not _could_player_see(door):
			doors.append(door)
	if doors.is_empty():
		return false
	var door: Door = doors.pick_random()
	_last_thing = door
	door.shut(_entity.house_shut_speed)
	_watch(Kind.DOOR_SHUTS, door, 1.5)
	door_shut.emit(door)
	return true


## The doors of the house it may move: not locked, not waiting to lock, not one that
## takes a key, not one the story names, and none it was told to leave alone.
func _free_doors() -> Array[Door]:
	var doors: Array[Door] = []
	for door: Door in _navigation.doors:
		if not is_instance_valid(door) or (door == _last_thing and not _must) or door.locked or door.key_id != &"" or door.free_side != 0 \
				or door.get("_lock_when_shut") == true or _story_doors.has(String(door.name)) or _is_left_alone(door):
			continue
		doors.append(door)
	return doors


## Also for the other tricks that would do something with a door.
func is_left_alone(door: Door) -> bool:
	return _story_doors.has(String(door.name)) or _is_left_alone(door)


func _is_left_alone(node: Node) -> bool:
	return node.is_in_group(LEFT_ALONE_GROUP) or _entity.house_leaves_alone.has(String(node.name))


func _door_nearest() -> float:
	return maxf(_entity.house_door_nearest, DOOR_NEVER_NEARER)


func _on_door_stopped(is_shut: bool, door: Door) -> void:
	if is_shut and _moved_by_hand.get(door, false) and _entity.state == Entity.State.GONE:
		if not _shut_by_player.has(door):
			_shut_by_player.append(door)
	else:
		_shut_by_player.erase(door)


## The middle of the doorway, at the height of the eyes.
func _middle(door: Door) -> Vector3:
	return door.global_transform * Vector3(door.width * 0.5, minf(door.height * 0.7, 1.5), 0.0)


## Is there a clear line from the player's eyes to any part of the door, lit or not?
func _could_player_see(door: Door) -> bool:
	var skipped: Array[RID] = [(door.get_node("Hinge") as CollisionObject3D).get_rid()]
	for across: float in [0.08, 0.5, 0.92]:
		for up: float in [0.15, 0.55, 0.9]:
			var point: Vector3 = door.global_transform * Vector3(door.width * across, door.height * up, 0.0)
			if _senses.first_hit(_senses.player_eyes(), point, skipped).is_empty():
				return true
	return false


# The fan


func _wait_at_a_fan() -> bool:
	for node: Node in get_tree().get_nodes_in_group(LightFixture.GROUP):
		var fan: CeilingFan = node as CeilingFan
		if fan != null and _is_fan_free(fan) and _distance_to(fan.global_position) < FAN_NEAR + 6.0 \
				and _flat_distance_to(fan.global_position) < FAN_NEAR and _is_light_on_player_floor(fan.global_position):
			phase = Phase.FAN_WAITS
			_time = 0.0
			return true
	return false


func _update_fan_waiting() -> void:
	if _time > FAN_WAIT_SECONDS:
		# Nobody came: something else, soon.
		_finish()
		_retry_left = RETRY_SECONDS
		return
	if _entity.is_other_trick_on() or _entity.is_player_grabbed():
		return
	for node: Node in get_tree().get_nodes_in_group(LightFixture.GROUP):
		var fan: CeilingFan = node as CeilingFan
		if fan != null and _is_fan_free(fan) and _flat_distance_to(fan.global_position) < UNDER_FAN \
				and _is_light_on_player_floor(fan.global_position):
			_fan = fan
			_fan.disturb_fan(0.0)
			phase = Phase.FAN_STOPS
			_time = 0.0
			_happened(Kind.FAN)
			_watch(Kind.FAN, _fan, _fan.spin_up_time + 4.0)
			fan_stopped.emit(_fan)
			return


func _is_fan_free(fan: CeilingFan) -> bool:
	return absf(fan.get("_speed") as float) > fan.turns_per_minute * 0.5 and not fan.get("_disturbed") and not _is_left_alone(fan)


# Small things


func _swing_a_bulb() -> bool:
	var bulbs: Array[HangingBulb] = []
	for node: Node in get_tree().get_nodes_in_group(LightFixture.GROUP):
		var bulb: HangingBulb = node as HangingBulb
		if bulb != null and not _is_left_alone(bulb) and _distance_to(bulb.global_position) < _entity.house_bulb_distance \
				and _is_light_on_player_floor(bulb.global_position):
			bulbs.append(bulb)
	if bulbs.is_empty():
		return false
	var bulb: HangingBulb = bulbs.pick_random()
	bulb.push(_entity.house_bulb_push)
	_watch(Kind.BULB, bulb, 3.0)
	bulb_swung.emit(bulb)
	return true


func _open_a_fridge() -> bool:
	var fridges: Array[Fridge] = []
	for node: Node in get_tree().get_nodes_in_group(LightFixture.GROUP):
		var fridge: Fridge = node as Fridge
		if fridge != null and not fridge.is_open and not _is_left_alone(fridge) \
				and _distance_to(fridge.global_position) >= _door_nearest() \
				and _distance_to(fridge.global_position) <= _entity.house_fridge_farthest \
				and not _senses.is_clear_to_eyes(fridge.global_position + Vector3.UP * 1.0) \
				and not _senses.is_clear_to_eyes(fridge.global_position + Vector3.UP * 1.9):
			fridges.append(fridge)
	if fridges.is_empty():
		return false
	var fridge: Fridge = fridges.pick_random()
	fridge.open_door()
	_watch(Kind.FRIDGE, fridge, 1.5)
	fridge_opened.emit(fridge)
	return true


func _strike_thirteen() -> bool:
	var clocks: Array[GrandfatherClock] = []
	for node: Node in _level().find_children("*", "GrandfatherClock", true, false):
		var clock: GrandfatherClock = node as GrandfatherClock
		if not _is_left_alone(clock) and _distance_to(clock.global_position) <= _entity.house_clock_distance:
			clocks.append(clock)
	if clocks.is_empty():
		return false
	var clock: GrandfatherClock = clocks.pick_random()
	clock.chime(13)
	_watch(Kind.CLOCK, clock, 13.0 * clock.seconds_between_strokes)
	clock_struck_thirteen.emit(clock)
	return true


# Lamps


func _put_lamps_out() -> bool:
	var lit: Array[LightFixture] = []
	for node: Node in get_tree().get_nodes_in_group(LightFixture.GROUP):
		var lamp: LightFixture = node as LightFixture
		if lamp == null or lamp is Television or lamp is Fridge or not lamp.is_lit() or lamp.light == null or _is_left_alone(lamp) or EntityLamps.counts_for_safe(lamp):
			continue
		if _distance_to(lamp.light.global_position) <= _entity.house_lamps_farthest and _is_light_on_player_floor(lamp.light.global_position):
			lit.append(lamp)
	if lit.size() < 2:
		return false
	# The nearest ones, and of those the farthest goes first.
	lit.sort_custom(func(a: LightFixture, b: LightFixture) -> bool:
		return _distance_to(a.light.global_position) < _distance_to(b.light.global_position))
	_lamps = lit.slice(0, maxi(_entity.house_lamps_most, 2))
	_lamps.reverse()
	_lamps_out = 0
	_lamps_seen = false
	phase = Phase.LAMPS_GO
	_time = _entity.house_lamp_seconds
	return true


func _update_lamps_going() -> void:
	if _time < _entity.house_lamp_seconds:
		return
	_time = 0.0
	while _lamps_out < _lamps.size():
		var lamp: LightFixture = _lamps[_lamps_out]
		_lamps_out += 1
		# One that was switched off or blew in the meantime is left as it is.
		if is_instance_valid(lamp) and lamp.is_lit():
			_watch(Kind.LAMPS, lamp, 0.0)
			lamp.go_out()
			lamp_went_out.emit(lamp)
			return
		_lamps[_lamps_out - 1] = null
	phase = Phase.LAMPS_DARK


## Every lamp it put out works again, but stays off until the player switches it on.
func _bring_lamps_back() -> void:
	for lamp: LightFixture in _lamps:
		if is_instance_valid(lamp) and lamp.is_out:
			EntityLamps.free_switched_off(lamp)
	_lamps.clear()
	_lamps_out = 0
	lamps_came_back.emit()


# Seeing it happen


func _watch(kind: int, node: Node3D, seconds: float) -> void:
	_watches.append([kind, node, seconds])
	# What is seen at the very moment counts too: a lamp is dark right after.
	_update_watches(0.0)


func _update_watches(delta: float) -> void:
	for index: int in range(_watches.size() - 1, -1, -1):
		var watch: Array = _watches[index]
		var node: Node3D = watch[1] as Node3D
		if not is_instance_valid(node):
			_watches.remove_at(index)
			continue
		if _entity.is_seen_by_player(_points_of(node)):
			_watches.remove_at(index)
			if watch[0] == Kind.LAMPS:
				if _lamps_seen:
					continue
				_lamps_seen = true
			_entity.lose_sanity(_entity.sanity_lost_by_house)
			seen.emit(KIND_NAMES[watch[0] as int], _points_of(node)[0])
			continue
		watch[2] = (watch[2] as float) - delta
		if (watch[2] as float) <= 0.0:
			_watches.remove_at(index)


func _points_of(node: Node3D) -> PackedVector3Array:
	if node is Door:
		var door: Door = node as Door
		var hinge: Node3D = door.get_node("Hinge")
		# A little off the panel on both sides, so the panel itself is not in the way.
		var points: PackedVector3Array = []
		for off: float in [-0.12, 0.12]:
			points.append(hinge.global_transform * Vector3(door.width * 0.5, door.height * 0.6, off))
			points.append(hinge.global_transform * Vector3(door.width * 0.9, door.height * 0.6, off))
		return points
	if node is LightFixture and (node as LightFixture).light != null:
		return [(node as LightFixture).light.global_position, node.global_position]
	return [node.global_position + Vector3.UP * 1.6, node.global_position + Vector3.UP * 0.8]


# Where things are


func _distance_to(point: Vector3) -> float:
	return point.distance_to(_senses.player_eyes())


func _flat_distance_to(point: Vector3) -> float:
	var gap: Vector3 = point - _senses.player_floor()
	return Vector2(gap.x, gap.z).length()


func _is_on_player_floor(feet: Vector3) -> bool:
	return absf(feet.y - _senses.player_floor().y) < FLOOR_HEIGHT


## For things that hang from the ceiling.
func _is_light_on_player_floor(at: Vector3) -> bool:
	return at.y - _senses.player_floor().y < 6.0 and _senses.is_on_floor_with(at, _senses.player_floor().y)


func _level() -> Node:
	var node: Node = _entity
	while node.get_parent() != null and node.get_parent() != get_tree().root:
		node = node.get_parent()
	return node
