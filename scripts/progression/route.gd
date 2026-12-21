class_name Route
extends Node3D
## Holds the story pieces of a level: locks, keys, notes, triggers and checkpoints.
## Put it in the level once. When the level starts again after the player is caught,
## it brings back the last checkpoint.


## Without a checkpoint to come back to, the story starts from nothing.
func _enter_tree() -> void:
	if not Progress.has_checkpoint():
		Progress.clear()
		Inventory.clear()


func _ready() -> void:
	_restore.call_deferred()


func _restore() -> void:
	Progress.restore(Progress.level_of(self))
