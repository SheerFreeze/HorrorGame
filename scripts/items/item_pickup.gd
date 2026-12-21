class_name ItemPickup
extends StaticBody3D
## Something in the level the player takes with the use key. It goes into the bag;
## with a full bag it stays where it is.

@export var item: Item
@export_range(1, 99) var count: int = 1
@export var prompt: String = "Take"

const NO_ROOM: String = "No room in your bag"
## Seconds the message stays up.
const MESSAGE_TIME: float = 1.5

var _message_left: float = 0.0


func _process(delta: float) -> void:
	_message_left = maxf(_message_left - delta, 0.0)


func get_prompt() -> String:
	return NO_ROOM if _message_left > 0.0 else prompt


func interact(_user: Node3D) -> void:
	count = Inventory.pick_up(item, count)
	if count > 0:
		_message_left = MESSAGE_TIME
	else:
		queue_free()
