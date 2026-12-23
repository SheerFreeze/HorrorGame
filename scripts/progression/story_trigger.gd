class_name StoryTrigger
extends Area3D
## Something happens once when the player is here, or anywhere once everything it needs is done. Scene: scenes/progression/story_trigger.tscn.
## Connect `triggered` to whatever should happen, or let it move a door by itself.

signal triggered

## Remembered under this name. Empty: it happens again after the player dies.
@export var id: StringName = &"trigger"
## Only works once this has been done. Empty: always.
@export var needs: StringName = &""
@export var also_needs: StringName = &""
## Never happens once this has been done. Empty: nothing stops it.
@export var unless: StringName = &""
## The player does not have to be here.
@export var anywhere: bool = false
## The player has to stay this long first.
@export_range(0.0, 60.0, 0.1, "suffix:s") var stay_seconds: float = 0.0
@export var message: String = ""
@export_group("Door")
## The name of the door in the house scenes. Empty: no door.
@export var door_name: String = ""
@export_enum("Nothing", "Unlock", "Unlock and open a crack", "Shut", "Shut and lock") var door_action: int = 0
@export_range(0.0, 110.0, 1.0, "suffix:°") var crack_degrees: float = 25.0
@export_range(1.0, 200.0, 1.0, "suffix:°/s") var door_speed: float = 20.0

var _stayed: float = 0.0


func _physics_process(delta: float) -> void:
	if Progress.has(id):
		set_physics_process(false)
		return
	if not _is_ready_for_it() or not (anywhere or _player_is_here()):
		_stayed = 0.0
		return
	_stayed += delta
	if _stayed >= stay_seconds:
		_trigger()


func _is_ready_for_it() -> bool:
	if unless != &"" and Progress.has(unless):
		return false
	return [needs, also_needs].all(func(step: StringName) -> bool: return step == &"" or Progress.has(step))


func _player_is_here() -> bool:
	return get_overlapping_bodies().any(func(body: Node3D) -> bool: return body is PlayerController)


func _trigger() -> void:
	set_physics_process(false)
	Progress.add(id)
	if message != "":
		Progress.message_shown.emit(message)
	if door_name != "" and door_action != 0:
		_use_door()
	triggered.emit()


func _use_door() -> void:
	var door: Door = Progress.find_door(Progress.level_of(self), door_name)
	if door == null:
		return
	match door_action:
		1:
			door.unlock_door()
		2:
			door.unlock_door()
			door.open_to(crack_degrees, door_speed)
		3:
			door.shut(door_speed)
		4:
			door.shut(door_speed)
			door.lock_door()
