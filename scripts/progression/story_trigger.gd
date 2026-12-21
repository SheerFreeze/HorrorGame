class_name StoryTrigger
extends Area3D
## Something happens once when the player is here. Scene: scenes/progression/story_trigger.tscn.
## Connect `triggered` to whatever should happen, or let it move a door by itself.

signal triggered

@export var id: StringName = &"trigger"
## Only works once this has been done. Empty: always.
@export var needs: StringName = &""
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
	if (needs != &"" and not Progress.has(needs)) or not _player_is_here():
		_stayed = 0.0
		return
	_stayed += delta
	if _stayed >= stay_seconds:
		_trigger()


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
			door.set_locked(false)
		2:
			door.set_locked(false)
			door.open_to(crack_degrees, door_speed)
		3:
			door.shut(door_speed)
		4:
			var was_open: bool = door.is_open
			door.shut(door_speed)
			if was_open:
				await door.swing_ended
			door.set_locked(true)
