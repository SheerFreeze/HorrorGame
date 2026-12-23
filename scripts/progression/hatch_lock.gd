class_name HatchLock
extends Node
## Locks the attic hatch of the house until a key is in Progress, the way DoorLock does for
## doors: the hatch stays as it is in the house scenes, and the story's lock is here.

@export var hatch_name: String = "AtticHatch"
@export var key_id: StringName = &"attic_hatch_key"
@export var locked_message: String = "It won't come down"
## Counts as done once the player has pulled at the locked hatch.
@export var tried_id: StringName = &"attic_hatch_tried"


func _ready() -> void:
	var hatch: AtticHatch = Progress.level_of(self).find_child(hatch_name, true, false) as AtticHatch
	if hatch == null:
		return
	hatch.key_id = key_id
	hatch.locked_message = locked_message
	if tried_id != &"":
		hatch.rattled.connect(func() -> void: Progress.add(tried_id))
