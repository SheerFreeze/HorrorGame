class_name MissingBody
extends Node3D
## What happens after the first kill: the player tries an outside door and a phone, then a
## phone rings upstairs. The body is gone when they come to look, only its blood is left.
## `Pool` lies under the body, `Trail` leads away from it along local -Z.

signal phone_rang
signal found_gone

@export var thing: HallThing
@export var phone: Phone
@export var dead_id: StringName = &"hall_thing_dead"
@export var needs: Array[StringName] = [&"outside_door_tried", &"phone_tried"]
@export var rang_id: StringName = &"phone_rang"
@export var found_id: StringName = &"body_found_gone"
## It only rings while the player is lower than this, so on the main floor.
@export var downstairs_below: float = 2.4
@export_range(0.0, 60.0, 0.5, "suffix:s") var quiet_seconds: float = 5.0
@export_group("Finding it gone")
## How close the player has to be to where it lay, with that place in view.
@export var see_distance: float = 9.0
@export_range(5.0, 90.0, 1.0, "suffix:°") var look_angle: float = 40.0
## Closer than this it counts without looking.
@export var close_distance: float = 2.5
## The trail points here, for example past the end of the hall.
@export var trail_toward: Marker3D

var _quiet: float = 0.0
var _player: PlayerController

@onready var _pool: Node3D = $Pool
@onready var _trail: Node3D = $Trail


func _ready() -> void:
	_pool.visible = Progress.has(dead_id)
	_trail.hide()
	if Progress.has(dead_id):
		_place()
	if Progress.has(rang_id):
		_take_body()
		# It rings until it is answered.
		if not Progress.has(phone.heard_id):
			phone.ring.call_deferred()
	thing.died.connect(func() -> void:
		_place()
		_pool.show())


func _physics_process(delta: float) -> void:
	if Progress.has(found_id):
		set_physics_process(false)
		return
	if not Progress.has(dead_id):
		return
	if _player == null:
		_player = Progress.find_player(Progress.level_of(self))
	if Progress.has(rang_id):
		if _is_seen():
			Progress.add(found_id)
			found_gone.emit()
		return
	var is_time: bool = needs.all(func(step: StringName) -> bool: return Progress.has(step)) \
			and _player.global_position.y < downstairs_below and not _is_a_phone_up()
	_quiet = _quiet + delta if is_time else 0.0
	if _quiet >= quiet_seconds:
		Progress.add(rang_id)
		_take_body()
		phone.ring()
		phone_rang.emit()


func _take_body() -> void:
	thing.queue_free()
	_trail.show()


func _place() -> void:
	global_position = Progress.place_of(dead_id).origin
	var way: Vector3 = trail_toward.global_position - global_position
	rotation.y = atan2(-way.x, -way.z)


func _is_seen() -> bool:
	var camera: Camera3D = _player.get_node("Head/Camera")
	var gap: Vector3 = global_position - camera.global_position
	if absf(global_position.y - _player.global_position.y) > 1.0 or gap.length() > see_distance:
		return false
	return gap.length() < close_distance or gap.angle_to(-camera.global_basis.z) < deg_to_rad(look_angle)


func _is_a_phone_up() -> bool:
	return Progress.level_of(self).find_children("*", "Phone", true, false).any(
			func(other: Node) -> bool: return (other as Phone).is_up)
