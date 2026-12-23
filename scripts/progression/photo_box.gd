class_name PhotoBox
extends StaticBody3D
## A box of photos: E holds them up (scenes/progression/photos_screen.tscn), and from then
## on the journal keeps them. Scene: scenes/progression/photo_box.tscn (origin at the bottom).

signal looked_through

@export var id: StringName = &"house_photos"
@export var prompt: String = "Look through the photos"
## How they are named in the journal.
@export var journal_title: String = "Photos of the house"


func get_prompt() -> String:
	return prompt


func interact(_user: Node3D) -> void:
	Journal.keep_thing(id, journal_title, &"house_photos")
	Progress.add(id)
	looked_through.emit()
	var screen: Node = get_tree().get_first_node_in_group(&"house_photos")
	if screen != null:
		screen.call(&"open")
