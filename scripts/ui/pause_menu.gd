class_name PauseMenu
extends CanvasLayer
## The pause menu. Scene: scenes/ui/pause_menu.tscn. Drop it anywhere in a level:
## the pause key (Esc) freezes the game and frees the mouse, and again resumes.

## How much of the game shows behind the settings. The pause words let more through.
@export_range(0.0, 1.0) var settings_brightness: float = 0.25

var _pause_brightness: float = 1.0

@onready var _choices: VBoxContainer = $Choices
@onready var _resume_button: Button = $Choices/Resume
@onready var _settings_button: Button = $Choices/Settings
@onready var _quit_button: Button = $Choices/Quit
@onready var _settings_menu: SettingsMenu = $SettingsMenu
@onready var _backdrop: ShaderMaterial = $Backdrop.material


func _ready() -> void:
	hide()
	_pause_brightness = _backdrop.get_shader_parameter("brightness")
	_resume_button.pressed.connect(resume)
	_settings_button.pressed.connect(_open_settings)
	_settings_menu.closed.connect(_close_settings)
	_quit_button.pressed.connect(_quit)
	# Pointing at a choice picks it, so only one is ever marked.
	for button: Button in _choices.get_children():
		if not button.disabled:
			button.mouse_entered.connect(button.grab_focus)


## Before the player sees the key, so Esc only ever means the menu.
func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	get_viewport().set_input_as_handled()
	if _settings_menu.visible:
		_settings_menu.close()
	elif visible:
		resume()
	elif not get_tree().paused:
		pause()


func pause() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	_resume_button.grab_focus()


func resume() -> void:
	hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _open_settings() -> void:
	_choices.hide()
	_backdrop.set_shader_parameter("brightness", settings_brightness)
	_settings_menu.open()


func _close_settings() -> void:
	_backdrop.set_shader_parameter("brightness", _pause_brightness)
	_choices.show()
	_settings_button.grab_focus()


func _quit() -> void:
	get_tree().quit()
