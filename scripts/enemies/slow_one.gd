class_name SlowOne
extends AtticThing
## The slow one: the thing from the attic (its look, its three shots, each of which stops
## it for a moment), sent by the entity into a room that has changed. It is awake from the
## start, walks the entity's own ways through the house instead of straight at the player,
## opens the doors in its way, and never gives up.
##
## The entity makes it and tells it to `come()`; by itself in a level it only stands there.
## It never starts the level again by itself: the entity sees to the death.

## One of its footsteps.
signal stepped(place: Vector3)

@export_group("Walking")
## Metres from one footstep to the next.
@export_range(0.2, 2.0, 0.05, "suffix:m") var step_length: float = 0.55
## Seconds a closed door holds it before it opens it.
@export_range(0.0, 20.0, 0.1, "suffix:s") var door_seconds: float = 3.0

var _mover: EntityMover
var _navigation: EntityNavigation
var _walked: float = 0.0


## Sets it going: after the player, by the ways the entity knows.
func come(navigation: EntityNavigation, player: PlayerController) -> void:
	_navigation = navigation
	_player = player
	_mover = EntityMover.new()
	_mover.name = "Mover"
	add_child(_mover)
	_mover.setup(self, navigation)
	_mover.door_seconds = door_seconds
	state = State.CHASING
	woke.emit()


func is_coming() -> bool:
	return state == State.CHASING


## True while it stands at a closed door, about to open it.
func is_at_door() -> bool:
	return _mover != null and _mover.is_at_door


func _physics_process(delta: float) -> void:
	if state != State.CHASING or _mover == null or not is_instance_valid(_player):
		return
	_stopped -= delta
	if _stopped > 0.0:
		return
	var player_at: Vector3 = _player.global_position
	_mover.go_to(_navigation.closest(player_at))
	var before: Vector3 = global_position
	var way: Vector3 = _mover.advance(delta, speed)
	_face(way, delta * 8.0)
	_walked += before.distance_to(global_position)
	if _walked >= step_length:
		_walked = 0.0
		stepped.emit(global_position)
	var gap: Vector3 = player_at - global_position
	if _flat(gap).length() < catch_distance and absf(gap.y) < 1.5 and _sees(player_at + EYE):
		_catch()
