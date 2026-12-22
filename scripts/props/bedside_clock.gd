class_name BedsideClock
extends Node3D
## A small clock with lit numbers that can be read in the dark. It keeps time from what it
## is set to; `set_time(hour, minute)` sets it from outside, like the grandfather clock.

@export_range(1, 12) var hour: int = 2
@export_range(0, 59) var minute: int = 30
## Off: it always shows the same time.
@export var runs: bool = true

var _seconds: float = 0.0

@onready var _digits: Label3D = $Digits


func _ready() -> void:
	set_time(hour, minute)


func _process(delta: float) -> void:
	if not runs:
		return
	_seconds += delta
	if _seconds >= 60.0:
		_seconds -= 60.0
		var minutes: int = (hour % 12) * 60 + minute + 1
		set_time(minutes / 60, minutes % 60)


func set_time(new_hour: int, new_minute: int) -> void:
	hour = 12 if new_hour % 12 == 0 else new_hour % 12
	minute = clampi(new_minute, 0, 59)
	if _digits != null:
		_digits.text = "%d:%02d" % [hour, minute]
