class_name LightBulb
extends ItemPickup
## A spare light bulb to pick up. Scene: scenes/props/items/light_bulb.tscn.
## With one in the bag, the use key on a blown light fits it (scripts/props/bulb_fitting.gd).


func _ready() -> void:
	BulbFitting.ensure(self)
