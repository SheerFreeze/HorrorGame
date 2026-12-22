class_name OneSideMovable
extends Movable
## Something heavy that can be moved aside only from one side: its front (+Z).
## From the other side it gives `wrong_side_message` and stays. Once moved it is no longer solid.

signal refused

@export var wrong_side_message: String = "It won't move from this side"
## On when moving it opens a way a creature can then walk: the entity works out again where
## it can walk, once this has finished moving.
@export var opens_a_way: bool = false


func get_prompt() -> String:
	return "" if is_moved else prompt


func interact(user: Node3D) -> void:
	if is_moved:
		return
	if not is_on_working_side(user):
		refused.emit()
		if wrong_side_message != "":
			Progress.message_shown.emit(wrong_side_message)
		return
	super(user)
	if opens_a_way:
		get_tree().create_timer(seconds).timeout.connect(_tell_walkers)


func is_on_working_side(user: Node3D) -> bool:
	return user != null and to_local(user.global_position).z > 0.0


## Anything in the level that works out where creatures can walk does so again.
func _tell_walkers() -> void:
	var level: Node = Progress.level_of(self)
	if level == null:
		return
	for walker: Node in level.find_children("*", "EntityNavigation", true, false):
		var navigation := walker as EntityNavigation
		if navigation != null and navigation.is_ready:
			navigation.rebuild()
