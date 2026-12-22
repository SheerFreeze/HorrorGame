class_name EntityRoaches
extends MultiMeshInstance3D
## Roaches that pour out from under something, spread over the floor and up the walls,
## and are gone in the dark. All of them are one draw; only `most` can be out at once.

@export var per_second: float = 14.0
@export var slowest: float = 0.25
@export var fastest: float = 0.9
## How long each one runs about, in seconds.
@export var shortest_life: float = 5.0
@export var longest_life: float = 11.0
## They are gone this far from where they came out.
@export var farthest: float = 4.5

## The most that can be out at once.
var most: int = 70
## Started and not stopped yet.
var is_going: bool = false
## New ones keep coming out.
var is_pouring: bool = false

var _senses: EntitySenses
var _source: Vector3 = Vector3.ZERO
var _source_radius: float = 0.3
var _skipped: Array[RID] = []
var _owed: float = 0.0
var _tick: int = 0
var _at: Array[Vector3] = []
var _normal: Array[Vector3] = []
var _heading: Array[Vector3] = []
var _speed: Array[float] = []
var _life: Array[float] = []
var _size: Array[float] = []


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	# Its own copy: the buffer must not be shared with another entity.
	multimesh = multimesh.duplicate()
	multimesh.instance_count = 0


func setup(senses: EntitySenses) -> void:
	_senses = senses


func count() -> int:
	return _at.size()


func start(source: Vector3, radius: float, skipped: Array[RID]) -> void:
	_source = source
	_source_radius = radius
	_skipped = skipped
	is_going = true
	is_pouring = true
	_owed = 3.0
	multimesh.instance_count = maxi(most, _at.size())
	multimesh.visible_instance_count = _at.size()
	custom_aabb = AABB(source - Vector3.ONE * (farthest + 1.0), Vector3.ONE * (farthest + 1.0) * 2.0)


## No more come out. The ones that are out run off.
func stop() -> void:
	is_going = false
	is_pouring = false


## All of them are gone this instant.
func clear() -> void:
	stop()
	for list: Array in [_at, _normal, _heading, _speed, _life, _size]:
		list.clear()
	multimesh.visible_instance_count = 0


func _physics_process(delta: float) -> void:
	if is_pouring:
		_owed += per_second * delta
		while _owed >= 1.0:
			_owed -= 1.0
			if _at.size() < most:
				_let_one_out()
	if _at.is_empty():
		return
	_tick += 1
	for i: int in range(_at.size() - 1, -1, -1):
		_life[i] -= delta
		if _at[i].distance_to(_source) > farthest:
			_life[i] = minf(_life[i], 0.35)
		if _life[i] <= 0.0:
			_forget(i)
			continue
		# They look around a few times a second, not all at once.
		if (_tick + i) % 5 == 0:
			_feel_ahead(i)
		# Now and then one stops dead.
		if (_tick / 20 + i) % 9 != 0:
			_at[i] += _heading[i] * _speed[i] * delta
	for i: int in _at.size():
		var size: float = _size[i] * minf(_life[i] / 0.35, 1.0)
		var there := Basis.looking_at(_heading[i], _normal[i]).scaled_local(Vector3.ONE * maxf(size, 0.01))
		multimesh.set_instance_transform(i, Transform3D(there, _at[i]))
	multimesh.visible_instance_count = _at.size()


func _let_one_out() -> void:
	var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	_at.append(_source + way * randf_range(0.0, _source_radius * 0.6) + Vector3.UP * 0.004)
	_normal.append(Vector3.UP)
	_heading.append(way)
	_speed.append(randf_range(slowest, fastest))
	_life.append(randf_range(shortest_life, longest_life))
	_size.append(randf_range(0.75, 1.3))


func _feel_ahead(i: int) -> void:
	_heading[i] = _heading[i].rotated(_normal[i], randf_range(-0.45, 0.45)).normalized()
	var above: Vector3 = _at[i] + _normal[i] * 0.03
	var ahead: Dictionary = _senses.first_hit(above, above + _heading[i] * 0.14, _skipped)
	if not ahead.is_empty():
		# Up the wall, or from the wall onto the floor or the ceiling.
		var wall: Vector3 = ahead["normal"]
		var way: Vector3 = _normal[i].slide(wall)
		if way.length() < 0.1:
			_heading[i] = -_heading[i]
			return
		_at[i] = (ahead["position"] as Vector3) + wall * 0.004
		_normal[i] = wall
		_heading[i] = way.normalized()
		return
	var next: Vector3 = above + _heading[i] * 0.12
	if _senses.first_hit(next, next - _normal[i] * 0.08, _skipped).is_empty():
		# An edge: it turns back.
		_heading[i] = -_heading[i]


func _forget(i: int) -> void:
	for list: Array in [_at, _normal, _heading, _speed, _life, _size]:
		list.remove_at(i)
