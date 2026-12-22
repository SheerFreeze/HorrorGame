class_name OneSideMovable
extends Movable
## Something heavy that can be moved aside only from one side: its front (+Z).
## From the other side it gives `wrong_side_message` and stays. Once moved it is no longer solid.

signal refused

@export var wrong_side_message: String = "It won't move from this side"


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


func is_on_working_side(user: Node3D) -> bool:
	return user != null and to_local(user.global_position).z > 0.0
