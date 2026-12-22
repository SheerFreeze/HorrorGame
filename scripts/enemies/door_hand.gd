class_name DoorHand
extends Node3D
## A pale hand that comes round a doorway, takes hold of the edge of an open door and
## goes away again. Scene: scenes/enemies/door_hand.tscn. It only shows itself: whoever
## uses it swings the door. It touches nobody, changes no sanity and needs no Entity.
##
## Where to put it: under the `Hinge` of a door (scenes/props/door.tscn), so it moves with
## the door, at (width - 0.01, about 1.05, 0). The origin is the middle of the door's free
## edge, where the fingers hold on. Its axes, seen with the door shut:
##   +Z points out of the room, to where the arm comes from. The fingertips lie on the
##      other side of the door, the side the player sees from inside the room.
##   +Y runs along the edge of the door, up.
##   -X points along the door to its hinge. Where the hinge is at +X instead, tick Mirrored.
## So on a door whose local +Z points out of the room it stands unturned; where -Z does,
## turn it 180 degrees round Y and tick Mirrored. The door must open into the room.
## It fits a door 0.045 m thick and needs the door about 12 degrees open: call pull_back()
## before it is nearer shut than that, or vanish() as it slams.
##
## Call reach_in(), then grip(), then pull_back(); each has a signal for when it is done.

## The hand is at the edge of the door, fingers open.
signal reached_in
## The fingers are round the edge.
signal gripped
## It is out of sight again.
signal pulled_back

enum Phase { AWAY, REACHING, REACHED, GRIPPING, HOLDING, LEAVING }

## How far each finger joint is bent round the door, in degrees, from the knuckle on.
const GRIPS: Dictionary[StringName, Array] = {
	&"Index": [-15.0, 80.0, 15.0, 10.0], &"Middle": [0.0, 78.0, 0.0, 5.0],
	&"Ring": [-5.0, 80.0, 5.0, 5.0], &"Little": [-5.0, 50.0, 40.0, 5.0], &"Thumb": [-8.0, 4.0, 10.0],
}
## And while it is open.
const OPEN: Array[float] = [-8.0, 10.0, 14.0, 12.0]
## The wrist when it holds on, from the origin, and how far the hand is turned to the door.
const WRIST := Vector3(0.045, 0.0, 0.105)
const HAND_TURN: float = 15.0
## As the door shuts, the hand turns to lie along the outside of it, round the knuckles,
## or the arm would go through the wall: from this many degrees open on, fully by the last.
const TURNS_FROM: float = 50.0
const TURNED_BY: float = 14.0
const TURNED: float = -55.0
const KNUCKLES: float = 0.085
## A hand still open keeps this much further off the edge.
const OPEN_GAP := Vector3(0.05, 0.0, 0.02)
## The arm comes through the doorway here and from behind the wall there, from the shut
## door's edge.
## Pieces the arm is made of.
const PIECES: int = 32
const DOORWAY := Vector3(-0.16, -0.02, 0.42)
const FAR_END := Vector3(2.4, -0.25, 0.75)
## Where the hand is hidden before and after.
const HIDDEN_AT := Vector3(0.6, -0.04, 0.42)

## Tick it where the door's hinge is on the +X side of the hand.
@export var mirrored: bool = false
## Seconds the fingers take to close, one after the other.
@export var grip_seconds: float = 0.45

var phase: Phase = Phase.AWAY

var _time: float = 0.0
var _seconds: float = 1.0
## 0 is hidden behind the wall, 1 is at the door.
var _reach: float = 0.0
var _reach_from: float = 0.0
## 0 is open, 1 is closed round the door.
var _grip: float = 0.0
var _grip_from: float = 0.0
var _door: Door
## The hand's own place on the shut door, seen from the door.
var _on_door: Transform3D = Transform3D.IDENTITY
var _shut: Transform3D = Transform3D.IDENTITY
var _fingers: Dictionary[StringName, Array] = {}
var _path: PackedVector3Array = []

@onready var _look: Node3D = $Look
@onready var _hand: Node3D = $Look/Hand
@onready var _wrist: Node3D = $Look/Hand/Wrist
@onready var _arm: MultiMeshInstance3D = $Look/Arm


func _ready() -> void:
	# Only the look of the other hand is used.
	_hand.set_physics_process(false)
	_hand.top_level = false
	_hand.visible = true
	(_hand.get_node("Arm") as Node3D).visible = false
	for finger: Node in _wrist.get_node("Fingers").get_children():
		var joints: Array[Node3D] = [finger as Node3D]
		for joint: Node in finger.find_children("Joint*", "Node3D"):
			joints.append(joint as Node3D)
		_fingers[finger.name] = joints
	_arm.multimesh.instance_count = PIECES
	_look.top_level = true
	_find_door()
	_set_away()


## Comes round the doorway to the edge of the door.
func reach_in(seconds: float) -> void:
	if phase != Phase.AWAY:
		return
	_shut = _shut_place()
	_begin(Phase.REACHING, seconds)
	_look.visible = true
	set_process(true)
	_pose()


## Closes its fingers round the edge. Only once it has reached the door.
func grip() -> void:
	if phase == Phase.REACHED:
		_begin(Phase.GRIPPING, grip_seconds)


## Lets go and is drawn back out of sight.
func pull_back(seconds: float) -> void:
	if phase != Phase.AWAY and phase != Phase.LEAVING:
		_begin(Phase.LEAVING, seconds)


## Gone this instant, with no signal.
func vanish() -> void:
	_set_away()


func is_out() -> bool:
	return phase != Phase.AWAY


func _process(delta: float) -> void:
	_time += delta
	var done: float = clampf(_time / _seconds, 0.0, 1.0)
	match phase:
		Phase.REACHING:
			_reach = lerpf(_reach_from, 1.0, smoothstep(0.0, 1.0, done))
		Phase.GRIPPING:
			_grip = done
		Phase.LEAVING:
			# First the fingers open, then it goes, faster and faster.
			_grip = _grip_from * (1.0 - smoothstep(0.0, 0.3, done))
			var gone: float = clampf(inverse_lerp(0.2, 1.0, done), 0.0, 1.0)
			_reach = _reach_from * (1.0 - gone * gone)
	_pose()
	if done < 1.0:
		return
	match phase:
		Phase.REACHING:
			_begin(Phase.REACHED, 1.0)
			reached_in.emit()
		Phase.GRIPPING:
			_begin(Phase.HOLDING, 1.0)
			gripped.emit()
		Phase.LEAVING:
			_set_away()
			pulled_back.emit()


func _begin(new_phase: Phase, seconds: float) -> void:
	phase = new_phase
	_time = 0.0
	_seconds = maxf(seconds, 0.01)
	_reach_from = _reach
	_grip_from = _grip


func _set_away() -> void:
	phase = Phase.AWAY
	_reach = 0.0
	_grip = 0.0
	_look.visible = false
	set_process(false)


func _find_door() -> void:
	var hinge: Node3D = null
	var node: Node = get_parent()
	while node != null and not node is Door:
		if node.get_parent() is Door:
			hinge = node as Node3D
		node = node.get_parent()
	_door = node as Door
	if _door == null:
		return
	var here: Transform3D = global_transform
	_on_door = Transform3D(Basis.IDENTITY, hinge.position) * hinge.global_transform.affine_inverse() * here \
			if hinge != null else _door.global_transform.affine_inverse() * here


## Where it would be if the door were shut: the doorway, which does not swing with the
## door. Without a door it is where it stands when it starts.
func _shut_place() -> Transform3D:
	return _door.global_transform * _on_door if _door != null else global_transform


# All of this is seen from the shut door's edge, with the hinge at -X.

func _pose() -> void:
	var flip := Transform3D(Basis.from_scale(Vector3(-1.0 if mirrored else 1.0, 1.0, 1.0)), Vector3.ZERO)
	_look.global_transform = _shut * flip
	# From the swinging door to the shut one.
	var swung: Transform3D = (_shut * flip).affine_inverse() * global_transform * flip
	var open_gap: Vector3 = OPEN_GAP * (1.0 - smoothstep(0.0, 0.5, _grip))
	var degrees: float = rad_to_deg(acos(clampf(swung.basis.x.x, -1.0, 1.0)))
	var turned: float = lerpf(TURNED, HAND_TURN, smoothstep(TURNED_BY, TURNS_FROM, degrees))
	var straight := Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1))
	var turn: Basis = straight.rotated(Vector3.UP, deg_to_rad(turned))
	var knuckles: Vector3 = WRIST - Vector3.BACK.rotated(Vector3.UP, deg_to_rad(HAND_TURN)) * KNUCKLES
	var at_door: Transform3D = swung * Transform3D(turn, knuckles + turn.z * KNUCKLES + open_gap)
	var from := Transform3D(straight.rotated(Vector3.UP, deg_to_rad(55.0)), HIDDEN_AT)
	var back: Vector3 = at_door.basis.z
	var place: Vector3 = from.origin.bezier_interpolate(Vector3(-0.85, -0.02, 0.5), at_door.origin + back * 0.2 + swung.basis.x * 0.78, at_door.origin, _reach)
	var facing: Quaternion = from.basis.get_rotation_quaternion().slerp(at_door.basis.get_rotation_quaternion(), smoothstep(0.05, 0.5, _reach))
	_hand.transform = Transform3D(Basis(facing), place)
	_pose_fingers(HAND_TURN - turned)
	_pose_arm(place, Basis(facing).z)


## `turned`: how far the hand itself is turned away; the fingers make up for it.
func _pose_fingers(turned: float) -> void:
	var late: float = 0.0
	for finger: StringName in [&"Index", &"Middle", &"Ring", &"Little", &"Thumb"]:
		var closed: float = smoothstep(late, late + 0.5, _grip)
		late += 0.12
		var joints: Array = _fingers[finger]
		for i: int in joints.size():
			var bend: float = lerpf(OPEN[i], GRIPS[finger][i], closed)
			if i == 0 and finger != &"Thumb":
				bend += turned
			(joints[i] as Node3D).rotation.x = -deg_to_rad(bend)


## One long arm that bends like a hose: from the wrist through the doorway, then away
## behind the wall, so nobody in the room can see where it ends.
func _pose_arm(wrist: Vector3, back: Vector3) -> void:
	var through: Vector3 = HIDDEN_AT.lerp(DOORWAY, smoothstep(0.0, 0.5, _reach))
	var length: float = wrist.distance_to(through)
	var points: PackedVector3Array = []
	for i: int in 24:
		points.append(wrist.bezier_interpolate(wrist + back * length * 0.25, through + Vector3(0, 0, -0.35) * minf(length, 1.0), through, i / 24.0))
	for i: int in 25:
		points.append(through.bezier_interpolate(through + Vector3(0, 0, 0.3), FAR_END - Vector3(1.6, 0, 0), FAR_END, i / 24.0))
	# Evenly along it, so the pieces always overlap.
	var total: float = 0.0
	for i: int in range(1, points.size()):
		total += points[i].distance_to(points[i - 1])
	var count: int = PIECES
	var step: float = total / count
	_path = [points[0]]
	var walked: float = 0.0
	for i: int in range(1, points.size()):
		var piece: float = points[i].distance_to(points[i - 1])
		while piece > 0.0 and _path.size() <= count and walked + piece >= step * _path.size() - 0.0001:
			_path.append(points[i - 1].lerp(points[i], clampf((step * _path.size() - walked) / piece, 0.0, 1.0)))
		walked += piece
	for i: int in mini(count, _path.size() - 1):
		var along: Vector3 = (_path[i + 1] - _path[i]).normalized()
		var side: Vector3 = along.cross(Vector3.UP).normalized() if absf(along.y) < 0.99 else Vector3.RIGHT
		_arm.multimesh.set_instance_transform(i, Transform3D(Basis(side, along, side.cross(along)), (_path[i] + _path[i + 1]) * 0.5))
