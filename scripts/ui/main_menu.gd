class_name MainMenu
extends Node3D
## The first screen. Scene: scenes/ui/main_menu.tscn. The real house stands behind the
## words, seen by a camera that drifts slowly. The level loads while the player looks.

@export_file("*.tscn") var level: String = "res://scenes/main.tscn"
@export_group("Camera")
## How far the camera drifts to each side of where it stands.
@export var drift: Vector3 = Vector3(1.6, 0.12, 0.8)
## Seconds for one slow sway, there and back.
@export_range(5.0, 120.0, 1.0, "suffix:s") var drift_time: float = 48.0
@export_group("Fades")
@export_range(0.0, 5.0, 0.1, "suffix:s") var fade_in: float = 2.0
@export_range(0.0, 5.0, 0.1, "suffix:s") var fade_out: float = 1.2
## The rain comes up from this far down to its own volume, evenly in dB.
@export_range(0.0, 15.0, 0.1, "suffix:s") var sound_fade_in: float = 4.0
@export_range(-40.0, 0.0, 0.5, "suffix:dB") var sound_starts_at_db: float = -40.0

var _time: float = 0.0
var _start_place: Vector3
var _shade_fade: Tween

@onready var _camera: Camera3D = $Camera
@onready var _choices: VBoxContainer = $Screen/Choices
@onready var _start_button: Button = $Screen/Choices/Start
@onready var _continue_button: Button = $Screen/Choices/Continue
@onready var _new_game: VBoxContainer = $Screen/NewGame
@onready var _new_game_yes: Button = $Screen/NewGame/Yes
@onready var _new_game_back: Button = $Screen/NewGame/Back
@onready var _settings_button: Button = $Screen/Choices/Settings
@onready var _quit_button: Button = $Screen/Choices/Quit
@onready var _settings_menu: SettingsMenu = $Screen/SettingsMenu
@onready var _settings_shade: ColorRect = $Screen/SettingsShade
@onready var _brightness_slider: Control = $Screen/SettingsMenu/Pages/Display/Brightness/Slider
@onready var _black: ColorRect = $Screen/Black


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_start_place = _camera.position
	_settings_shade.modulate.a = 0.0
	_start_button.pressed.connect(_ask_or_start)
	_continue_button.pressed.connect(_continue)
	_new_game_yes.pressed.connect(_start)
	_new_game_back.pressed.connect(_close_question)
	_continue_button.disabled = not SaveGame.exists()
	_continue_button.focus_mode = Control.FOCUS_NONE if _continue_button.disabled else Control.FOCUS_ALL
	_settings_button.pressed.connect(_open_settings)
	_settings_menu.closed.connect(_close_settings)
	_quit_button.pressed.connect(get_tree().quit)
	# Brightness can only be judged on the house itself, so show it clearly meanwhile.
	_brightness_slider.focus_entered.connect(_fade_shade.bind(0.0))
	_brightness_slider.focus_exited.connect(_fade_shade.bind(1.0))
	for button: Button in _choices.get_children() + [_new_game_yes, _new_game_back]:
		if not button.disabled:
			button.mouse_entered.connect(button.grab_focus)
	# With a saved game, going on is the likely choice.
	(_start_button if _continue_button.disabled else _continue_button).grab_focus()
	ResourceLoader.load_threaded_request(level)
	_fade_sound_in()
	_black.show()
	await _fade_black(0.0, fade_in)
	_black.hide()


func _process(delta: float) -> void:
	_time += delta
	var sway: float = TAU * _time / drift_time
	_camera.position = _start_place + drift * Vector3(sin(sway), sin(sway * 2.0), sin(sway * 0.5))


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	if _settings_menu.visible:
		get_viewport().set_input_as_handled()
		_settings_menu.close()
	elif _new_game.visible:
		get_viewport().set_input_as_handled()
		_close_question()


## A new game wipes the saved one at its first checkpoint, so ask first.
func _ask_or_start() -> void:
	if not SaveGame.exists():
		_start()
		return
	_choices.hide()
	_new_game.show()
	_new_game_back.grab_focus()


func _close_question() -> void:
	_new_game.hide()
	_choices.show()
	_start_button.grab_focus()


func _start() -> void:
	await _leave()
	Inventory.clear()
	Progress.clear()
	SaveGame.delete()
	SaveGame.is_on = true
	get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(level) as PackedScene)


## The saved game goes into Progress; the level then puts everything back from the checkpoint.
func _continue() -> void:
	await _leave()
	Inventory.clear()
	var game: Dictionary = SaveGame.load_game()
	SaveGame.is_on = true
	var saved_level: String = game["level"]
	if saved_level == "" or saved_level == level:
		get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(level) as PackedScene)
	else:
		get_tree().change_scene_to_file(saved_level)


func _leave() -> void:
	# The black now covers the words, so nothing can be clicked twice.
	get_viewport().gui_release_focus()
	_black.show()
	await _fade_black(1.0, fade_out)
	while ResourceLoader.load_threaded_get_status(level) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame


func _open_settings() -> void:
	_choices.hide()
	_fade_shade(1.0)
	_settings_menu.open()


func _close_settings() -> void:
	_choices.show()
	_settings_button.grab_focus()
	_fade_shade(0.0)


func _fade_shade(alpha: float) -> void:
	if _shade_fade != null:
		_shade_fade.kill()
	_shade_fade = create_tween()
	_shade_fade.tween_property(_settings_shade, "modulate:a", alpha, 0.2)


func _fade_sound_in() -> void:
	var rain: Node = get_node_or_null(^"RainSound")
	if rain == null or sound_fade_in <= 0.0:
		return
	var full_db: float = rain.get(&"volume_db")
	rain.set(&"volume_db", full_db + sound_starts_at_db)
	create_tween().tween_property(rain, "volume_db", full_db, sound_fade_in)


func _fade_black(alpha: float, time: float) -> void:
	var fade: Tween = create_tween()
	fade.tween_property(_black, "modulate:a", alpha, time)
	await fade.finished
