class_name LatchPick
extends StaticBody3D
## The crack of the latched closet door. With the coat hanger the player tries to lift the
## latch and fails, until something on the other side pulls the hanger away.
## It lies just in front of the door, so it is used instead of the door. `Hanger` is the
## hanger poking through the crack.

signal scraped(attempt: int)
signal pulled_away

@export var door_name: String = "Door_ChildsCloset_to_ChildsRoom"
@export var hanger_id: StringName = &"hanger"
@export var lost_id: StringName = &"hanger_lost"
## Gone once the door is open.
@export var open_id: StringName = &"closet_latch_lifted"
@export_range(1, 10) var attempts: int = 3
@export_range(0.3, 5.0, 0.1, "suffix:s") var attempt_seconds: float = 1.6
@export var closed_prompt: String = "Latched on the other side"
@export var try_prompt: String = "Try the latch with the hanger"

var _tries: int = 0
var _is_busy: bool = false

@onready var _hanger: Node3D = $Hanger


func _ready() -> void:
	_hanger.hide()
	if Progress.has(open_id):
		queue_free()
		return
	Progress.added.connect(func(id: StringName) -> void:
		if id == open_id:
			queue_free())


func get_prompt() -> String:
	if _is_busy:
		return ""
	return try_prompt if _can_try() else closed_prompt


func interact(_user: Node3D) -> void:
	if _is_busy:
		return
	if not _can_try():
		var door: Door = Progress.find_door(Progress.level_of(self), door_name)
		if door != null:
			door.rattle()
		return
	_try()


func _can_try() -> bool:
	return Progress.has(hanger_id) and not Progress.has(lost_id)


func _try() -> void:
	_is_busy = true
	_tries += 1
	scraped.emit(_tries)
	_hanger.show()
	var rest: Transform3D = _hanger.transform
	var tween: Tween = create_tween()
	for i: int in 4:
		tween.tween_property(_hanger, "position:y", rest.origin.y + (0.05 if i % 2 == 0 else -0.01), attempt_seconds / 4.0)
	await tween.finished
	if _tries >= attempts:
		pulled_away.emit()
		var pull: Tween = create_tween()
		pull.tween_property(_hanger, "position:z", rest.origin.z + 0.7, 0.09)
		await pull.finished
		Progress.add(lost_id)
	_hanger.hide()
	_hanger.transform = rest
	_is_busy = false
