class_name PauseMenu
extends CanvasLayer
## The pause menu. Scene: scenes/ui/pause_menu.tscn. Drop it anywhere in a level:
## the pause key (Esc) freezes the game and frees the mouse, and again resumes.

## How much of the game shows behind the settings. The pause words let more through.
@export_range(0.0, 1.0) var settings_brightness: float = 0.25
@export_file("*.tscn") var main_menu: String = "res://scenes/ui/main_menu.tscn"

var _pause_brightness: float = 1.0
var _fade: Tween

@onready var _choices: VBoxContainer = $Choices
@onready var _resume_button: Button = $Choices/Resume
@onready var _settings_button: Button = $Choices/Settings
@onready var _main_menu_button: Button = $Choices/MainMenu
@onready var _quit_button: Button = $Choices/Quit
@onready var _settings_menu: SettingsMenu = $SettingsMenu
@onready var _backdrop: ColorRect = $Backdrop
@onready var _backdrop_material: ShaderMaterial = _backdrop.material
@onready var _brightness_slider: Control = $SettingsMenu/Pages/Display/Brightness/Slider


func _ready() -> void:
	hide()
	_pause_brightness = _backdrop_material.get_shader_parameter("brightness")
	_resume_button.pressed.connect(resume)
	_settings_button.pressed.connect(_open_settings)
	_settings_menu.closed.connect(_close_settings)
	_main_menu_button.pressed.connect(_leave)
	_quit_button.pressed.connect(_quit)
	# Brightness can only be judged on the game itself, so show it clearly meanwhile.
	_brightness_slider.focus_entered.connect(_fade_backdrop.bind(0.0))
	_brightness_slider.focus_exited.connect(_fade_backdrop.bind(1.0))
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
		# An open screen, such as the bag, closes first.
		var screen: Node = get_tree().get_first_node_in_group(&"open_screen")
		if screen != null:
			screen.call("close")
		else:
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
	_backdrop_material.set_shader_parameter("brightness", settings_brightness)
	_settings_menu.open()


func _close_settings() -> void:
	_backdrop_material.set_shader_parameter("brightness", _pause_brightness)
	_choices.show()
	_settings_button.grab_focus()


func _fade_backdrop(alpha: float) -> void:
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_backdrop, "modulate:a", alpha, 0.2)


func _leave() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(main_menu)


func _quit() -> void:
	get_tree().quit()
