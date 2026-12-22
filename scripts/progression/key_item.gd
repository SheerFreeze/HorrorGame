class_name KeyItem
extends StaticBody3D
## Something the player takes and keeps, such as a key. Scene: scenes/progression/key_item.tscn.
## A door with the same Key Id opens with it.

signal taken

## The name the rest of the game knows it by, for example cellar_key.
@export var id: StringName = &"key"
@export var prompt: String = "Take the key"
## Shown after taking it. Empty shows nothing.
@export var taken_message: String = ""


func _ready() -> void:
	if Progress.has(id):
		queue_free()


func get_prompt() -> String:
	return prompt


func interact(_user: Node3D) -> void:
	Progress.add(id)
	if taken_message != "":
		Progress.message_shown.emit(taken_message)
	taken.emit()
	queue_free()
