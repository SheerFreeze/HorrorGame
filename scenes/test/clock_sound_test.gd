extends Node3D
## For listening to the grandfather clock in the great room, in the rain, without the entity.
## Over and over: it ticks and strikes three, ticks on, stops dead, stands still, and starts again.
## Every second time it stops while it is still striking.

@export var ticking_before: float = 15.0
@export var ticking_after: float = 15.0
@export var standing_still: float = 8.0

@onready var _clock: GrandfatherClock = $Clock


func _ready() -> void:
	$Main/Entity.queue_free()
	var mid_strike: bool = false
	while true:
		_clock.set_time(2, 59)
		# The hands pass that last minute in the time given. The ticks keep their pace.
		_clock.time_speed = 60.0 / ticking_before
		print("CLOCK ticking")
		await _wait(ticking_before)
		_clock.time_speed = 1.0
		print("CLOCK striking three")
		await _wait(3.0 if mid_strike else ticking_after)
		_clock.stop_dead()
		print("CLOCK stopped dead%s" % (", while striking" if mid_strike else ""))
		await _wait(standing_still)
		_clock.start_again()
		mid_strike = not mid_strike


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
