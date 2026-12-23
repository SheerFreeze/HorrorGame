class_name EntitySlow
extends Node
## The slow one: now and then, when the player has come well into a room that has changed,
## something starts toward them from somewhere outside that room, out of sight, and walks.
## It is slow, it opens doors, no light holds it and it never gives up. It takes many
## bullets; reaching the player it kills them. While it is about, nothing else of the entity
## happens. Its body is `scenes/enemies/slow_one.tscn`; the numbers are on the Entity, in
## the group The slow one.

signal came(place: Vector3)
signal stepped(place: Vector3)
signal was_hit(place: Vector3, health_left: float)
signal died(place: Vector3)
signal caught_player

const SCENE: PackedScene = preload("res://scenes/enemies/slow_one.tscn")
## Seconds of play so far, over every death and Continue.
const PLAY_KEY: StringName = &"entity_play_seconds"
## The seconds of play at which the last one came.
const LAST_KEY: StringName = &"entity_slow_one_last"
const TRY_SECONDS: float = 0.25
## How long it looks for a place to start from before it lets that visit be.
const GIVE_UP_SECONDS: float = 6.0
const TRIES_A_LOOK: int = 12
## A dead one goes once the player is this far off and cannot see it.
const BODY_GOES_AT: float = 10.0

## The one that is about, or lies dead, or null.
var thing: SlowOne

var _entity: Entity
var _player: PlayerController
var _senses: EntitySenses
var _navigation: EntityNavigation
var _played: float = 0.0
var _kept_at: float = 0.0
var _is_wanted: bool = false
var _must: bool = false
var _room: AABB
var _want_left: float = 0.0
var _try_left: float = 0.0
var _has_caught: bool = false


func setup(entity: Entity, player: PlayerController, senses: EntitySenses, navigation: EntityNavigation) -> void:
	_entity = entity
	_player = player
	_senses = senses
	_navigation = navigation
	var kept: Variant = Progress.value_of(PLAY_KEY)
	_played = float(kept) if kept is float or kept is int else 0.0
	_kept_at = _played


## Counts the time played. Every frame of the level, whatever else goes on.
func count(delta: float) -> void:
	_played += delta
	if _played - _kept_at >= 1.0:
		_kept_at = _played
		Progress.remember_value(PLAY_KEY, _played)


func played_seconds() -> float:
	return _played


func seconds_since_last() -> float:
	var kept: Variant = Progress.value_of(LAST_KEY)
	if not (kept is float or kept is int):
		return INF
	return maxf(_played - float(kept), 0.0)


## How likely it is to come when the player is well inside a room changed this far.
func chance_for(stage: int) -> float:
	match stage:
		1:
			return _entity.slow_one_chance_first
		2:
			return _entity.slow_one_chance_second
		3:
			return _entity.slow_one_chance_third
	return 0.0


## The rules that have nothing to do with chance.
func may_come() -> bool:
	return _entity.uses_slow_one and _entity.can_hunt and not is_busy() \
			and _entity.state == Entity.State.GONE and not _entity.is_physical \
			and _played >= _entity.slow_one_first_seconds \
			and seconds_since_last() >= _entity.slow_one_wait_seconds


## The player is well inside a changed room: this is the moment it may come.
func consider(room: AABB, stage: int) -> void:
	if not may_come() or randf() >= chance_for(stage):
		return
	_want(room)


## It comes as soon as it can start out of sight, whatever the chance and the times.
func ask() -> void:
	_must = true
	_want(AABB())


func is_wanted() -> bool:
	return _is_wanted


## It is on its way, or has just caught the player: nothing else of the entity happens.
func is_busy() -> bool:
	return is_instance_valid(thing) and (thing.is_coming() or _has_caught)


func is_up() -> bool:
	return is_instance_valid(thing) and thing.is_coming() and _navigation.is_up(thing.global_position)


func describe() -> String:
	if not _entity.uses_slow_one:
		return "no slow one"
	if is_busy():
		return "the slow one is %.1f m off%s" % [thing.global_position.distance_to(_player.global_position), ", at a door" if thing.is_at_door() else ""]
	if _is_wanted:
		return "the slow one looks for a place to start"
	if _played < _entity.slow_one_first_seconds:
		return "no slow one for %.0f s more" % (_entity.slow_one_first_seconds - _played)
	var since: float = seconds_since_last()
	if since < _entity.slow_one_wait_seconds:
		return "no slow one for %.0f s more" % (_entity.slow_one_wait_seconds - since)
	return "the slow one may come"


## While it is not about: looks for its place to start, and takes a dead one away.
func update(delta: float) -> void:
	if is_instance_valid(thing) and not is_busy():
		if thing.global_position.distance_to(_player.global_position) > BODY_GOES_AT \
				and not _is_in_sight(thing.global_position):
			thing.queue_free()
			thing = null
	if not _is_wanted:
		return
	_want_left -= delta
	_try_left -= delta
	if not _must and (_want_left <= 0.0 or not may_come()):
		_is_wanted = false
		return
	if _try_left > 0.0 or _entity.state != Entity.State.GONE or _entity.is_physical or _navigation.is_working():
		return
	_try_left = TRY_SECONDS
	var spot: Vector3 = _find_start()
	if spot != Vector3.INF:
		_start(spot)


## Takes it away at once, alive or dead.
func vanish() -> void:
	_is_wanted = false
	_must = false
	if is_instance_valid(thing):
		thing.queue_free()
	thing = null
	_has_caught = false


func _want(room: AABB) -> void:
	_is_wanted = true
	_room = room
	_want_left = GIVE_UP_SECONDS
	_try_left = 0.0


## A place outside the room, out of sight, 8 to 15 m off by the way it has to walk.
func _find_start() -> Vector3:
	var at: Vector3 = _navigation.closest(_player.global_position)
	var indoors: bool = not _navigation.is_on_outdoor_map(at)
	for _try: int in TRIES_A_LOOK:
		var spot: Vector3 = _navigation.random_point_near(_player.global_position, _entity.slow_one_farthest)
		if _room.has_volume() and _room.grow(0.4).has_point(spot + Vector3.UP * 0.5):
			continue
		if indoors and _navigation.is_on_outdoor_map(spot):
			continue
		var points: PackedVector3Array = _navigation.path(spot, at)
		if points.is_empty() or points[points.size() - 1].distance_to(at) > 0.6:
			continue
		var length: float = EntityNavigation.path_length(points)
		if length < _entity.slow_one_nearest or length > _entity.slow_one_farthest:
			continue
		if _is_in_sight(spot):
			continue
		return spot
	return Vector3.INF


func _is_in_sight(spot: Vector3) -> bool:
	for height: float in [0.2, 0.9, 1.6]:
		if _senses.is_clear_to_eyes(spot + Vector3.UP * height):
			return true
	return false


func _start(spot: Vector3) -> void:
	vanish()
	thing = SCENE.instantiate() as SlowOne
	thing.speed = _entity.slow_one_speed
	thing.health = _entity.slow_one_health
	thing.hit_stops_seconds = _entity.slow_one_hit_stops_seconds
	thing.blow_stops_seconds = _entity.slow_one_blow_stops_seconds
	thing.catch_distance = _entity.slow_one_catch_distance
	thing.door_seconds = _entity.slow_one_door_seconds
	Progress.level_of(self).add_child(thing)
	thing.global_position = spot
	var toward: Vector3 = _player.global_position - spot
	thing.rotation.y = atan2(-toward.x, -toward.z)
	thing.stepped.connect(stepped.emit)
	thing.was_hit.connect(func(health_left: float) -> void: was_hit.emit(thing.global_position, health_left))
	thing.died.connect(func() -> void: died.emit(thing.global_position))
	thing.caught_player.connect(_on_caught)
	Progress.remember_value(LAST_KEY, _played)
	Progress.remember_value(PLAY_KEY, _played)
	thing.come(_navigation, _player)
	came.emit(spot)


## A real death, always: the same end as any other.
func _on_caught() -> void:
	_has_caught = true
	caught_player.emit()
	if not _entity.restart_when_caught:
		return
	var death: Node = _player.get_node_or_null("Death")
	if death != null and death.has_method(&"kill"):
		death.call(&"kill", thing, &"SlowOne")
		return
	_player.set_physics_process(false)
	await get_tree().create_timer(1.2, false).timeout
	get_tree().reload_current_scene()
