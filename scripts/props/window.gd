@tool
class_name HouseWindow
extends Node3D
## A pane of glass filling a window opening. Scene: scenes/props/window.tscn.
## The origin sits at the bottom middle of the opening; the pane runs along
## local X. Width and height resize it in the editor too. The glass blocks the
## player but lets light and the view through.

@export var width: float = 1.6:
	set(value):
		width = value
		_apply_size()
@export var height: float = 2.0:
	set(value):
		height = value
		_apply_size()


func _ready() -> void:
	_apply_size()


func _apply_size() -> void:
	var collision: CollisionShape3D = get_node_or_null("Glass/Collision")
	var mesh_instance: MeshInstance3D = get_node_or_null("Glass/Mesh")
	if collision == null or mesh_instance == null:
		return
	var pane := Vector3(maxf(width, 0.1), maxf(height, 0.1), 0.03)
	var centre := Vector3(0.0, height * 0.5, 0.0)
	(collision.shape as BoxShape3D).size = pane
	collision.position = centre
	(mesh_instance.mesh as BoxMesh).size = pane
	mesh_instance.position = centre
