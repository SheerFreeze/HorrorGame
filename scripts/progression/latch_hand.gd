class_name LatchHand
extends RefCounted
## The hand that comes out of the dark in the hanger game and takes the wire. A stand-in,
## drawn flat: too long in the fingers, and each has a joint too many.
## The wire goes between `draw_behind` and `draw_in_front`.

const SKIN := Color(0.44, 0.40, 0.37)
const EDGE := Color(0.10, 0.08, 0.08)
const LIT := Color(0.60, 0.55, 0.50)
const DIRT := Color(0.19, 0.14, 0.12)
const NAIL := Color(0.12, 0.09, 0.08)
## One finger, from the knuckle on.
const JOINTS: Array[float] = [27.0, 25.0, 23.0, 20.0]
const WIDTHS: Array[float] = [9.0, 7.0, 6.5, 5.5, 3.5]
## How far each piece is turned toward the palm, open and closed, in degrees.
const OPEN: Array[float] = [4.0, 12.0, 24.0, 38.0]
const CLOSED: Array[float] = [15.0, 75.0, 145.0, 185.0]
## The fingers side by side: place across the palm, and length.
const FINGERS: Array[Vector2] = [Vector2(-19.0, 0.86), Vector2(-6.5, 1.04), Vector2(6.5, 1.1), Vector2(19.0, 0.98)]

## Where the wire lies in the hand.
var at: Vector2 = Vector2.ZERO
## Which way the fingers point.
var forward: Vector2 = Vector2.UP
## Where the arm comes from.
var arm_from: Vector2 = Vector2.ZERO
## 0 is open, 1 is shut round the wire.
var closed: float = 0.0


func draw_behind(board: CanvasItem) -> void:
	var side: Vector2 = forward.orthogonal()
	var wrist: Vector2 = at - forward * 70.0
	var arm: PackedVector2Array = []
	var arm_widths: PackedFloat32Array = []
	for i: int in 15:
		var along: float = i / 14.0
		arm.append(arm_from.bezier_interpolate(arm_from.lerp(wrist, 0.4) + Vector2(18.0, 0.0), wrist - forward * 50.0, wrist, along))
		arm_widths.append(lerpf(17.0, 10.0, along))
	var palm: PackedVector2Array = [wrist, at - forward * 52.0, at - forward * 32.0, at - forward * 12.0]
	var palm_widths: PackedFloat32Array = [11.0, 17.0, 23.0, 24.0]
	_limb(board, arm, arm_widths, 3.0, EDGE)
	_limb(board, palm, palm_widths, 3.0, EDGE)
	_limb(board, arm, arm_widths, 0.0, SKIN)
	_limb(board, palm, palm_widths, 0.0, SKIN)
	# Sinews from the knuckles to the wrist, and what it has been digging in.
	for finger: Vector2 in FINGERS:
		board.draw_line(at - forward * 14.0 + side * finger.x, wrist + side * finger.x * 0.35, SKIN.darkened(0.28), 2.5, true)
	for i: int in 13:
		var along: Vector2 = (arm[i + 1] - arm[i]).normalized()
		var off: Vector2 = along.orthogonal() * (sin(i * 2.7) * 7.0)
		board.draw_line(arm[i] - off * 0.6, arm[i + 1] - off * 0.3, Color(DIRT, 0.45), 1.5, true)


func draw_in_front(board: CanvasItem) -> void:
	var side: Vector2 = forward.orthogonal()
	for i: int in FINGERS.size():
		# One after the other.
		var bend: float = smoothstep(i * 0.12, 0.6 + i * 0.12, closed)
		var splay: float = deg_to_rad(-FINGERS[i].x * 0.9) * (1.0 - bend)
		_finger(board, at - forward * 13.0 + side * FINGERS[i].x, forward.rotated(splay), bend, FINGERS[i].y)
	# The thumb comes over them from the other side.
	var root: Vector2 = at - forward * 44.0 - side * 19.0
	var open_tip: Vector2 = root + forward * 34.0 - side * 34.0
	var shut_tip: Vector2 = root + forward * 38.0 + side * 16.0
	var shut: float = smoothstep(0.4, 1.0, closed)
	var tip: Vector2 = open_tip.lerp(shut_tip, shut)
	var knuckle: Vector2 = root.lerp(tip, 0.5) - side * lerpf(3.0, 11.0, shut)
	_digit(board, [root, knuckle, tip], [10.0, 7.5, 4.5])


func _finger(board: CanvasItem, knuckle: Vector2, along: Vector2, bend: float, length: float) -> void:
	var points: PackedVector2Array = [knuckle]
	for i: int in JOINTS.size():
		var turned: float = deg_to_rad(lerpf(OPEN[i], CLOSED[i], bend))
		points.append(points[i] + along * cos(turned) * JOINTS[i] * length)
	_digit(board, points, WIDTHS)


func _digit(board: CanvasItem, points: PackedVector2Array, widths: Array[float]) -> void:
	_limb(board, points, widths, 2.0, EDGE)
	_limb(board, points, widths, 0.0, SKIN)
	for i: int in range(1, points.size() - 1):
		board.draw_circle(points[i], widths[i] * 0.55, LIT.lerp(SKIN, 0.45), true, -1.0, true)
	var last: Vector2 = points[points.size() - 1]
	var out: Vector2 = (last - points[points.size() - 2]).normalized()
	board.draw_line(last, last + out * (widths[points.size() - 1] + 5.0), NAIL, 5.0, true)


## A chain of round pieces, each end with its own thickness.
func _limb(board: CanvasItem, points: PackedVector2Array, widths: Array, more: float, colour: Color) -> void:
	for i: int in points.size():
		board.draw_circle(points[i], widths[i] + more, colour, true, -1.0, true)
		if i == 0 or points[i].distance_to(points[i - 1]) < 0.5:
			continue
		var across: Vector2 = (points[i] - points[i - 1]).normalized().orthogonal()
		var from: Vector2 = across * (widths[i - 1] + more)
		var to: Vector2 = across * (widths[i] + more)
		board.draw_colored_polygon([points[i - 1] + from, points[i] + to, points[i] - to, points[i - 1] - from], colour)
