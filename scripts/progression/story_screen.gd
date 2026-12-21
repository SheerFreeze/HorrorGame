class_name StoryScreen
extends CanvasLayer
## A plain stand-in for the note page and short messages, until the real ones are made.
## The game is paused while a note is open; E closes it.

@export_range(0.5, 20.0, 0.1, "suffix:s") var message_seconds: float = 4.0

var _message_tween: Tween

@onready var _page: Control = $Page
@onready var _title: Label = $Page/Lines/Title
@onready var _text: Label = $Page/Lines/Text
@onready var _message: Label = $Message


func _ready() -> void:
	_page.hide()
	_message.modulate.a = 0.0
	Progress.note_opened.connect(_open)
	Progress.message_shown.connect(_show_message)


func _input(event: InputEvent) -> void:
	if not _page.visible:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_page.hide()
		get_tree().paused = false


func _open(title: String, text: String) -> void:
	_title.text = title
	_title.visible = title != ""
	_text.text = text
	# After this key press has passed, or it would close the page again.
	await get_tree().process_frame
	_page.show()
	get_tree().paused = true


func _show_message(text: String) -> void:
	_message.text = text
	if _message_tween != null:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_property(_message, "modulate:a", 1.0, 0.3)
	_message_tween.tween_interval(message_seconds)
	_message_tween.tween_property(_message, "modulate:a", 0.0, 1.0)
