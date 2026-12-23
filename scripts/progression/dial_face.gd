class_name DialFace
extends Control
## A round face with two hands, drawn: the watch from the drain, and the face of the
## grandfather clock while its hands are set. With Can Set on, either hand is dragged with
## the mouse: the short one from hour to hour, the long one in steps.
## A stand-in look.

## A hand was moved by the player.
signal hands_moved(hour: int, minute: int)

@export_range(1, 12) var hour: int = 12:
	set(value):
		hour = value
		queue_redraw()
@export_range(0, 59) var minute: int = 0:
	set(value):
		minute = value
		queue_redraw()
## Whether the hands can be dragged.
@export var can_set: bool = false
## The long hand moves this many minutes at a time.
@export_range(1, 30, 1, "suffix:min") var minute_step: int = 5
## Drawn as a wrist watch with a strap and cracked glass; off draws a clock face.
@export var is_watch: bool = false
@export var face_color: Color = Color(0.82, 0.78, 0.66)
@export var rim_color: Color = Color(0.45, 0.36, 0.2)
@export var mark_color: Color = Color(0.12, 0.1, 0.08)
@export var hand_color: Color = Color(0.08, 0.07, 0.06)

## 0 no hand, 1 the short hand, 2 the long hand.
var _dragging: int = 0


func set_hands(new_hour: int, new_minute: int) -> void:
	hour = 12 if posmod(new_hour, 12) == 0 else posmod(new_hour, 12)
	minute = posmod(new_minute, 60)


## Moves the hands as the player would, for checks and anything that sets them for him.
func turn_to(new_hour: int, new_minute: int) -> void:
	set_hands(new_hour, snappedi(new_minute, minute_step))
	hands_moved.emit(hour, minute)


func _gui_input(event: InputEvent) -> void:
	if not can_set:
		return
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_dragging = _hand_near(button.position) if button.pressed else 0
		if button.pressed:
			_drag_to(button.position)
		accept_event()
	elif event is InputEventMouseMotion and _dragging != 0:
		_drag_to((event as InputEventMouseMotion).position)
		accept_event()


## The hand that points nearest to where the mouse is. Where both point much the same way,
## near the middle takes the short one and further out the long one.
func _hand_near(at: Vector2) -> int:
	var turn: float = _turn_of(at)
	var to_short: float = absf(angle_difference(turn, _short_turn()))
	var to_long: float = absf(angle_difference(turn, _long_turn()))
	if absf(to_short - to_long) < deg_to_rad(20.0):
		return 1 if at.distance_to(size * 0.5) < minf(size.x, size.y) * 0.46 * 0.55 else 2
	return 1 if to_short < to_long else 2


func _drag_to(at: Vector2) -> void:
	var part: float = fposmod(_turn_of(at), TAU) / TAU
	var before: Vector2i = Vector2i(hour, minute)
	if _dragging == 2:
		minute = posmod(roundi(part * 60.0 / minute_step) * minute_step, 60)
	else:
		var whole: int = posmod(roundi(part * 12.0 - minute / 60.0), 12)
		hour = 12 if whole == 0 else whole
	if Vector2i(hour, minute) != before:
		hands_moved.emit(hour, minute)


## The angle from straight up, clockwise.
func _turn_of(at: Vector2) -> float:
	var from_middle: Vector2 = at - size * 0.5
	return atan2(from_middle.x, -from_middle.y)


func _short_turn() -> float:
	return (hour % 12 + minute / 60.0) / 12.0 * TAU


func _long_turn() -> float:
	return minute / 60.0 * TAU


func _draw() -> void:
	var middle: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * (0.3 if is_watch else 0.46)
	if is_watch:
		# The strap, above and below.
		var strap: Color = Color(0.16, 0.1, 0.07)
		draw_rect(Rect2(middle.x - radius * 0.52, 0.0, radius * 1.04, size.y), strap)
		for hole: int in 4:
			draw_circle(Vector2(middle.x, size.y - radius * (0.35 + hole * 0.28)), radius * 0.045, Color(0, 0, 0, 0.7))
		draw_rect(Rect2(middle.x + radius, middle.y - radius * 0.09, radius * 0.14, radius * 0.18), rim_color)
	draw_circle(middle, radius * 1.1, rim_color.darkened(0.35))
	draw_circle(middle, radius * 1.05, rim_color)
	draw_circle(middle, radius, face_color)
	draw_arc(middle, radius * 0.97, 0.0, TAU, 64, face_color.darkened(0.25), radius * 0.02, true)
	for mark: int in 60:
		var way: Vector2 = Vector2.UP.rotated(mark / 60.0 * TAU)
		var is_hour: bool = mark % 5 == 0
		var is_quarter: bool = mark % 15 == 0
		var inner: float = 0.8 if is_quarter else (0.85 if is_hour else 0.91)
		var wide: float = radius * (0.035 if is_quarter else (0.022 if is_hour else 0.008))
		draw_line(middle + way * radius * inner, middle + way * radius * 0.94, mark_color, wide, true)
	var font: Font = get_theme_default_font()
	var letters: int = int(radius * 0.17)
	var names: PackedStringArray = PackedStringArray(["12", "3", "6", "9"] if is_watch else ["XII", "III", "VI", "IX"])
	for quarter: int in 4:
		var at: Vector2 = middle + Vector2.UP.rotated(quarter * TAU / 4.0) * radius * 0.66
		var wide: Vector2 = font.get_string_size(names[quarter], HORIZONTAL_ALIGNMENT_LEFT, -1.0, letters)
		draw_string(font, at + Vector2(-wide.x * 0.5, wide.y * 0.3), names[quarter], HORIZONTAL_ALIGNMENT_LEFT, -1.0, letters, mark_color)
	var short_way: Vector2 = Vector2.UP.rotated(_short_turn())
	var long_way: Vector2 = Vector2.UP.rotated(_long_turn())
	draw_line(middle - short_way * radius * 0.08, middle + short_way * radius * 0.5, hand_color, radius * 0.055, true)
	draw_line(middle - long_way * radius * 0.1, middle + long_way * radius * 0.8, hand_color, radius * 0.035, true)
	draw_circle(middle, radius * 0.05, hand_color)
	if is_watch:
		# Cracked glass.
		var crack: Color = Color(1, 1, 1, 0.5)
		var start: Vector2 = middle + Vector2(radius * 0.55, -radius * 0.6)
		draw_polyline([start, middle + Vector2(radius * 0.2, -radius * 0.25), middle + Vector2(radius * 0.3, radius * 0.1),
				middle + Vector2(-radius * 0.1, radius * 0.45)], crack, radius * 0.012, true)
		draw_line(middle + Vector2(radius * 0.2, -radius * 0.25), middle + Vector2(-radius * 0.45, -radius * 0.5), crack, radius * 0.01, true)
		draw_line(middle + Vector2(radius * 0.3, radius * 0.1), middle + Vector2(radius * 0.8, radius * 0.35), crack, radius * 0.01, true)
