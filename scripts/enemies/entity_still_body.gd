class_name EntityStillBody
extends EntityBody
## The placeholder look of the Still One: nearly a person, but the arms and neck are
## too long and the joints bend the wrong way. It never moves by itself: it only has
## poses, a new one each time it is seen again. Its behaviour is in entity_still_one.gd.
## In Limbs: two legs, then two arms.

@export_group("Person shape")
@export var hip_height: float = 0.95
@export var shoulder_height: float = 1.5
@export var neck_length: float = 0.3
@export var arm_length: float = 0.95

## Which pose it stands in, for the checks.
var pose: int = -1

@onready var _spine: Node3D = $Spine
@onready var _neck: Node3D = $Neck


func _process(delta: float) -> void:
	_solid = move_toward(_solid, _wanted_solid, delta / maxf(change_seconds, 0.01))
	_apply_solid()


## Another pose, with its face turned to this point.
func strike_pose(look_at_point: Vector3) -> void:
	var last: int = pose
	while pose == last:
		pose = randi() % 5
	var near: bool = look_at_point.distance_to(global_position) < 3.5
	var lean: float = randf_range(-0.05, 0.12) + (0.15 if near else 0.0)
	var sway: float = randf_range(-0.12, 0.12)
	var hips := Vector3(0.0, hip_height, 0.0)
	var shoulders := Vector3(sway, shoulder_height - absf(sway) * 0.3, -lean)
	var chin: Vector3 = shoulders + Vector3(randf_range(-0.08, 0.08), neck_length, -0.06)
	_torso.position = shoulders
	_torso.rotation = Vector3.ZERO
	_head.position = chin - shoulders
	var gap: Vector3 = look_at_point - _head.global_position
	if gap.length() > 0.2 and absf(gap.normalized().y) < 0.98:
		_head.look_at(look_at_point)
		# Tilted over, like a dog that listens.
		_head.rotate_object_local(Vector3.BACK, randf_range(0.25, 0.8) * (1.0 if randf() < 0.5 else -1.0))
	_lay(_spine, hips, shoulders, 2.6)
	_lay(_neck, shoulders, chin, 0.8)
	var stride: float = randf_range(0.0, 0.32)
	for side: int in 2:
		var out: float = -1.0 if side == 0 else 1.0
		var foot := Vector3(out * randf_range(0.1, 0.2), 0.04, stride * out)
		# One knee may bend backward.
		var knee: Vector3 = hips.lerp(foot, 0.5) + Vector3(out * 0.05, 0.0, randf_range(-0.16, 0.12))
		_lay(_limbs[side].get_node("Upper") as Node3D, hips + Vector3(out * 0.09, 0.0, 0.0), knee, 1.3)
		_lay(_limbs[side].get_node("Lower") as Node3D, knee, foot, 0.95)
		var shoulder: Vector3 = shoulders + Vector3(out * 0.19, -0.04, 0.0)
		var hand: Vector3 = shoulder + _hand_offset(out, near) * arm_length
		var elbow: Vector3 = shoulder.lerp(hand, 0.5) \
				+ Vector3(out * randf_range(0.04, 0.2), randf_range(-0.05, 0.1), randf_range(-0.1, 0.2))
		_lay(_limbs[side + 2].get_node("Upper") as Node3D, shoulder, elbow, 0.85)
		_lay(_limbs[side + 2].get_node("Lower") as Node3D, elbow, hand, 0.65)


## Where the player may see it: head, chest, feet and both sides.
func sight_points() -> PackedVector3Array:
	return global_transform * PackedVector3Array([
		Vector3(0.0, shoulder_height + neck_length, 0.0), Vector3(0.0, 1.2, 0.0), Vector3(0.0, 0.3, 0.0),
		Vector3(-0.32, 1.0, 0.0), Vector3(0.32, 1.0, 0.0)])


func _build() -> void:
	strike_pose(global_transform * Vector3(0.0, 1.6, -5.0))


func _hand_offset(out: float, near: bool) -> Vector3:
	if near and randf() < 0.7:
		return Vector3(out * -0.05, 0.05, -1.0)
	match pose:
		0:
			# Hanging straight down, too far.
			return Vector3(out * 0.06, -1.0, 0.0)
		1:
			# One arm held out, the other down.
			return Vector3(0.1, 0.0, -0.98) if out > 0.0 else Vector3(out * 0.1, -0.98, 0.05)
		2:
			# Hands up beside its face.
			return Vector3(out * 0.1, 0.35, -0.3)
		3:
			# Spread wide.
			return Vector3(out * 0.9, -0.3, 0.0)
	# Twisted behind its back.
	return Vector3(out * -0.15, -0.7, 0.45)


func _lay(part: Node3D, from: Vector3, to: Vector3, thickness: float) -> void:
	_stretch(part, global_transform * from, global_transform * to, thickness)
