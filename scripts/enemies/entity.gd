class_name Entity
extends Node3D
## The entity in its hunting form. Scene: scenes/enemies/entity.tscn. Drop it
## anywhere in a level that has a Player: it finds the player and its own way
## around, takes form out of sight and hunts. Light keeps it away, closed doors
## hold it for a while, and hiding makes it lose you. Every number is up here.

signal took_form
## It saw or heard something and is on its way.
signal noticed
signal chasing
## It gave up after a chase.
signal lost
signal faded
signal caught
## The flashlight just drove it back.
signal driven_back
## It reached a closed door and is working on it.
signal door_reached(door: Door)
signal door_opened(door: Door)

enum State { WAITING, GONE, WANDER, INVESTIGATE, CHASE, SEARCH, CAUGHT }

@export_group("Coming and going")
## Seconds after the level starts before it can first take form.
@export var first_form_seconds: float = 15.0
## Seconds it stays gone after it loses the player.
@export var gone_seconds: float = 30.0
## It takes form at least this far from the player, always out of sight.
@export var form_nearest: float = 9.0
@export var form_farthest: float = 26.0
## Seconds it wanders without noticing anything before it fades again.
@export var wander_seconds: float = 120.0

@export_group("Speed (metres per second)")
## The player walks 1.8 and sprints 3.2.
@export var wander_speed: float = 1.0
@export var investigate_speed: float = 1.8
@export var chase_speed: float = 2.8
@export var retreat_speed: float = 3.6

@export_group("Sight")
## How far it sees a standing player. Crouching and crawling shorten this.
@export var sight_distance: float = 14.0
## How wide it sees, in degrees.
@export var sight_angle: float = 150.0
## This close it senses the player on any side, if nothing is in between.
@export var close_sense: float = 2.0
## Seconds in plain view before it is sure and gives chase.
@export var notice_seconds: float = 0.8

@export_group("Hearing (how far each sound carries, metres)")
@export var hear_sprint: float = 20.0
@export var hear_walk: float = 7.0
@export var hear_crouch: float = 1.0
@export var hear_door: float = 15.0

@export_group("Light")
## The flashlight keeps it away within this distance.
@export var light_reach: float = 11.0
## How near the middle of the beam it has to be, in degrees.
@export var light_angle: float = 20.0
## It tries to come round to the unlit side, keeping about this far away.
@export var light_circle_distance: float = 6.0
## Seconds out of the light before it dares to come again.
@export var light_fear_seconds: float = 1.5
## Extra battery used while the beam holds it, times the normal use.
@export var light_extra_drain: float = 3.0
## Below this charge the light is too weak to stop it.
@export_range(0.0, 1.0) var light_weakest_charge: float = 0.08

@export_group("Doors, hiding and catching")
## Seconds a closed door holds it.
@export var door_seconds: float = 3.0
## It still knows where the player went this long after losing sight,
## so hiding in front of it does not help.
@export var memory_seconds: float = 1.5
## Seconds it searches near the place it lost the player.
@export var search_seconds: float = 20.0
@export var search_distance: float = 7.0
## How close it has to be to catch the player.
@export var catch_distance: float = 0.9
## Fade to black and start the level again when caught. Turn this off once there
## is a real death screen on the `caught` signal.
@export var restart_when_caught: bool = true

@export_group("Testing")
## Shows on screen what it is doing.
@export var show_state: bool = false

var state: State = State.WAITING
## True while it has a body and can catch the player.
var is_physical: bool = false
var is_lit: bool = false

var _player: PlayerController
var _state_time: float = 0.0
var _awareness: float = 0.0
var _last_seen: Vector3 = Vector3.ZERO
var _unseen_time: float = 0.0
var _was_chasing: bool = false
var _saw_player_hide: bool = false
var _look_left: float = 0.0
var _fear_left: float = 0.0
var _retreat_left: float = 0.0
var _retreat_point: Vector3 = Vector3.ZERO

@onready var _navigation: EntityNavigation = $Navigation
@onready var _mover: EntityMover = $Mover
@onready var _senses: EntitySenses = $Senses
@onready var _body: EntityBody = $Body
@onready var _state_label: Label = $Screen/State
@onready var _black: ColorRect = $Screen/Black


func _ready() -> void:
	_state_label.visible = show_state
	_black.color.a = 0.0
	_mover.setup(self, _navigation)
	_mover.door_reached.connect(door_reached.emit)
	_mover.door_opened.connect(door_opened.emit)
	_navigation.ready_to_walk.connect(_on_ready_to_walk)


func _physics_process(delta: float) -> void:
	if _player == null or state == State.WAITING or state == State.CAUGHT:
		return
	_state_time += delta
	if state == State.GONE:
		_mover.doors_moved_by_others()
		if _state_time >= 0.0:
			_try_to_form()
		return
	_listen()
	var sees: bool = _look(delta)
	_feel_light(delta)
	if _try_to_catch(sees):
		return
	match state:
		State.WANDER:
			_wander()
		State.INVESTIGATE:
			_investigate()
		State.CHASE:
			_chase(sees, delta)
		State.SEARCH:
			_search(delta)
	_move(delta)


func _process(_delta: float) -> void:
	if not show_state:
		return
	var parts: PackedStringArray = [State.keys()[state]]
	if is_physical:
		parts.append("%.1f m away" % _senses.distance_to_player())
		parts.append("sure %d%%" % roundi(_awareness * 100.0))
		if is_lit:
			parts.append("held by light")
		if _mover.is_at_door:
			parts.append("at a door")
	_state_label.text = "Entity: " + ", ".join(parts)


## Tell it about a sound anywhere in the level, for example something thrown to
## distract it. `carries` is how far the sound can be heard, in metres.
func hear(point: Vector3, carries: float) -> void:
	if not is_physical or state == State.CAUGHT or not _senses.hears(point, carries):
		return
	if state == State.CHASE:
		# While chasing, a sound only matters once it has lost sight of the player.
		if _unseen_time > memory_seconds:
			_last_seen = point
		return
	_last_seen = point
	if state != State.INVESTIGATE:
		var was_unaware: bool = state == State.WANDER
		_change_state(State.INVESTIGATE)
		if was_unaware:
			noticed.emit()


## Makes it take form now, out of the player's sight. For story moments.
func take_form() -> void:
	if state == State.GONE:
		_state_time = 0.0


## Sends it away at once. For story moments.
func fade_away() -> void:
	if not is_physical:
		return
	is_physical = false
	is_lit = false
	_awareness = 0.0
	_was_chasing = false
	_mover.stop()
	_body.come_apart()
	_change_state(State.GONE)
	_state_time = -gone_seconds
	faded.emit()


func _on_ready_to_walk() -> void:
	var players: Array[Node] = get_tree().root.find_children("*", "PlayerController", true, false)
	if players.is_empty():
		push_warning("Entity: there is no Player in this level.")
		return
	_player = players[0] as PlayerController
	_senses.setup(self, _player)
	_mover.doors_moved_by_others()
	_change_state(State.GONE)
	_state_time = -first_form_seconds


func _change_state(new_state: State) -> void:
	state = new_state
	_state_time = 0.0
	_look_left = 0.0


## Looks for a place to appear: near enough to matter, reachable, out of sight.
func _try_to_form() -> void:
	for _try: int in 6:
		var spot: Vector3 = _navigation.random_point()
		var distance: float = spot.distance_to(_player.global_position)
		if distance < form_nearest or distance > form_farthest:
			continue
		if _senses.player_could_see(spot) or not _can_reach_player_from(spot):
			continue
		global_position = spot
		rotation.y = randf_range(-PI, PI)
		is_physical = true
		_awareness = 0.0
		_fear_left = 0.0
		_mover.stop()
		_body.gather()
		_change_state(State.WANDER)
		took_form.emit()
		return


func _can_reach_player_from(spot: Vector3) -> bool:
	var goal: Vector3 = _navigation.closest(_player.global_position)
	var points: PackedVector3Array = _navigation.path(spot, goal)
	return points.size() > 1 and points[points.size() - 1].distance_to(goal) < 0.6


func _listen() -> void:
	for door: Door in _mover.doors_moved_by_others():
		hear(door.to_global(Vector3(door.width * 0.5, 0.0, 0.0)), hear_door)
	if not _player.is_on_floor():
		return
	var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	if speed < 0.2:
		return
	var carries: float = hear_crouch
	if speed > 2.4:
		carries = hear_sprint
	elif speed > 1.2:
		carries = hear_walk
	hear(_player.global_position, carries)


## Grows sure of what it sees. Returns whether the player is in view right now.
func _look(delta: float) -> bool:
	var sees: bool = _senses.sees_player(sight_distance, sight_angle, close_sense)
	if state == State.CHASE:
		return sees
	if sees:
		var nearness: float = 1.0 - _senses.distance_to_player() / sight_distance
		var haste: float = 1.0 if state == State.WANDER else 2.0
		_awareness += delta / maxf(notice_seconds, 0.01) * (0.6 + nearness) * haste
		if _awareness >= 1.0:
			_start_chase()
	else:
		_awareness = maxf(_awareness - delta * 0.25, 0.0)
	return sees


func _start_chase() -> void:
	if state == State.WANDER:
		noticed.emit()
	_awareness = 1.0
	_was_chasing = true
	_saw_player_hide = false
	_unseen_time = 0.0
	_last_seen = _player.global_position
	_change_state(State.CHASE)
	chasing.emit()


func _feel_light(delta: float) -> void:
	is_lit = _senses.is_lit(light_reach, light_angle, light_weakest_charge)
	if not is_lit:
		_fear_left -= delta
		return
	if _fear_left <= 0.0:
		driven_back.emit()
		_retreat_left = 0.0
	_fear_left = light_fear_seconds
	var light: Flashlight = _player.flashlight
	light.add_charge(-light_extra_drain * delta / (light.battery_minutes * 60.0))
	# Light on it gives the player away.
	if state != State.CHASE:
		_start_chase()


func _try_to_catch(sees: bool) -> bool:
	if is_lit or state != State.CHASE or _mover.is_at_door:
		return false
	if not (sees or _saw_player_hide) or not _senses.can_grab(catch_distance if sees else catch_distance + 0.9):
		return false
	_catch()
	return true


func _wander() -> void:
	if _state_time > wander_seconds:
		fade_away()
		return
	if not _mover.has_arrived():
		return
	var spot: Vector3 = _navigation.random_point()
	if spot.distance_to(_player.global_position) < form_farthest and _can_reach_player_from(spot):
		_mover.go_to(spot)


func _investigate() -> void:
	_mover.go_to(_navigation.closest(_last_seen))
	if _mover.has_arrived():
		_change_state(State.SEARCH)


func _chase(sees: bool, delta: float) -> void:
	_unseen_time = 0.0 if sees else _unseen_time + delta
	if _unseen_time <= memory_seconds:
		_last_seen = _player.global_position
		_saw_player_hide = true
	elif _last_seen.distance_to(_player.global_position) > 1.5:
		_saw_player_hide = false
	if _fear_left > 0.0:
		return
	_mover.go_to(_navigation.closest(_last_seen))
	if not sees and _mover.has_arrived():
		_change_state(State.SEARCH)


func _search(delta: float) -> void:
	if _state_time > (search_seconds if _was_chasing else search_seconds * 0.4):
		if _was_chasing:
			lost.emit()
			fade_away()
		else:
			_change_state(State.WANDER)
		return
	if not _mover.has_arrived():
		return
	# Stops to look around, then tries another spot close by.
	_look_left -= delta
	rotate_y(sin(_state_time * 2.3) * 1.6 * delta)
	if _look_left > 0.0:
		return
	var angle: float = randf() * TAU
	var offset := Vector3(cos(angle), 0.0, sin(angle)) * randf_range(1.5, search_distance)
	var spot: Vector3 = _navigation.closest(_last_seen + offset)
	if EntityNavigation.path_length(_navigation.path(global_position, spot)) < search_distance * 2.5:
		_mover.go_to(spot)
		_look_left = randf_range(0.8, 2.0)


func _move(delta: float) -> void:
	_mover.door_seconds = door_seconds
	var speed: float = wander_speed
	if state == State.INVESTIGATE or state == State.SEARCH:
		speed = investigate_speed
	elif state == State.CHASE:
		speed = chase_speed
	if _fear_left > 0.0:
		speed = retreat_speed if is_lit else chase_speed
		_shy_from_light(delta)
	_body.frenzy = 1.0 if state == State.CHASE else (0.5 if state != State.WANDER else 0.0)
	var direction: Vector3 = _mover.advance(delta, speed)
	# Paths run a little above the floor; its body rests on the floor itself.
	_body.position.y = lerpf(_body.position.y, _senses.floor_offset(), 1.0 - exp(-20.0 * delta))
	direction.y = 0.0
	if _fear_left > 0.0 or (state == State.CHASE and _unseen_time <= 0.0):
		direction = _player.global_position - global_position
		direction.y = 0.0
	if direction.length() > 0.01:
		var wanted: float = atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, wanted, 1.0 - exp(-9.0 * delta))


## Backs out of the beam and looks for a way round to the unlit side.
func _shy_from_light(delta: float) -> void:
	_retreat_left -= delta
	if _retreat_left <= 0.0:
		_retreat_left = 0.7
		_retreat_point = _find_retreat()
	_mover.go_to(_retreat_point)


func _find_retreat() -> Vector3:
	var away: Vector3 = _player.global_position.direction_to(global_position)
	away.y = 0.0
	away = away.normalized()
	var best: Vector3 = _navigation.closest(global_position + away * 4.0)
	var best_score: float = INF
	var now: float = _senses.distance_to_player()
	for i: int in 12:
		var direction: Vector3 = away.rotated(Vector3.UP, TAU * float(i) / 12.0)
		var spot: Vector3 = _navigation.closest(_player.global_position + direction * light_circle_distance)
		if spot.distance_to(_player.global_position) < 2.5:
			continue
		var in_beam: bool = _senses.angle_from_view(spot) < light_angle + 15.0 and _senses.player_could_see(spot)
		if in_beam:
			continue
		var points: PackedVector3Array = _navigation.path(global_position, spot)
		if points.size() < 2 or points[points.size() - 1].distance_to(spot) > 0.6:
			continue
		if _nearest_to_player(points) < minf(2.2, now - 0.3):
			continue
		var length: float = EntityNavigation.path_length(points)
		if length < best_score:
			best_score = length
			best = spot
	return best


func _nearest_to_player(points: PackedVector3Array) -> float:
	var nearest: float = INF
	for i: int in range(1, points.size()):
		var near: Vector3 = Geometry3D.get_closest_point_to_segment(_player.global_position, points[i - 1], points[i])
		nearest = minf(nearest, near.distance_to(_player.global_position))
	return nearest


func _catch() -> void:
	_change_state(State.CAUGHT)
	_mover.stop()
	caught.emit()
	if not restart_when_caught:
		return
	_player.set_physics_process(false)
	_player.set_process_unhandled_input(false)
	var tween: Tween = create_tween()
	tween.tween_property(_black, "color:a", 1.0, 0.5)
	tween.tween_interval(1.5)
	tween.tween_callback(get_tree().reload_current_scene)
