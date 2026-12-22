class_name ShownWhen
extends Node3D
## Only there once something has happened, or only until something has. The player never
## sees it appear or go, so use it for things in a room they are not in at that moment.

## Shown once this has happened. Empty: shown from the start.
@export var needs: StringName = &""
## Gone once this has happened. Empty: it stays.
@export var until: StringName = &""


func _ready() -> void:
	_set_shown()
	Progress.added.connect(func(id: StringName) -> void:
		if id == needs or id == until:
			_set_shown())


func _set_shown() -> void:
	visible = (needs == &"" or Progress.has(needs)) and not (until != &"" and Progress.has(until))
