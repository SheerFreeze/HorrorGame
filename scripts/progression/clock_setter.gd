class_name ClockSetter
extends StaticBody3D
## Lets the player set the hands of the grandfather clock: E on its face shows the face
## close up, either hand is dragged, and stepping back sets the clock. Every setting costs
## sanity and stirs the house, right or wrong, and the clock itself gives no sign: what the
## right time opens is somewhere else. Scene: scenes/progression/clock_setter.tscn, once in
## the route; it finds the clock and puts itself on it. The game keeps running.

## He stepped back with the hands moved.
signal hands_set(hour: int, minute: int, is_right: bool)
signal opened
signal closed

## The clock. Empty takes the first grandfather clock in the level.
@export var clock: NodePath
## The right time is the watch's, kept in Progress under this name.
@export var time_id: StringName = &"clock_puzzle_time"
## Added to Progress when the hands are set to the right time.
@export var right_id: StringName = &"clock_time_set"
@export var prompt: String = "Set the hands"
## Sanity taken each time the hands are set (0 to 1).
@export_range(0.0, 1.0, 0.01) var sanity_cost: float = 0.08
## Something in the house acts by itself each time the hands are set.
@export var stirs_house: bool = true
## Walking further than this from where it was opened lets go of the hands.
@export_range(0.5, 5.0, 0.1, "suffix:m") var walk_off: float = 1.5

var is_open: bool = false

var _clock: Node3D
var _player: PlayerController
var _opened_at: Vector3
var _were_moved: bool = false

@onready var _screen: Control = $Layer/Screen
@onready var _face: DialFace = $Layer/Screen/Face
@onready var _hint: Label = $Layer/Screen/Hint


func _ready() -> void:
	_screen.hide()
	_face.hands_moved.connect(func(_hour: int, _minute: int) -> void: _were_moved = true)
	# Not every node of the level is there yet.
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_clock = get_node_or_null(clock) as Node3D
	if _clock == null:
		var found: Array[Node] = Progress.level_of(self).find_children("*", "GrandfatherClock", true, false)
		_clock = found[0] as Node3D if not found.is_empty() else null
	if _clock == null:
		# No clock in this level: nothing to set.
		collision_layer = 0
		return
	global_transform = _clock.global_transform


func get_prompt() -> String:
	return prompt if _clock != null else ""


func interact(_user: Node3D) -> void:
	if _clock != null:
		open()


func _input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close()


func _process(_delta: float) -> void:
	if is_open and _player != null and _player.global_position.distance_to(_opened_at) > walk_off:
		close()


func open() -> void:
	if is_open or _clock == null:
		return
	is_open = true
	_were_moved = false
	var shown: Vector2i = _clock_time()
	_face.set_hands(shown.x, snappedi(shown.y, _face.minute_step) % 60)
	_hint.text = "Drag a hand        %s   Step back" % Settings.key_name("interact")
	_player = Progress.find_player(Progress.level_of(self))
	if _player != null:
		_opened_at = _player.global_position
		_player.get_node("HUD").hide()
	# The pause key closes screens in this group before it pauses.
	add_to_group(&"open_screen")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_screen.show()
	opened.emit()


## Steps back from the face. If a hand was moved, the clock is set to what they show.
func close() -> void:
	if not is_open:
		return
	is_open = false
	_screen.hide()
	if _player != null and is_instance_valid(_player):
		_player.get_node("HUD").show()
	remove_from_group(&"open_screen")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()
	if _were_moved:
		_set_clock(_face.hour, _face.minute)


func _set_clock(hour: int, minute: int) -> void:
	_clock.call(&"set_time", hour, minute)
	var is_right: bool = Vector2i(hour, minute) == WatchScreen.time_for(time_id)
	hands_set.emit(hour, minute, is_right)
	for node: Node in Progress.level_of(self).find_children("*", "Entity", true, false):
		var entity: Entity = node as Entity
		entity.lose_sanity(sanity_cost)
		if stirs_house:
			entity.stir_house()
	if is_right:
		Progress.add(right_id)


## What the clock shows now: x the hour, y the minute.
func _clock_time() -> Vector2i:
	if _clock.has_method(&"get_minute"):
		return Vector2i(_clock.call(&"get_hour"), _clock.call(&"get_minute"))
	# The clock only gives its hour, so the minute is read from its own count of seconds.
	var seconds: Variant = _clock.get(&"_seconds")
	var minute: int = int(fposmod(float(seconds), 3600.0) / 60.0) if seconds != null else 0
	return Vector2i(_clock.call(&"get_hour"), minute)
