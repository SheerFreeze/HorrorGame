class_name LatchGameScreen
extends CanvasLayer
## The close look at the crack of the latched door: the bent hanger is steered through the gap,
## hooked under the latch on the far side and lifted slowly. A good lift drops back; the last
## one is stopped by a hand that comes out of the dark, closes round the wire and tears it out
## of his. Scene: inside scenes/progression/latch_pick.tscn.
## The game keeps running. A stand-in look, drawn flat; all its numbers are in board pixels
## (the board is 680 by 400).

signal picked_up
## The wire touched the door, or was let go, and slid back out.
signal slipped
## The hook took the weight of the latch.
signal latch_caught
## The latch fell back into place.
signal latch_dropped
## A lift went well and dropped back anyway. `count` starts at 1.
signal good_try(count: int)
## The last good lift: a hand comes up out of the dark on the far side.
signal hand_came
## It has closed round the wire and holds it, for a moment.
signal hand_gripped
## It tears the hanger out of his hand.
signal pulled_away
signal closed

const BOARD: Vector2 = Vector2(680, 400)
const HAND: Vector2 = Vector2(70, 300)
const DOOR_LEFT: float = 230.0
const DOOR_RIGHT: float = 400.0
const GAP_MIDDLE: float = 301.0
const LATCH_LEFT: float = 450.0
const LATCH_RIGHT: float = 610.0
const LATCH_REST: float = 220.0
## Which way the hand pulls, and where its arm comes from.
const PULL: Vector2 = Vector2(0.8, 0.6)
const ARM_FROM: Vector2 = Vector2(600, 470)

## Good lifts before it is pulled away.
@export_range(1, 10) var tries_needed: int = 3
@export_group("Feel")
## How tall the gap in the door is.
@export_range(12.0, 80.0, 1.0, "suffix:px") var gap_height: float = 34.0
## How far the wire shakes at most. It shakes more the faster it is moved.
@export_range(0.0, 20.0, 0.5, "suffix:px") var shake: float = 7.0
## How fast the tip follows the mouse: lower is heavier.
@export_range(0.05, 1.0, 0.01) var follow: float = 0.22
## Lifting faster than this lets the latch slip off the hook.
@export_range(40.0, 600.0, 5.0, "suffix:px/s") var lift_speed: float = 190.0
## How far the latch must come up to be open.
@export_range(40.0, 200.0, 1.0, "suffix:px") var lift_height: float = 120.0
## How far up a good try gets before it drops back, as a part of the whole way.
@export_range(0.1, 1.0, 0.05) var drops_at: float = 0.6
## How far up the last try gets before the hanger is pulled away.
@export_range(0.1, 1.0, 0.05) var pulled_at: float = 0.8
## How close to the hanger the mouse must be to take it.
@export_range(10.0, 120.0, 1.0, "suffix:px") var grip_reach: float = 46.0
@export_group("Hand")
## How long the hand takes to come up out of the dark.
@export_range(0.05, 2.0, 0.05, "suffix:s") var hand_comes_in: float = 0.35
## How long it takes to close round the wire.
@export_range(0.05, 1.0, 0.05, "suffix:s") var hand_closes_in: float = 0.15
## How long it holds the wire, tugging, before it tears it away.
@export_range(0.0, 3.0, 0.05, "suffix:s") var hand_holds: float = 0.45
@export_group("Leaving")
@export_range(0.5, 5.0, 0.1, "suffix:m") var walk_off: float = 1.5
## How long the empty crack is shown after the hanger is gone.
@export_range(0.0, 4.0, 0.1, "suffix:s") var stays_after_pull: float = 0.9

var good_tries: int = 0
var is_held: bool = false
var is_lifting: bool = false
var is_pulled: bool = false

var _tip: Vector2 = HAND
var _target: Vector2 = HAND
var _latch_y: float = LATCH_REST
var _is_dropping: bool = false
var _jolt: float = 0.0
var _hand: LatchHand = LatchHand.new()
## Seconds since the hand began to come; below 0 there is none.
var _hand_time: float = -1.0
## Where it takes the wire, and the bit of wire beyond that, seen from there.
var _taken_at: Vector2 = Vector2.ZERO
var _beyond: Vector2 = Vector2.ZERO
## How much wire there is from his hand to that place. It never gets longer.
var _wire_length: float = 0.0
## How far the hand has pulled it.
var _pulled_by: float = 0.0
var _pull_speed: float = 0.0
var _player: PlayerController
var _opened_at: Vector3

@onready var _board: Control = $Screen/Board
@onready var _hint: Label = $Screen/Hint


func _ready() -> void:
	hide()
	_board.draw.connect(_draw_board)


func _exit_tree() -> void:
	_hand_time = -1.0
	close()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventMouseMotion:
		steer(_on_board((event as InputEventMouseMotion).position))
	elif event.is_action_pressed("fire"):
		get_viewport().set_input_as_handled()
		if event is InputEventMouseButton:
			steer(_on_board((event as InputEventMouseButton).position))
		grip()
	elif event.is_action_released("fire"):
		let_go()


func open() -> void:
	if visible:
		return
	_fit_board()
	_put_back()
	_hint.text = "%s   Hold to take the hanger          %s   Step back" % [Settings.key_names("fire"), Settings.key_name("interact")]
	_player = Progress.find_player(Progress.level_of(self))
	if _player != null:
		_opened_at = _player.global_position
		_player.get_node("HUD").hide()
	add_to_group(&"open_screen")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()


func close() -> void:
	if not visible:
		return
	# Stepping back does not save the hanger.
	if is_grabbed() and not is_pulled:
		_tear_away()
	hide()
	is_held = false
	if _player != null:
		_player.get_node("HUD").show()
	remove_from_group(&"open_screen")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


## Where the mouse wants the tip, in board pixels.
func steer(point: Vector2) -> void:
	_target = point


## Takes the hanger if the mouse is on it. `anywhere` takes it from any distance.
func grip(anywhere: bool = false) -> void:
	if is_held or is_pulled or not visible:
		return
	if anywhere or _target.distance_to(_tip) <= grip_reach:
		is_held = true
		picked_up.emit()


func let_go() -> void:
	if is_held and not is_grabbed():
		_slip()


## From the moment the hand comes.
func is_grabbed() -> bool:
	return _hand_time >= 0.0


func tip() -> Vector2:
	return _tip


## 0 with the latch down, 1 with it open.
func lifted() -> float:
	return (LATCH_REST - _latch_y) / lift_height


func _physics_process(delta: float) -> void:
	if not visible:
		return
	if _player != null and _player.global_position.distance_to(_opened_at) > walk_off:
		close()
		return
	var ticks: float = delta * 60.0
	_jolt = maxf(0.0, _jolt - ticks)
	if is_grabbed():
		_move_hand(delta, ticks)
	elif is_held:
		_move_tip(delta, ticks)
	if _is_dropping and not is_lifting:
		_latch_y = minf(LATCH_REST, _latch_y + 12.0 * ticks)
		if _latch_y >= LATCH_REST:
			_is_dropping = false
			latch_dropped.emit()
	_board.queue_redraw()


func _move_tip(delta: float, ticks: float) -> void:
	var step: Vector2 = (_target - _tip) * minf(1.0, follow * ticks)
	var wobble: float = minf(shake, _target.distance_to(_tip) * 0.09)
	var next: Vector2 = _tip + step + Vector2(randf_range(-wobble, wobble), randf_range(-wobble, wobble))
	if next.x > DOOR_LEFT and next.x < DOOR_RIGHT and absf(next.y - GAP_MIDDLE) > gap_height * 0.5:
		_slip()
		return
	var under_latch: bool = next.x > LATCH_LEFT and next.x < LATCH_RIGHT
	var too_fast: bool = (_tip.y - next.y) / delta > lift_speed
	if is_lifting:
		if not under_latch or next.y > _latch_y + 22.0 or too_fast:
			is_lifting = false
			_is_dropping = true
		else:
			_latch_y = minf(_latch_y, next.y - 8.0)
	elif under_latch and _tip.y > _latch_y + 6.0 and next.y <= _latch_y + 8.0:
		if too_fast or _is_dropping:
			next.y = _latch_y + 30.0
		else:
			is_lifting = true
			latch_caught.emit()
	elif under_latch and _tip.y < _latch_y - 2.0 and next.y >= _latch_y - 4.0:
		next.y = _latch_y - 5.0
	_tip = next
	if not is_lifting:
		return
	if good_tries < tries_needed - 1 and lifted() >= drops_at:
		good_tries += 1
		is_lifting = false
		_is_dropping = true
		_jolt = 6.0
		good_try.emit(good_tries)
	elif good_tries >= tries_needed - 1 and lifted() >= pulled_at:
		good_tries = tries_needed
		is_lifting = false
		_begin_grab()


func _begin_grab() -> void:
	var corner: Vector2 = Vector2(DOOR_RIGHT + 10.0, GAP_MIDDLE)
	_taken_at = corner.lerp(_tip, 0.5)
	_beyond = _tip - _taken_at
	_wire_length = _length(_route(_taken_at))
	_pulled_by = 0.0
	_pull_speed = 6.0
	_hand_time = 0.0
	hand_came.emit()


## It comes up, closes round the wire, tugs at it and then tears it away.
func _move_hand(delta: float, ticks: float) -> void:
	var before: float = _hand_time
	_hand_time += delta
	var shut_at: float = hand_comes_in + hand_closes_in
	if before < shut_at and _hand_time >= shut_at:
		_jolt = 9.0
		hand_gripped.emit()
	if is_pulled:
		# Let go of: all of it goes through the gap, faster and faster.
		_pull_speed = minf(_pull_speed + 2.5 * ticks, 70.0)
		_pulled_by += _pull_speed * ticks
	elif _hand_time >= shut_at + hand_holds:
		_tear_away()
	elif _hand_time >= shut_at:
		# Two tugs against his grip.
		var held: float = (_hand_time - shut_at) / hand_holds
		_pulled_by = 13.0 * absf(sin(held * TAU)) + randf_range(0.0, 2.0)
	_tip = _hand_place() + _beyond


func _tear_away() -> void:
	is_held = false
	is_pulled = true
	_is_dropping = true
	_jolt = 16.0
	pulled_away.emit()
	get_tree().create_timer(stays_after_pull, false).timeout.connect(close)


## Where the hand has the wire.
func _hand_place() -> Vector2:
	return _taken_at + PULL * _pulled_by


func _slip() -> void:
	_jolt = 10.0
	_put_back()
	slipped.emit()


func _put_back() -> void:
	is_held = false
	if is_lifting or _latch_y < LATCH_REST:
		_is_dropping = true
	is_lifting = false
	_tip = HAND
	if not is_pulled:
		_target = HAND


## The board fills the screen, with room for the line of keys under it.
func _fit_board() -> void:
	var room: Vector2 = _board.get_viewport_rect().size - Vector2(40.0, 240.0)
	var fit: float = minf(room.x / BOARD.x, room.y / BOARD.y)
	_board.scale = Vector2(fit, fit)


func _on_board(screen_point: Vector2) -> Vector2:
	return _board.get_global_transform().affine_inverse() * screen_point


## The wire from the hand to the hook, as it lies now.
func _wire_points() -> PackedVector2Array:
	var points: PackedVector2Array = [Vector2(HAND.x - 24.0, HAND.y + 14.0), Vector2(HAND.x, HAND.y + 4.0)]
	# Past the door the wire lies in the gap.
	if _tip.x > DOOR_LEFT:
		points.append(Vector2(DOOR_LEFT - 30.0, GAP_MIDDLE))
		if _tip.x > DOOR_RIGHT:
			points.append(Vector2(DOOR_RIGHT + 10.0, GAP_MIDDLE))
	points.append(_tip)
	return points


## The way the wire takes from where his hand was, through the gap, to `end`.
func _route(end: Vector2) -> PackedVector2Array:
	return [Vector2(HAND.x - 24.0, HAND.y + 14.0), Vector2(HAND.x, HAND.y + 4.0), Vector2(DOOR_LEFT - 30.0, GAP_MIDDLE),
			Vector2(DOOR_RIGHT + 10.0, GAP_MIDDLE), end]


func _length(points: PackedVector2Array) -> float:
	var length: float = 0.0
	for index: int in range(1, points.size()):
		length += points[index].distance_to(points[index - 1])
	return length


## The wire while the hand has it: as long as it was, slid along through the gap.
func _taken_wire() -> PackedVector2Array:
	var route: PackedVector2Array = _route(_hand_place())
	var gone: float = _length(route) - _wire_length
	while route.size() > 2 and gone >= route[0].distance_to(route[1]):
		gone -= route[0].distance_to(route[1])
		route.remove_at(0)
	route[0] = route[0].move_toward(route[1], maxf(gone, 0.0))
	route.append(_tip)
	return route


## The hand as it is now: up from below, turning toward the wire, then closing round it.
func _place_hand() -> void:
	var came: float = 1.0 - pow(1.0 - clampf(_hand_time / hand_comes_in, 0.0, 1.0), 3.0)
	_hand.closed = clampf((_hand_time - hand_comes_in) / hand_closes_in, 0.0, 1.0)
	_hand.at = _hand_place() + Vector2(90.0, 330.0) * (1.0 - came)
	_hand.forward = Vector2(-PULL.x, -PULL.y).rotated(0.6 * (1.0 - came))
	_hand.arm_from = ARM_FROM + PULL * _pulled_by + Vector2(20.0, 200.0) * (1.0 - came)


func _draw_board() -> void:
	var shift: Vector2 = Vector2(randf_range(-_jolt, _jolt), randf_range(-_jolt, _jolt)) * 0.5
	_board.draw_set_transform(shift)
	# His side of the door, in what light he has, and the dark on the other side.
	_board.draw_rect(Rect2(0.0, 0.0, DOOR_LEFT, BOARD.y), Color(0.085, 0.078, 0.07))
	_board.draw_rect(Rect2(DOOR_RIGHT, 0.0, BOARD.x - DOOR_RIGHT, BOARD.y), Color(0.032, 0.03, 0.034))
	for ring: int in 4:
		_board.draw_circle(Vector2(HAND.x + 60.0, HAND.y - 30.0), 70.0 + ring * 45.0, Color(1.0, 0.86, 0.62, 0.018))
	# The door, cut through: two pieces of wood with the gap between them.
	var wood: Color = Color(0.2, 0.15, 0.11)
	var grain: Color = Color(0.11, 0.08, 0.06, 0.6)
	var raw: Color = Color(0.5, 0.4, 0.28)
	var top: Rect2 = Rect2(DOOR_LEFT, 0.0, DOOR_RIGHT - DOOR_LEFT, GAP_MIDDLE - gap_height * 0.5)
	var bottom: Rect2 = Rect2(DOOR_LEFT, GAP_MIDDLE + gap_height * 0.5, DOOR_RIGHT - DOOR_LEFT, BOARD.y - GAP_MIDDLE - gap_height * 0.5)
	for part: Rect2 in [top, bottom]:
		_board.draw_rect(part, wood)
		for line: int in 6:
			var x: float = DOOR_LEFT + 16.0 + line * 28.0 + (5.0 if line % 2 == 0 else -4.0)
			_board.draw_line(Vector2(x, part.position.y), Vector2(x + (3.0 if line % 3 == 0 else -2.0), part.end.y), grain, 1.5)
		_board.draw_line(part.position, Vector2(part.position.x, part.end.y), Color(0.42, 0.33, 0.24), 3.0)
		_board.draw_line(Vector2(part.end.x, part.position.y), part.end, Color(0.07, 0.05, 0.04), 3.0)
	# The broken edges of the gap, bare wood.
	_board.draw_line(Vector2(DOOR_LEFT, top.end.y), Vector2(DOOR_RIGHT, top.end.y), raw, 3.0)
	_board.draw_line(Vector2(DOOR_LEFT, bottom.position.y), Vector2(DOOR_RIGHT, bottom.position.y), raw, 3.0)
	for splinter: int in 7:
		var x: float = DOOR_LEFT + 14.0 + splinter * 23.0
		_board.draw_line(Vector2(x, top.end.y), Vector2(x + 5.0, top.end.y + 5.0 + (splinter % 3) * 2.0), raw, 1.5)
		_board.draw_line(Vector2(x + 9.0, bottom.position.y), Vector2(x + 5.0, bottom.position.y - 4.0 - (splinter % 2) * 3.0), raw, 1.5)
	# The frame the latch is screwed to, and the catch its free end lies in.
	var steel: Color = Color(0.36, 0.36, 0.38)
	_board.draw_rect(Rect2(LATCH_RIGHT + 26.0, 0.0, BOARD.x - LATCH_RIGHT - 26.0, BOARD.y), Color(0.13, 0.1, 0.08))
	_board.draw_line(Vector2(LATCH_RIGHT + 26.0, 0.0), Vector2(LATCH_RIGHT + 26.0, BOARD.y), Color(0.3, 0.24, 0.18), 2.0)
	_board.draw_rect(Rect2(LATCH_RIGHT - 10.0, LATCH_REST - 18.0, 44.0, 46.0), Color(0.24, 0.24, 0.26))
	_board.draw_rect(Rect2(LATCH_RIGHT - 10.0, LATCH_REST - 18.0, 44.0, 46.0), steel, false, 1.5)
	for screw: Vector2 in [Vector2(LATCH_RIGHT + 24.0, LATCH_REST - 10.0), Vector2(LATCH_RIGHT + 24.0, LATCH_REST + 20.0)]:
		_board.draw_circle(screw, 3.5, steel)
		_board.draw_line(screw - Vector2(2.5, 2.5), screw + Vector2(2.5, 2.5), Color(0.1, 0.1, 0.1), 1.0)
	_board.draw_rect(Rect2(LATCH_LEFT - 14.0, LATCH_REST + 18.0, 7.0, GAP_MIDDLE - gap_height * 0.5 - LATCH_REST - 30.0), Color(0.2, 0.2, 0.22))
	_board.draw_polyline([Vector2(LATCH_LEFT - 10.0, LATCH_REST - 14.0), Vector2(LATCH_LEFT - 10.0, LATCH_REST + 18.0),
			Vector2(LATCH_LEFT + 16.0, LATCH_REST + 18.0), Vector2(LATCH_LEFT + 16.0, LATCH_REST + 6.0)], steel, 4.0, true)
	# How high it has to go: a notch in the catch's post.
	var open_y: float = LATCH_REST - lift_height + 5.0
	_board.draw_line(Vector2(LATCH_LEFT - 30.0, open_y), Vector2(LATCH_LEFT - 12.0, open_y), Color(1, 1, 1, 0.3), 2.0)
	# The latch, hinged on its right end.
	var hinge: Vector2 = Vector2(LATCH_RIGHT + 8.0, LATCH_REST + 5.0)
	var free_end: Vector2 = Vector2(LATCH_LEFT, _latch_y + 5.0)
	_board.draw_line(hinge + Vector2(2.0, 4.0), free_end + Vector2(2.0, 4.0), Color(0, 0, 0, 0.5), 13.0, true)
	_board.draw_line(hinge, free_end, Color(0.5, 0.38, 0.18), 12.0, true)
	var across: Vector2 = (free_end - hinge).normalized().orthogonal() * 3.0
	_board.draw_line(hinge + across, free_end + across, Color(0.74, 0.6, 0.32), 2.5, true)
	_board.draw_circle(free_end, 6.0, Color(0.5, 0.38, 0.18))
	_board.draw_circle(hinge, 10.0, Color(0.5, 0.38, 0.18))
	_board.draw_circle(hinge, 4.0, Color(0.2, 0.15, 0.08))
	# The wire, from his hand to the hook, and the other hand round it.
	if is_grabbed():
		_place_hand()
		_hand.draw_behind(_board)
	var wire: Color = Color(0.8, 0.8, 0.76)
	var points: PackedVector2Array = _taken_wire() if is_grabbed() else _wire_points()
	var shadow: PackedVector2Array = points.duplicate()
	for index: int in shadow.size():
		shadow[index] += Vector2(2.0, 3.0)
	_board.draw_polyline(shadow, Color(0, 0, 0, 0.55), 4.0, true)
	_board.draw_polyline(points, wire, 3.0, true)
	var hook: Vector2 = points[points.size() - 1]
	_board.draw_arc(hook + Vector2(7.0, 0.0), 7.0, PI, PI * 2.6, 14, wire, 3.0, true)
	# The twisted end he holds it by.
	var held_end: Vector2 = points[0]
	_board.draw_arc(held_end + Vector2(-9.0, 0.0), 9.0, 0.0, TAU, 20, wire, 3.0, true)
	_board.draw_line(held_end, held_end + Vector2(8.0, -3.0), wire, 5.0, true)
	if is_grabbed():
		_hand.draw_in_front(_board)
	if not is_held and not is_pulled:
		_board.draw_arc(_tip, 26.0, 0.0, TAU, 32, Color(1, 1, 1, 0.5), 1.5, true)
