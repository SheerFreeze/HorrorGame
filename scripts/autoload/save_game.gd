extends Node
## Autoload "SaveGame": the one saved game. It is written by itself each time the player
## reaches a checkpoint, and each time something is done after the first one; there is no
## saving by hand and there are no slots. So quitting is like dying: back at the last
## checkpoint with what was carried there, and what was done stays done.
## Continue on the main menu reads it back into Progress. The level then puts everything
## back from the checkpoint, the same way it does after dying.

signal saved

const VERSION: int = 1

## Checks point this somewhere else, so they never touch the player's own save.
var path: String = "user://save.dat"

## Only a game begun from the main menu is saved. A level started by itself (from the
## editor, or by a check) never touches the saved game.
var is_on: bool = false

var _is_waiting: bool = false


func _ready() -> void:
	Progress.checkpoint_reached.connect(func(_id: StringName) -> void: _write_soon())
	Progress.added.connect(func(_id: StringName) -> void: _write_soon())


## Once a frame at most, however many things happen in it.
func _write_soon() -> void:
	if _is_waiting:
		return
	_is_waiting = true
	_write_now.call_deferred()


func _write_now() -> void:
	_is_waiting = false
	if is_on and Progress.has_checkpoint():
		write()


func exists() -> bool:
	return not _read().is_empty()


## Writes what Progress holds now. False when it could not.
func write() -> bool:
	if not Progress.has_method(&"to_data"):
		return false
	var level: Node = get_tree().current_scene
	var data: Dictionary = {
		"version": VERSION,
		"level": "" if level == null else level.scene_file_path,
		"progress": Progress.call(&"to_data"),
	}
	# Written beside the old one first, so a crash halfway never leaves a broken save.
	var file: FileAccess = FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		push_warning("Could not write the saved game: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_var(data)
	file.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if DirAccess.rename_absolute(path + ".new", path) != OK:
		push_warning("Could not put the saved game in place.")
		return false
	saved.emit()
	return true


## Puts the saved game into Progress. Returns the level to load, or "" for the first one.
## False in `found` means there was nothing to load and nothing was changed.
func load_game() -> Dictionary:
	var data: Dictionary = _read()
	if data.is_empty() or not Progress.has_method(&"from_data"):
		return {"found": false, "level": ""}
	Progress.call(&"from_data", data["progress"])
	var level: String = data.get("level", "")
	# Only a scene of this game, never a path from somewhere else.
	if not level.begins_with("res://scenes/") or not ResourceLoader.exists(level, "PackedScene"):
		level = ""
	return {"found": true, "level": level}


func delete() -> void:
	for file: String in [path, path + ".new"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)


## Empty when there is no save, it is from another version, or it cannot be read.
func _read() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	# A file that is not whole would only print errors when read.
	if file == null or file.get_length() < 8 or file.get_32() != file.get_length() - 4:
		return {}
	file.seek(0)
	var data: Variant = file.get_var()
	if not data is Dictionary:
		return {}
	var read: Dictionary = data
	if read.get("version") != VERSION or not read.get("progress") is Dictionary:
		return {}
	var checkpoint: Variant = (read["progress"] as Dictionary).get("checkpoint")
	if not checkpoint is Dictionary or (checkpoint as Dictionary).is_empty():
		return {}
	return read
