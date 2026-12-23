extends Node3D
## Puts itself, with everything under it, on the first thing of one kind in the level, such as
## the fridge. So what stands in there goes along when that is moved in the editor.

## The class name of that thing.
@export var kind: StringName = &"Fridge"


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	var found: Array[Node] = Progress.level_of(self).find_children("*", String(kind), true, false)
	if not found.is_empty():
		global_transform = (found[0] as Node3D).global_transform
