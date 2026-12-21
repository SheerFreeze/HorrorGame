extends Node3D
## For listening to the TV. The player starts in front of one. Once `seconds_alone` are over, the
## entity switches it on with a certain scare, as soon as the TV is off and out of sight.

@export var seconds_alone: float = 45.0


func _ready() -> void:
	await get_tree().create_timer(seconds_alone, false).timeout
	var entity: Entity = get_node_or_null("Main/Entity") as Entity
	if entity != null:
		entity.scare_with_tv()
		print("TV test: a scare is ready. Leave the TV off and look away.")
