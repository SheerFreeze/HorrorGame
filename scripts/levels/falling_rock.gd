class_name FallingRock
extends Node3D
## A rock hanging over the path that breaks off when the player comes near: it trembles, then drops.
## Being under it kills. Scene: scenes/levels/realm/falling_rock.tscn (origin on the path under the
## rock, -Z the way the player walks). `Trigger` is where the player sets it off: move it. It only
## works after `start()`.

signal loosened
signal fell
signal hit_player

## How long the rock is, from its point up to the roof.
@export_range(2.0, 120.0, 0.5, "suffix:m") var length: float = 30.0
## How far above the path its point hangs.
@export_range(1.0, 30.0, 0.1, "suffix:m") var point_height: float = 4.5
## Seconds it trembles before it drops.
@export_range(0.0, 5.0, 0.05, "suffix:s") var warning_seconds: float = 0.9
@export_range(1.0, 80.0, 0.5, "suffix:m/s²") var gravity: float = 22.0
## Works at once, without `start()`.
@export var starts_armed: bool = false

var is_armed: bool = false
var is_falling: bool = false

var _speed: float = 0.0
var _fallen: float = 0.0

@onready var _rock: Node3D = $Rock
@onready var _mesh: MeshInstance3D = $Rock/Mesh
@onready var _hurt: Area3D = $Rock/Hurt


func _ready() -> void:
	is_armed = starts_armed
	_rock.position.y = point_height
	_mesh.scale = Vector3(length * 0.07, length, length * 0.07)
	_mesh.position.y = length / 2.0
	($Trigger as Area3D).body_entered.connect(_on_trigger)
	_hurt.body_entered.connect(_on_hurt)
	set_process(false)


func start() -> void:
	is_armed = true
	for body: Node3D in ($Trigger as Area3D).get_overlapping_bodies():
		_on_trigger(body)


func stop() -> void:
	is_armed = false


func _on_trigger(body: Node3D) -> void:
	if not body is PlayerController or not is_armed or is_falling:
		return
	is_falling = true
	loosened.emit()
	var home: Vector3 = _rock.position
	var tremble: Tween = create_tween()
	for step: int in maxi(int(warning_seconds / 0.05), 1):
		tremble.tween_property(_rock, "position", home + Vector3(randf_range(-0.06, 0.06), randf_range(-0.05, 0.0), randf_range(-0.06, 0.06)), 0.05)
	await tremble.finished
	fell.emit()
	set_process(true)
	for inside: Node3D in _hurt.get_overlapping_bodies():
		_on_hurt(inside)


func _process(delta: float) -> void:
	_speed += gravity * delta
	_fallen += _speed * delta
	_rock.position.y -= _speed * delta
	if _fallen > length + 600.0:
		queue_free()


func _on_hurt(body: Node3D) -> void:
	if not body is PlayerController or not is_processing():
		return
	var death: Death = body.get_node_or_null("Death") as Death
	if death != null and not death.is_dying:
		hit_player.emit()
		death.kill(null, Death.UNSEEN)
