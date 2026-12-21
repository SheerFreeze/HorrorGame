extends Node3D
## For listening to the wind, the house creaks, the woods and the fox, without the entity.
## Creaks, woods and fox come more often here than in the game. The front door is in front of the player.

## How many times more often than in the game.
@export var more_often: float = 4.0


func _ready() -> void:
	$Main/Entity.queue_free()
	for maker: OccasionalSounds in [$Ambience/HouseCreaks, $Ambience/WoodsCreaks, $Ambience/Animals]:
		maker.shortest_wait /= more_often
		maker.longest_wait /= more_often
		maker._wait_again()
		maker.sounded.connect(func(_place: Vector3) -> void: print("AMBIENCE %s" % maker.name))
