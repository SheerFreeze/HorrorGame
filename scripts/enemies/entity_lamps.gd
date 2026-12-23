class_name EntityLamps
extends Node
## What the entity does to the lamps in the house. They flicker when it is near,
## go out as it passes. When it has left they work again, but stay switched off until the
## player switches them on. While it hunts, a lit lamp
## stops it for a moment, until the bulb blows. Numbers come from entity.gd.

signal lamp_blown(lamp: LightFixture)

## How much further than the going-out distance it must be before a lamp works again.
const COME_BACK_EXTRA: float = 2.0

var flicker_distance: float = 9.0
var out_distance: float = 3.5
var hold_distance: float = 4.0
var hold_seconds: float = 4.0
var pop_chance: float = 0.3

## The lamp that is stopping it right now, or null.
var holding: LightFixture
## The lamp a stand-off is at (entity_standoff.gd works that one itself), or null.
var standing_off: LightFixture
## On: it is leaving and the lamps are left in peace.
var is_calm: bool = false

var _body: Node3D
var _senses: EntitySenses
## Lamps it put out itself. Others that are out are none of its business.
var _put_out: Array[LightFixture] = []
## How worn each bulb is from holding it, 0 to 1 (blown). It never gets that back; a new bulb starts fresh.
var _strain: Dictionary[LightFixture, float] = {}
## Seconds until a lamp blows in this hunt; INF for the ones that are spared.
var _fuses: Dictionary[LightFixture, float] = {}


func setup(body: Node3D, senses: EntitySenses) -> void:
	_body = body
	_senses = senses


func update(delta: float, is_hunting: bool, can_be_held: bool) -> void:
	_forget_removed_lamps()
	holding = null
	if not is_hunting:
		_fuses.clear()
	for lamp: LightFixture in _lamps():
		var distance: float = _distance(lamp)
		if _put_out.has(lamp):
			if distance > out_distance + COME_BACK_EXTRA:
				_let_back(lamp)
			continue
		if not lamp.is_lit() or distance > flicker_distance:
			continue
		if is_hunting:
			if not is_calm and lamp != standing_off:
				_hunt_near(lamp, distance, delta, can_be_held)
		elif distance < out_distance:
			lamp.go_out()
			_put_out.append(lamp)
		elif randf() < delta * 0.8:
			lamp.flicker(randf_range(0.2, 0.9))


## The lamps nearest to where it takes form go dark for a moment.
func take_form() -> void:
	for lamp: LightFixture in _lamps():
		if lamp.is_lit() and _distance(lamp) < flicker_distance:
			lamp.go_out(randf_range(1.5, 4.0))
			_switch_off(lamp)


## It is gone: every lamp it put out works again, switched off.
func let_go() -> void:
	_forget_removed_lamps()
	holding = null
	standing_off = null
	is_calm = false
	_fuses.clear()
	for lamp: LightFixture in _put_out.duplicate():
		_let_back(lamp)


func _hunt_near(lamp: LightFixture, distance: float, delta: float, can_be_held: bool) -> void:
	lamp.flicker(0.3)
	if lamp is Television:
		# Not a lamp: it neither stops it nor blows. Saved for its own moment.
		return
	if can_be_held and distance < minf(hold_distance, lamp.reach) \
			and _senses.lamp_reaches(_light_position(lamp), _body.global_position):
		holding = lamp
		add_wear(lamp, delta / hold_seconds)
		if _strain[lamp] >= 1.0:
			holding = null
			blow(lamp)
		return
	if not _fuses.has(lamp):
		_fuses[lamp] = randf_range(0.8, 3.0) if randf() < pop_chance else INF
	_fuses[lamp] -= delta
	if _fuses[lamp] <= 0.0:
		blow(lamp)


## How worn this bulb is from holding it: 0 fresh, 1 blown.
func wear_of(lamp: LightFixture) -> float:
	return _strain.get(lamp, 0.0)


func add_wear(lamp: LightFixture, amount: float) -> void:
	if not _strain.has(lamp):
		_strain[lamp] = 0.0
		if not lamp.repaired.is_connected(_on_repaired):
			lamp.repaired.connect(_on_repaired.bind(lamp))
	_strain[lamp] += amount


func blow(lamp: LightFixture) -> void:
	lamp.pop()
	lamp_blown.emit(lamp)


func _on_repaired(lamp: LightFixture) -> void:
	_strain.erase(lamp)


func _let_back(lamp: LightFixture) -> void:
	_put_out.erase(lamp)
	free_switched_off(lamp)


## A light that was put out works again, but stays dark until somebody switches it on.
static func free_switched_off(lamp: LightFixture) -> void:
	_switch_off(lamp)
	lamp.come_back()


## The wall switch that works this light, or null.
static func switch_of(lamp: LightFixture) -> WallSwitch:
	if lamp.get_parent() == null:
		return null
	for node: Node in lamp.get_parent().get_children():
		var wall: WallSwitch = node as WallSwitch
		if wall == null:
			continue
		if wall.lights.has(lamp) or (wall.lights.is_empty() and wall.use_room_lights \
				and (lamp is CeilingFan or not lamp.can_switch or lamp.on_wall_switch)):
			return wall
	return null


## Does this light count for a safe that opens by which rooms are switched on, and is not
## open yet? The entity never undoes that (nor solves it).
static func counts_for_safe(lamp: LightFixture) -> bool:
	if switch_of(lamp) == null:
		return false
	for node: Node in lamp.get_tree().get_nodes_in_group(&"switch_safe"):
		var safe: SwitchSafe = node as SwitchSafe
		if safe != null and not safe.is_open and safe.room_names.has(lamp.get_parent().name):
			return true
	return false


## Not a fridge: its light goes by its door, and nobody could switch it on again.
static func _switch_off(lamp: LightFixture) -> void:
	if not lamp is Fridge and not counts_for_safe(lamp):
		lamp.set_on(false)


func _lamps() -> Array[LightFixture]:
	var lamps: Array[LightFixture] = []
	for node: Node in get_tree().get_nodes_in_group(LightFixture.GROUP):
		var lamp: LightFixture = node as LightFixture
		if lamp != null and _senses.is_on_floor_with(_light_position(lamp), _body.global_position.y):
			lamps.append(lamp)
		elif lamp != null and _put_out.has(lamp):
			# It went up or down the stairs.
			_let_back(lamp)
	return lamps


## Along the floor, in metres.
func _distance(lamp: LightFixture) -> float:
	var gap: Vector3 = _light_position(lamp) - _body.global_position
	return Vector2(gap.x, gap.z).length()


func _light_position(lamp: LightFixture) -> Vector3:
	return lamp.light.global_position if lamp.light != null else lamp.global_position


func _forget_removed_lamps() -> void:
	for i: int in range(_put_out.size() - 1, -1, -1):
		if not is_instance_valid(_put_out[i]):
			_put_out.remove_at(i)
