extends Node3D
## The attic by itself, to try the maze and its things without playing up to it: the player starts
## at the top of the hatch's ladder with the pistol, a full clip and a box of rounds.
## Play it with F6 on scenes/test/attic_test.tscn. Nothing here is part of the game.

@export var loose_rounds: int = 24


func _ready() -> void:
	Inventory.clear()
	Inventory.pick_up(load("res://resources/items/pistol.tres") as Item)
	Inventory.pick_up(load("res://resources/items/ammo.tres") as Item, loose_rounds)
