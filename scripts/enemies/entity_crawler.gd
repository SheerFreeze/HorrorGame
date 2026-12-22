class_name EntityCrawler
extends EntityForm
## The Crawler: low, fast and frantic. While it can see the player it lunges now and
## then: it freezes and shakes, then rushes. The freeze is the player's warning.
## Light and lamps stop a lunge, and it never starts one at a closed door.

enum Lunge { NONE, WARNING, RUSH }

@export_group("Lunge")
## Shortest and longest time of chasing between two lunges, in seconds.
@export var lunge_wait_shortest: float = 3.0
@export var lunge_wait_longest: float = 5.0
## Seconds it freezes and shakes first.
@export var lunge_warning_seconds: float = 0.4
@export var lunge_speed: float = 4.2
@export var lunge_seconds: float = 0.8

@export_group("Scratching at doors")
## Shortest and longest time between two scratches, in seconds.
@export var scratch_shortest: float = 0.12
@export var scratch_longest: float = 0.45

@export_group("Look")
## The real model shows. Off: the placeholder shapes, as before there was a model.
@export var use_model: bool = true:
	set(value):
		use_model = value
		if body != null:
			body.shows_model = value

var lunge: Lunge = Lunge.NONE

var _wait_left: float = 0.0
var _lunge_left: float = 0.0
var _scratch_left: float = 0.0


func _ready() -> void:
	if body != null:
		body.shows_model = use_model


func begin(_entity: Entity) -> void:
	body.shows_model = use_model
	_end_lunge()


func stop(_entity: Entity) -> void:
	_end_lunge()
	body.shake = 0.0
	body.stretch = 0.0


func update(delta: float, entity: Entity) -> void:
	_update_lunge(delta, entity)
	_scratch(delta, entity)
	body.shake = 1.0 if lunge == Lunge.WARNING else (0.35 if entity.is_lit else 0.0)
	body.stretch = 1.0 if lunge == Lunge.RUSH else 0.0


func chase_speed_now() -> float:
	match lunge:
		Lunge.WARNING:
			return 0.0
		Lunge.RUSH:
			return lunge_speed
	return chase_speed


func describe() -> String:
	return ["", "about to lunge", "lunging"][lunge]


func _update_lunge(delta: float, entity: Entity) -> void:
	if not entity.can_rush():
		if lunge != Lunge.NONE:
			_end_lunge()
		else:
			# Light and closed doors set it back; it always needs time to work itself up.
			_wait_left = maxf(_wait_left, lunge_wait_shortest)
		return
	match lunge:
		Lunge.NONE:
			if not entity.is_player_in_view():
				return
			_wait_left -= delta
			if _wait_left <= 0.0:
				lunge = Lunge.WARNING
				_lunge_left = lunge_warning_seconds
				entity.about_to_lunge.emit()
		Lunge.WARNING:
			_lunge_left -= delta
			if _lunge_left <= 0.0:
				lunge = Lunge.RUSH
				_lunge_left = lunge_seconds
				entity.lunged.emit()
		Lunge.RUSH:
			_lunge_left -= delta
			if _lunge_left <= 0.0:
				_end_lunge()


func _end_lunge() -> void:
	lunge = Lunge.NONE
	_wait_left = randf_range(lunge_wait_shortest, lunge_wait_longest)


func _scratch(delta: float, entity: Entity) -> void:
	var door: Door = entity.door_in_the_way()
	if door == null:
		_scratch_left = 0.0
		return
	_scratch_left -= delta
	if _scratch_left <= 0.0:
		_scratch_left = randf_range(scratch_shortest, scratch_longest)
		body.scrabble()
		entity.door_scratched.emit(door)
