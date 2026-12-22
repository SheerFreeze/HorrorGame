class_name KeyBox
extends StaticBody3D
## A metal key box on the wall with three number wheels. Scene: scenes/props/storage/key_box.tscn,
## with its back on the wall and its front facing +Z.
## E on a wheel turns it one number on. When the three show the code, the door swings open
## and what hangs inside (the node Key) can be taken. It stays open, also after dying.

## A wheel was turned by hand. `dial` counts from 0, left to right.
signal dial_turned(dial: int, digit: int)
## The right code was set and the door starts to open.
signal opened
## Someone pulled at the shut door.
signal rattled

const MESSAGE_TIME: float = 1.5
## The physics layer of things the player can use but not bump into.
const USE_LAYER: int = 2

## Three numbers, left to right.
@export var code: String = "374"
## What the wheels show when the level starts.
@export var starts_at: String = "000"
## Remembered once it has been opened. Give each box in the game its own.
@export var open_id: StringName = &"key_box_open"
@export var locked_message: String = "Locked"
## Degrees the door swings open.
@export_range(30.0, 170.0, 1.0) var open_angle: float = 115.0
## Seconds between the last number and the door moving.
@export var open_delay: float = 0.35
## Seconds the door takes to swing open.
@export var open_time: float = 0.7

var is_open: bool = false

var _message_left: float = 0.0
var _dials: Array[KeyBoxDial] = []

@onready var _door: Node3D = $Door
@onready var _key: CollisionObject3D = get_node_or_null("Key") as CollisionObject3D


func _ready() -> void:
	for node: Node in get_children():
		var dial: KeyBoxDial = node as KeyBoxDial
		if dial != null:
			var index: int = _dials.size()
			_dials.append(dial)
			dial.set_digit(_digit_of(starts_at, index))
			dial.turned.connect(_on_dial_turned.bind(index))
	# Nothing inside can be taken through the shut door.
	if _key != null:
		_key.collision_layer = 0
	if Progress.has(open_id):
		_open(false)


func _process(delta: float) -> void:
	_message_left = maxf(_message_left - delta, 0.0)


func get_prompt() -> String:
	if is_open:
		return ""
	return locked_message if _message_left > 0.0 else "Open"


func interact(_user: Node3D) -> void:
	if is_open:
		return
	_message_left = MESSAGE_TIME
	rattled.emit()


## The numbers showing now, left to right.
func shown() -> String:
	var text: String = ""
	for dial: KeyBoxDial in _dials:
		text += str(dial.digit)
	return text


## Sets the wheels from outside, for example for a test. The right code opens the box.
func set_shown(numbers: String) -> void:
	for index: int in _dials.size():
		_dials[index].set_digit(_digit_of(numbers, index))
	_check_code()


func _on_dial_turned(index: int) -> void:
	dial_turned.emit(index, _dials[index].digit)
	_check_code()


func _check_code() -> void:
	if is_open or _dials.is_empty():
		return
	for index: int in _dials.size():
		if _dials[index].digit != _digit_of(code, index):
			return
	_open(true)


func _open(is_swinging: bool) -> void:
	is_open = true
	Progress.add(open_id)
	for index: int in _dials.size():
		_dials[index].is_stuck = true
		if not is_swinging:
			_dials[index].set_digit(_digit_of(code, index))
	var target: float = deg_to_rad(-open_angle)
	if not is_swinging:
		_door.rotation.y = target
		_free_key()
		return
	opened.emit()
	var tween: Tween = create_tween()
	tween.tween_interval(open_delay)
	tween.tween_property(_door, "rotation:y", target, open_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_free_key)


func _free_key() -> void:
	if is_instance_valid(_key):
		_key.collision_layer = USE_LAYER


## The number at a place in a code. Missing or odd characters count as 0.
func _digit_of(numbers: String, index: int) -> int:
	if index >= numbers.length() or not numbers[index].is_valid_int():
		return 0
	return int(numbers[index])
