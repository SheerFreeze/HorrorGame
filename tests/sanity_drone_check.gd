extends Node
## Works the sanity drone by hand, with a chase drone beside it, and reads its level.
## Run headless: godot --headless --path . res://tests/sanity_drone_check.tscn

var _failed: int = 0
var _capture := AudioEffectCapture.new()

@onready var _chase: ChaseDrone = $ChaseDrone
@onready var _sanity: SanityDrone = $SanityDrone


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(50.0).timeout.connect(func() -> void: get_tree().quit(1))
	_capture.buffer_length = 3.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), _capture)
	# Only the sanity drone is listened to: the chase drone is on, but makes no sound.
	_chase.stream = null
	_chase.fade_in = 0.2
	_chase.fade_out = 0.2
	_chase.follow_time = 0.05
	_chase.set_distance(40.0)
	_sanity.follow_time = 0.1
	# What is heard is measured with a steady tone in the drone's place: the drone itself swells by 6 dB,
	# so two levels heard at different places in it cannot be compared.
	var drone: AudioStream = _sanity.stream
	_sanity.stream = _steady_tone()
	_expect("its own loudest (dB): in the background", _sanity.full_db, -20.0, -8.0)
	# The rest is measured from 0 dB, where the giving way shows.
	_sanity.full_db = 0.0

	_expect("silent at 100 % sanity (dBFS)", await _at(1.0), -200.0, -70.0)
	_expect("silent at 21 %", await _at(0.21), -200.0, -70.0)
	_expect("playing", 1.0 if _sanity.get_node("Drone").playing else 0.0, 0.0, 0.0)
	var a: float = await _at(0.15)
	var b: float = await _at(0.10)
	var c: float = await _at(0.05)
	var full: float = await _at(0.0)
	_expect("it is in at 15 % (level dB)", _level_at_last, -99.0, 0.0)
	_expect("level at 10 % (dB): half way", await _level(0.10), -6.5, -5.5)
	_expect("level at 0 % (dB): full", await _level(0.0), -0.2, 0.1)
	_expect("heard at 15, 10, 5 and 0 %% it rises: %.1f %.1f %.1f %.1f dBFS" % [a, b, c, full], 1.0 if a < b and b < c and c < full else 0.0, 1.0, 1.0)
	_expect("each step is 3 to 9 dB over the last (smallest step, dB)", minf(b - a, minf(c - b, full - c)), 2.0, 9.0)
	_expect("the tone at full (dBFS RMS)", full, -16.5, -14.5)
	# The drone itself, over a quarter of its length: its swell goes from -11 to -5 dBFS around -14.
	_sanity.stream = drone
	await get_tree().create_timer(0.3).timeout
	_expect("the drone is back and playing", 1.0 if _sanity.get_node("Drone").playing else 0.0, 1.0, 1.0)
	_expect("the drone at full (dBFS RMS)", await _at(0.0), -26.0, -6.0)

	_chase.start()
	await get_tree().create_timer(0.5).timeout
	_expect("a hunt far off changes nothing (dB)", await _level(0.0), -0.3, 0.1)
	_chase.set_distance(1.0)
	var near: float = await _level(0.0)
	_expect("the entity near: it gives way (dB)", near, _chase.near_db - _sanity.under_drone_by_db - 0.2, _chase.near_db - _sanity.under_drone_by_db + 0.2)
	_chase.set_distance(13.5)
	_expect("half way in: between the two (dB)", await _level(0.0), near + 0.3, -0.3)
	_chase.stop()
	_expect("the hunt over: full again (dB)", await _level(0.0), -0.3, 0.1)
	_expect("sanity back over 20 %: silent again (dBFS)", await _at(0.5), -200.0, -70.0)
	_expect("and stopped", 1.0 if _sanity.get_node("Drone").playing else 0.0, 0.0, 0.0)
	AudioServer.remove_bus_effect(AudioServer.get_bus_index("Music"), 0)
	# The heart.
	var heart: Heartbeat = _sanity.get_node("Heartbeat")
	heart.fade_time = 0.1
	var beats: Array[int] = [0]
	heart.beat.connect(func() -> void: beats[0] += 1)
	_sanity.set_sanity(0.6)
	await get_tree().create_timer(2.0).timeout
	_expect("no heartbeat at 60 % (beats in 2 s)", beats[0], 0.0, 0.0)
	_sanity.set_sanity(0.49)
	beats[0] = 0
	await get_tree().create_timer(4.0).timeout
	_expect("just under 50 %: about 60 a minute (beats in 4 s)", beats[0], 4.0, 5.0)
	var soft: float = linear_to_db(heart.volume_linear)
	_expect("and soft (dB)", soft, -14.5, -13.5)
	_sanity.set_sanity(0.25)
	await get_tree().create_timer(1.5).timeout
	_expect("at 25 %: 90 a minute", heart.get_bpm(), 89.0, 91.0)
	_sanity.set_sanity(0.0)
	beats[0] = 0
	await get_tree().create_timer(4.0).timeout
	_expect("at 0 %: about 120 a minute (beats in 4 s)", beats[0], 7.0, 9.0)
	_expect("and louder (dB)", linear_to_db(heart.volume_linear), -8.5, -7.5)
	_sanity.set_sanity(0.8)
	await get_tree().create_timer(1.0).timeout
	beats[0] = 0
	await get_tree().create_timer(2.0).timeout
	_expect("sanity back: the heart is quiet again (beats in 2 s)", beats[0], 0.0, 0.0)
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


var _level_at_last: float = 0.0


func _level(sanity: float) -> float:
	_sanity.set_sanity(sanity)
	await get_tree().create_timer(1.0).timeout
	_level_at_last = _sanity.get_level_db()
	return _level_at_last


## What is heard on the bus (dBFS RMS) at that much sanity, over two seconds.
func _at(sanity: float) -> float:
	await _level(sanity)
	_capture.clear_buffer()
	await get_tree().create_timer(2.0).timeout
	var frames: PackedVector2Array = _capture.get_buffer(_capture.get_frames_available())
	var energy: float = 0.0
	for frame: Vector2 in frames:
		energy += (frame.x * frame.x + frame.y * frame.y) * 0.5
	return maxf(linear_to_db(sqrt(energy / maxi(frames.size(), 1))), -200.0)


## One second of a 200 Hz sine at -15 dBFS RMS, looping.
func _steady_tone() -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(44100 * 2)
	for i: int in 44100:
		data.encode_s16(i * 2, int(sin(TAU * 200.0 * i / 44100.0) * 0.2515 * 32767.0))
	var tone := AudioStreamWAV.new()
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate = 44100
	tone.data = data
	tone.loop_mode = AudioStreamWAV.LOOP_FORWARD
	tone.loop_end = 44100
	return tone


func _expect(what: String, value: float, low: float, high: float) -> void:
	var good: bool = value >= low and value <= high
	print("%s %s: %.1f" % ["CHK " if good else "FAIL", what, value])
	if not good:
		_failed += 1
