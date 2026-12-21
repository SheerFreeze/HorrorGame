@tool
class_name SpiralStair
extends Node3D
## A spiral or curved stair turning around this node's origin.
## It starts at start_angle (0 = +X, 90 = +Z) at height 0 and climbs `rise`
## metres over `turns` turns (0.25 = a quarter turn), counter-clockwise seen from
## above unless `clockwise` is on. Tight spirals have a centre post; wide curved
## stairs that sweep around an open hall do not.
## Change the numbers in the Inspector, then press "Rebuild steps": the steps,
## the post and the walking surface are recreated as child nodes and saved with
## the scene. Walking uses one gently sloped collision plate per step.

const STEP_MATERIAL: String = "res://resources/materials/graybox_stair.tres"

@export var inner_radius: float = 0.15
@export var outer_radius: float = 1.35
@export var rise: float = 3.7
@export var turns: float = 1.0
@export_range(4, 64) var steps: int = 20
@export var start_angle: float = 90.0
## Turn clockwise seen from above instead of counter-clockwise.
@export var clockwise: bool = false
## The centre post; off for wide curved stairs that sweep around an open hall.
@export var has_post: bool = true
@export_tool_button("Rebuild steps", "Reload") var rebuild_button: Callable = rebuild


func rebuild(scene_owner: Node = null) -> void:
	var target_owner: Node = scene_owner
	if target_owner == null:
		target_owner = owner if owner != null else self
	for child: Node in get_children():
		remove_child(child)
		child.free()
	var material: Material = load(STEP_MATERIAL) if ResourceLoader.exists(STEP_MATERIAL) else null
	var sweep: float = deg_to_rad(360.0 * turns)
	var step_angle: float = sweep / steps
	var step_rise: float = rise / steps
	var radial: float = outer_radius - inner_radius
	var middle_radius: float = (inner_radius + outer_radius) * 0.5
	var walk_radius: float = inner_radius + radial * 0.6
	var slope: float = atan2(step_rise, walk_radius * step_angle)
	var direction: float = -1.0 if clockwise else 1.0

	if has_post:
		_build_post(material, target_owner)

	var walk := StaticBody3D.new()
	walk.name = "WalkingSurface"
	_add_owned(self, walk, target_owner)

	for i: int in steps:
		var angle: float = deg_to_rad(start_angle) + direction * step_angle * (i + 0.5)
		var turn := Basis(Vector3.UP, -angle)
		var top: float = step_rise * (i + 1)

		var step := MeshInstance3D.new()
		step.name = "Step%02d" % (i + 1)
		var mesh := BoxMesh.new()
		mesh.size = Vector3(radial, 0.06, outer_radius * step_angle * 1.05)
		mesh.material = material
		step.mesh = mesh
		step.transform = Transform3D(turn, Vector3(cos(angle) * middle_radius, top - 0.03, sin(angle) * middle_radius))
		_add_owned(self, step, target_owner)

		# Local X points out from the centre, local Z along increasing angle;
		# tilt so the way of travel climbs.
		var plate_basis: Basis = turn * Basis(Vector3.RIGHT, -direction * slope)
		var collision := CollisionShape3D.new()
		collision.name = "Plate%02d" % (i + 1)
		var shape := BoxShape3D.new()
		shape.size = Vector3(radial, 0.12, outer_radius * step_angle * 1.25)
		collision.shape = shape
		var centre := Vector3(cos(angle) * middle_radius, step_rise * (i + 0.5), sin(angle) * middle_radius)
		collision.transform = Transform3D(plate_basis, centre - plate_basis.y * 0.06)
		_add_owned(walk, collision, target_owner)


func _build_post(material: Material, target_owner: Node) -> void:
	var post := MeshInstance3D.new()
	post.name = "Post"
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = inner_radius
	post_mesh.bottom_radius = inner_radius
	post_mesh.height = rise + 1.0
	post_mesh.material = material
	post.mesh = post_mesh
	post.position = Vector3(0.0, (rise + 1.0) * 0.5, 0.0)
	_add_owned(self, post, target_owner)

	var post_body := StaticBody3D.new()
	post_body.name = "PostCollision"
	_add_owned(self, post_body, target_owner)
	var post_collision := CollisionShape3D.new()
	post_collision.name = "Collision"
	var post_shape := CylinderShape3D.new()
	post_shape.radius = inner_radius
	post_shape.height = rise + 1.0
	post_collision.shape = post_shape
	post_collision.position = Vector3(0.0, (rise + 1.0) * 0.5, 0.0)
	_add_owned(post_body, post_collision, target_owner)


func _add_owned(parent: Node, child: Node, target_owner: Node) -> void:
	parent.add_child(child)
	if target_owner != child:
		child.owner = target_owner
