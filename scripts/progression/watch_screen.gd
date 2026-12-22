class_name WatchScreen
extends CanvasLayer
## The stopped watch from the drain, held up to look at. Its hands show the time the
## grandfather clock has to be set to; nothing writes it out.
## Scene: scenes/progression/watch_screen.tscn, once in the route. The game keeps running.
## The time is rolled once a game and stays the same after dying.

signal opened
signal closed

## The time is kept in Progress under this name.
@export var time_id: StringName = &"clock_puzzle_time"
## Walking further than this from where it was opened puts it away.
@export_range(0.5, 5.0, 0.1, "suffix:m") var walk_off: float = 1.5

var _player: PlayerController
var _opened_at: Vector3

@onready var _face: DialFace = $Screen/Face
@onready var _hint: Label = $Screen/Hint


## The time on the watch: x the hour (1 to 12), y the minute (a step of five). Never a
## time the clocks of the house pass through by themselves in the night.
static func time_for(id: StringName = &"clock_puzzle_time") -> Vector2i:
	var kept: Variant = Progress.value_of(id)
	if kept == null:
		var hours: Array[int] = [7, 8, 9, 10, 11, 12, 1]
		kept = hours.pick_random() * 60 + randi_range(0, 11) * 5
		Progress.remember_value(id, kept)
	return Vector2i(int(kept) / 60, int(kept) % 60)


func _ready() -> void:
	hide()
	add_to_group(&"watch_screen")
	var time: Vector2i = time_for(time_id)
	_face.set_hands(time.x, time.y)


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close()


func _process(_delta: float) -> void:
	if visible and _player != null and _player.global_position.distance_to(_opened_at) > walk_off:
		close()


func open() -> void:
	_hint.text = Settings.key_name("interact") + "   Put it away"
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
