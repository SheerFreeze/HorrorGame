class_name Route
extends Node3D
## Holds the story pieces of a level: locks, keys, notes, triggers and checkpoints.
## Put it in the level once. When the level starts again after the player is caught,
## it brings back the last checkpoint.


## Runs before anything in the level is ready, so taken things know they are taken.
func _enter_tree() -> void:
	Progress.roll_back()


func _ready() -> void:
	_restore.call_deferred()


func _restore() -> void:
	Progress.restore(Progress.level_of(self))
