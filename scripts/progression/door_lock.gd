class_name DoorLock
extends Node
## Locks a door of the house when the level starts, and says what opens it.
## Doors stay as they are in the house scenes; the story's locks are all here.

## The name of the door in the house scenes, for example Door_RearHall_to_CellarStair.
@export var door_name: String = ""
@export var starts_locked: bool = true
@export var locked_message: String = "Locked"
## The item that unlocks it. Empty: no key fits, only the story opens it.
@export var key_id: StringName = &""
## The side where the lock turns without a key.
@export_enum("+Z side:1", "None:0", "-Z side:-1") var free_side: int = 0
## Counts as done once the player has tried the locked door. Several doors can share it.
@export var tried_id: StringName = &""
## A key that sits in the lock on the free side. Only looks.
@export var key_look: PackedScene
@export var key_height: float = 1.0


func _ready() -> void:
	var door: Door = Progress.find_door(Progress.level_of(self), door_name)
	if door == null:
		return
	door.locked_message = locked_message
	door.key_id = key_id
	door.free_side = free_side
	if starts_locked and not Progress.has(_unlocked_id()):
		door.place(0.0, true)
	if tried_id != &"":
		door.rattled.connect(func() -> void: Progress.add(tried_id))
	if key_look != null:
		var key: Node3D = key_look.instantiate()
		door.get_node("Hinge").add_child(key)
		key.position = Vector3(door.width - 0.08, key_height, free_side * door.thickness * 0.5)
		key.rotation.y = 0.0 if free_side > 0 else PI
	door.unlocked.connect(func() -> void: Progress.add(_unlocked_id()))


## An opened lock stays open, also after dying.
func _unlocked_id() -> StringName:
	return StringName("unlocked " + door_name)
