class_name RealmCell
extends Node3D
## The cell behind the door at the end of the realm's path. Scene: scenes/levels/realm/realm_cell.tscn
## (origin on the floor in the middle of the doorway it is entered by; the room lies toward -Z).
## From the realm nothing of the room is seen: the door swings open toward the path when the player comes
## up to it (`Approach`) and shows only black (`DoorIn/Void`), like a portal. The moment their eyes pass
## that black the room is there and the realm is not (`entered`). Once they stand inside (`Inside`) and no
## part of the doorway is in their view, it is gone too: the wall is whole (`sealed`), and the only door
## is the locked one ahead (`Room/DoorOut`).

signal entry_opened
## The player's eyes are through the doorway: the room shows and what is outside can be taken away.
signal entered
## The doorway behind the player is a wall now.
signal sealed

@export_group("The door in")
## Seconds the door takes to swing open.
@export_range(0.1, 6.0, 0.05, "suffix:s") var open_seconds: float = 1.2
## How far it swings, out toward the path.
@export_range(30.0, 120.0, 1.0, "suffix:°") var open_angle: float = 92.0
@export_group("The door gone")
## The doorway only goes while every part of it is at least this far from the middle of the player's view.
@export_range(40.0, 120.0, 1.0, "suffix:°") var away_angle: float = 68.0
## How far inside the player must be before the doorway is closed to walking, in metres.
@export_range(0.5, 3.0, 0.05, "suffix:m") var block_depth: float = 1.0
## Kept in `Progress` once the player is in, so a game that starts again in the cell finds it shut in.
@export var sealed_id: StringName = &"realm_cell_sealed"
@export_group("The cell's air")
## The look of the air in the cell (no haze, no glow from below). The player's view takes it on entering.
@export var cell_environment: Environment
## How far the player sees from then on, in metres.
@export_range(10.0, 4000.0, 10.0, "suffix:m") var view_distance: float = 200.0

var is_open: bool = false
var is_entered: bool = false
var is_sealed: bool = false

var _is_inside: bool = false
var _is_blocked: bool = false
var _player: PlayerController

@onready var _room: Node3D = $Room
@onready var _hinge: AnimatableBody3D = $DoorIn/Hinge
@onready var _void: Node3D = $DoorIn/Void
@onready var _marks: Node3D = $DoorIn/Marks
@onready var _plug_mesh: Node3D = $Room/EntryPlug/Mesh
@onready var _plug_shape: CollisionShape3D = $Room/EntryPlug/Collision


func _ready() -> void:
	_room.hide()
	_void.hide()
	_plug_mesh.hide()
	_plug_shape.set_deferred("disabled", true)
	($Approach as Area3D).body_entered.connect(_on_approach)
	($Inside as Area3D).body_entered.connect(_on_inside.bind(true))
	($Inside as Area3D).body_exited.connect(_on_inside.bind(false))
	if Progress.has(sealed_id):
		seal.call_deferred()


func _process(_delta: float) -> void:
	if is_entered or not is_open:
		return
	# Exactly as the eyes pass the black of the doorway, so the change is never seen.
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var eyes: Vector3 = to_local(camera.global_position)
	if eyes.z < _void.position.z and absf(eyes.x) < 0.75 and eyes.y > -0.5 and eyes.y < 2.6:
		enter()


func _physics_process(_delta: float) -> void:
	if not is_entered or is_sealed:
		return
	if not _is_blocked and _player != null and is_instance_valid(_player) and to_local(_player.global_position).z < _plug_shape.get_parent_node_3d().position.z - block_depth:
		_is_blocked = true
		_plug_shape.set_deferred("disabled", false)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if _is_inside and camera != null and not _is_in_view(camera):
		seal()


## Swings the door from the realm open, toward the path. Behind it is only black.
func open_entry() -> void:
	if is_open or is_entered:
		return
	is_open = true
	_void.show()
	var swing: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	swing.tween_property(_hinge, "rotation:y", -deg_to_rad(open_angle), open_seconds)
	entry_opened.emit()


## The room is there and the realm's door is not. The doorway stays, black, until `seal()`.
func enter() -> void:
	if is_entered:
		return
	is_entered = true
	is_open = true
	_room.show()
	_void.show()
	_hinge.hide()
	(_hinge.get_node("Collision") as CollisionShape3D).set_deferred("disabled", true)
	Progress.add(sealed_id)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		camera.far = view_distance
		if cell_environment != null:
			camera.environment = cell_environment
	entered.emit()


## The doorway becomes wall, whatever the player sees.
func seal() -> void:
	if is_sealed:
		return
	enter()
	is_sealed = true
	_is_blocked = true
	_void.hide()
	_plug_mesh.show()
	_plug_shape.set_deferred("disabled", false)
	sealed.emit()


## Whether any part of the doorway is near enough to the middle of the view to be seen.
func _is_in_view(camera: Camera3D) -> bool:
	var forward: Vector3 = -camera.global_basis.z
	var least: float = cos(deg_to_rad(away_angle))
	for mark: Node in _marks.get_children():
		var toward: Vector3 = ((mark as Node3D).global_position - camera.global_position).normalized()
		if forward.dot(toward) > least:
			return true
	return false


func _on_approach(body: Node3D) -> void:
	if body is PlayerController:
		_player = body as PlayerController
		open_entry()


func _on_inside(body: Node3D, is_in: bool) -> void:
	if body is PlayerController:
		_player = body as PlayerController
		_is_inside = is_in
