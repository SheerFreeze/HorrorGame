class_name JournalLine
extends Node
## One thought in the journal: a vague line that appears when a step begins and is crossed
## out when it is done. If the player is still on it after a while, a clearer line is
## written under it. Put these under the journal's `Lines`, in the order they should read.

## It is written once this has happened. Empty: from the start.
@export var begins: StringName = &""
## It is crossed out once this has happened. Empty: never.
@export var ends: StringName = &""
@export_multiline var text: String = ""
## Written under it after `Clearer After`. Empty: none.
@export_multiline var clearer_text: String = ""
## Seconds of play on this step before the clearer line is written.
@export_range(10.0, 3600.0, 5.0, "suffix:s") var clearer_after: float = 240.0


func is_written() -> bool:
	return begins == &"" or Progress.has(begins)


func is_done() -> bool:
	return ends != &"" and Progress.has(ends)
