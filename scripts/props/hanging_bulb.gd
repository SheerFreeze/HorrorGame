@tool
class_name HangingBulb
extends LightFixture
## A bare bulb on a cord that swings, so every shadow around it moves.
## Scene: scenes/props/lights/hanging_bulb.tscn, with its origin on the ceiling.
## Whatever disturbs lights can also call push().

## The bulb got a push, from the player's hand or something else.
signal pushed(degrees: float)

## The cord never swings out further than this, in degrees.
const MOST_SWING: float = 70.0

@export_group("Swing")
## Length of the cord in metres. 0.35 suits the 2.4 m cellar.
@export_range(0.1, 6.0, 0.05) var cord_length: float = 0.35:
	set(value):
		cord_length = value
		_apply_cord()
## Seconds for one swing there and back.
@export_range(0.5, 10.0, 0.1) var swing_time: float = 2.4
## Seconds until a swing is half as wide.
@export_range(0.5, 60.0, 0.5) var settle_time: float = 6.0
## How far it always sways a little by itself, in degrees. 0 hangs still.
@export_range(0.0, 45.0, 0.5) var idle_sway: float = 1.5
## How far it swings when the player switches it, in degrees.
@export_range(0.0, 45.0, 0.5) var touch_push: float = 7.0

## Swing in radians and its speed: x is towards +X, y is towards +Z.
var _swing: Vector2 = Vector2.ZERO
var _swing_speed: Vector2 = Vector2.ZERO
var _time: float = 0.0

@onready var _pivot: Node3D = $Pivot


func _ready() -> void:
	super()
	_apply_cord()
	# Bulbs next to each other should not sway in step.
	_time = randf_range(0.0, 100.0)


func _process(delta: float) -> void:
	super(delta)
	# Small steps keep the swing steady when the game stutters.
	var left: float = minf(delta, 0.1)
	while left > 0.0:
		var step: float = minf(left, 0.01)
		_swing_speed -= _swing * _pace() * _pace() * step
		_swing_speed *= pow(0.5, 2.0 * step / settle_time)
		_swing += _swing_speed * step
		left -= step
	_swing = _swing.limit_length(deg_to_rad(MOST_SWING))
	_time += delta
	var sway := Vector2(sin(_time * _pace()), 0.6 * sin(_time * _pace() * 0.83)) * deg_to_rad(idle_sway)
	_tilt(_swing + sway)


func interact(user: Node3D) -> void:
	super(user)
	if can_switch and user != null:
		var away: Vector3 = to_local(user.global_position) * Vector3(-1.0, 0.0, -1.0)
		push(touch_push, away)


## Swings it out by about this many degrees. Pushes it towards `direction` as
## seen by the lamp, or a random way if that is left out.
func push(degrees: float, direction: Vector3 = Vector3.ZERO) -> void:
	var way := Vector2(direction.x, direction.z)
	way = Vector2.from_angle(randf() * TAU) if way.is_zero_approx() else way.normalized()
	_swing_speed += way * deg_to_rad(degrees) * _pace()
	pushed.emit(degrees)


func _pace() -> float:
	return TAU / swing_time


func _tilt(swing: Vector2) -> void:
	var angle: float = swing.length()
	if angle < 0.0001:
		_pivot.basis = Basis.IDENTITY
		return
	_pivot.basis = Basis(Vector3(-swing.y, 0.0, swing.x) / angle, angle)


func _apply_cord() -> void:
	var cord: Node3D = get_node_or_null("Pivot/Cord")
	var end: Node3D = get_node_or_null("Pivot/End")
	var collision: Node3D = get_node_or_null("Collision")
	if cord == null or end == null or collision == null:
		return
	cord.scale.y = cord_length
	cord.position.y = -cord_length * 0.5
	end.position.y = -cord_length
	collision.position.y = -cord_length - 0.08
