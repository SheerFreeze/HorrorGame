class_name SettingSlider
extends SettingRow
## A setting with a slider. Scene: scenes/ui/setting_slider.tscn.

@export var lowest: float = 0.0
@export var highest: float = 100.0

@onready var _slider: HSlider = $Slider
@onready var _value_label: Label = $Value


func _ready() -> void:
	_slider.min_value = lowest
	_slider.max_value = highest
	super()
	_slider.value_changed.connect(_on_slider_moved)


func _focus_target() -> Control:
	return _slider


func _show_value() -> void:
	_slider.set_value_no_signal(Settings.get_value(group, key))
	_value_label.text = str(roundi(_slider.value))


func _on_slider_moved(value: float) -> void:
	Settings.set_value(group, key, value)
