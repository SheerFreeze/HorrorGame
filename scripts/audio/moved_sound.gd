class_name MovedSound
extends AudioStreamPlayer3D
## The sound of something being pushed aside. Put it inside a `Movable` (scenes/progression/movable.tscn)
## and give it a Stream: it plays once when its parent is moved. Scene: scenes/audio/moved_sound.tscn.


func _ready() -> void:
	var thing: Node = get_parent()
	if thing.has_signal(&"moved"):
		thing.connect(&"moved", play)
