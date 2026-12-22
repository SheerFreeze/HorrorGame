class_name TapePlayer
extends StaticBody3D
## The old tape recorder in the child's closet: a family that used to be here. It slows
## down and gets deeper until it cuts off. The recording itself is made separately: put it on
## `Tape`, or listen to these signals. Without one, `stand_in` says in words what is heard.

signal play_pressed
## It starts to run slower and slower.
signal slowing_down
signal cut_off
## It makes a small click, to be found by.
signal clicked

@export var heard_id: StringName = &"tape_heard"
@export var prompt: String = "Press play"
## How long it plays without a recording on `Tape`.
@export_range(1.0, 180.0, 1.0, "suffix:s") var stand_in_seconds: float = 20.0
## When it starts to slow down, as a part of the whole tape.
@export_range(0.0, 1.0, 0.05) var slows_from: float = 0.5
## Test text, shown at the start and when it slows down. Gone once there is a recording.
@export var stand_in: PackedStringArray = []

var is_playing: bool = false

var _time: float = 0.0
var _length: float = 0.0
var _has_slowed: bool = false

@onready var _tape: AudioStreamPlayer3D = $Tape
@onready var _reels: Array[Node] = [$Look/Cassette/ReelLeft, $Look/Cassette/ReelRight]
@onready var _button: Node3D = $Look/PlayButton
@onready var _light: OmniLight3D = $Light


func get_prompt() -> String:
	return "" if is_playing or Progress.has(heard_id) else prompt


func interact(_user: Node3D) -> void:
	if is_playing or Progress.has(heard_id):
		return
	is_playing = true
	_time = 0.0
	_has_slowed = false
	_length = _tape.stream.get_length() if _tape.stream != null else stand_in_seconds
	_button.position.y -= 0.004
	_tape.play()
	_say(0)
	play_pressed.emit()


func _process(delta: float) -> void:
	if not is_playing:
		return
	_time += delta
	var done: float = _time / _length
	var speed: float = 1.0 if done < slows_from else lerpf(1.0, 0.15, (done - slows_from) / (1.0 - slows_from))
	for reel: Node3D in _reels:
		reel.rotate_object_local(Vector3.UP, -3.0 * speed * delta)
	if done >= slows_from and not _has_slowed:
		_has_slowed = true
		_say(1)
		slowing_down.emit()
	if done >= 1.0:
		is_playing = false
		_tape.stop()
		_button.position.y += 0.004
		cut_off.emit()
		Progress.add(heard_id)


## Helps the player find it.
func click() -> void:
	clicked.emit()
	var tween: Tween = create_tween()
	tween.tween_property(_light, "light_energy", 0.5, 0.05)
	tween.tween_property(_light, "light_energy", _light.light_energy, 0.6)


func _say(line: int) -> void:
	if _tape.stream == null and line < stand_in.size():
		Progress.message_shown.emit(stand_in[line])
