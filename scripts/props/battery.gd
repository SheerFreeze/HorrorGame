class_name Battery
extends StaticBody3D
## Flashlight batteries the player picks up with the interact key.
## Scene: scenes/props/items/battery.tscn. They go straight into the flashlight.
## If it is already full, they stay where they are for later.

## How much charge this gives. 1 fills an empty flashlight, 0.5 half fills it.
@export_range(0.05, 1.0, 0.05) var charge_amount: float = 0.5
@export var prompt: String = "Take batteries"
@export var full_message: String = "Flashlight is already full"

## Seconds the full message stays up.
const MESSAGE_TIME: float = 1.5
## At this charge or above the flashlight counts as full.
const FULL_CHARGE: float = 0.99

var _message_left: float = 0.0


func _process(delta: float) -> void:
	_message_left = maxf(_message_left - delta, 0.0)


func get_prompt() -> String:
	return full_message if _message_left > 0.0 else prompt


func interact(user: Node3D) -> void:
	var player: PlayerController = user as PlayerController
	if player == null:
		return
	if player.flashlight.charge >= FULL_CHARGE:
		_message_left = MESSAGE_TIME
		return
	player.flashlight.add_charge(charge_amount)
	queue_free()
