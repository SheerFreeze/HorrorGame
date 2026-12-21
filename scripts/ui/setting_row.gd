class_name SettingRow
extends HBoxContainer
## One line on the settings screen. Pick the setting with Group and Key in the
## Inspector; the names are in scripts/autoload/settings.gd.

@export var group: String = "sound"
@export var key: String = "master"
@export var caption: String = "":
	set(value):
		caption = value
		if is_node_ready():
			_caption_label.text = value

const FADED: float = 0.75

@onready var _caption_label: Label = $Caption


func _ready() -> void:
	_caption_label.text = caption
	var target: Control = _focus_target()
	target.focus_entered.connect(_mark.bind(true))
	target.focus_exited.connect(_mark.bind(false))
	mouse_entered.connect(target.grab_focus)
	for child: Node in find_children("*", "Control", true, false):
		(child as Control).mouse_entered.connect(target.grab_focus)
	Settings.changed.connect(_on_setting_changed)
	_mark(false)
	_show_value()


## A thin line beside the row you are on, like the rest of the menu.
func _draw() -> void:
	if _focus_target().has_focus():
		draw_rect(Rect2(-28.0, 0.0, 2.0, size.y), Color(0.96, 0.95, 0.91))


## The part of the row that the arrow keys work on.
func _focus_target() -> Control:
	return self


func _show_value() -> void:
	pass


func _mark(is_on: bool) -> void:
	modulate.a = 1.0 if is_on else FADED
	queue_redraw()


func _on_setting_changed(changed_group: String, changed_key: String) -> void:
	if changed_group == group and changed_key == key:
		_show_value()
