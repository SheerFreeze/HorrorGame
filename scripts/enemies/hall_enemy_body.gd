class_name HallEnemyBody
extends Node3D
## The look of the first enemy, the thing whose hand closed the bedroom door: too thin,
## its arms down to its knees, fingers with a joint too many, a jaw that opens too far.
## Scene: scenes/enemies/hall_enemy_body.tscn. Only looks: it hits nothing, makes no sound
## and does not move by itself. Whoever uses it moves its parent.
##
## The origin is on the floor and it faces -Z. It is 1.95 m tall and its head stays above
## 1.65 m in every pose but the fall. Leave its own transform alone: it leans, sways and
## falls by itself, and its feet keep to the floor as its parent moves.
##
## Call walk(), scream(), run() and fall(). lie_down() is the end of the fall at once, for a
## body that is already dead. foot_down() at every footstep sound keeps the feet in time
## with it, and flinch() is for a hit.

enum Act { STAND, WALK, SCREAM, RUN, FALL }

const THIGH: float = 0.49
const SHIN: float = 0.47
const UPPER_ARM: float = 0.44
const FOREARM: float = 0.43
const ANKLE: float = 0.075
const SPINE: float = 0.54
const HEAD_HEIGHT: float = 1.79

@export_group("Steps")
## Metres from one footfall to the next. The same as the footstep sounds.
@export_range(0.2, 3.0, 0.05, "suffix:m") var walk_step: float = 0.95
@export_range(0.2, 4.0, 0.05, "suffix:m") var run_step: float = 1.7
@export_range(0.0, 0.5, 0.01, "suffix:m") var walk_lift: float = 0.1
@export_range(0.0, 0.8, 0.01, "suffix:m") var run_lift: float = 0.34
@export_group("Scream")
## How far the jaw drops.
@export_range(0.0, 90.0, 1.0, "suffix:°") var jaw_open: float = 52.0
## How hard it shakes while it screams.
@export_range(0.0, 1.0, 0.05) var shaking: float = 0.5
@export_group("Changing")
## Seconds to go from one way of moving to the next.
@export_range(0.02, 2.0, 0.01, "suffix:s") var change_seconds: float = 0.18
@export_range(0.2, 3.0, 0.05, "suffix:s") var fall_seconds: float = 0.85
## How far a hit throws its chest back.
@export_range(0.0, 60.0, 1.0, "suffix:°") var flinch_degrees: float = 16.0
@export_group("Look")
## Goes on the hands too, which come from another scene.
@export var skin: Material
@export_group("Testing")
## What it starts with. Pick another in the running game (Scene dock, Remote) to see it.
@export var act: Act = Act.STAND:
	set(value):
		act = value
		_act_time = 0.0
		_fall_from = _pose


## Where everything is, seen from this node. The knees and elbows follow from it.
class Pose:
	var pelvis := Transform3D.IDENTITY
	var chest := Transform3D.IDENTITY
	var head := Transform3D.IDENTITY
	## Left, right.
	var hands: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
	var feet: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
	## Which way the elbows and knees point.
	var elbows: Array[Vector3] = [Vector3.BACK, Vector3.BACK]
	var knees: Array[Vector3] = [Vector3.FORWARD, Vector3.FORWARD]
	var jaw: float = 0.0
	## 0 is open, 1 is a claw.
	var curl: float = 0.3

	func mixed(other: Pose, weight: float) -> Pose:
		var mix := Pose.new()
		mix.pelvis = pelvis.interpolate_with(other.pelvis, weight)
		mix.chest = chest.interpolate_with(other.chest, weight)
		mix.head = head.interpolate_with(other.head, weight)
		for side: int in 2:
			mix.hands[side] = hands[side].interpolate_with(other.hands[side], weight)
			mix.feet[side] = feet[side].interpolate_with(other.feet[side], weight)
			mix.elbows[side] = elbows[side].lerp(other.elbows[side], weight)
			mix.knees[side] = knees[side].lerp(other.knees[side], weight)
		mix.jaw = lerpf(jaw, other.jaw, weight)
		mix.curl = lerpf(curl, other.curl, weight)
		return mix


var _pose := Pose.new()
var _fall_from := Pose.new()
var _act_time: float = 0.0
var _time: float = 0.0
## Steps taken so far, two to a cycle.
var _cycle: float = 0.0
var _cycle_error: float = 0.0
var _last_position: Vector3 = Vector3.INF
## 0 to 1, how much it runs, screams and moves at all.
var _running: float = 0.0
var _screaming: float = 0.0
var _moving: float = 0.0
var _flinch: float = 0.0
var _flinch_side: float = 1.0
var _joints: Array[Array] = [[], []]

@onready var _pelvis: Node3D = $Pelvis
@onready var _waist: Node3D = $Waist
@onready var _chest: Node3D = $Chest
@onready var _neck: Node3D = $Neck
@onready var _head: Node3D = $Head
@onready var _jaw: Node3D = $Head/Jaw
@onready var _arms: Array[Node3D] = [$ArmLeft, $ArmRight]
@onready var _legs: Array[Node3D] = [$LegLeft, $LegRight]


func _ready() -> void:
	for side: int in 2:
		var hand: Node3D = _arms[side].get_node("Hand")
		# Only the look of the hand is used.
		hand.set_physics_process(false)
		hand.top_level = false
		hand.visible = true
		(hand.get_node("Arm") as Node3D).visible = false
		for mesh: Node in hand.find_children("*", "MeshInstance3D"):
			if skin != null and mesh.name != &"Nail":
				(mesh as MeshInstance3D).material_override = skin
		for finger: Node in hand.get_node("Wrist/Fingers").get_children():
			_joints[side].append(finger)
			_joints[side].append_array(finger.find_children("Joint*", "Node3D"))
	if act == Act.FALL:
		lie_down()
	_pose = _wanted()
	_apply()


func stand() -> void:
	act = Act.STAND


func walk() -> void:
	act = Act.WALK


func scream() -> void:
	act = Act.SCREAM


func run() -> void:
	act = Act.RUN


## Its knees give way and it goes down on its face.
func fall() -> void:
	if act != Act.FALL:
		act = Act.FALL


## Already dead: it lies there at once.
func lie_down() -> void:
	act = Act.FALL
	_act_time = 100.0
	_pose = _lying()
	if is_node_ready():
		_apply()


## A footstep is heard now: the nearest footfall comes to it.
func foot_down() -> void:
	_cycle_error = roundf(_cycle * 2.0) * 0.5 - _cycle


func flinch() -> void:
	_flinch = 1.0
	_flinch_side = -_flinch_side


func _process(delta: float) -> void:
	_time += delta
	_act_time += delta
	_count_steps(delta)
	var change: float = delta / maxf(change_seconds, 0.01)
	_running = move_toward(_running, 1.0 if act == Act.RUN else 0.0, change)
	_screaming = move_toward(_screaming, 1.0 if act == Act.SCREAM else 0.0, change)
	_flinch = move_toward(_flinch, 0.0, delta * 4.0)
	_pose = _wanted()
	_apply()


func _count_steps(delta: float) -> void:
	if _last_position == Vector3.INF:
		_last_position = global_position
	var way: Vector3 = global_position - _last_position
	_last_position = global_position
	var walked: float = Vector2(way.x, way.z).length()
	if walked > 2.0:
		# It was put somewhere else.
		walked = 0.0
	_cycle += walked / _cycle_length()
	var correction: float = _cycle_error * (1.0 - exp(-12.0 * delta))
	_cycle += correction
	_cycle_error -= correction
	var speed: float = walked / maxf(delta, 0.001)
	_moving = lerpf(_moving, clampf(speed / 0.6, 0.0, 1.0), 1.0 - exp(-14.0 * delta))


func _cycle_length() -> float:
	return 2.0 * lerpf(walk_step, run_step, _running)


func _wanted() -> Pose:
	if act != Act.FALL:
		return _upright()
	var done: float = clampf(_act_time / fall_seconds, 0.0, 1.0)
	if done >= 1.0:
		return _lying()
	# Down on its knees first, then over, faster and faster.
	if done < 0.4:
		return _above_floor(_fall_from.mixed(_kneeling(), smoothstep(0.0, 0.4, done)))
	var over: float = (done - 0.4) / 0.6
	return _above_floor(_kneeling().mixed(_lying(), over * over))


## Between two poses a hand or foot that turns over would go through the floor.
func _above_floor(pose: Pose) -> Pose:
	for side: int in 2:
		pose.hands[side].origin.y = maxf(pose.hands[side].origin.y, 0.085 + 0.3 * maxf(pose.hands[side].basis.z.y, 0.0))
		pose.feet[side].origin.y = maxf(pose.feet[side].origin.y, 0.07 + 0.17 * maxf(pose.feet[side].basis.z.y, 0.0))
	return pose


## Standing, walking, screaming and running, and everything between them.
func _upright() -> Pose:
	var pose := Pose.new()
	var beat: float = _cycle * TAU
	var breath: float = sin(_time * 1.7) * 0.006
	var shake: Vector3 = Vector3(sin(_time * 71.0), sin(_time * 83.0 + 1.0), sin(_time * 67.0 + 2.0)) * shaking * _screaming
	# Lowest just after a foot comes down.
	var bob: float = -cos(beat * 2.0 - 0.6) * lerpf(0.018, 0.05, _running) * _moving
	var sway: float = sin(beat) * lerpf(0.03, 0.015, _running) * _moving
	var hips := Vector3(sway, lerpf(0.955, 0.9, _running) + bob, lerpf(0.04, 0.1, _running))
	var twist: float = -cos(beat) * lerpf(0.1, 0.3, _running) * _moving
	pose.pelvis = Transform3D(Basis.from_euler(Vector3(lerpf(-0.12, -0.3, _running), -twist * 0.7, sin(beat) * 0.05 * _moving)), hips)

	var lean: float = lerpf(lerpf(-0.3, -0.6, _running), 0.2, _screaming)
	lean += deg_to_rad(flinch_degrees) * _flinch
	var spine: Basis = Basis.from_euler(Vector3(lean, twist + _flinch * _flinch_side * 0.35, -sway * 1.5 + 0.05))
	pose.chest = Transform3D(spine * Basis.from_euler(shake * 0.03), hips + spine * Vector3(0.0, SPINE + breath, 0.0))

	# The head stays level, a little crooked, and pushes forward when it runs.
	var tilt: float = 0.22 + sin(_time * 0.9) * 0.05
	var look := Vector3(lerpf(lerpf(0.06, 0.1, _running), 0.3, _screaming), sin(_time * 0.6) * 0.06, lerpf(tilt, 0.08, _running))
	look += shake * 0.12
	var forward: float = lerpf(lerpf(-0.2, -0.33, _running), -0.02, _screaming)
	pose.head = Transform3D(Basis.from_euler(look), Vector3(sway * 0.5, HEAD_HEIGHT + bob * 0.3, forward) + shake * 0.006)
	pose.jaw = maxf(_screaming, _running * (0.55 + 0.1 * sin(_time * 19.0)))
	pose.curl = lerpf(lerpf(0.35, 0.55, _running), 0.3 + shake.x * 0.1, _screaming)

	for side: int in 2:
		var out: float = -1.0 if side == 0 else 1.0
		pose.feet[side] = _foot(side)
		pose.knees[side] = Vector3(out * 0.12, 0.0, -1.0)
		var shoulder: Vector3 = pose.chest * _shoulder(side)
		var swing: float = cos(beat + PI * float(side)) * _moving
		var hanging: Vector3 = shoulder + Vector3(out * 0.05, -0.8, -0.04 + swing * 0.16)
		var reaching: Vector3 = shoulder + Vector3(out * (0.05 + 0.05 * swing), -0.1 + swing * 0.14, -0.66 + swing * 0.16)
		var spread: Vector3 = shoulder + Vector3(out * 0.44, -0.52, -0.22) + shake * 0.02
		var place: Vector3 = hanging.lerp(reaching, _running).lerp(spread, _screaming)
		# Palms in when they hang, down and out when they reach.
		var down: Basis = _hand_basis(Vector3(0.0, -1.0, -0.12), Vector3(-out, 0.0, 0.15))
		var ahead: Basis = _hand_basis(Vector3(-out * 0.1, 0.12, -1.0), Vector3(0.0, -1.0, -0.35))
		var apart: Basis = _hand_basis(Vector3(out * 0.55, -0.6, -0.55), Vector3(-out * 0.35, -0.3, -1.0))
		var turn: Quaternion = down.get_rotation_quaternion().slerp(ahead.get_rotation_quaternion(), _running)
		pose.hands[side] = Transform3D(Basis(turn.slerp(apart.get_rotation_quaternion(), _screaming)), place)
		pose.elbows[side] = Vector3(out * 0.35, 0.0, 1.0).lerp(Vector3(out * 0.9, -0.6, 0.3), _running).lerp(Vector3(out, 0.2, 0.9), _screaming)
	return pose


## Where a foot is: carried back by the floor, then swung forward through the air.
func _foot(side: int) -> Transform3D:
	var at: float = fposmod(_cycle + 0.5 * float(side), 1.0)
	var on_floor: float = lerpf(0.6, 0.32, _running)
	var length: float = _cycle_length() * on_floor
	var out: float = -1.0 if side == 0 else 1.0
	var place := Vector3(out * lerpf(0.1, 0.07, _running), ANKLE, 0.02)
	var pitch: float = 0.0
	if at < on_floor:
		var done: float = at / on_floor
		place.z += lerpf(-length, length, done) * 0.5 * _moving
		# The heel comes up at the end.
		var heel: float = smoothstep(0.65, 1.0, done) * _moving
		place.y += heel * 0.09
		pitch = -heel * 0.7
	else:
		var done: float = (at - on_floor) / (1.0 - on_floor)
		place.z += lerpf(length, -length, smoothstep(0.0, 1.0, done)) * 0.5 * _moving
		place.y += (sin(done * PI) * lerpf(walk_lift, run_lift, _running) + 0.09 * (1.0 - smoothstep(0.0, 0.5, done))) * _moving
		pitch = lerpf(-0.7 - 0.5 * _running, 0.25, smoothstep(0.0, 0.8, done)) * (1.0 - smoothstep(0.85, 1.0, done)) * _moving
	return Transform3D(Basis.from_euler(Vector3(pitch, -out * 0.12, 0.0)), place)


func _kneeling() -> Pose:
	var pose := Pose.new()
	pose.pelvis = Transform3D(Basis.from_euler(Vector3(-0.1, 0.1, 0.05)), Vector3(0.02, 0.555, 0.12))
	var spine: Basis = Basis.from_euler(Vector3(-0.35, 0.25, 0.12))
	pose.chest = Transform3D(spine, pose.pelvis.origin + spine * Vector3(0.0, 0.5, 0.0))
	pose.head = Transform3D(Basis.from_euler(Vector3(0.35, 0.2, 0.3)), pose.chest * Vector3(0.0, 0.29, -0.02))
	pose.jaw = 0.7
	pose.curl = 0.1
	for side: int in 2:
		var out: float = -1.0 if side == 0 else 1.0
		pose.feet[side] = Transform3D(Basis.from_euler(Vector3(-2.7, 0.0, 0.0)), Vector3(out * 0.13, 0.07, 0.5))
		pose.knees[side] = Vector3(out * 0.2, -0.3, -1.0)
		var shoulder: Vector3 = pose.chest * _shoulder(side)
		pose.hands[side] = Transform3D(_hand_basis(Vector3(out * 0.25, -0.3, -1.0), Vector3(0.0, -1.0, 0.3)), Vector3(shoulder.x + out * 0.16, 0.17, shoulder.z - 0.1))
		pose.elbows[side] = Vector3(out, 0.0, 0.6)
	return pose


## On its face, one arm still stretched out ahead, its head turned aside.
func _lying() -> Pose:
	var pose := Pose.new()
	var flat: Basis = Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0))
	pose.pelvis = Transform3D(flat * Basis.from_euler(Vector3(0.0, 0.28, 0.0)), Vector3(0.0, 0.115, 0.22))
	pose.chest = Transform3D(Basis(Vector3.UP, 0.16) * flat * Basis.from_euler(Vector3(0.04, -0.12, 0.0)), Vector3(-0.05, 0.135, -0.26))
	pose.head = Transform3D(Basis(Vector3.UP, 0.35) * flat * Basis.from_euler(Vector3(0.05, -1.25, 0.0)), Vector3(-0.13, 0.1, -0.555))
	pose.jaw = 0.6
	pose.curl = 0.17
	pose.hands[0] = Transform3D(_hand_basis(Vector3(-0.35, 0.0, -1.0), Vector3.DOWN), Vector3(-0.36, 0.085, -0.98))
	pose.hands[1] = Transform3D(_hand_basis(Vector3(1.0, 0.0, -0.35), Vector3.DOWN), Vector3(0.5, 0.085, 0.05))
	pose.elbows = [Vector3(-1.0, 0.0, 0.2), Vector3(1.0, 0.0, 0.0)]
	pose.feet[0] = Transform3D(Basis(Vector3.UP, 0.2) * Basis.from_euler(Vector3(-2.85, 0.0, 0.0)), Vector3(-0.16, 0.07, 1.04))
	pose.feet[1] = Transform3D(Basis(Vector3.UP, -0.5) * Basis.from_euler(Vector3(-2.85, 0.0, 0.0)), Vector3(0.24, 0.07, 0.86))
	pose.knees = [Vector3(-0.6, -0.05, 0.0), Vector3(1.0, 0.0, -0.2)]
	return pose


## The hand's fingers point along its -Z, its palm looks along -Y.
func _hand_basis(fingers: Vector3, palm: Vector3) -> Basis:
	var back: Vector3 = -fingers.normalized()
	var across: Vector3 = (-palm).cross(back).normalized()
	return Basis(across, back.cross(across), back)


func _shoulder(side: int) -> Vector3:
	return Vector3(-0.175 if side == 0 else 0.175, 0.0, 0.0)


func _apply() -> void:
	_pelvis.transform = _pose.pelvis
	_chest.transform = _pose.chest
	_head.transform = _pose.head
	_jaw.rotation.x = -deg_to_rad(jaw_open) * _pose.jaw
	_lay(_waist, _pose.chest * Vector3(0.0, -0.3, 0.0), _pose.pelvis * Vector3(0.0, 0.03, 0.0), -_pose.chest.basis.z, true)
	_lay(_neck, _pose.head * Vector3(0.0, -0.05, 0.045), _pose.chest * Vector3(0.0, 0.03, 0.01), -_pose.head.basis.z, true)
	for side: int in 2:
		var hip: Vector3 = _pose.pelvis * Vector3(-0.08 if side == 0 else 0.08, -0.03, 0.0)
		_place_limb(_legs[side], hip, _pose.feet[side], _pose.knees[side], THIGH, SHIN, ^"Foot")
		_place_limb(_arms[side], _pose.chest * _shoulder(side), _pose.hands[side], _pose.elbows[side], UPPER_ARM, FOREARM, ^"Hand")
		if side == 0:
			# The same hand, the other way round.
			var hand: Node3D = _arms[0].get_node("Hand")
			hand.transform = hand.transform * Transform3D(Basis.from_scale(Vector3(-1.0, 1.0, 1.0)), Vector3.ZERO)
		for i: int in _joints[side].size():
			(_joints[side][i] as Node3D).rotation.x = -_pose.curl * (0.45 + 0.12 * float(i % 3))


## Two bones of a fixed length from `from` toward the hand or foot. One that is out of
## reach comes along.
func _place_limb(limb: Node3D, from: Vector3, end: Transform3D, bend: Vector3, first: float, second: float, end_name: NodePath) -> void:
	var gap: Vector3 = end.origin - from
	var length: float = clampf(gap.length(), absf(first - second) + 0.02, first + second - 0.004)
	var along: Vector3 = gap.normalized()
	var side: Vector3 = (bend - along * bend.dot(along)).normalized()
	var near: float = (first * first - second * second + length * length) / (2.0 * length)
	var joint: Vector3 = from + along * near + side * sqrt(maxf(first * first - near * near, 0.0))
	var to: Vector3 = from + along * length
	_lay(limb.get_node("Upper") as Node3D, from, joint, side)
	_lay(limb.get_node("Lower") as Node3D, joint, to, side)
	(limb.get_node(end_name) as Node3D).transform = Transform3D(end.basis, to)


## Puts a bone's top at `from`, hanging along its -Y toward `to`, its -Z toward `front`.
## `stretched`: a bone 1 m long made as long as the gap.
func _lay(bone: Node3D, from: Vector3, to: Vector3, front: Vector3, stretched: bool = false) -> void:
	var up: Vector3 = (from - to).normalized()
	var across: Vector3 = up.cross(-front).normalized()
	bone.transform = Transform3D(Basis(across, up * (from.distance_to(to) if stretched else 1.0), across.cross(up)), from)
