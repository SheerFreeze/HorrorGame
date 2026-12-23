class_name BulbFitting
extends Node
## New bulbs for blown lights, and the memory of which bulbs are blown.
## There is one in a level, and it makes itself: a light bulb to pick up
## (scenes/props/items/light_bulb.tscn) or the entity asks for it with
## BulbFitting.ensure(). It needs no entity.
##
## With a light bulb in the bag, the use key on a blown light fits one: after Fit
## Seconds the light works again and is on. Walking away breaks it off and keeps the bulb.
## Lights that cannot be pointed at (a ceiling light) get a reach of their own down from
## the ceiling while they are blown. A TV and a fridge take no bulb.
##
## Which bulbs are blown is kept in Progress, so they stay blown after dying and on
## Continue, and a fitted bulb stays fitted. A new game clears it.

signal fitting_started(lamp: LightFixture)
## The player walked off before it was in. They keep the bulb.
signal fitting_cancelled(lamp: LightFixture)
signal bulb_fitted(lamp: LightFixture)

const GROUP: StringName = &"bulb_fitting"
## The id of the item in resources/items/light_bulb.tres.
const ITEM_ID: StringName = &"light_bulb"
## The name the blown bulbs are kept under in Progress.
const KEPT_AS: StringName = &"burst_bulbs"
## Seconds between two looks for lights that were added to the level.
const LOOK_SECONDS: float = 0.5

## Seconds it takes to fit a bulb.
@export var fit_seconds: float = 2.0
## Walking this far from where it began breaks it off, in metres.
@export var cancel_distance: float = 0.6
@export var fit_prompt: String = "Fit a new bulb"
@export var fitting_prompt: String = "Fitting a new bulb"
## A blown light with nothing to point at can be reached down to this height above the
## floor under it, in metres. The use key reaches 2 m from the eyes.
@export var reach_bottom: float = 2.6
## How wide that reach is, in metres.
@export var reach_radius: float = 0.3

static var _made: BulbFitting

var _level: Node
var _known: Dictionary[LightFixture, bool] = {}
var _own_message: Dictionary[LightFixture, String] = {}
var _reaches: Dictionary[LightFixture, StaticBody3D] = {}
var _look_left: float = 0.0
var _has_put_back: bool = false
var _fitting: LightFixture
var _fitter: Node3D
var _fit_left: float = 0.0
var _fit_from: Vector3 = Vector3.ZERO


## The one in this level; made now if there is none.
static func ensure(from: Node) -> BulbFitting:
	if is_instance_valid(_made) and not _made.is_queued_for_deletion():
		return _made
	_made = BulbFitting.new()
	_made.name = "BulbFitting"
	Progress.level_of(from).add_child.call_deferred(_made)
	return _made


## Can a new bulb go in this kind of light at all?
static func takes_bulb(lamp: LightFixture) -> bool:
	return lamp != null and lamp.light != null and not lamp is Television and not lamp is Fridge


func _ready() -> void:
	add_to_group(GROUP)
	_level = Progress.level_of(self)
	Inventory.bag.changed.connect(_refresh_prompts)
	_look_for_lights()


func _exit_tree() -> void:
	if Inventory.bag.changed.is_connected(_refresh_prompts):
		Inventory.bag.changed.disconnect(_refresh_prompts)
	if _made == self:
		_made = null


func _process(delta: float) -> void:
	_look_left -= delta
	if _look_left <= 0.0:
		_look_for_lights()
	if _fitting != null:
		_go_on_fitting(delta)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or event.is_echo():
		return
	var player: Node3D = Progress.find_player(_level)
	if player == null:
		return
	var ray: RayCast3D = player.get_node_or_null("Head/Camera/InteractRay") as RayCast3D
	if ray == null or not ray.is_colliding():
		return
	# As the player finds what the use key works: the first node up that can be used.
	var node: Node = ray.get_collider() as Node
	while node != null and not node.has_method("interact"):
		node = node.get_parent()
	if node is LightFixture:
		try_fit(node as LightFixture, player)


func is_fitting() -> bool:
	return _fitting != null


## How many bulbs the player carries.
func bulbs_carried() -> int:
	return Inventory.bag.count_of(ITEM_ID)


## Begins fitting a bulb in this light. False when it cannot: not blown, no bulb in the
## bag, not a light that takes one, or one is being fitted already.
func try_fit(lamp: LightFixture, user: Node3D = null) -> bool:
	if _fitting != null or not takes_bulb(lamp) or not lamp.is_broken or bulbs_carried() < 1:
		return false
	if user == null:
		user = Progress.find_player(_level)
	_fitting = lamp
	_fitter = user
	_fit_left = fit_seconds
	_fit_from = user.global_position if user != null else Vector3.ZERO
	_refresh_prompts()
	fitting_started.emit(lamp)
	return true


## The lights that are blown now, as they are kept: their paths from the top of the level.
func blown() -> PackedStringArray:
	var kept: Variant = Progress.value_of(KEPT_AS)
	var paths: PackedStringArray = []
	if kept is Array:
		for path: Variant in kept as Array:
			paths.append(String(path))
	return paths


func _go_on_fitting(delta: float) -> void:
	var lamp: LightFixture = _fitting
	var walked_off: bool = is_instance_valid(_fitter) and _fitter.global_position.distance_to(_fit_from) > cancel_distance
	if not is_instance_valid(lamp) or not lamp.is_broken or walked_off or bulbs_carried() < 1:
		_fitting = null
		_refresh_prompts()
		if is_instance_valid(lamp):
			fitting_cancelled.emit(lamp)
		return
	_fit_left -= delta
	if _fit_left > 0.0:
		return
	_fitting = null
	Inventory.bag.take(ITEM_ID, 1)
	lamp.repair()
	lamp.set_on(true)
	bulb_fitted.emit(lamp)


func _look_for_lights() -> void:
	_look_left = LOOK_SECONDS
	_forget_removed_lights()
	var kept: PackedStringArray = blown()
	var is_first_look: bool = not _has_put_back
	_has_put_back = true
	for node: Node in get_tree().get_nodes_in_group(LightFixture.GROUP):
		var lamp: LightFixture = node as LightFixture
		if lamp == null or _known.has(lamp) or not _level.is_ancestor_of(lamp):
			continue
		_known[lamp] = true
		_own_message[lamp] = lamp.broken_message
		lamp.popped.connect(_on_popped.bind(lamp))
		lamp.repaired.connect(_on_repaired.bind(lamp))
		if lamp.is_broken:
			_on_popped(lamp)
		elif is_first_look and kept.has(_path_of(lamp)):
			# Blown before the level started again: dark, without the flash or a sound.
			lamp.is_broken = true
			lamp.set_on(lamp.is_on)
			_on_popped(lamp)


## Lights that were taken out of the level. A freed one cannot be named any more, so
## the lists are built anew from the ones that are left.
func _forget_removed_lights() -> void:
	for kept: Dictionary in [_known, _own_message, _reaches]:
		var keys: Array = kept.keys()
		var values: Array = kept.values()
		var is_whole: bool = true
		for key: Variant in keys:
			if not is_instance_valid(key):
				is_whole = false
		if is_whole:
			continue
		kept.clear()
		for index: int in keys.size():
			if is_instance_valid(keys[index]):
				kept[keys[index]] = values[index]


func _on_popped(lamp: LightFixture) -> void:
	var kept: PackedStringArray = blown()
	if not kept.has(_path_of(lamp)):
		kept.append(_path_of(lamp))
		Progress.remember_value(KEPT_AS, Array(kept))
	if takes_bulb(lamp) and not _reaches.has(lamp) and not _can_be_pointed_at(lamp):
		_reaches[lamp] = _make_reach(lamp)
	_refresh_prompts()


func _on_repaired(lamp: LightFixture) -> void:
	var kept: PackedStringArray = blown()
	var at: int = kept.find(_path_of(lamp))
	if at >= 0:
		kept.remove_at(at)
		Progress.remember_value(KEPT_AS, Array(kept))
	if _reaches.has(lamp):
		if is_instance_valid(_reaches[lamp]):
			_reaches[lamp].queue_free()
		_reaches.erase(lamp)
	lamp.broken_message = _own_message.get(lamp, lamp.broken_message)
	if _fitting == lamp:
		_fitting = null
	_refresh_prompts()


func _path_of(lamp: LightFixture) -> String:
	return String(_level.get_path_to(lamp))


## What a blown light says under the crosshair.
func _refresh_prompts() -> void:
	_forget_removed_lights()
	var has_bulb: bool = bulbs_carried() > 0
	for lamp: LightFixture in _known:
		if not lamp.is_broken or not takes_bulb(lamp):
			continue
		if lamp == _fitting:
			lamp.broken_message = fitting_prompt
		else:
			lamp.broken_message = fit_prompt if has_bulb else _own_message.get(lamp, lamp.broken_message)


## Has the light something of its own the use key can find?
func _can_be_pointed_at(lamp: LightFixture) -> bool:
	var node: Node = lamp
	if node is CollisionObject3D:
		return true
	return not lamp.find_children("*", "CollisionObject3D", true, false).is_empty()


## Something to point at for a light that has nothing: from the light down toward the floor.
func _make_reach(lamp: LightFixture) -> StaticBody3D:
	var top: Vector3 = lamp.light.global_position
	var query := PhysicsRayQueryParameters3D.create(top + Vector3.DOWN * 0.3, top + Vector3.DOWN * 12.0, 1)
	var hit: Dictionary = lamp.get_world_3d().direct_space_state.intersect_ray(query)
	var floor_height: float = (hit["position"] as Vector3).y if not hit.is_empty() else top.y - 4.5
	var bottom: float = minf(floor_height + reach_bottom, top.y - 0.3)
	var shape := CylinderShape3D.new()
	shape.radius = reach_radius
	shape.height = top.y - bottom
	var collision := CollisionShape3D.new()
	collision.shape = shape
	var reach := BulbReach.new()
	reach.name = "BulbReach"
	reach.collision_layer = 2
	reach.collision_mask = 0
	reach.top_level = true
	reach.fitting = self
	reach.lamp = lamp
	reach.add_child(collision)
	lamp.add_child(reach)
	reach.global_transform = Transform3D(Basis.IDENTITY, Vector3(top.x, (top.y + bottom) * 0.5, top.z))
	return reach


## What the use key finds under a blown ceiling light.
class BulbReach:
	extends StaticBody3D

	var fitting: BulbFitting
	var lamp: LightFixture

	func get_prompt() -> String:
		return lamp.broken_message if is_instance_valid(lamp) else ""

	func interact(user: Node3D) -> void:
		if is_instance_valid(fitting) and is_instance_valid(lamp):
			fitting.try_fit(lamp, user)
