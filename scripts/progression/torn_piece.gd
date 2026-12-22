class_name TornPiece
extends Control
## One piece of the torn note on the table (scenes/progression/torn_note.tscn). It draws its
## part of the whole sheet, so two pieces fit when they lie at the same place.

signal dragged(by: Vector2)
signal dropped

## The whole sheet.
const SHEET := Vector2(600.0, 260.0)
## How far each tear strays from a straight line, from top to bottom. The two differ,
## so only the right neighbours fit.
const TEARS: Array[Array] = [
	[6.0, -10.0, 14.0, -4.0, -22.0, 8.0, 18.0, -12.0, 4.0],
	[-14.0, 10.0, -6.0, 24.0, 30.0, -8.0, -18.0, 12.0, -4.0],
]
const PAPER := Color(0.63, 0.59, 0.49)
const TORN := Color(0.78, 0.75, 0.66)
const LINES := Color(0.42, 0.45, 0.5, 0.45)
const INK := Color(0.1, 0.09, 0.13)

## Which piece of the sheet, from the left.
@export_range(0, 2) var index: int = 0
## Written on the first piece.
@export var heading: String = "Key box"
@export var under_heading: String = "by the side door"
## A few words scrawled at the bottom, about where the next piece is.
@export var scrawl: String = ""

var digit: int = 0:
	set(value):
		digit = value
		queue_redraw()

var _is_held: bool = false


func _has_point(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, _outline())


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_is_held = event.pressed
		if _is_held:
			get_parent().move_child(self, -1)
		else:
			dropped.emit()
		accept_event()
	elif event is InputEventMouseMotion and _is_held:
		dragged.emit(event.relative)
		accept_event()


func _draw() -> void:
	draw_colored_polygon(_outline(), PAPER)
	for y: float in [112.0, 162.0, 212.0]:
		draw_line(Vector2(_edge_x(index - 1, y), y), Vector2(_edge_x(index, y), y), LINES, 1.5)
	for tear: int in [index - 1, index]:
		if tear >= 0 and tear < TEARS.size():
			draw_polyline(_tear(tear), TORN, 3.0, true)
	var font: Font = get_theme_default_font()
	if index == 0:
		draw_string(font, Vector2(22.0, 52.0), heading, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 30, INK)
		draw_string(font, Vector2(22.0, 82.0), under_heading, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 19, INK)
	if scrawl != "":
		draw_string(font, Vector2(200.0 * index + 26.0, 243.0), scrawl, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, INK)
	draw_string(font, Vector2(200.0 * index + 40.0, 205.0), str(digit), HORIZONTAL_ALIGNMENT_CENTER, 120.0, 96, INK)


func _outline() -> PackedVector2Array:
	var right: PackedVector2Array = _tear(index) if index < TEARS.size() else PackedVector2Array([Vector2(SHEET.x, 0.0), SHEET])
	var left: PackedVector2Array = _tear(index - 1) if index > 0 else PackedVector2Array([Vector2.ZERO, Vector2(0.0, SHEET.y)])
	left.reverse()
	return right + left


## The tear between piece `tear` and the next one, from top to bottom.
func _tear(tear: int) -> PackedVector2Array:
	var points: PackedVector2Array = []
	var strays: Array = TEARS[tear]
	for i: int in strays.size():
		points.append(Vector2(200.0 * (tear + 1) + strays[i], SHEET.y * i / (strays.size() - 1)))
	return points


## Where the edge after piece `tear` is at this height. -1 and 2 are the sheet's own edges.
func _edge_x(tear: int, y: float) -> float:
	if tear < 0:
		return 0.0
	if tear >= TEARS.size():
		return SHEET.x
	var points: PackedVector2Array = _tear(tear)
	for i: int in points.size() - 1:
		if y <= points[i + 1].y:
			return lerpf(points[i].x, points[i + 1].x, inverse_lerp(points[i].y, points[i + 1].y, y))
	return points[-1].x
