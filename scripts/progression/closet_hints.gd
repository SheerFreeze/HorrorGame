class_name ClosetHints
extends Area3D
## Helps a player who is stuck in the child's closet: when nothing new was done for a while,
## the door shifts against its latch, or the tape player clicks.

@export var tape_player: TapePlayer
@export var door_name: String = "Door_ChildsCloset_to_ChildsRoom"
@export var open_id: StringName = &"closet_latch_lifted"
@export_range(5.0, 300.0, 1.0, "suffix:s") var every_seconds: float = 60.0

var _waited: float = 0.0


func _ready() -> void:
	Progress.added.connect(func(_id: StringName) -> void: _waited = 0.0)


func _physics_process(delta: float) -> void:
	if Progress.has(open_id):
		set_physics_process(false)
		return
	if tape_player.is_playing or not get_overlapping_bodies().any(func(body: Node3D) -> bool: return body is PlayerController):
		return
	_waited += delta
	if _waited < every_seconds:
		return
	_waited = 0.0
	if not Progress.has(tape_player.heard_id):
		tape_player.click()
	else:
		var door: Door = Progress.find_door(Progress.level_of(self), door_name)
		if door != null:
			door.rattle()
