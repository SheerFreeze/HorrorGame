extends Node3D
## Makes lightning strike near and far, outdoors, indoors and in the cellar, and measures the thunder.
## Run headless, in real time: godot --headless --path . res://tests/thunder_check.tscn

var _failed: int = 0
var _capture := AudioEffectCapture.new()

@onready var _thunder: Thunder = $RainSound/Thunder
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(70.0).timeout.connect(func() -> void: get_tree().quit(1))
	_capture.buffer_length = 4.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Thunder"), _capture)
	# Only the ones asked for here.
	_thunder.shortest_wait = 500.0
	_thunder.longest_wait = 600.0
	_thunder._wait = 500.0

	var waits: Array[float] = []
	var metres: Array[float] = []
	_thunder.shortest_wait = 60.0
	_thunder.longest_wait = 180.0
	for i: int in 4000:
		waits.append(_thunder.next_wait())
		metres.append(_thunder.roll_metres())
	_thunder.shortest_wait = 500.0
	_thunder.longest_wait = 600.0
	_say(waits.min() >= 60.0 and waits.max() <= 180.0, "one comes every %.0f to %.0f s" % [waits.min(), waits.max()])
	_say(metres.min() >= 0.0 and metres.max() <= 1715.0, "between %.0f and %.0f m away: at most %.1f s after the flash" % [metres.min(), metres.max(), metres.max() / 343.0])
	var close: float = metres.filter(func(m: float) -> bool: return m < _thunder.close_within).size() / 40.0
	var far: float = metres.filter(func(m: float) -> bool: return m >= _thunder.medium_within).size() / 40.0
	_say(close > 5.0 and close < 25.0 and far > 35.0, "%.0f %% are close, %.0f %% far" % [close, far])

	var flash: Dictionary = {}
	_thunder.lightning_struck.connect(func(place: Vector3, m: float, seconds: float, hits: bool) -> void:
		flash.merge({"place": place, "metres": m, "seconds": seconds, "hits": hits, "at": Time.get_ticks_msec()}, true))
	var heard_at: Array[int] = [0]
	_thunder.thundered.connect(func(_m: float) -> void: heard_at[0] = Time.get_ticks_msec())

	# From here always the same take, so loudness can be compared.
	var take: AudioStream = _thunder.close_takes[0]
	_thunder.close_takes = [take] as Array[AudioStream]
	_thunder.medium_takes = [take] as Array[AudioStream]
	_thunder.distant_takes = [take] as Array[AudioStream]
	await get_tree().create_timer(0.3).timeout
	var near_out: float = await _strike("outside, right here", 0.0, 1.5)
	_say(flash.hits and is_zero_approx(flash.seconds), "  flash and thunder together, and it hits the ground")
	_say(_thunder.get_cutoff_hz() > 15000.0, "  nothing taken away (%.0f Hz)" % _thunder.get_cutoff_hz())
	_stop()
	await _strike("outside, 343 m", 343.0, 2.5)
	_say(absf((heard_at[0] - int(flash.at)) / 1000.0 - 1.0) < 0.25, "  the thunder came %.2f s after the flash" % ((heard_at[0] - int(flash.at)) / 1000.0))
	_say(absf(Vector2(flash.place.x - _camera.position.x, flash.place.z - _camera.position.z).length() - 343.0) < 1.0 and is_zero_approx(flash.place.y), "  the place is 343 m off, on the ground")
	_stop()
	_thunder.farthest = 686.0   # so the farthest one does not take 5 s of this check
	var far_out: float = await _strike("outside, the farthest", 686.0, 4.0)
	_say(not flash.hits, "  that one does not hit the ground")
	_say(far_out < near_out - 6.0, "  far is quieter than near (%.1f against %.1f)" % [far_out, near_out])
	_say(absf(_thunder.get_cutoff_hz() - _thunder.far_hz) < 50.0, "  and duller: %.0f Hz" % _thunder.get_cutoff_hz())
	_stop()
	_thunder.farthest = 1715.0

	var hz: Dictionary[String, float] = {}
	var loud: Dictionary[String, float] = {}
	for place: Array in [["upstairs", Vector3(28.5, 6.6, 16.0)], ["downstairs", Vector3(28.5, 1.6, 16.0)], ["cellar", Vector3(28.5, -1.6, 16.0)], ["front porch", Vector3(28.5, 2.0, 36.0)]]:
		_camera.position = place[1]
		_thunder._is_first_update = true
		await get_tree().create_timer(0.2).timeout
		loud[place[0]] = await _strike("%s, right here" % place[0], 0.0, 1.5)
		hz[place[0]] = _thunder.get_cutoff_hz()
		print("      low-pass %.0f Hz, bus %.1f dB" % [hz[place[0]], AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Thunder"))])
		_stop()
	_say(is_equal_approx(hz["upstairs"], 1200.0) and is_equal_approx(hz["downstairs"], 700.0) and is_equal_approx(hz["cellar"], 180.0), "each place has its own low-pass")
	_say(hz["front porch"] > 15000.0, "the porch counts as outside")
	_say(loud["cellar"] < loud["downstairs"] and loud["downstairs"] < near_out, "the cellar is quietest, then downstairs, then outside")
	_say(loud["cellar"] > -50.0, "but it still comes through in the cellar (%.1f dBFS)" % loud["cellar"])
	# A place where no rain is heard at all: none of the thunder either.
	var deep := RainZone.new()
	deep.collision_layer = 1024
	deep.collision_mask = 0
	deep.zone_priority = 3
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(10, 10, 10)
	deep.add_child(shape)
	add_child(deep)
	deep.position = Vector3(28.5, -200.0, 16.0)
	_camera.position = deep.position
	_thunder._is_first_update = true
	await get_tree().create_timer(0.3).timeout
	# The capture sits before the bus fader, so the fader is what is read here.
	var fader: float = AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Thunder"))
	_say(_thunder.get_parent().current_zone() == deep and fader < -70.0, "far under the earth, where no rain is heard, no thunder either (bus %.0f dB)" % fader)
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _stop() -> void:
	for player: AudioStreamPlayer in [_thunder.get_node("First"), _thunder.get_node("Second")]:
		player.stop()
	await get_tree().create_timer(0.1).timeout


func _say(good: bool, what: String) -> void:
	print("%s %s" % ["CHK " if good else "FAIL", what])
	if not good:
		_failed += 1


## Strikes there and returns the loudness (dBFS RMS) of what is heard in that many seconds.
func _strike(label: String, metres: float, seconds: float) -> float:
	_capture.clear_buffer()
	_thunder.strike(metres)
	await get_tree().create_timer(seconds).timeout
	var frames: PackedVector2Array = _capture.get_buffer(_capture.get_frames_available())
	var energy: float = 0.0
	var peak: float = 0.0
	for frame: Vector2 in frames:
		energy += (frame.x * frame.x + frame.y * frame.y) * 0.5
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	var rms: float = maxf(linear_to_db(sqrt(energy / maxi(frames.size(), 1))), -99.0)
	var good: bool = rms > -60.0
	# The capture sits before the bus fader: add it to get what goes on to the mix.
	rms += AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Thunder"))
	print("%s %-28s RMS %6.1f  peak %6.1f dBFS" % ["CHK " if good else "FAIL", label, rms, maxf(linear_to_db(peak), -99.0) + AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Thunder"))])
	if not good:
		_failed += 1
	return rms
