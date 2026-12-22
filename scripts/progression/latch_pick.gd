class_name LatchPick
extends StaticBody3D
## The crack of the latched closet door. With the coat hanger the player tries to lift the
## latch by hand (`Game`, scenes/progression/latch_game.tscn) and fails, until something on
## the other side pulls the hanger away.
## It lies just in front of the door, so it is used instead of the door. `Hanger` is the
## hanger poking through the crack.

## A lift went well and the latch dropped back anyway.
signal scraped(attempt: int)
signal pulled_away

@export var door_name: String = "Door_ChildsCloset_to_ChildsRoom"
@export var hanger_id: StringName = &"hanger"
@export var lost_id: StringName = &"hanger_lost"
## Gone once the door is open.
@export var open_id: StringName = &"closet_latch_lifted"
## Good lifts before the hanger is pulled away.
@export_range(1, 10) var attempts: int = 3
@export var closed_prompt: String = "Latched on the other side"
@export var try_prompt: String = "Try the latch with the hanger"

@onready var _hanger: Node3D = $Hanger
@onready var _game: LatchGameScreen = $Game


func _ready() -> void:
	_hanger.hide()
	_game.tries_needed = attempts
	_game.good_try.connect(func(count: int) -> void: scraped.emit(count))
	_game.pulled_away.connect(_on_pulled_away)
	_game.closed.connect(_hanger.hide)
	if Progress.has(open_id):
		queue_free()
		return
	Progress.added.connect(func(id: StringName) -> void:
		if id == open_id:
			queue_free())


func get_prompt() -> String:
	if _game.visible:
		return ""
	return try_prompt if _can_try() else closed_prompt


func interact(_user: Node3D) -> void:
	if _game.visible:
		return
	if not _can_try():
		var door: Door = Progress.find_door(Progress.level_of(self), door_name)
		if door != null:
			door.rattle()
		return
	_hanger.show()
	_game.open()


func _can_try() -> bool:
	return Progress.has(hanger_id) and not Progress.has(lost_id)


func _on_pulled_away() -> void:
	pulled_away.emit()
	Progress.add(lost_id)
	var rest: Vector3 = _hanger.position
	var pull: Tween = create_tween()
	pull.tween_property(_hanger, "position:z", rest.z + 0.7, 0.09)
	await pull.finished
	_hanger.hide()
	_hanger.position = rest
