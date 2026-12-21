class_name SettingsMenu
extends Control
## The settings screen. Scene: scenes/ui/settings_menu.tscn. The groups are on the
## left; each shows the page of the same name on the right.

signal closed

@onready var _groups: VBoxContainer = $Groups
@onready var _pages: Control = $Pages
@onready var _back_button: Button = $Groups/Back


func _ready() -> void:
	hide()
	_back_button.pressed.connect(close)
	for button: Button in _groups.get_children():
		button.mouse_entered.connect(button.grab_focus)
		if button != _back_button:
			button.pressed.connect(_show_page.bind(String(button.name)))
	for page: Control in _pages.get_children():
		var reset_button: Button = page.get_node("Reset")
		reset_button.mouse_entered.connect(reset_button.grab_focus)
		reset_button.pressed.connect(Settings.reset.bind(String(page.name).to_lower()))


func open() -> void:
	show()
	var first: Button = _groups.get_child(0)
	first.button_pressed = true
	first.grab_focus()
	_show_page(String(first.name))


func close() -> void:
	hide()
	closed.emit()


func _show_page(page_name: String) -> void:
	for page: Control in _pages.get_children():
		page.visible = page.name == page_name
