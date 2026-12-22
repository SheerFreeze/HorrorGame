class_name NotePiece
extends StaticBody3D
## A torn piece of the note with the key box number. Scene: scenes/progression/note_piece.tscn.
## Taking it lays it on the table with the others (scenes/progression/torn_note.tscn).

signal taken

## Must be one of the table's Piece Ids.
@export var id: StringName = &"note_piece_1"
@export var prompt: String = "Take the piece of paper"


func _ready() -> void:
	if Progress.has(id):
		queue_free()


func get_prompt() -> String:
	return prompt


func interact(_user: Node3D) -> void:
	Progress.add(id)
	taken.emit()
	var table: TornNoteScreen = get_tree().get_first_node_in_group(&"torn_note")
	if table != null:
		table.open()
	queue_free()
