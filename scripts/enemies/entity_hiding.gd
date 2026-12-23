class_name EntityHiding
extends Node
## The entity's memory of where the player hides. A place is a wardrobe the player stood
## in, or a bed (or other furniture) they lay under, while a hunt was on and it was near
## or looking for them. Each hunt counts a place once. The more often a place was used,
## the harder it is searched: the 2nd time it searches near there first, the 3rd time it
## stops there and checks, and from the 4th time it goes straight there and opens it.
## A place under which the player lies is never opened: there it stays and watches, and
## only someone who moves or has a light on is found (the user's rule for beds).
## Every hunt in which the player hides somewhere else, the other places lose one time.
## All forms share this, and it is kept in Progress: through a death, until a new game.
## Without a hunt it now and then already waits inside a wardrobe used too often.

signal searched(place: Node3D, step: int)
signal waited_inside(place: Node3D)
signal door_slammed(place: Node3D)

enum Phase { NONE, GOING, CHECKING, OPENING }
enum Wait { NONE, ARMED, SHOWN, SLAMMING }

const MEMORY_KEY: StringName = &"entity_hiding"
const SCRATCHES: PackedScene = preload("res://scenes/enemies/entity_scratches.tscn")
const WAITING: PackedScene = preload("res://scenes/enemies/entity_waiting.tscn")
const SCRATCHES_NAME: String = "EntityScratches"
## Seconds it may take to get to a place before it gives that up.
const GOING_LONGEST: float = 25.0
## A door has swung this far when what is inside can be seen, in degrees.
const SEEN_FROM_DEGREES: float = 25.0

var phase: Phase = Phase.NONE
var wait: Wait = Wait.NONE
## Testing: the next wardrobe the player opens has it inside, whatever was remembered.
var is_wait_forced: bool = false

var _entity: Entity
var _player: PlayerController
var _senses: EntitySenses
var _navigation: EntityNavigation
var _mover: EntityMover
var _level: Node
## How often each place was used: the path of its node in the level, and the times.
var _times: Dictionary[String, int] = {}
var _wardrobes: Array[Node3D] = []
var _is_hunting: bool = false
## Places the player used in this hunt, and places it has been to in this hunt.
var _used: Dictionary[String, bool] = {}
var _handled: Dictionary[String, bool] = {}
var _target: Node3D
var _front: Vector3 = Vector3.INF
var _left: float = 0.0
var _going: float = 0.0
var _marks_left: float = 0.0
var _wait_place: Node3D
var _wait_left: float = 0.0
var _wait_again_left: float = 0.0
var _was_near: Dictionary[String, bool] = {}
var _thing: Node3D


func setup(entity: Entity, player: PlayerController, senses: EntitySenses, navigation: EntityNavigation, mover: EntityMover) -> void:
	_entity = entity
	_player = player
	_senses = senses
	_navigation = navigation
	_mover = mover
	_level = _find_level()
	_times.clear()
	var kept: Variant = Progress.value_of(MEMORY_KEY)
	if kept is Dictionary:
		for key: Variant in kept as Dictionary:
			_times[String(key)] = int((kept as Dictionary)[key])
	_wardrobes.clear()
	for node: Node in _level.find_children("*", "Node3D", true, false):
		if _is_wardrobe(node):
			_wardrobes.append(node as Node3D)
	_mark_wardrobes()


func describe() -> String:
	var parts: PackedStringArray = []
	if wait == Wait.ARMED:
		parts.append("waits inside %s" % _wait_place.name)
	elif wait != Wait.NONE:
		parts.append("was inside %s, the door slams" % _wait_place.name)
	elif is_wait_forced:
		parts.append("waits inside the next wardrobe opened")
	if phase != Phase.NONE and _target != null:
		parts.append(["", "goes to %s", "checks %s", "opens %s"][phase] % _target.name)
	var known: PackedStringArray = []
	for key: String in _times:
		known.append("%s %d" % [key.get_file(), _times[key]])
	parts.append("hiding places: " + (", ".join(known) if not known.is_empty() else "none remembered"))
	return ", ".join(parts)


## How often this place has been used so far.
func times_used(place: Node3D) -> int:
	return _times.get(_key(place), 0) if place != null else 0


## Sets how often a place counts as used. For story moments and testing.
func remember(place: Node3D, times: int) -> void:
	if place == null:
		return
	if times <= 0:
		_times.erase(_key(place))
	else:
		_times[_key(place)] = mini(times, _entity.hiding_most_times)
	_save()
	_mark_wardrobes()


func forget_all() -> void:
	_times.clear()
	_save()
	_mark_wardrobes()


## The wardrobe or the bed nearest to the player, within this many metres, or null.
func nearest_place(metres: float) -> Node3D:
	var best: Node3D = null
	var best_distance: float = metres
	for node: Node in _level.find_children("*", "Node3D", true, false):
		var piece: Node3D = node as Node3D
		if not (_is_wardrobe(piece) or piece.scene_file_path.get_file().begins_with("bed_")) or not piece.scene_file_path.contains(EntitySenses.FURNITURE_FOLDER):
			continue
		var distance: float = piece.global_position.distance_to(_player.global_position)
		if distance < best_distance:
			best_distance = distance
			best = piece
	return best


## The place the player is hiding in right now, or null.
func player_place() -> Node3D:
	for wardrobe: Node3D in _wardrobes:
		if is_instance_valid(wardrobe) and _is_inside(wardrobe, _player.global_position):
			return wardrobe
	if not _senses.is_under_furniture():
		return null
	var eyes: Vector3 = _senses.player_eyes()
	var hit: Dictionary = _senses.first_hit(eyes, eyes + Vector3.UP * 0.8, [])
	var node: Node = hit.get("collider") as Node
	while node != null:
		if node is Node3D and node.scene_file_path.contains(EntitySenses.FURNITURE_FOLDER):
			return node as Node3D
		node = node.get_parent()
	return null


## Does this place open (a wardrobe), or does the player lie under it?
func opens(place: Node3D) -> bool:
	return _is_wardrobe(place)


func begin_hunt() -> void:
	_is_hunting = true
	_used.clear()
	_handled.clear()
	drop_target()
	vanish()


## The hunt is over: what was used counts once more, and the rest once less.
func end_hunt() -> void:
	if not _is_hunting:
		return
	_is_hunting = false
	drop_target()
	if _used.is_empty() or not _entity.uses_hiding_memory:
		return
	for key: String in _times.keys():
		if not _used.has(key):
			_times[key] -= 1
			if _times[key] <= 0:
				_times.erase(key)
	for key: String in _used:
		_times[key] = mini(_times.get(key, 0) + 1, _entity.hiding_most_times)
	_used.clear()
	_save()


## Every physics step while the entity is about, with a body or without.
func update(delta: float) -> void:
	_marks_left -= delta
	if _marks_left <= 0.0:
		_marks_left = 1.0
		_mark_wardrobes()
	if not _is_hunting or not _entity.uses_hiding_memory:
		return
	var place: Node3D = player_place()
	if place == null or _used.has(_key(place)):
		return
	var looks_for_them: bool = _entity.state == Entity.State.CHASE or _entity.state == Entity.State.SEARCH \
			or _entity.state == Entity.State.INVESTIGATE
	if looks_for_them or _entity.distance_to_player() <= _entity.hiding_counts_within:
		_used[_key(place)] = true


## It has lost the player in a chase. A place used too often that is near enough: the
## spot in front of it, where it goes straight away. Otherwise Vector3.INF.
func straight_spot() -> Vector3:
	if not _is_hunting or not _entity.uses_hiding_memory:
		return Vector3.INF
	var place: Node3D = _pick(_entity.hiding_often_times)
	return Vector3.INF if place == null else _front_of(place)


## A search begins: the place it remembers best, if one is near enough, comes first.
func begin_search() -> void:
	drop_target()
	if not _is_hunting or not _entity.uses_hiding_memory:
		return
	var place: Node3D = _pick(1)
	if place == null:
		return
	_target = place
	_front = _front_of(place)
	phase = Phase.GOING
	_going = 0.0
	_entity.search_near(_front)


## Called while it searches. True while it is busy with a place it remembers.
func drive_search(delta: float) -> bool:
	if phase == Phase.NONE:
		return false
	if not is_instance_valid(_target) or not _entity.uses_hiding_memory:
		drop_target()
		return false
	_entity.hold_search_clock(delta)
	match phase:
		Phase.GOING:
			_going += delta
			_mover.go_to(_front)
			if _going > GOING_LONGEST:
				drop_target()
				return false
			if _mover.has_arrived() and _entity.global_position.distance_to(_front) < 1.0:
				return _arrive()
		Phase.CHECKING:
			_entity.face(_target.global_position, delta)
			if player_place() == _target and _entity.player_gives_away():
				drop_target()
				_entity.find_player()
				return true
			_left -= delta
			if _left <= 0.0:
				drop_target()
				return false
		Phase.OPENING:
			_entity.face(_target.global_position, delta)
			_left -= delta
			if _left <= 0.0:
				var found: bool = player_place() == _target
				drop_target()
				if found:
					_entity.find_player()
					return true
				return false
	return true


## It is looking under something right now.
func is_checking_low() -> bool:
	return phase == Phase.CHECKING and _target != null and not opens(_target)


func drop_target() -> void:
	phase = Phase.NONE
	_target = null
	_front = Vector3.INF


## Without a hunt: now and then it is already inside a wardrobe used too often.
func haunt(delta: float) -> void:
	_wait_again_left -= delta
	match wait:
		Wait.NONE:
			_look_for_a_wait()
		Wait.ARMED:
			if not is_instance_valid(_wait_place) or _is_inside(_wait_place, _player.global_position) \
					or _wait_place.global_position.distance_to(_player.global_position) > _entity.hiding_wait_near + 5.0:
				# Never opened: nobody knows it was there.
				wait = Wait.NONE
				_wait_place = null
			elif _is_open_enough(_wait_place):
				_show_inside()
		Wait.SHOWN:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_slam()
		Wait.SLAMMING:
			var shut: bool = true
			for door: Door in _doors_of(_wait_place):
				if door.is_open or door.degrees_left() > 1.0:
					shut = false
			_wait_left -= delta
			if shut or _wait_left <= 0.0:
				_end_wait()


## The next wardrobe the player opens has it inside. For story moments and testing.
func wait_inside_next() -> void:
	is_wait_forced = true


## It waits inside this wardrobe now, until the player opens it or walks away.
func wait_inside(place: Node3D) -> bool:
	if wait == Wait.ARMED and _wait_place == place:
		return true
	if wait != Wait.NONE or not opens(place) or _is_open_enough(place) or _is_inside(place, _player.global_position):
		return false
	wait = Wait.ARMED
	_wait_place = place
	return true


func is_waiting_shown() -> bool:
	return wait == Wait.SHOWN or wait == Wait.SLAMMING


## Whatever of it shows inside a wardrobe goes at once.
func vanish() -> void:
	if _thing != null and is_instance_valid(_thing):
		_thing.queue_free()
	_thing = null
	wait = Wait.NONE
	_wait_place = null


func _look_for_a_wait() -> void:
	if not _entity.uses_hiding_memory:
		return
	for wardrobe: Node3D in _wardrobes:
		if not is_instance_valid(wardrobe):
			continue
		var key: String = _key(wardrobe)
		var distance: float = wardrobe.global_position.distance_to(_player.global_position)
		var near: bool = distance <= _entity.hiding_wait_near
		var was_near: bool = _was_near.get(key, false)
		# It counts as walking up to it again only after having been well away.
		if near or distance > _entity.hiding_wait_near + 2.5:
			_was_near[key] = near
		if is_wait_forced and _is_open_enough(wardrobe) and not _is_inside(wardrobe, _player.global_position):
			is_wait_forced = false
			_wait_place = wardrobe
			_show_inside()
			return
		if not near or was_near or _wait_again_left > 0.0 or _times.get(key, 0) < _entity.hiding_often_times:
			continue
		if _is_open_enough(wardrobe) or _is_any_door_open(wardrobe) or _is_inside(wardrobe, _player.global_position) or _entity.is_other_trick_on():
			continue
		# Rolled once each time the player walks up to it.
		if randf() < _entity.hiding_wait_chance:
			wait = Wait.ARMED
			_wait_place = wardrobe
			return


func _show_inside() -> void:
	wait = Wait.SHOWN
	_wait_left = _entity.hiding_wait_show_seconds
	_thing = WAITING.instantiate() as Node3D
	_wait_place.add_child(_thing)
	_thing.position = Vector3(0.0, 0.05, -0.05)
	waited_inside.emit(_wait_place)


func _slam() -> void:
	wait = Wait.SLAMMING
	_wait_left = 1.5
	for door: Door in _doors_of(_wait_place):
		door.shut(_entity.hiding_slam_speed)
	_entity.lose_sanity(_entity.sanity_lost_by_waiting)
	door_slammed.emit(_wait_place)


func _end_wait() -> void:
	vanish()
	_wait_again_left = _entity.hiding_wait_again_seconds


func _arrive() -> bool:
	var key: String = _key(_target)
	var step: int = mini(_times.get(key, 0) + 1, 4)
	_handled[key] = true
	searched.emit(_target, step)
	if step <= 2:
		# It searches round here now, as it would anywhere.
		drop_target()
		return false
	if step == 3:
		phase = Phase.CHECKING
		_left = _entity.hiding_check_seconds
	elif opens(_target):
		phase = Phase.OPENING
		_left = _entity.hiding_open_seconds
		for door: Door in _doors_of(_target):
			if not door.is_open and not door.locked:
				door.interact(_entity)
	else:
		# Under a bed nothing opens: it stays, and waits for them to move.
		phase = Phase.CHECKING
		_left = _entity.hiding_bed_stay_seconds
	return true


## The remembered place it goes to: used at least `least` times, not been to in this
## hunt, near enough to walk to. The one used most often, then the nearest.
func _pick(least: int) -> Node3D:
	var best: Node3D = null
	var best_times: int = 0
	var best_length: float = INF
	for key: String in _times:
		var times: int = _times[key]
		if times < least or _handled.has(key) or times < best_times:
			continue
		var place: Node3D = _level.get_node_or_null(NodePath(key)) as Node3D
		if place == null or not place.is_visible_in_tree():
			continue
		var front: Vector3 = _front_of(place)
		if front == Vector3.INF:
			continue
		var points: PackedVector3Array = _navigation.path(_entity.global_position, front)
		if points.size() < 2 or points[points.size() - 1].distance_to(front) > 0.6:
			continue
		var length: float = EntityNavigation.path_length(points)
		if length > _entity.hiding_reach:
			continue
		if times > best_times or length < best_length:
			best = place
			best_times = times
			best_length = length
	return best


## Where it stands to deal with a place: before a wardrobe's doors, or beside a bed.
func _front_of(place: Node3D) -> Vector3:
	var offsets: PackedVector3Array = [Vector3(0, 0, 1.3)]
	if not opens(place):
		offsets = [Vector3(1.5, 0, 0), Vector3(-1.5, 0, 0), Vector3(0, 0, 1.7), Vector3(0, 0, -1.7)]
	var best: Vector3 = Vector3.INF
	var best_gap: float = 0.9
	for offset: Vector3 in offsets:
		var wanted: Vector3 = place.to_global(offset)
		var spot: Vector3 = _navigation.closest(wanted)
		var gap: float = spot.distance_to(wanted)
		if gap < best_gap:
			best_gap = gap
			best = spot
	return best


func _mark_wardrobes() -> void:
	if _entity == null:
		return
	for wardrobe: Node3D in _wardrobes:
		if not is_instance_valid(wardrobe):
			continue
		var marks: Node = wardrobe.get_node_or_null(SCRATCHES_NAME)
		var wanted: bool = _entity.uses_hiding_memory and _times.get(_key(wardrobe), 0) >= _entity.hiding_often_times
		if wanted and marks == null:
			# Not while they stand in it and would see them come.
			if _player != null and _is_inside(wardrobe, _player.global_position):
				continue
			marks = SCRATCHES.instantiate()
			marks.name = SCRATCHES_NAME
			wardrobe.add_child(marks)
		elif not wanted and marks != null:
			marks.queue_free()


func _save() -> void:
	Progress.remember_value(MEMORY_KEY, _times.duplicate())


func _key(place: Node3D) -> String:
	return String(_level.get_path_to(place))


func _is_wardrobe(node: Node) -> bool:
	return node is Node3D and node.scene_file_path.contains(EntitySenses.FURNITURE_FOLDER) \
			and node.scene_file_path.get_file().begins_with("wardrobe")


## Standing between its sides, behind its doors.
func _is_inside(wardrobe: Node3D, point: Vector3) -> bool:
	var at: Vector3 = wardrobe.to_local(point)
	return absf(at.x) < 0.8 and absf(at.z) < 0.44 and at.y > -0.2 and at.y < 2.6


func _doors_of(place: Node3D) -> Array[Door]:
	var doors: Array[Door] = []
	if place == null or not is_instance_valid(place):
		return doors
	for child: Node in place.get_children():
		if child is Door:
			doors.append(child as Door)
	return doors


func _is_any_door_open(place: Node3D) -> bool:
	for door: Door in _doors_of(place):
		if door.is_open:
			return true
	return false


## A door of it has swung far enough to see inside.
func _is_open_enough(place: Node3D) -> bool:
	for door: Door in _doors_of(place):
		if door.is_open and door.degrees_left() < absf(door.target_degrees()) - SEEN_FROM_DEGREES:
			return true
	return false


func _find_level() -> Node:
	var node: Node = _entity
	while node.get_parent() != null and node.get_parent() != get_tree().root:
		node = node.get_parent()
	return node
