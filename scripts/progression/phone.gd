class_name Phone
extends StaticBody3D
## A telephone. Every one of them is dead, except the one that rings. Its sounds are made
## separately and follow these signals.

## The handset was picked up and there is only the dead tone.
signal dead_tone_started
## The handset was lifted.
signal picked_up
signal ring_started
## It stopped in the middle of a ring.
signal ring_stopped
## Something is on the line.
signal growl_started
signal growl_ended
signal put_down

## Counts as done once any phone has been tried.
@export var tried_id: StringName = &"phone_tried"
@export var prompt: String = "Pick up the phone"
@export_range(0.5, 20.0, 0.1, "suffix:s") var dead_tone_seconds: float = 3.5
@export_group("The call")
## Counts as done once the player has listened to it.
@export var heard_id: StringName = &"call_heard"
## Nothing on the line before it starts.
@export_range(0.0, 10.0, 0.1, "suffix:s") var silence_seconds: float = 2.0
@export_range(1.0, 60.0, 0.5, "suffix:s") var growl_seconds: float = 9.0
@export_group("Test text, until the sounds are there")
@export var dead_tone_text: String = ""
@export var growl_text: String = ""
@export var ring_text: String = ""
@export var ring_stopped_text: String = ""

var is_ringing: bool = false
## The next one to pick it up hears what called.
var has_caller: bool = false
var is_up: bool = false

@onready var _handset: Node3D = $Look/Handset


func get_prompt() -> String:
	return "" if is_up else prompt


func interact(_user: Node3D) -> void:
	if is_up:
		return
	is_up = true
	stop_ringing()
	picked_up.emit()
	Progress.add(tried_id)
	var rest: Transform3D = _handset.transform
	create_tween().tween_property(_handset, "transform", rest.translated_local(Vector3(0.0, 0.12, 0.16)), 0.35)
	if has_caller:
		has_caller = false
		await _wait(silence_seconds)
		growl_started.emit()
		_say(growl_text)
		await _wait(growl_seconds)
		growl_ended.emit()
		Progress.add(heard_id)
	dead_tone_started.emit()
	_say(dead_tone_text)
	await _wait(dead_tone_seconds)
	put_down.emit()
	create_tween().tween_property(_handset, "transform", rest, 0.35)
	await _wait(0.4)
	is_up = false


func ring() -> void:
	if is_ringing:
		return
	is_ringing = true
	has_caller = true
	ring_started.emit()
	_say(ring_text)


func stop_ringing() -> void:
	if not is_ringing:
		return
	is_ringing = false
	ring_stopped.emit()
	_say(ring_stopped_text)


func _say(text: String) -> void:
	if text != "":
		Progress.message_shown.emit(text)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout
