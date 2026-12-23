class_name Item
extends Resource
## One kind of thing the player can carry. Make a new one in resources/items/ and
## put it on an ItemPickup in the level.

## The name the rest of the game knows it by, for example fuse_pantry.
@export var id: StringName = &""
@export var title: String = ""
@export_multiline var description: String = ""
@export var icon: Texture2D
## How many fit in one slot.
@export_range(1, 99) var stack_size: int = 1
## Goes in the hand instead of a slot.
@export var is_weapon: bool = false
## A gun: how many rounds it holds when full. 0 is not a gun.
@export_range(0, 99) var rounds: int = 0
## Batteries: how much one fills the flashlight. 1 fills it completely, 0 is not a battery.
@export_range(0.0, 1.0, 0.05) var charge: float = 0.0
## A drink: how much sanity it gives back. 0 is not a drink.
@export_range(0.0, 1.0, 0.05) var sanity: float = 0.0
