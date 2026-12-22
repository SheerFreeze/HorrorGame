class_name ShownWhen
extends Node3D
## Only there once something has happened. The player never sees it appear, so use it for
## things in a room they are not in yet.

@export var needs: StringName = &""


func _ready() -> void:
	visible = Progress.has(needs)
	Progress.added.connect(func(id: StringName) -> void:
		if id == needs:
			show())
