class_name Pistol
extends Node3D
## The gun in the player's hand. Scene: scenes/player/pistol.tscn, under the camera.
## It shows while the Inventory's weapon is a pistol; the rounds in it are the Inventory's.
## Whatever is hit gets `take_shot(point, direction)` if it has that method.

signal fired
## The trigger was pulled on an empty gun.
signal emptied
signal reload_started
## One round went into the clip.
signal round_loaded
## The clip is pushed back in.
signal clip_going_in
## The gun is ready again.
signal reloaded
## A bullet went into something. `into` is what it hit.
signal hit(point: Vector3, into: Node)

@export_group("Shooting")
@export var reach: float = 60.0
## Seconds before the next shot.
@export_range(0.05, 2.0, 0.01, "suffix:s") var shot_seconds: float = 0.24
## How far a shot can be off, from the hip and when aiming.
@export_range(0.0, 10.0, 0.1, "suffix:°") var spread_hip: float = 1.8
@export_range(0.0, 10.0, 0.1, "suffix:°") var spread_aimed: float = 0.3
## How far the view kicks up with each shot.
@export_range(0.0, 10.0, 0.1, "suffix:°") var kick: float = 1.6
## How long the muzzle flash stays after it was first drawn.
@export_range(0.01, 0.5, 0.01, "suffix:s") var flash_seconds: float = 0.05
@export_group("Reloading")
## The item in the bag that holds loose rounds.
@export var ammo_id: StringName = &"ammo"
## Seconds to take the clip out, and the same again to put it back.
@export_range(0.1, 6.0, 0.1, "suffix:s") var clip_seconds: float = 0.9
## Seconds to push one round into the clip.
@export_range(0.1, 3.0, 0.05, "suffix:s") var round_seconds: float = 0.6
@export_group("Aiming")
@export var aim_position: Vector3 = Vector3(0.0, -0.075, -0.32)
@export_range(20.0, 90.0, 1.0, "suffix:°") var aim_fov: float = 55.0
@export var aim_speed: float = 10.0
@export_group("Holes")
@export var hole: PackedScene
@export var most_holes: int = 60

var is_reloading: bool = false
var is_aiming: bool = false
## The trigger was pulled while loading: no more rounds go in.
var _stop_loading: bool = false
## Off while the story has the player's hands.
var can_shoot: bool = true

var _wait_left: float = 0.0
var _recoil: float = 0.0
var _rest: Vector3 = Vector3.ZERO
var _raised: float = 0.0
var _fov: float = 70.0
var _holes: Array[Node3D] = []

@onready var _camera: Camera3D = get_parent() as Camera3D
@onready var _player: PlayerController = _find_player()
@onready var _flash: Light3D = $Flash


func _ready() -> void:
	_rest = position
	_fov = _camera.fov
	_flash.hide()
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not is_in_hand() or not can_shoot or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	# It has to be up first: changing from the bat takes a moment.
	if event.is_action_pressed("fire") and _raised >= 1.0:
		shoot()
	elif event.is_action_pressed("reload"):
		reload()


func _process(delta: float) -> void:
	_wait_left = maxf(_wait_left - delta, 0.0)
	_recoil = move_toward(_recoil, 0.0, delta * 5.0)
	var held: bool = is_in_hand()
	is_aiming = held and can_shoot and not is_reloading \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_action_pressed("aim")
	_raised = move_toward(_raised, 1.0 if held else 0.0, delta * 2.5)
	visible = _raised > 0.0
	var ease_in: float = 1.0 - exp(-aim_speed * delta)
	if visible:
		_camera.fov = lerpf(_camera.fov, aim_fov if is_aiming else _fov, ease_in)
	var wanted: Vector3 = aim_position if is_aiming else _rest
	wanted += Vector3.DOWN * (0.3 * (1.0 - _raised) + (0.12 if is_reloading else 0.0)) + Vector3.BACK * 0.05 * _recoil
	position = position.lerp(wanted, ease_in)
	rotation.x = deg_to_rad(9.0) * _recoil - (0.5 if is_reloading else 0.0)


func is_in_hand() -> bool:
	return Inventory.weapon != null and Inventory.weapon.rounds > 0


func shoot() -> void:
	if is_reloading:
		_stop_loading = true
		return
	if _wait_left > 0.0:
		return
	_wait_left = shot_seconds
	if Inventory.rounds <= 0:
		emptied.emit()
		return
	Inventory.rounds -= 1
	_recoil = 1.0
	fired.emit()
	_show_flash()
	var off: float = deg_to_rad(spread_aimed if is_aiming else spread_hip)
	var direction: Vector3 = -_camera.global_basis.z
	direction = direction.rotated(_camera.global_basis.x, randf_range(-off, off))
	direction = direction.rotated(_camera.global_basis.y, randf_range(-off, off)).normalized()
	_send_bullet(_camera.global_position, direction)
	_player.set_view(_player.rotation.y, _camera.global_rotation.x + deg_to_rad(kick))


## Takes the clip out and pushes in loose rounds from the bag, one by one, until it is full,
## the box is empty or the trigger is pulled. The clip then goes back in.
func reload() -> void:
	if is_reloading or Inventory.rounds >= Inventory.weapon.rounds or Inventory.bag.count_of(ammo_id) == 0:
		return
	is_reloading = true
	_stop_loading = false
	reload_started.emit()
	await _pause(clip_seconds)
	while is_in_hand() and not _stop_loading and Inventory.rounds < Inventory.weapon.rounds \
			and Inventory.bag.count_of(ammo_id) > 0:
		await _pause(round_seconds)
		if is_in_hand() and not _stop_loading and Inventory.bag.take(ammo_id):
			Inventory.rounds += 1
			round_loaded.emit()
	clip_going_in.emit()
	await _pause(clip_seconds)
	is_reloading = false
	reloaded.emit()


func _pause(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout


func _send_bullet(from: Vector3, direction: Vector3) -> void:
	# 1 the house, 4 things that can be shot and walked through.
	var ray := PhysicsRayQueryParameters3D.create(from, from + direction * reach, 0b1001, [_player.get_rid()])
	var found: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	if found.is_empty():
		return
	var into: Node = found["collider"] as Node
	var target: Node = into
	while target != null and not target.has_method("take_shot"):
		target = target.get_parent()
	if target != null:
		target.call("take_shot", found["position"], direction)
	else:
		_leave_hole(into as Node3D, found["position"], found["normal"])
	hit.emit(found["position"], into)


## The hole moves along with what it is in. It goes right through a door.
func _leave_hole(into: Node3D, point: Vector3, normal: Vector3) -> void:
	_add_hole(into, point, normal)
	if into.get_parent() is Door:
		_add_hole(into, point - normal * (into.get_parent() as Door).thickness, -normal)


func _add_hole(into: Node3D, point: Vector3, normal: Vector3) -> void:
	var new_hole: Node3D = hole.instantiate()
	into.add_child(new_hole)
	var side: Vector3 = Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT
	new_hole.global_transform = Transform3D(Basis.looking_at(-normal, side), point + normal * 0.002)
	_holes = _holes.filter(func(old: Node3D) -> bool: return is_instance_valid(old))
	_holes.append(new_hole)
	if _holes.size() > most_holes:
		(_holes.pop_front() as Node3D).queue_free()


## The flash stays until it has been drawn once, then for `flash_seconds`: the first shot's
## frame runs long, and a flash that is timed only would be over before anyone saw it.
func _show_flash() -> void:
	_flash.show()
	await RenderingServer.frame_post_draw
	await get_tree().create_timer(flash_seconds, false).timeout
	_flash.hide()


func _find_player() -> PlayerController:
	var node: Node = get_parent()
	while node != null and not node is PlayerController:
		node = node.get_parent()
	return node as PlayerController
