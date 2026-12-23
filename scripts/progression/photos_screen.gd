class_name PhotosScreen
extends CanvasLayer
## The photos from the box, held up one at a time: the four sides of the house at night.
## Scene: scenes/progression/photos_screen.tscn, once in the route. The game keeps running.

signal opened
signal closed
## Another photo was put on top.
signal turned(side: int)

## Walking further than this from where it was opened puts them away.
@export_range(0.5, 5.0, 0.1, "suffix:m") var walk_off: float = 1.5

var _player: PlayerController
var _opened_at: Vector3

@onready var _photo: HousePhoto = $Screen/Photo
@onready var _hint: Label = $Screen/Hint
@onready var _count: Label = $Screen/Count


func _ready() -> void:
	hide()
	add_to_group(&"house_photos")
	($Screen/Next as Button).pressed.connect(turn.bind(1))
	($Screen/Back as Button).pressed.connect(turn.bind(-1))


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed("move_right"):
		turn(1)
	elif event.is_action_pressed("move_left"):
		turn(-1)


func _process(_delta: float) -> void:
	if visible and _player != null and _player.global_position.distance_to(_opened_at) > walk_off:
		close()


## The next photo (1) or the one before (-1).
func turn(by: int) -> void:
	_photo.side = posmod(_photo.side + by, 4) as HousePhoto.Face
	_count.text = "%d / 4" % (_photo.side + 1)
	turned.emit(_photo.side)


func open() -> void:
	_hint.text = "%s   Put them away" % Settings.key_name("interact")
	_count.text = "%d / 4" % (_photo.side + 1)
	_photo.queue_redraw()
	_player = Progress.find_player(Progress.level_of(self))
	if _player != null:
		_opened_at = _player.global_position
		_player.get_node("HUD").hide()
	# The pause key closes screens in this group before it pauses.
	add_to_group(&"open_screen")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	opened.emit()


func close() -> void:
	if not visible:
		return
	hide()
	if _player != null and is_instance_valid(_player):
		_player.get_node("HUD").show()
	remove_from_group(&"open_screen")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()
