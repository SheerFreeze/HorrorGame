extends Node3D
## For listening to the clicks: a wall switch and fan, lamps, and batteries on the floor, without
## the entity. The flashlight starts half empty, so a battery fits. The floor lamp's bulb blows
## every `pop_every` seconds, if it is lit.

@export var pop_every: float = 20.0


func _ready() -> void:
	$Main/Entity.queue_free()
	($Main/Player as PlayerController).flashlight.charge = 0.5
	var lamp: LightFixture = $Room/FloorLamp
	while true:
		await get_tree().create_timer(pop_every, false).timeout
		if lamp.is_lit():
			lamp.pop()
			await get_tree().create_timer(3.0, false).timeout
			lamp.repair()
