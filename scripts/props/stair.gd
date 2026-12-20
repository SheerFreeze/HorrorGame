@tool
class_name Stair
extends Node3D
## A straight flight of stairs. The foot is at this node's origin and the flight
## rises toward local -Z; its width runs along local +X.
## Change the numbers in the Inspector, then press "Rebuild steps": the steps and
## the walking ramp are recreated as child nodes and saved with the scene.
## Walking uses the invisible ramp (smoother than climbing box steps with a
## CharacterBody3D); the steps are what you see.

const STEP_MATERIAL: String = "res://resources/materials/graybox_stair.tres"

@export var width: float = 1.1
@export var run_length: float = 2.2
@export var rise: float = 1.65
@export_range(1, 40) var steps: int = 9
## Solid steps fill down to the foot level; otherwise only treads (for flights
## with something underneath them).
@export var solid: bool = true
@export_tool_button("Rebuild steps", "Reload") var rebuild_button: Callable = rebuild


func rebuild(scene_owner: Node = null) -> void:
	var target_owner: Node = scene_owner
	if target_owner == null:
		target_owner = owner if owner != null else self
	for child: Node in get_children():
		remove_child(child)
		child.free()
	var material: Material = load(STEP_MATERIAL) if ResourceLoader.exists(STEP_MATERIAL) else null
	var run: float = run_length / steps
	var step_rise: float = rise / steps
	for i: int in steps:
		var top: float = step_rise * (i + 1)
		var block_height: float = (top + 0.05) if solid else 0.05
		var step := MeshInstance3D.new()
		step.name = "Step%02d" % (i + 1)
		var mesh := BoxMesh.new()
		mesh.size = Vector3(width, block_height, run)
		mesh.material = material
		step.mesh = mesh
		step.position = Vector3(width * 0.5, top - block_height * 0.5, -run * (i + 0.5))
		_add_owned(self, step, target_owner)

	var ramp := StaticBody3D.new()
	ramp.name = "Ramp"
	_add_owned(self, ramp, target_owner)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	var shape := BoxShape3D.new()
	var slope_length: float = sqrt(run_length * run_length + rise * rise)
	shape.size = Vector3(width, 0.2, slope_length)
	collision.shape = shape
	var basis := Basis(Vector3.RIGHT, atan2(rise, run_length))
	var middle := Vector3(width * 0.5, rise * 0.5, -run_length * 0.5)
	collision.transform = Transform3D(basis, middle - basis.y * 0.1)
	_add_owned(ramp, collision, target_owner)


func _add_owned(parent: Node, child: Node, target_owner: Node) -> void:
	parent.add_child(child)
	if target_owner != child:
		child.owner = target_owner
