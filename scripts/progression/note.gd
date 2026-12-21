class_name Note
extends StaticBody3D
## Something to read. Scene: scenes/progression/note.tscn. It stays where it is.

signal opened

## The name the rest of the game knows it by. It counts as done once it has been read.
@export var id: StringName = &"note"
@export var prompt: String = "Read"
@export var title: String = ""
@export_multiline var text: String = ""


func get_prompt() -> String:
	return prompt


func interact(_user: Node3D) -> void:
	Progress.add(id)
	opened.emit()
	Progress.note_opened.emit(title, text)
