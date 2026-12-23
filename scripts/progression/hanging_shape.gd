class_name HangingShape
extends StaticBody3D
## Something wrapped and tied up that hangs from a tree by the well's rope. The knot is worked
## loose by holding the use key, it falls, and the rope can be taken. Once the player has gone
## and cannot see the place, it is not there any more: an empty sheet and marks lead away.
## Scene: scenes/progression/hanging_shape.tscn, origin at the foot of the trunk; it hangs
## toward +X, so turn it to where there is room.

## The player began on the knot, or went on with it.
signal knot_worked
## They let go of it before it was loose.
signal knot_left
signal fell
signal hit_ground
signal rope_taken
## It is gone. Nobody saw it go.
signal went

@export var rope_id: StringName = &"well_rope"
## Remembered once it lies on the ground.
@export var down_id: StringName = &"orchard_shape_down"
## Remembered once it is gone.
@export var gone_id: StringName = &"orchard_shape_gone"
## Until this has happened the player will not touch the knot. Empty: at once.
@export var needs: StringName = &"rope_hook_empty"
## How long the knot takes altogether. Letting go keeps what was done.
@export_range(0.5, 30.0, 0.5, "suffix:s") var knot_seconds: float = 6.0
## How far off the player must be before it goes.
@export_range(3.0, 60.0, 0.5, "suffix:m") var goes_beyond: float = 14.0
## How far it turns from side to side as it hangs.
@export_range(0.0, 90.0, 1.0, "suffix:°") var turns: float = 35.0
@export_group("Lines")
@export var knot_prompt: String = "Hold to work the knot loose"
@export var rope_prompt: String = "Take the rope"
@export var before_prompt: String = "Look at the knot"
@export var before_message: String = ""
@export var taken_message: String = ""

const REACH: float = 2.4

var _worked: float = 0.0
var _worker: PlayerController
var _is_falling: bool = false
var _time: float = 0.0
var _hangs_at: float = 0.0

@onready var _reach: CollisionShape3D = $Reach
@onready var _shape: Node3D = $Shape
@onready var _solid: CollisionShape3D = $Shape/Collision
@onready var _hung_rope: Node3D = $HungRope
@onready var _loose_rope: Node3D = $LooseRope
@onready var _left_behind: Node3D = $LeftBehind


func _ready() -> void:
	_hangs_at = _shape.position.y
	_loose_rope.hide()
	_left_behind.hide()
	if Progress.has(gone_id):
		_leave()
	elif Progress.has(down_id):
		_lie()


func get_prompt() -> String:
	if _is_falling or Progress.has(rope_id):
		return ""
	if Progress.has(down_id):
		return rope_prompt
	return knot_prompt if _is_time() else before_prompt


func interact(user: Node3D) -> void:
	if _is_falling or Progress.has(rope_id):
		return
	if Progress.has(down_id):
		Progress.add(rope_id)
		_loose_rope.hide()
		_reach.set_deferred(&"disabled", true)
		if taken_message != "":
			Progress.message_shown.emit(taken_message)
		rope_taken.emit()
	elif _is_time():
		_worker = user as PlayerController
		knot_worked.emit()
	elif before_message != "":
		Progress.message_shown.emit(before_message)


## 0 is tight, 1 is loose.
func loosened() -> float:
	return clampf(_worked / knot_seconds, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	_time += delta
	if Progress.has(gone_id) or _is_falling:
		return
	if Progress.has(down_id):
		if Progress.has(rope_id) and _is_left_alone():
			_leave()
			Progress.add(gone_id)
			went.emit()
		return
	# Slow, and never quite the same way; it shudders while the knot is worked at.
	_shape.rotation.y = deg_to_rad(turns) * (sin(_time * 0.37) * 0.7 + sin(_time * 0.23) * 0.3)
	_shape.rotation.z = 0.0
	if _worker == null:
		return
	if not is_instance_valid(_worker) or not Input.is_action_pressed("interact") or not _is_at_knot(_worker):
		_worker = null
		knot_left.emit()
		return
	_worked += delta
	_shape.rotation.z = deg_to_rad(1.6) * sin(_time * 17.0) * loosened()
	_shape.position.y = _hangs_at - 0.12 * loosened()
	if _worked >= knot_seconds:
		_worker = null
		_fall()


func _is_time() -> bool:
	return needs == &"" or Progress.has(needs)


func _is_at_knot(player: PlayerController) -> bool:
	var camera: Camera3D = player.get_node("Head/Camera")
	var gap: Vector3 = _reach.global_position - camera.global_position
	return gap.length() < REACH and -camera.global_basis.z.dot(gap.normalized()) > 0.8


func _fall() -> void:
	_is_falling = true
	_solid.set_deferred(&"disabled", true)
	_hung_rope.hide()
	fell.emit()
	var drop: Tween = create_tween()
	drop.tween_property(_shape, "position:y", 0.0, 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	drop.tween_callback(hit_ground.emit)
	drop.tween_property(_shape, "rotation:z", -PI / 2.0, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	await drop.finished
	_is_falling = false
	Progress.add(down_id)
	_lie()


func _lie() -> void:
	_solid.set_deferred(&"disabled", true)
	_hung_rope.hide()
	_shape.position.y = 0.2
	_shape.rotation = Vector3(0.0, 0.0, -PI / 2.0)
	_loose_rope.visible = not Progress.has(rope_id)
	_reach.position = _loose_rope.position
	_reach.set_deferred(&"disabled", Progress.has(rope_id))


func _leave() -> void:
	_solid.set_deferred(&"disabled", true)
	_reach.set_deferred(&"disabled", true)
	_shape.hide()
	_hung_rope.hide()
	_loose_rope.hide()
	_left_behind.show()


## Far enough off, and nothing of the place in view.
func _is_left_alone() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_to(_shape.global_position) < goes_beyond:
		return false
	for point: Vector3 in [Vector3(0, 0.2, 0), Vector3(1.0, 0.2, 0), Vector3(2.0, 0.2, 0), Vector3(3.2, 0.2, 0)]:
		if camera.is_position_in_frustum(to_global(point)):
			return false
	return true
