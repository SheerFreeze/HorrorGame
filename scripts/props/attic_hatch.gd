class_name AtticHatch
extends Node3D
## The hatch in a ceiling with a ladder that folds down (scenes/props/attic_hatch.tscn). Origin on the underside of
## the ceiling in the middle of the hole; the ladder comes down toward +Z. E on the cord pulls it down; after that it
## is walked up like stairs. The ceiling needs a hole of its own under it (2.6 m long, 1 m wide).

signal swing_started(is_opening: bool)
## The ladder's lower half hit the floor.
signal ladder_dropped
signal opened
signal closed
## Someone pulled the cord while it is locked.
signal rattled

const MESSAGE_TIME: float = 1.5

@export var starts_open: bool = false
## Locked until this has been taken or done (a name in Progress). Empty: never locked.
@export var key_id: StringName = &""
@export var locked_message: String = "It won't come down"
## Kept open after dying under this name in Progress. Empty: it is shut again each time the level starts.
@export var open_id: StringName = &"attic_hatch_open"
@export_group("Times")
@export_range(0.1, 5.0, 0.05, "suffix:s") var swing_seconds: float = 1.3
@export_range(0.1, 5.0, 0.05, "suffix:s") var ladder_seconds: float = 0.7
@export_group("Shape")
## Degrees the panel swings down: the slope of the ladder.
@export_range(10.0, 80.0, 0.1, "suffix:°") var open_angle: float = 49.97
## Metres the lower half of the ladder slides out.
@export_range(0.0, 5.0, 0.01, "suffix:m") var ladder_slide: float = 2.4

var is_open: bool = false
var is_moving: bool = false

var _message_left: float = 0.0
var _tween: Tween

@onready var _hinge: Node3D = $Hinge
@onready var _lower: Node3D = $Hinge/Lower
@onready var _cord: Node3D = $Hinge/Cord
@onready var _plug: CollisionShape3D = $Plug/Collision
@onready var _ramp: CollisionShape3D = $Ramp/Collision


func _ready() -> void:
	add_to_group(&"openables")
	if starts_open or (open_id != &"" and Progress.has(open_id)):
		_set_pose(1.0, 1.0)
		is_open = true
	_set_solid()


func _process(delta: float) -> void:
	_message_left = maxf(_message_left - delta, 0.0)


func get_prompt() -> String:
	if _message_left > 0.0:
		return locked_message
	return "" if is_open or is_moving else "Pull"


func interact(_user: Node3D) -> void:
	if is_open or is_moving:
		return
	if is_locked():
		_message_left = MESSAGE_TIME
		rattled.emit()
		return
	open()


func is_locked() -> bool:
	return key_id != &"" and not Progress.has(key_id)


## Pulls it down, whether or not it is locked.
func open() -> void:
	if is_open or is_moving:
		return
	is_moving = true
	swing_started.emit(true)
	_tween = create_tween()
	_tween.tween_method(_swing, 0.0, 1.0, swing_seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_slide, 0.0, 1.0, ladder_seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_finish.bind(true))


## Folds it back up. Nothing stops it: do not call it with someone on the ladder.
func close() -> void:
	if not is_open or is_moving:
		return
	is_moving = true
	is_open = false
	_set_solid()
	swing_started.emit(false)
	_tween = create_tween()
	_tween.tween_method(_slide, 1.0, 0.0, ladder_seconds)
	_tween.tween_method(_swing, 1.0, 0.0, swing_seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(_finish.bind(false))


func _finish(now_open: bool) -> void:
	is_moving = false
	is_open = now_open
	_set_solid()
	if now_open:
		ladder_dropped.emit()
		if open_id != &"":
			Progress.add(open_id)
		opened.emit()
	else:
		closed.emit()


func _swing(amount: float) -> void:
	_hinge.rotation.x = deg_to_rad(open_angle) * amount
	# The cord keeps hanging straight down.
	_cord.rotation.x = -_hinge.rotation.x


func _slide(amount: float) -> void:
	_lower.position.z = ladder_slide * amount


func _set_pose(swing: float, slide: float) -> void:
	_swing(swing)
	_slide(slide)


## Shut, the hole is a floor; open, the ladder can be walked.
func _set_solid() -> void:
	_plug.set_deferred("disabled", is_open or is_moving)
	_ramp.set_deferred("disabled", not is_open)
