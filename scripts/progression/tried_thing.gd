class_name TriedThing
extends StaticBody3D
## Something the player tries or looks at, and that only answers with a line: a locked car,
## an empty key rack. Scene: scenes/progression/tried_thing.tscn. Resize `Reach` to fit.

signal tried

## Remembered under this name once it was tried with everything it needs. Empty: nothing is kept.
@export var id: StringName = &"tried"
@export var prompt: String = "Try it"
@export var message: String = ""
@export_group("Before")
## Until this has happened it answers with the lines below, and nothing is remembered. Empty: never.
@export var needs: StringName = &""
@export var prompt_before: String = ""
@export var message_before: String = ""


func get_prompt() -> String:
	return prompt if _is_time() else prompt_before


func interact(_user: Node3D) -> void:
	var line: String = message if _is_time() else message_before
	if line != "":
		Progress.message_shown.emit(line)
	if _is_time():
		Progress.add(id)
		tried.emit()


func _is_time() -> bool:
	return needs == &"" or Progress.has(needs)
