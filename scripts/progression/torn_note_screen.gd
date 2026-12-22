class_name TornNoteScreen
extends CanvasLayer
## The table where the pieces of the torn note are laid out, dragged and fitted together,
## and, when opened from the key box, the three wheels of its lock.
## Scene: scenes/progression/torn_note.tscn, once in the route. The game keeps running.
## The number is rolled once a game and stays the same after dying.

## Two pieces were fitted together.
signal pieces_joined
signal wheel_turned
## The wheels show the right number.
signal code_entered

## One per piece, from the left of the sheet. A piece shows once its name is in Progress.
@export var piece_ids: Array[StringName] = [&"note_piece_1", &"note_piece_2", &"note_piece_3"]
## The number is kept in Progress under this name.
@export var code_id: StringName = &"key_box_code"
## Pieces dropped closer than this to where they fit snap together.
@export_range(4.0, 80.0, 1.0, "suffix:px") var snap_distance: float = 26.0
## Walking further than this from where it was opened puts it away.
@export_range(0.5, 5.0, 0.1, "suffix:m") var walk_off: float = 1.5

var wheels: PackedInt32Array = [0, 0, 0]

## Whether piece 0 and 1, and piece 1 and 2, are fitted together.
var _joined: Array[bool] = [false, false]
var _player: PlayerController
var _opened_at: Vector3

@onready var _pieces: Array[TornPiece] = [$Screen/Table/Piece1, $Screen/Table/Piece2, $Screen/Table/Piece3]
@onready var _wheels: Control = $Screen/Wheels
@onready var _hint: Label = $Screen/Hint


func _ready() -> void:
	hide()
	add_to_group(&"torn_note")
	var code: PackedInt32Array = code_for(code_id)
	for i: int in _pieces.size():
		_pieces[i].digit = code[i]
		_pieces[i].dragged.connect(_on_dragged.bind(i))
		_pieces[i].dropped.connect(_on_dropped.bind(i))
		var wheel: Node = _wheels.get_child(i)
		(wheel.get_node("Up") as Button).pressed.connect(turn_wheel.bind(i, 1))
		(wheel.get_node("Down") as Button).pressed.connect(turn_wheel.bind(i, -1))
	for gap: int in _joined.size():
		if Progress.has(_join_id(gap)):
			_joined[gap] = true
			_pieces[gap + 1].position = _pieces[gap].position


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close()


func _process(_delta: float) -> void:
	if visible and _player != null and _player.global_position.distance_to(_opened_at) > walk_off:
		close()


## The number of the lock: three different digits from 1 to 9.
static func code_for(id: StringName) -> PackedInt32Array:
	var kept: Variant = Progress.value_of(id)
	if kept == null:
		var digits: Array = range(1, 10)
		digits.shuffle()
		kept = PackedInt32Array(digits.slice(0, 3))
		Progress.remember_value(id, kept)
	return kept


func open(with_wheels: bool = false) -> void:
	for i: int in _pieces.size():
		_pieces[i].visible = Progress.has(piece_ids[i])
	_wheels.visible = with_wheels
	_show_wheels()
	_hint.text = Settings.key_name("interact") + "   Put it away"
	_player = Progress.find_player(Progress.level_of(self))
	if _player != null:
		_opened_at = _player.global_position
		_player.get_node("HUD").hide()
	# The pause key closes screens in this group before it pauses.
	add_to_group(&"open_screen")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()


func close() -> void:
	if not visible:
		return
	hide()
	if _player != null:
		_player.get_node("HUD").show()
	remove_from_group(&"open_screen")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func turn_wheel(wheel: int, by: int) -> void:
	wheels[wheel] = posmod(wheels[wheel] + by, 10)
	_show_wheels()
	wheel_turned.emit()
	if wheels == code_for(code_id):
		code_entered.emit()
		await get_tree().create_timer(0.5).timeout
		close()


func is_joined(gap: int) -> bool:
	return _joined[gap]


func _show_wheels() -> void:
	for i: int in wheels.size():
		(_wheels.get_child(i).get_node("Digit") as Label).text = str(wheels[i])


func _on_dragged(by: Vector2, piece: int) -> void:
	for other: int in _group_of(piece):
		_pieces[other].position += by


## A piece fits its neighbour when both lie at the same place on the table.
func _on_dropped(piece: int) -> void:
	for gap: int in _joined.size():
		var group: Array[int] = _group_of(piece)
		if _joined[gap] or not (_pieces[gap].visible and _pieces[gap + 1].visible) or group.has(gap) == group.has(gap + 1):
			continue
		var mine: int = gap if group.has(gap) else gap + 1
		var theirs: int = gap + 1 if mine == gap else gap
		var apart: Vector2 = _pieces[theirs].position - _pieces[mine].position
		if apart.length() > snap_distance:
			continue
		for other: int in group:
			_pieces[other].position += apart
		_joined[gap] = true
		Progress.add(_join_id(gap))
		pieces_joined.emit()


## The pieces that move with this one.
func _group_of(piece: int) -> Array[int]:
	var first: int = piece
	var last: int = piece
	while first > 0 and _joined[first - 1]:
		first -= 1
	while last < _joined.size() and _joined[last]:
		last += 1
	var group: Array[int] = []
	group.assign(range(first, last + 1))
	return group


func _join_id(gap: int) -> StringName:
	return StringName("%s joined %d" % [code_id, gap])
