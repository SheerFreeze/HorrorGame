class_name SettingKey
extends SettingRow
## An action and its key. Click it, then press the new key or mouse button; Esc
## leaves it as it was. Scene: scenes/ui/setting_key.tscn. Key is the action's name.

const WAITING: String = "Press a key"
const WHEEL: Array[MouseButton] = [
	MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT,
]

var _is_waiting: bool = false

@onready var _value_label: Label = $Value


func _ready() -> void:
	super()
	focus_exited.connect(_on_focus_exited)


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if event.is_action_pressed("ui_accept") or (click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT):
		accept_event()
		_is_waiting = true
		_show_value()


## While waiting, this row gets every key before the menu does.
func _input(event: InputEvent) -> void:
	if not _is_waiting:
		return
	if not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index in WHEEL:
		return
	var code: int = Settings.key_code(event)
	if code == 0:
		return
	_is_waiting = false
	if not event.is_action("pause"):
		Settings.rebind(key, code)
	_show_value()


## Pointing at something else must not move on while waiting.
func _on_focus_exited() -> void:
	if _is_waiting:
		grab_focus.call_deferred()


func _show_value() -> void:
	var text: String = WAITING if _is_waiting else Settings.key_names(key)
	# A key that changed because of a swap elsewhere lights up for a moment.
	if _value_label.text != "" and _value_label.text != text and not has_focus():
		modulate.a = 1.0
		create_tween().tween_property(self, "modulate:a", FADED, 1.5).set_delay(0.5)
	_value_label.text = text


## One new key can change other rows too.
func _on_setting_changed(changed_group: String, _changed_key: String) -> void:
	if changed_group == group:
		_show_value()
