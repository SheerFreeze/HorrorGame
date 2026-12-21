class_name PauseMenu
extends CanvasLayer
## The pause menu. Scene: scenes/ui/pause_menu.tscn. Drop it anywhere in a level:
## the pause key (Esc) freezes the game and frees the mouse, and again resumes.

@onready var _choices: VBoxContainer = $Choices
@onready var _resume_button: Button = $Choices/Resume
@onready var _quit_button: Button = $Choices/Quit


func _ready() -> void:
	hide()
	_resume_button.pressed.connect(resume)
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
	if visible:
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


func _quit() -> void:
	get_tree().quit()
