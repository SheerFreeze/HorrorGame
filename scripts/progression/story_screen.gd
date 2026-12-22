class_name StoryScreen
extends CanvasLayer
## Short lines at the bottom of the screen, such as what the player thinks or picked up.
## Scene: scenes/progression/story_screen.tscn. Anything shows one with Progress.message_shown.
## A new line takes the place of the one before it.

## The shortest time a line stays, and how much longer each letter keeps it.
@export_range(0.5, 20.0, 0.1, "suffix:s") var message_seconds: float = 2.5
@export_range(0.0, 0.2, 0.005, "suffix:s") var seconds_per_letter: float = 0.05
@export_range(0.0, 2.0, 0.05, "suffix:s") var fade_in: float = 0.25
@export_range(0.0, 3.0, 0.05, "suffix:s") var fade_out: float = 0.8
## How far the line moves up while the bag is open, so it stays clear of it.
@export var above_bag: float = 330.0

var _message_tween: Tween
var _rest_top: float = 0.0
var _rest_bottom: float = 0.0

@onready var _message: Label = $Message


func _ready() -> void:
	_message.modulate.a = 0.0
	_rest_top = _message.offset_top
	_rest_bottom = _message.offset_bottom
	Progress.message_shown.connect(_show_message)


func _process(delta: float) -> void:
	var lift: float = above_bag if get_tree().get_first_node_in_group(&"open_screen") is BagScreen else 0.0
	_message.offset_bottom = move_toward(_message.offset_bottom, _rest_bottom - lift, 2000.0 * delta)
	_message.offset_top = _message.offset_bottom - (_rest_bottom - _rest_top)


func _show_message(text: String) -> void:
	if _message_tween != null:
		_message_tween.kill()
	_message_tween = create_tween()
	if _message.modulate.a > 0.0:
		# The line before goes first, quickly.
		_message_tween.tween_property(_message, "modulate:a", 0.0, 0.12)
	_message_tween.tween_callback(func() -> void: _message.text = text)
	_message_tween.tween_property(_message, "modulate:a", 1.0, fade_in)
	_message_tween.tween_interval(message_seconds + seconds_per_letter * text.length())
	_message_tween.tween_property(_message, "modulate:a", 0.0, fade_out)
