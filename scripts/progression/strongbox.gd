class_name Strongbox
extends StaticBody3D
## A box with no keyhole and no handle. It opens by itself, wherever the player is, once
## Open Id has happened (the grandfather clock set to the right time), and then the key in
## it can be taken. Scene: scenes/progression/strongbox.tscn (origin on the floor at the
## middle of its back, front +Z).

## He pulled at it while it was shut.
signal rattled
signal opened
signal key_taken

## It stands open once this is in Progress.
@export var open_id: StringName = &"clock_time_set"
## What the key in it gives.
@export var key_id: StringName = &"cellar_key_house_2"
## Remembered once he has tried it shut. Empty: nothing is kept.
@export var tried_id: StringName = &"strongbox_tried"
@export var prompt: String = "Try the box"
@export var prompt_key: String = "Take the key"
@export var shut_message: String = ""
@export var taken_message: String = ""
@export_range(0.0, 170.0, 1.0, "suffix:°") var open_angle: float = 105.0
@export_range(0.0, 5.0, 0.05, "suffix:s") var open_seconds: float = 0.5

var is_open: bool = false

@onready var _lid: Node3D = $Lid
@onready var _key: Node3D = $Key


func _ready() -> void:
	_key.visible = not Progress.has(key_id)
	if Progress.has(open_id):
		is_open = true
		_lid.rotation_degrees.x = -open_angle
	else:
		Progress.added.connect(_on_progress)


func get_prompt() -> String:
	if not is_open:
		return prompt
	return prompt_key if not Progress.has(key_id) else ""


func interact(_user: Node3D) -> void:
	if not is_open:
		if shut_message != "":
			Progress.message_shown.emit(shut_message)
		if tried_id != &"":
			Progress.add(tried_id)
		rattled.emit()
	elif not Progress.has(key_id):
		_key.hide()
		Progress.add(key_id)
		if taken_message != "":
			Progress.message_shown.emit(taken_message)
		key_taken.emit()


func _on_progress(id: StringName) -> void:
	if id != open_id or is_open:
		return
	is_open = true
	opened.emit()
	create_tween().tween_property(_lid, "rotation_degrees:x", -open_angle, open_seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
