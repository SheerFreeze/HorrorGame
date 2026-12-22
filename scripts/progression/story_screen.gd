class_name StoryScreen
extends CanvasLayer
## Short messages at the bottom of the screen, such as what the player thinks.

@export_range(0.5, 20.0, 0.1, "suffix:s") var message_seconds: float = 4.0

var _message_tween: Tween

@onready var _message: Label = $Message


func _ready() -> void:
	_message.modulate.a = 0.0
	Progress.message_shown.connect(_show_message)


func _show_message(text: String) -> void:
	_message.text = text
	if _message_tween != null:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_property(_message, "modulate:a", 1.0, 0.3)
	_message_tween.tween_interval(message_seconds)
	_message_tween.tween_property(_message, "modulate:a", 0.0, 1.0)
