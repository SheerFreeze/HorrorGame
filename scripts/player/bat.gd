class_name Bat
extends Node3D
## The bat in the player's hand. Scene: scenes/player/bat.tscn, under the camera.
## It shows while the Inventory's weapon is the item `bat`. Slow, short and weak on purpose:
## the blow lands only after the wind-up, and afterwards the player cannot swing or sprint
## for a moment. What it meets gets `take_blow(point, strength)` if it has that method,
## where a strength of 1 is one bullet's worth. Something that only knows
## `take_shot(point, direction)` gets one of those for each bullet's worth of blows.

## The wind-up begins.
signal swing_started
## The bat comes round. The blow lands at the end of it.
signal swung
## It met something: `into` is what. `was_target` is true for something that can be hurt.
signal landed(point: Vector3, into: Node, was_target: bool)
## It met nothing.
signal missed
## The player can swing and sprint again.
signal recovered

enum Phase { IDLE, WINDING_UP, RECOVERING }

@export var item_id: StringName = &"bat"
@export_group("Swing")
## From the click until the blow lands.
@export_range(0.1, 4.0, 0.05, "suffix:s") var wind_up_seconds: float = 1.0
## The last part of the wind-up, in which the bat comes round.
@export_range(0.05, 1.0, 0.01, "suffix:s") var strike_seconds: float = 0.14
## After the blow: no swinging and no sprinting.
@export_range(0.0, 4.0, 0.05, "suffix:s") var recover_seconds: float = 1.0
## Measured from the eyes.
@export_range(0.5, 4.0, 0.05, "suffix:m") var reach: float = 1.5
## How far to each side of the middle of the view a blow still meets something.
@export_range(0.0, 60.0, 1.0, "suffix:°") var half_width: float = 16.0
## 1 is one bullet's worth.
@export_range(0.05, 5.0, 0.05) var strength: float = 0.5
@export_group("In the hand")
## How long it takes to bring it up before it can be used.
@export_range(0.05, 3.0, 0.05, "suffix:s") var raise_seconds: float = 0.6
## How it is turned (degrees): held, drawn back, and at the end of the swing.
@export var rest_turn: Vector3 = Vector3(-35.0, 0.0, 12.0)
@export var back_turn: Vector3 = Vector3(25.0, 0.0, -50.0)
@export var end_turn: Vector3 = Vector3(-85.0, 35.0, 60.0)
@export var back_move: Vector3 = Vector3(0.1, 0.12, 0.08)
@export var end_move: Vector3 = Vector3(-0.3, 0.05, -0.1)

var phase: Phase = Phase.IDLE

var _time: float = 0.0
var _raised: float = 0.0
var _rest: Vector3 = Vector3.ZERO
## Blows that did not yet add up to a bullet, for things that only know bullets.
var _saved_up: Dictionary[int, float] = {}

@onready var _camera: Camera3D = get_parent() as Camera3D
@onready var _player: PlayerController = _find_player()


func _ready() -> void:
	_rest = position
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.is_action_pressed("fire"):
		swing()


func _physics_process(delta: float) -> void:
	var held: bool = is_in_hand() and _hands_are_free()
	_raised = move_toward(_raised, 1.0 if held else 0.0, delta / raise_seconds)
	if not held and phase != Phase.IDLE:
		_be_ready()
	match phase:
		Phase.WINDING_UP:
			var before: float = _time
			_time += delta
			var strikes_at: float = wind_up_seconds - strike_seconds
			if before < strikes_at and _time >= strikes_at:
				swung.emit()
			if _time >= wind_up_seconds:
				_time = 0.0
				phase = Phase.RECOVERING
				_player.can_sprint = false
				_land()
		Phase.RECOVERING:
			_time += delta
			if _time >= recover_seconds:
				_be_ready()
				recovered.emit()
	_pose()


func is_in_hand() -> bool:
	return Inventory.weapon != null and Inventory.weapon.id == item_id


## Starts a swing, if the bat is up and the last one is over.
func swing() -> void:
	if phase != Phase.IDLE or _raised < 1.0 or not is_in_hand() or not _hands_are_free():
		return
	phase = Phase.WINDING_UP
	_time = 0.0
	swing_started.emit()


## The story and the death scenes take the pistol away; the bat goes with it.
func _hands_are_free() -> bool:
	return _player.pistol.can_shoot and _player.pistol.process_mode != Node.PROCESS_MODE_DISABLED


func _be_ready() -> void:
	phase = Phase.IDLE
	_time = 0.0
	_player.can_sprint = true


func _land() -> void:
	var solid: Dictionary = {}
	for part: float in [0.0, -0.5, 0.5, -1.0, 1.0]:
		var direction: Vector3 = (-_camera.global_basis.z).rotated(_camera.global_basis.y.normalized(), deg_to_rad(half_width * part))
		var from: Vector3 = _camera.global_position
		# 1 the house, 4 things that can be hurt and walked through.
		var ray := PhysicsRayQueryParameters3D.create(from, from + direction * reach, 0b1001, [_player.get_rid()])
		# Something may already stand right against the player.
		ray.hit_from_inside = true
		var found: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
		if found.is_empty():
			continue
		var target: Node = _target_of(found["collider"] as Node)
		if target != null:
			_strike(target, found["position"], direction)
			landed.emit(found["position"], found["collider"], true)
			return
		if solid.is_empty():
			solid = found
	if solid.is_empty():
		missed.emit()
	else:
		landed.emit(solid["position"], solid["collider"], false)


func _target_of(into: Node) -> Node:
	while into != null and not into.has_method("take_blow") and not into.has_method("take_shot"):
		into = into.get_parent()
	return into


func _strike(target: Node, point: Vector3, direction: Vector3) -> void:
	if target.has_method("take_blow"):
		target.call("take_blow", point, strength)
		return
	var key: int = target.get_instance_id()
	var total: float = _saved_up.get(key, 0.0) + strength
	while total >= 0.999 and is_instance_valid(target):
		total -= 1.0
		target.call("take_shot", point, direction)
	_saved_up[key] = total


func _pose() -> void:
	visible = _raised > 0.0
	if not visible:
		return
	var turn: Vector3 = rest_turn
	var move: Vector3 = Vector3.ZERO
	var strikes_at: float = maxf(wind_up_seconds - strike_seconds, 0.01)
	if phase == Phase.WINDING_UP and _time < strikes_at:
		var back: float = smoothstep(0.0, 0.8, _time / strikes_at)
		turn = rest_turn.lerp(back_turn, back)
		move = back_move * back
	elif phase == Phase.WINDING_UP:
		var round_it: float = clampf((_time - strikes_at) / strike_seconds, 0.0, 1.0)
		turn = back_turn.lerp(end_turn, round_it)
		move = back_move.lerp(end_move, round_it)
	elif phase == Phase.RECOVERING:
		var home: float = smoothstep(0.25, 1.0, _time / maxf(recover_seconds, 0.01))
		turn = end_turn.lerp(rest_turn, home)
		move = end_move * (1.0 - home)
	position = _rest + move + Vector3.DOWN * 0.6 * (1.0 - _raised)
	rotation_degrees = turn


func _find_player() -> PlayerController:
	var node: Node = get_parent()
	while node != null and not node is PlayerController:
		node = node.get_parent()
	return node as PlayerController
