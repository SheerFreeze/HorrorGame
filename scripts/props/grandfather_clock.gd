@tool
class_name GrandfatherClock
extends StaticBody3D
## A clock with a swinging pendulum. It keeps time, strikes the hours, and stops
## dead while the entity is near. Scene: scenes/props/furniture/living/grandfather_clock.tscn.
## For story moments: stop_dead(), start_again(), chime() and set_time().

## Once a second while it runs. Every other one is a tock.
signal ticked(is_tock: bool)
## One stroke of the bell. `strokes_left` is 0 on the last one.
signal struck(strokes_left: int)
signal stopped
signal started

## A pendulum this long takes one second each way.
const BEAT: float = 1.0
const HALF_DAY: float = 43200.0
## Seconds between looks at where the entity is.
const LOOK_EVERY: float = 0.25
## The entity counts as near from just below the clock's floor up to the ceiling above it.
const FLOOR_BELOW: float = -1.0
const CEILING_ABOVE: float = 4.6

@export_group("Time")
## What the hands show when the level starts.
@export_range(1, 12) var start_hour: int = 11:
	set(value):
		start_hour = value
		_show_start_time()
@export_range(0, 59) var start_minute: int = 52:
	set(value):
		start_minute = value
		_show_start_time()
## 1 is real time. 10 passes an hour in six minutes.
@export_range(0.0, 60.0, 0.1) var time_speed: float = 1.0
@export var starts_running: bool = true
## How far the pendulum swings to each side.
@export_range(0.0, 7.0, 0.1, "suffix:°") var swing: float = 5.0

@export_group("Chime")
@export var strikes_hours: bool = true
@export_range(0.5, 5.0, 0.1, "suffix:s") var seconds_between_strokes: float = 2.2
## Chance that it strikes the wrong number: 0 never, 1 always.
@export_range(0.0, 1.0, 0.05) var wrong_chime_chance: float = 0.0

@export_group("Entity")
@export var stops_for_entity: bool = true
@export_range(0.0, 30.0, 0.5, "suffix:m") var stop_distance: float = 8.0
## It stays stopped this long after the entity was last near.
@export_range(0.0, 60.0, 0.5, "suffix:s") var stopped_seconds: float = 7.0

var is_running: bool = false

var _seconds: float = 0.0
var _beat: float = 0.0
var _is_tock: bool = false
var _strokes_left: int = 0
var _next_stroke: float = 0.0
var _stopped_by_story: bool = false
var _uneasy_left: float = 0.0
var _look_left: float = 0.0
var _entities: Array[Entity] = []

@onready var _hour_hand: Node3D = $HourHand
@onready var _minute_hand: Node3D = $MinuteHand
@onready var _pendulum: Node3D = $Pendulum


func _ready() -> void:
	_show_start_time()
	if Engine.is_editor_hint():
		set_process(false)
		return
	is_running = starts_running
	_stopped_by_story = not starts_running
	# Not every node of the level is there yet.
	await get_tree().process_frame
	if not is_inside_tree():
		return
	for node: Node in get_tree().root.find_children("*", "Entity", true, false):
		var entity: Entity = node as Entity
		_entities.append(entity)
		entity.jumped.connect(func(place: Vector3, _in_lamp: bool) -> void: _feel(place))
		entity.seen.connect(_feel)
		entity.shuffled.connect(_feel)


func _process(delta: float) -> void:
	_watch_for_entity(delta)
	_update_strokes(delta)
	if is_running:
		_run(delta)


## Stops the hands and the pendulum where they are, until start_again().
func stop_dead() -> void:
	_stopped_by_story = true
	_stop()


## Runs again, unless the entity is still near.
func start_again() -> void:
	_stopped_by_story = false
	if _uneasy_left <= 0.0:
		_start()


## Strikes the bell now, also when the clock has stopped.
func chime(strokes: int) -> void:
	_strokes_left = maxi(strokes, 0)
	_next_stroke = 0.0


func set_time(hour: int, minute: int) -> void:
	_seconds = fposmod(hour * 3600.0 + minute * 60.0, HALF_DAY)
	_turn_hands()


func get_hour() -> int:
	var hour: int = int(_seconds / 3600.0)
	return 12 if hour == 0 else hour


## The minute the hands show, 0 to 59.
func get_minute() -> int:
	return int(fmod(_seconds, 3600.0) / 60.0)


func _run(delta: float) -> void:
	_beat += delta / BEAT
	if _beat >= 1.0:
		_beat = fmod(_beat, 1.0)
		_is_tock = not _is_tock
		ticked.emit(_is_tock)
	var side: float = -1.0 if _is_tock else 1.0
	_pendulum.rotation.z = deg_to_rad(swing) * sin(_beat * PI) * side
	var hour_before: int = get_hour()
	_seconds = fposmod(_seconds + delta * time_speed, HALF_DAY)
	_turn_hands()
	if strikes_hours and get_hour() != hour_before:
		chime(_strokes_for_hour())


func _strokes_for_hour() -> int:
	var hour: int = get_hour()
	if randf() >= wrong_chime_chance:
		return hour
	# 13 is one of the wrong answers.
	return (hour - 1 + randi_range(1, 12)) % 13 + 1


func _update_strokes(delta: float) -> void:
	if _strokes_left <= 0:
		return
	_next_stroke -= delta
	if _next_stroke <= 0.0:
		_next_stroke = seconds_between_strokes
		_strokes_left -= 1
		struck.emit(_strokes_left)


func _watch_for_entity(delta: float) -> void:
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = LOOK_EVERY
		for entity: Entity in _entities:
			if is_instance_valid(entity) and entity.is_physical:
				_feel(entity.global_position)
	if _uneasy_left > 0.0:
		_uneasy_left -= delta
		if _uneasy_left <= 0.0 and not _stopped_by_story:
			_start()


## The entity is at this place.
func _feel(place: Vector3) -> void:
	# A level that starts again can still send this to the old clock.
	if not is_inside_tree():
		return
	var gap: Vector3 = place - global_position
	if not stops_for_entity or gap.y < FLOOR_BELOW or gap.y > CEILING_ABOVE:
		return
	if Vector2(gap.x, gap.z).length() > stop_distance:
		return
	_uneasy_left = maxf(stopped_seconds, LOOK_EVERY * 2.0)
	_stop()


func _stop() -> void:
	if not is_running:
		return
	is_running = false
	# It can stop in the middle of striking.
	_strokes_left = 0
	stopped.emit()


func _start() -> void:
	if is_running:
		return
	is_running = true
	started.emit()


func _show_start_time() -> void:
	if is_node_ready() or _hour_hand != null:
		set_time(start_hour, start_minute)


func _turn_hands() -> void:
	_hour_hand.rotation.z = -TAU * _seconds / HALF_DAY
	_minute_hand.rotation.z = -TAU * fmod(_seconds, 3600.0) / 3600.0
