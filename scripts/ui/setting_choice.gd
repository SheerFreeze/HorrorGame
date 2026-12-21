class_name SettingChoice
extends SettingRow
## A setting you step through with the arrows. Scene: scenes/ui/setting_choice.tscn.
## Shows Off and On, the screen sizes for the resolution, or the names in Names.

## Names for a setting that is a number, from 0 up. Empty for the others.
@export var names: Array[String] = []

@onready var _value_label: Label = $Value
@onready var _previous: Button = $Previous
@onready var _next: Button = $Next


func _ready() -> void:
	super()
	_previous.pressed.connect(_step.bind(-1))
	_next.pressed.connect(_step.bind(1))


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left", true):
		_step(-1)
	elif event.is_action_pressed("ui_right", true):
		_step(1)
	elif event.is_action_pressed("ui_accept"):
		_step(1)
	else:
		return
	accept_event()


func _show_value() -> void:
	var value: Variant = Settings.get_value(group, key)
	if value is bool:
		_value_label.text = "On" if value else "Off"
	elif value is Vector2i:
		_value_label.text = "%d x %d" % [value.x, value.y]
	elif value is int:
		_value_label.text = names[value]


func _step(by: int) -> void:
	var options: Array = [false, true]
	if key == "resolution":
		options = Settings.resolutions()
	elif not names.is_empty():
		options = range(names.size())
	var index: int = options.find(Settings.get_value(group, key))
	# A size saved on another screen is not in the list: start from the largest.
	index = options.size() - 1 if index < 0 else posmod(index + by, options.size())
	Settings.set_value(group, key, options[index])
