class_name RoofSlab
extends Node3D
## A piece of the roof that comes down across the path as the player nears it, and stays there:
## the only way on is to crawl under. Being under it as it lands kills.
## Scene: scenes/levels/realm/roof_slab.tscn (origin on the path where it lands, -Z the way the
## player walks). `Slab` stands where it comes to rest; it starts `Drop Height` above that, unseen.

signal loosened
signal landed
signal hit_player

@export_range(5.0, 200.0, 1.0, "suffix:m") var drop_height: float = 45.0
@export_range(0.2, 5.0, 0.05, "suffix:s") var fall_seconds: float = 1.3
@export var starts_armed: bool = false
## Sets itself down on whatever is under it when the level starts, so the gap to crawl through is right.
@export var settles_on_ground: bool = true

var is_armed: bool = false
var has_fallen: bool = false

var _is_dropping: bool = false

@onready var _slab: Node3D = $Slab
@onready var _hurt: Area3D = $Slab/Hurt
@onready var _rest: Vector3 = _slab.position


func _ready() -> void:
	is_armed = starts_armed
	_slab.position = _rest + Vector3.UP * drop_height
	_slab.hide()
	_set_solid(false)
	($Trigger as Area3D).body_entered.connect(_on_trigger)
	_hurt.body_entered.connect(_on_hurt)
	if settles_on_ground:
		_settle.call_deferred()


func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var from: Vector3 = global_position + Vector3.UP * 3.0
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 8.0))
	if not hit.is_empty():
		global_position.y = (hit["position"] as Vector3).y


func start() -> void:
	is_armed = true
	for body: Node3D in ($Trigger as Area3D).get_overlapping_bodies():
		_on_trigger(body)


func stop() -> void:
	is_armed = false


func _on_trigger(body: Node3D) -> void:
	if not body is PlayerController or not is_armed or has_fallen:
		return
	has_fallen = true
	loosened.emit()
	_slab.show()
	var fall: Tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(_slab, "position", _rest, fall_seconds)
	_is_dropping = true
	await fall.finished
	await get_tree().physics_frame
	await get_tree().physics_frame
	for inside: Node3D in _hurt.get_overlapping_bodies():
		_on_hurt(inside)
	_is_dropping = false
	_set_solid(true)
	landed.emit()


func _on_hurt(body: Node3D) -> void:
	if not body is PlayerController or not _is_dropping:
		return
	var death: Death = body.get_node_or_null("Death") as Death
	if death != null and not death.is_dying:
		hit_player.emit()
		death.kill(null, Death.UNSEEN)


func _set_solid(is_solid: bool) -> void:
	for shape: Node in _slab.find_children("*", "CollisionShape3D", false, false):
		(shape as CollisionShape3D).set_deferred("disabled", not is_solid)
