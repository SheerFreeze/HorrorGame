class_name DevSlider
extends HBoxContainer
## One slider in the dev panel. Scene: scenes/dev/dev_slider.tscn.

signal moved(value: float)
signal undone

@onready var _caption: Label = $Caption
@onready var _slider: HSlider = $Slider
@onready var _value: Label = $Value
@onready var _undo: Button = $Undo

var _unit: String = ""


func _ready() -> void:
	_slider.value_changed.connect(_on_slider_moved)
	_undo.pressed.connect(undone.emit)


func setup(caption: String, lowest: float, highest: float, step: float, unit: String) -> void:
	_caption.text = caption
	_unit = unit
	_slider.min_value = lowest
	_slider.max_value = highest
	_slider.step = step


## Shows a value without sending it back. A changed one is yellow and can be undone.
func show_value(value: float, is_changed: bool) -> void:
	_slider.set_value_no_signal(value)
	_value.text = "%s %s" % [String.num(value, 3), _unit]
	modulate = Color(1.0, 0.85, 0.4) if is_changed else Color.WHITE
	_undo.disabled = not is_changed


func _on_slider_moved(value: float) -> void:
	moved.emit(value)
