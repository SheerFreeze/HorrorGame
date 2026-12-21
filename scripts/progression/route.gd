class_name Route
extends Node3D
## Holds the story pieces of a level: locks, keys, notes, triggers and checkpoints.
## Put it in the level once. When the level starts again after the player is caught,
## it brings back the last checkpoint.


## The entity stays completely away until this has happened. Empty: it is there from the start.
@export var entity_needs: StringName = &"body_found_gone"


## Without a checkpoint to come back to, the story starts from nothing.
func _enter_tree() -> void:
	if not Progress.has_checkpoint():
		Progress.clear()
		Inventory.clear()


func _ready() -> void:
	_restore.call_deferred()
	_set_entity.call_deferred()
	Progress.added.connect(func(id: StringName) -> void:
		if id == entity_needs:
			_set_entity())


func _set_entity() -> void:
	var is_there: bool = entity_needs == &"" or Progress.has(entity_needs)
	for node: Node in Progress.level_of(self).find_children("*", "Entity", true, false):
		node.set("can_hunt", is_there)
		node.set("can_haunt", is_there)


func _restore() -> void:
	Progress.restore(Progress.level_of(self))
