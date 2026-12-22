class_name JournalSounds
extends AudioStreamPlayer
## A pencil on paper each time something is written into the journal.
## Scene: scenes/audio/journal_sounds.tscn, inside the Journal; it listens to its signal `written`.
## Its loudness is Volume dB on this node.


func _ready() -> void:
	var journal: Node = get_parent()
	if journal.has_signal(&"written"):
		journal.written.connect(_on_written)


func _on_written(_kind: StringName) -> void:
	play()
