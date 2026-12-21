class_name NotePage
extends CanvasLayer
## A note held up to read. Scene: scenes/ui/note_page.tscn, part of the player.
## The game keeps running behind it, on purpose. The page grows with its words and
## has room for about 15 lines.

## Walking further than this from where the note was opened puts it down.
@export_range(0.5, 5.0, 0.1, "suffix:m") var walk_off: float = 1.5
@export_range(0.0, 1.0, 0.05, "suffix:s") var fade: float = 0.15

var _opened_at: Vector3
var _tween: Tween

@onready var _player: PlayerController = owner as PlayerController
@onready var _screen: Control = $Screen
@onready var _title: Label = $Screen/Side/Paper/Lines/Title
@onready var _text: Label = $Screen/Side/Paper/Lines/Text
@onready var _hint: Label = $Screen/Side/Hint


func _ready() -> void:
	hide()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventMouseButton:
		# A click must not reach the game, or it would fire the gun or catch the mouse.
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if visible and _player.global_position.distance_to(_opened_at) > walk_off:
		close()


func open(title: String, text: String) -> void:
	_title.text = title
	_title.visible = title != ""
	_text.text = text
	_hint.text = Settings.key_name("interact") + "   Put it down"
	_opened_at = _player.global_position
	_player.get_node("HUD").hide()
	# The pause key closes screens in this group before it pauses.
	add_to_group(&"open_screen")
	# Not caught, so the view holds still, and not shown, as there is nothing to click.
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	show()
	if _tween != null:
		_tween.kill()
	_screen.modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(_screen, "modulate:a", 1.0, fade)


func close() -> void:
	hide()
	_player.get_node("HUD").show()
	remove_from_group(&"open_screen")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
