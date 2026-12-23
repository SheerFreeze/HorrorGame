class_name EntityBody
extends Node3D
## The placeholder look of the hunting form: a low, twitching thing that crawls
## on too many limbs and is never built the same way twice. Only looks; the
## behaviour is in entity.gd. The real forms replace this.
## Each limb is a node with an Upper and a Lower mesh; add or remove limbs freely.

const SCRABBLE_SECONDS: float = 0.18

@export_group("Shape")
## Height of its back above the floor, lowest and highest, in metres.
@export var lowest_back: float = 0.55
@export var highest_back: float = 1.0
## How far its hands reach out from its body.
@export var shortest_reach: float = 0.6
@export var longest_reach: float = 1.05
@export var limb_thickness: float = 0.055
## How often a twitch pulls a limb out of joint and sets it down somewhere else.
@export_range(0.0, 1.0) var joint_slip: float = 0.12
## Seconds to gather into a shape, or to come apart.
@export var change_seconds: float = 1.2
@export_group("Twitching")
## How far a twitch throws its body, in metres.
@export var twitch_amount: float = 0.09
## Twitches per second while it is hunting. It twitches less when calm.
@export var twitch_rate: float = 9.0
## How far its head can snap round, in degrees.
@export var head_snap: float = 70.0
@export_group("Crawling")
## How far a hand drags behind before it snaps forward.
@export var step_length: float = 0.55
## Seconds one hand takes to snap to its next place.
@export var step_seconds: float = 0.09

@export_group("Model")
## The real model, when this form has one. It is shown in place of the placeholder shapes
## and gets its pace from how fast the body moves over the floor.
@export var model: CrawlerBody
## Below this speed the model stops mid-step, in metres a second.
@export var model_still_below: float = 0.08

## Off: the placeholder shapes show, as before there was a model.
var shows_model: bool = true:
	set(value):
		shows_model = value
		_show_parts()
## 0 calm, 1 hunting. Set by the entity.
var frenzy: float = 0.0
## 1 while it freezes and shakes before a lunge. Set by the form.
var shake: float = 0.0
## 1 while it rushes: low and drawn out forward. Set by the form.
var stretch: float = 0.0
## 1 while shots have staggered it. Set by the entity.
var reel: float = 0.0
## How hard a bullet or the stagger jerks it about just now. Set by the entity.
var jerk: float = 0.0
## 1 while it hangs from the ceiling, its feet up; in between as it turns over. Set by the entity.
var hang: float = 0.0

var _limbs: Array[Node3D] = []
var _meshes: Array[GeometryInstance3D] = []
var _homes: Array[Vector3] = []
var _hands: Array[Vector3] = []
var _step_from: Array[Vector3] = []
var _step_to: Array[Vector3] = []
var _step_left: Array[float] = []
## How far up each elbow stands, and how thick each limb is.
var _elbows: Array[float] = []
var _widths: Array[float] = []
var _back: float = 0.8
var _solid: float = 0.0
var _wanted_solid: float = 0.0
var _twitch_left: float = 0.0
var _twitch: Vector3 = Vector3.ZERO
var _tilt: Vector3 = Vector3.ZERO
var _head_turn: Vector3 = Vector3.ZERO
var _torso_scale: Vector3 = Vector3.ONE
var _stretched: float = 0.0
var _last_position: Vector3 = Vector3.ZERO
var _model_meshes: Array[GeometryInstance3D] = []
var _model_speed: float = 0.0
var _model_scuttles: bool = false
var _model_moves: bool = false
var _scrabble_left: float = 0.0

@onready var _torso: Node3D = $Torso
@onready var _head: Node3D = $Torso/Head


func _ready() -> void:
	for child: Node in $Limbs.get_children():
		_limbs.append(child as Node3D)
	for mesh: Node in find_children("*", "GeometryInstance3D"):
		if model != null and model.is_ancestor_of(mesh):
			_model_meshes.append(mesh as GeometryInstance3D)
		else:
			_meshes.append(mesh as GeometryInstance3D)
	_show_parts()
	if model != null:
		# It only moves while the body is there and going somewhere.
		model.hold_still()
	_build()
	_apply_solid()


func _process(delta: float) -> void:
	_solid = move_toward(_solid, _wanted_solid, delta / maxf(change_seconds, 0.01))
	_apply_solid()
	if not visible:
		return
	if is_model_shown():
		rotation = Vector3(0.0, 0.0, PI * hang)
		_update_model(delta)
		return
	# The stand-in look: it doubles over and shakes, and straightens when it comes on.
	rotation = Vector3(-0.55 * reel + randf_range(-jerk, jerk), 0.0, randf_range(-jerk, jerk) + PI * hang)
	_update_twitch(delta)
	_stretched = move_toward(_stretched, stretch, delta * 8.0)
	_torso.position = Vector3(0.0, _back * (1.0 - _stretched * 0.4), 0.0) + _twitch
	_torso.rotation = _tilt * (1.0 - _stretched * 0.6)
	_torso.scale = _torso_scale * Vector3(1.0 - _stretched * 0.25, 1.0 - _stretched * 0.2, 1.0 + _stretched * 0.5)
	# The head snaps round in one go, never smoothly. In a rush it points at the player.
	_head.rotation = _head_turn * (1.0 - _stretched)
	if shake > 0.0:
		_torso.position += Vector3(randf_range(-1.0, 1.0), randf_range(-0.5, 1.0), randf_range(-1.0, 1.0)) * 0.1 * shake
		_torso.rotation += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 0.3 * shake
		_head.rotation += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 0.8 * shake
	_update_limbs(delta)


## Takes a new shape and appears.
## True while it is there or coming, false while it is gone or going.
func is_wanted() -> bool:
	return _wanted_solid > 0.0


func gather() -> void:
	_build()
	_wanted_solid = 1.0


## A hand claws at whatever is in front of it.
func scrabble() -> void:
	_scrabble_left = SCRABBLE_SECONDS
	if _limbs.is_empty():
		return
	var limb: int = randi() % _limbs.size()
	_start_step(limb, -global_basis.z * 0.5 + Vector3(randf_range(-0.2, 0.2), randf_range(0.5, 1.4), randf_range(-0.2, 0.2)))


func come_apart() -> void:
	_wanted_solid = 0.0


func _build() -> void:
	_back = randf_range(lowest_back, highest_back)
	shake = 0.0
	stretch = 0.0
	_torso_scale = Vector3(randf_range(0.7, 1.15), randf_range(0.65, 1.1), randf_range(0.95, 1.6))
	_homes.clear()
	_hands.clear()
	_step_from.clear()
	_step_to.clear()
	_step_left.clear()
	_elbows.clear()
	_widths.clear()
	for i: int in _limbs.size():
		# Spread unevenly around the body, so it never looks like an animal.
		var angle: float = TAU * (float(i) + randf_range(-0.3, 0.3)) / float(_limbs.size())
		var reach: float = randf_range(shortest_reach, longest_reach)
		_homes.append(Vector3(sin(angle) * reach * 0.75, 0.0, cos(angle) * reach))
		var hand: Vector3 = global_transform * _homes[i]
		_hands.append(hand)
		_step_from.append(hand)
		_step_to.append(hand)
		_step_left.append(0.0)
		_elbows.append(randf_range(0.1, 1.35))
		_widths.append(randf_range(0.6, 1.5))
	_last_position = global_position


func _update_twitch(delta: float) -> void:
	_twitch_left -= delta
	if _twitch_left > 0.0:
		return
	var rate: float = lerpf(twitch_rate * 0.25, twitch_rate, frenzy)
	_twitch_left = randf_range(0.3, 1.7) / maxf(rate, 0.1)
	var strength: float = lerpf(0.4, 1.0, frenzy)
	_twitch = Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 1.0), randf_range(-1.0, 1.0)) * twitch_amount * strength
	_tilt = Vector3(randf_range(-0.25, 0.25), randf_range(-0.3, 0.3), randf_range(-0.35, 0.35)) * strength
	if randf() < 0.4:
		var snap: float = deg_to_rad(head_snap) * strength
		_head_turn = Vector3(randf_range(-0.6, 0.6) * snap, randf_range(-1.0, 1.0) * snap, randf_range(-1.0, 1.0) * snap)
	if randf() < joint_slip * frenzy and not _limbs.is_empty():
		var limb: int = randi() % _limbs.size()
		_elbows[limb] = randf_range(-0.2, 1.6)
		_homes[limb] = _homes[limb].rotated(Vector3.UP, randf_range(-0.7, 0.7))
		_start_step(limb, Vector3.ZERO)
	# Now and then a hand scrabbles for no reason.
	if randf() < 0.35 and not _limbs.is_empty():
		_start_step(randi() % _limbs.size(), Vector3(randf_range(-0.2, 0.2), 0.0, randf_range(-0.2, 0.2)))


func _update_limbs(delta: float) -> void:
	var travel: Vector3 = global_position - _last_position
	_last_position = global_position
	var lead: Vector3 = travel.normalized() * step_length * 0.6 if travel.length() > 0.001 else Vector3.ZERO
	for i: int in _limbs.size():
		var home: Vector3 = global_transform * _homes[i]
		if _step_left[i] > 0.0:
			_step_left[i] = maxf(_step_left[i] - delta, 0.0)
			var done: float = 1.0 - _step_left[i] / step_seconds
			_hands[i] = _step_from[i].lerp(_step_to[i], done) + _away() * sin(done * PI) * 0.16
		elif _hands[i].distance_to(home) > step_length:
			_start_step(i, lead)
		_pose_limb(i)


func _start_step(limb: int, offset: Vector3) -> void:
	_step_from[limb] = _hands[limb]
	_step_to[limb] = global_transform * _homes[limb] + offset
	_step_left[limb] = step_seconds


func _pose_limb(limb: int) -> void:
	var side: Vector3 = (global_basis * _homes[limb]).normalized()
	var shoulder: Vector3 = _torso.global_position + side * 0.14
	var hand: Vector3 = _hands[limb]
	# Elbows stand up higher than its back, like a spider's.
	var elbow: Vector3 = shoulder.lerp(hand, 0.45) + _away() * _back * _elbows[limb]
	_stretch(_limbs[limb].get_node("Upper") as Node3D, shoulder, elbow, _widths[limb] * 1.2)
	_stretch(_limbs[limb].get_node("Lower") as Node3D, elbow, hand, _widths[limb] * 0.8)


## Away from what it crawls on: up from the floor, down from the ceiling.
func _away() -> Vector3:
	return Vector3.DOWN if hang > 0.5 else Vector3.UP


## Lays a 1 m tall mesh between two points.
func _stretch(part: Node3D, from: Vector3, to: Vector3, thickness: float) -> void:
	var along: Vector3 = to - from
	var length: float = maxf(along.length(), 0.01)
	var up: Vector3 = along / length
	var across: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	var width: float = limb_thickness * thickness * 2.0
	part.global_transform = Transform3D(Basis(across * width, up * length * 1.08, across.cross(up) * width), (from + to) * 0.5)


## True while the model is what the player sees of it.
func is_model_shown() -> bool:
	return model != null and shows_model


func _show_parts() -> void:
	if not is_node_ready() or model == null:
		return
	var with_model: bool = is_model_shown()
	_torso.visible = not with_model
	$Limbs.visible = not with_model
	if model != null:
		model.visible = with_model
		if not with_model:
			model.hold_still()
			_model_moves = false


## The model crawls or scuttles at the pace the body really moves, stops when it stops,
## and takes the shaking, the rush and the scratching as plain jolts of the whole of it.
func _update_model(delta: float) -> void:
	var moved: Vector3 = global_position - _last_position
	_last_position = global_position
	moved.y = 0.0
	_model_speed = lerpf(_model_speed, moved.length() / maxf(delta, 0.0001), 1.0 - exp(-10.0 * delta))
	if _model_speed < model_still_below:
		if _model_moves:
			_model_moves = false
			model.hold_still()
	else:
		# A little slack between the two gaits, so it does not flick from one to the other.
		var scuttles: bool = _model_speed >= model.scuttle_from or (_model_scuttles and _model_speed >= model.scuttle_from * 0.8)
		if scuttles != _model_scuttles or not _model_moves:
			_model_scuttles = scuttles
			_model_moves = true
			if scuttles:
				model.scuttle()
			else:
				model.crawl()
		model.floor_speed = _model_speed
	_stretched = move_toward(_stretched, stretch, delta * 8.0)
	_scrabble_left = maxf(_scrabble_left - delta, 0.0)
	# The model has no poses of its own for these yet, so the whole of it is jolted:
	# shaking before a lunge or in the light, worked up while something holds it where it
	# is, and jerked by bullets. It never tips forward: its head would go into the floor.
	var jolt: float = maxf(shake, 0.25 * frenzy if not _model_moves else 0.0) + jerk * 2.0
	model.position = Vector3(randf_range(-1.0, 1.0), randf_range(0.0, 1.0), randf_range(-1.0, 1.0)) * 0.05 * jolt
	# A scratch at a door: the front of it rears up for a moment.
	model.rotation = Vector3(randf_range(-0.4, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 0.14 * jolt \
			+ Vector3(0.3 * _scrabble_left / SCRABBLE_SECONDS, 0.0, 0.0)
	# Rushing it is low and drawn out; staggered it sinks down and pulls in.
	model.scale = Vector3(1.0 - _stretched * 0.12 + reel * 0.06, 1.0 - _stretched * 0.22 - reel * 0.3, 1.0 + _stretched * 0.3 - reel * 0.12)


func _apply_solid() -> void:
	visible = _solid > 0.0
	for mesh: GeometryInstance3D in _model_meshes:
		mesh.transparency = 1.0 - _solid
	for mesh: GeometryInstance3D in _meshes:
		mesh.set_instance_shader_parameter("solid", _solid)
