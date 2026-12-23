class_name Cellphone
extends CanvasLayer
## He takes out his own phone, once, a moment after something has been done: no signal.
## Then he says a line. Scene: scenes/progression/cellphone.tscn, in the route. The phone
## is a stand-in drawn on the screen; the game keeps running and nothing is taken from the
## player. It is never something the player does.

## The phone comes up.
signal taken_out
## He has seen there is no signal.
signal no_signal_seen
signal put_away

## Remembered under this name, so it happens once.
@export var id: StringName = &"cellphone_tried"
## It happens once this has been done.
@export var needs: StringName = &"hall_thing_dead"
## How long after that he takes it out.
@export_range(0.0, 30.0, 0.1, "suffix:s") var after_seconds: float = 2.5
## The phone is up this long.
@export_range(0.5, 20.0, 0.1, "suffix:s") var shown_seconds: float = 3.5
@export_range(0.05, 3.0, 0.05, "suffix:s") var slide_seconds: float = 0.45
## What he says as he puts it away.
@export_multiline var message: String = ""

var _waited: float = 0.0

@onready var _phone: Control = $Phone


func _ready() -> void:
	_phone.hide()
	if Progress.has(id):
		set_process(false)


func _process(delta: float) -> void:
	if needs != &"" and not Progress.has(needs):
		return
	_waited += delta
	if _waited >= after_seconds:
		set_process(false)
		_try()


func _try() -> void:
	Progress.add(id)
	var rest: float = _phone.position.y
	_phone.position.y = rest + _phone.size.y + 60.0
	_phone.show()
	taken_out.emit()
	var up: Tween = create_tween()
	up.tween_property(_phone, "position:y", rest, slide_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await up.finished
	no_signal_seen.emit()
	await get_tree().create_timer(shown_seconds, false).timeout
	if message != "":
		Progress.message_shown.emit(message)
	var down: Tween = create_tween()
	down.tween_property(_phone, "position:y", rest + _phone.size.y + 60.0, slide_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await down.finished
	_phone.hide()
	_phone.position.y = rest
	put_away.emit()
