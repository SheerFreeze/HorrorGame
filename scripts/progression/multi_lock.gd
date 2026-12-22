class_name MultiLock
extends StaticBody3D
## Several locks on one door, each with its own key, opened in any order.
## Scene: scenes/progression/multi_lock.tscn. It lies just in front of the door, so it is
## used instead of the door until the last lock is off. One child of `Locks` per key, in
## the order of `Key Ids`; a lock that is off is hidden.

## A lock came off. `left` is how many are still on.
signal lock_opened(left: int)
signal all_opened

@export var door_name: String = ""
## One key per lock.
@export var key_ids: Array[StringName] = []
## Remembered once the player has looked at the locks.
@export var seen_id: StringName = &"locks_seen"
@export var unlock_prompt: String = "Unlock"
## %d is how many locks are still on.
@export var locked_prompt: String = "%d locks"
@export var locked_message: String = ""

@onready var _locks: Node3D = $Locks


func _ready() -> void:
	if _left() == 0:
		queue_free()
		return
	for i: int in key_ids.size():
		_lock_look(i).visible = not Progress.has(_open_id(i))


func get_prompt() -> String:
	return unlock_prompt if not _usable().is_empty() else locked_prompt % _left()


func interact(_user: Node3D) -> void:
	Progress.add(seen_id)
	var usable: Array[int] = _usable()
	if usable.is_empty():
		var door: Door = Progress.find_door(Progress.level_of(self), door_name)
		if door != null:
			door.rattle()
		if locked_message != "":
			Progress.message_shown.emit(locked_message)
		return
	# One lock a time, so each key is felt.
	var lock: int = usable[0]
	Progress.add(_open_id(lock))
	_lock_look(lock).hide()
	lock_opened.emit(_left())
	if _left() > 0:
		return
	var last_door: Door = Progress.find_door(Progress.level_of(self), door_name)
	if last_door != null:
		last_door.unlock_door()
	all_opened.emit()
	queue_free()


## The locks that are still on and whose key the player has.
func _usable() -> Array[int]:
	var found: Array[int] = []
	for i: int in key_ids.size():
		if not Progress.has(_open_id(i)) and Progress.has(key_ids[i]):
			found.append(i)
	return found


func _left() -> int:
	var count: int = 0
	for i: int in key_ids.size():
		if not Progress.has(_open_id(i)):
			count += 1
	return count


func _lock_look(lock: int) -> Node3D:
	return _locks.get_child(lock) as Node3D


func _open_id(lock: int) -> StringName:
	return StringName("%s lock %d open" % [door_name, lock])
