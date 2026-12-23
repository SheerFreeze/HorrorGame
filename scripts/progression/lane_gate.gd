class_name LaneGate
extends Node3D
## A double gate across a lane outside. The player opens it with the use key, and it stays
## open for the rest of the game. Until `needs` has happened it does not open, and he says
## why at the bottom of the screen.
## Scene: scenes/progression/lane_gate.tscn, origin on the ground in the middle, the lane
## along Z. The leaves swing away from whoever opens it.

signal opened
## The player tried it and it stayed shut.
signal refused
signal swing_ended

## Remembered once it is open. Give each gate its own.
@export var id: StringName = &"gate_open"
## What must have happened first. Empty: it opens at once.
@export var needs: StringName = &""
@export var prompt: String = "Open the gate"
## What he says while it does not open yet: a hint at what comes first.
@export var shut_message: String = ""
@export_range(10.0, 120.0, 1.0, "suffix:°") var opens_to: float = 95.0
@export_range(0.2, 10.0, 0.1, "suffix:s") var seconds: float = 2.2

var is_open: bool = false

@onready var _left: Node3D = $Left
@onready var _right: Node3D = $Right


func _ready() -> void:
	if Progress.has(id):
		is_open = true
		_swing(opens_to)


func get_prompt() -> String:
	return "" if is_open else prompt


func interact(user: Node3D) -> void:
	if is_open:
		return
	if needs != &"" and not Progress.has(needs):
		refused.emit()
		if shut_message != "":
			Progress.message_shown.emit(shut_message)
		return
	is_open = true
	Progress.add(id)
	# Away from the player: they stand at +Z or at -Z of it.
	var side: float = 1.0 if user == null or to_local(user.global_position).z > 0.0 else -1.0
	var tween: Tween = create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(_swing, 0.0, opens_to * side, seconds).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_on_swung)
	opened.emit()


## Degrees; above 0 the leaves go toward -Z.
func _swing(degrees: float) -> void:
	_left.rotation_degrees.y = degrees
	_right.rotation_degrees.y = -degrees


func _on_swung() -> void:
	swing_ended.emit()
	# Creatures can walk through now, so where they can walk is worked out again.
	for walker: Node in Progress.level_of(self).find_children("*", "EntityNavigation", true, false):
		var navigation: EntityNavigation = walker as EntityNavigation
		if navigation != null and navigation.is_ready:
			navigation.rebuild()
