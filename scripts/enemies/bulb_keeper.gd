class_name BulbKeeper
extends Node
## The memory of which bulbs are blown. There is one in a level, and the entity makes it
## with BulbKeeper.ensure().
##
## Which bulbs are blown is kept in Progress, so they stay blown after dying and on
## Continue, and a light that was mended (a spare bulb put in, or repair() from anywhere)
## stays mended. A new game clears it. The spare bulb itself and putting one in belong to
## the light (scripts/props/light_fixture.gd), not to this.

const GROUP: StringName = &"bulb_keeper"
## The name the blown bulbs are kept under in Progress.
const KEPT_AS: StringName = &"burst_bulbs"
## Seconds between two looks for lights that were added to the level.
const LOOK_SECONDS: float = 0.5

static var _made: BulbKeeper

var _level: Node
var _known: Dictionary[LightFixture, bool] = {}
var _look_left: float = 0.0
var _has_put_back: bool = false


## The one in this level; made now if there is none.
static func ensure(from: Node) -> BulbKeeper:
	if is_instance_valid(_made) and not _made.is_queued_for_deletion():
		return _made
	_made = BulbKeeper.new()
	_made.name = "BulbKeeper"
	Progress.level_of(from).add_child.call_deferred(_made)
	return _made


## Can a new bulb go in this kind of light at all? The light says so itself where it can
## (its Takes Bulb); otherwise every light but a TV and a fridge.
static func takes_bulb(lamp: LightFixture) -> bool:
	if lamp == null or lamp.light == null:
		return false
	var says: Variant = lamp.get(&"takes_bulb")
	if says is bool:
		return says as bool
	return not lamp is Television and not lamp is Fridge


func _ready() -> void:
	add_to_group(GROUP)
	_level = Progress.level_of(self)
	_look_for_lights()


func _exit_tree() -> void:
	if _made == self:
		_made = null


func _process(delta: float) -> void:
	_look_left -= delta
	if _look_left <= 0.0:
		_look_for_lights()


## The lights that are blown now, as they are kept: their paths from the top of the level.
func blown() -> PackedStringArray:
	var kept: Variant = Progress.value_of(KEPT_AS)
	var paths: PackedStringArray = []
	if kept is Array:
		for path: Variant in kept as Array:
			paths.append(String(path))
	return paths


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
## the list is built anew from the ones that are left.
func _forget_removed_lights() -> void:
	var keys: Array = _known.keys()
	var is_whole: bool = true
	for key: Variant in keys:
		if not is_instance_valid(key):
			is_whole = false
	if is_whole:
		return
	_known.clear()
	for key: Variant in keys:
		if is_instance_valid(key):
			_known[key] = true


func _on_popped(lamp: LightFixture) -> void:
	var kept: PackedStringArray = blown()
	if not kept.has(_path_of(lamp)):
		kept.append(_path_of(lamp))
		Progress.remember_value(KEPT_AS, Array(kept))


func _on_repaired(lamp: LightFixture) -> void:
	var kept: PackedStringArray = blown()
	var at: int = kept.find(_path_of(lamp))
	if at >= 0:
		kept.remove_at(at)
		Progress.remember_value(KEPT_AS, Array(kept))


func _path_of(lamp: LightFixture) -> String:
	return String(_level.get_path_to(lamp))
