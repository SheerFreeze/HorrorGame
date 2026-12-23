class_name SlowOne
extends CharacterBody3D
## The slow one: a thing of its own that the entity sends into a room that has changed. It
## walks, slowly, by the ways the entity knows, opens the doors in its way and never gives
## up. No light holds it. It takes many bullets, each of which only stops it for a moment;
## it does not stagger, rush or back off. Reaching the player it kills them.
##
## The entity makes it and tells it to `come()`; by itself in a level it only stands there.
## It never starts the level again by itself: the entity sees to the death. The look is a
## stand-in (`Body`), origin on the floor, front -Z.

## A bullet or a blow hit it. `health_left` 0 or less means that one killed it.
signal was_hit(health_left: float)
signal died
signal caught_player
## One of its footsteps.
signal stepped(place: Vector3)

enum State { STANDING, COMING, DEAD, DONE }

## What it takes to bring it down: a bullet takes 1, a blow what the weapon says.
@export var health: float = 12.0
@export_range(0.1, 10.0, 0.05, "suffix:m/s") var speed: float = 0.6
## Seconds a bullet stops it where it is.
@export_range(0.0, 3.0, 0.05, "suffix:s") var hit_stops_seconds: float = 0.3
## Seconds a blow from a weapon in the hand holds it where it stands. Shorter than the
## time between two swings, and it gets nearer with every swing.
@export_range(0.0, 5.0, 0.05, "suffix:s") var blow_stops_seconds: float = 2.0
@export_range(0.3, 2.0, 0.05, "suffix:m") var catch_distance: float = 0.85
## Metres from one footstep to the next.
@export_range(0.2, 2.0, 0.05, "suffix:m") var step_length: float = 0.55
## Seconds a closed door holds it before it opens it.
@export_range(0.0, 20.0, 0.1, "suffix:s") var door_seconds: float = 3.0

const EYE: Vector3 = Vector3(0.0, 1.5, 0.0)

var state: State = State.STANDING

var _player: PlayerController
var _navigation: EntityNavigation
var _mover: EntityMover
var _stopped: float = 0.0
var _walked: float = 0.0

@onready var _body: Node3D = $Body


## Sets it going: after the player, by the ways the entity knows.
func come(navigation: EntityNavigation, player: PlayerController) -> void:
	_navigation = navigation
	_player = player
	_mover = EntityMover.new()
	_mover.name = "Mover"
	add_child(_mover)
	_mover.setup(self, navigation)
	_mover.door_seconds = door_seconds
	state = State.COMING


func is_coming() -> bool:
	return state == State.COMING


## True while it stands at a closed door, about to open it.
func is_at_door() -> bool:
	return _mover != null and _mover.is_at_door


## The pistol's bullets find it through this.
func take_shot(_point: Vector3, _direction: Vector3) -> void:
	_hurt(1.0, hit_stops_seconds)


## A blow from a weapon held in the hand. `strength` is what it takes off: 1 is a bullet's worth.
func take_blow(_point: Vector3, strength: float = 1.0) -> void:
	_hurt(strength, blow_stops_seconds)


func _hurt(amount: float, stops_seconds: float) -> void:
	if state == State.DEAD or state == State.DONE or amount <= 0.0:
		return
	health -= amount
	_stopped = maxf(_stopped, stops_seconds)
	was_hit.emit(health)
	if health <= 0.0:
		_die()
		return
	var flinch: Tween = create_tween()
	flinch.tween_property(_body, "rotation:x", 0.12, 0.06)
	flinch.tween_property(_body, "rotation:x", 0.0, 0.2)


func _physics_process(delta: float) -> void:
	if state != State.COMING or not is_instance_valid(_player):
		return
	_stopped -= delta
	if _stopped > 0.0:
		return
	var player_at: Vector3 = _player.global_position
	_mover.go_to(_navigation.closest(player_at))
	var before: Vector3 = global_position
	var way: Vector3 = _mover.advance(delta, speed) * Vector3(1, 0, 1)
	if way.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), clampf(delta * 6.0, 0.0, 1.0))
	_walked += before.distance_to(global_position)
	if _walked >= step_length:
		_walked = 0.0
		stepped.emit(global_position)
	var gap: Vector3 = player_at - global_position
	if Vector2(gap.x, gap.z).length() < catch_distance and absf(gap.y) < 1.5 and _sees(player_at + EYE):
		state = State.DONE
		caught_player.emit()


## Nothing solid between its eyes and a point.
func _sees(point: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(global_position + EYE, point, 1)
	query.exclude = [get_rid(), _player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _die() -> void:
	state = State.DEAD
	collision_layer = 0
	collision_mask = 0
	died.emit()
	var fall: Tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(_body, "rotation:x", -PI / 2.0, 0.7)
