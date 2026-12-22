extends Node3D
## Runs the grandfather clock and checks what is heard: ticks, the hour, stopping dead, starting again.
## Sounds that are still missing in clock_sounds.tscn are replaced by plain tones, and it says so.
## Run headless: godot --headless --path . res://tests/clock_sounds_check.tscn

var _capture := AudioEffectCapture.new()
var _failed: int = 0
var _ticks: Array[bool] = []
var _strokes: int = 0

@onready var _clock: GrandfatherClock = $Clock
@onready var _sounds: ClockSounds = $Clock/ClockSounds
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(60.0).timeout.connect(func() -> void: get_tree().quit(1))
	_capture.buffer_length = 9.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"), _capture)
	_clock.ticked.connect(func(is_tock: bool) -> void: _ticks.append(is_tock))
	_clock.struck.connect(func(_left: int) -> void: _strokes += 1)
	_fill_empty_slots()
	await _check_ticks()
	await _check_hour()
	await _check_stopping()
	await _check_starting()
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	# Let the players finish, so nothing is left at exit.
	_clock.stop_dead()
	await _wait(1.0)
	get_tree().quit(1 if _failed > 0 else 0)


func _check_ticks() -> void:
	_ticks.clear()
	var peak: float = await _hear("ticking", 4.2)
	var in_turn: bool = true
	for i: int in range(1, _ticks.size()):
		in_turn = in_turn and _ticks[i] != _ticks[i - 1]
	_expect("4 or 5 ticks in 4.2 s", _ticks.size() in [4, 5])
	_expect("tick and tock take turns", in_turn)
	_expect("ticks are heard", peak > -60.0)
	for metres: float in [5.0, 10.0, 20.0]:
		_camera.position.z = metres
		await _hear("ticking at %d m" % metres, 2.1)
	_camera.position.z = 2.0


func _check_hour() -> void:
	# Only the bell, so the ticks do not count as strokes.
	var tick_db: float = _sounds.tick_db
	var tock_db: float = _sounds.tock_db
	_sounds.tick_db = -80.0
	_sounds.tock_db = -80.0
	await _wait(1.1)
	_clock.set_time(2, 59)
	_clock.time_speed = 60.0
	_strokes = 0
	var peak: float = await _hear("three o'clock", 7.0)
	_clock.time_speed = 1.0
	_expect("three strokes at three", _strokes == 3)
	_expect("the bell is heard", peak > -40.0)
	await _until_quiet()
	for metres: float in [10.0, 30.0]:
		_camera.position.z = metres
		_clock.chime(1)
		await _hear("bell at %d m" % metres, 1.0)
	_camera.position.z = 2.0
	await _until_quiet()
	_sounds.tick_db = tick_db
	_sounds.tock_db = tock_db


func _check_stopping() -> void:
	_clock.chime(5)
	await _wait(2.6)
	_ticks.clear()
	_strokes = 0
	_capture.clear_buffer()
	_clock.stop_dead()
	await _wait(0.1)
	_expect("the works are heard jamming", ($Clock/ClockSounds/Works as AudioStreamPlayer3D).playing)
	await _wait(_sounds.choke + 0.2)
	_expect("the bell is choked", not ($Clock/ClockSounds/Bell as AudioStreamPlayer3D).playing)
	await _hear("stopping while it strikes", 0.1, false)
	await _wait(_sounds.stopping.get_length())
	var peak: float = await _hear("stopped", 3.0)
	_expect("dead silence", peak < -80.0)
	_expect("no ticks or strokes", _ticks.is_empty() and _strokes == 0)
	# Story moments may strike a stopped clock, also right after it was choked.
	_clock.chime(1)
	peak = await _hear("struck while stopped", 0.5)
	_expect("a stopped clock can strike", peak > -40.0)
	await _until_quiet()


func _check_starting() -> void:
	_ticks.clear()
	_clock.start_again()
	var peak: float = await _hear("started again", 2.2)
	_expect("it ticks again", _ticks.size() in [2, 3] and peak > -60.0)
	# The bell again at once, while the last stroke is being choked.
	_clock.chime(1)
	await _wait(0.2)
	_clock.stop_dead()
	await _wait(_sounds.choke * 0.5)
	_clock.chime(1)
	await _wait(_sounds.choke + 0.2)
	var bell: AudioStreamPlayer3D = $Clock/ClockSounds/Bell
	_expect("a new stroke is not choked", bell.playing and is_equal_approx(bell.volume_db, _sounds.bell_db))


func _fill_empty_slots() -> void:
	var tones: Dictionary[StringName, Array] = {
		&"tick_takes": [1800.0, 0.05], &"tock_takes": [1400.0, 0.05], &"bell": [220.0, 4.0],
		&"stopping": [500.0, 0.3], &"starting": [700.0, 0.1],
	}
	for slot: StringName in tones:
		if _sounds.get(slot) == null:
			print("CHK %s: empty in the game, a tone stands in" % slot)
			_sounds.set(slot, _make_tone(tones[slot][0], tones[slot][1]))


func _make_tone(hertz: float, seconds: float) -> AudioStreamWAV:
	var rate: int = 48000
	var count: int = int(rate * seconds)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i: int in count:
		data.encode_s16(i * 2, int(12000.0 * sin(TAU * hertz * i / rate) * (1.0 - float(i) / count)))
	var tone := AudioStreamWAV.new()
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate = rate
	tone.data = data
	return tone


func _expect(what: String, is_so: bool) -> void:
	print("%s %s" % ["  ok " if is_so else "FAIL", what])
	if not is_so:
		_failed += 1


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until_quiet() -> void:
	while ($Clock/ClockSounds/Bell as AudioStreamPlayer3D).playing:
		await get_tree().process_frame
	await _wait(0.2)


## Prints the level of each 0.2 s and returns the peak in dBFS.
func _hear(label: String, seconds: float, start_fresh: bool = true) -> float:
	if start_fresh:
		_capture.clear_buffer()
	await _wait(seconds)
	var frames: PackedVector2Array = _capture.get_buffer(_capture.get_frames_available())
	var part: int = int(AudioServer.get_mix_rate() * 0.2)
	var parts: PackedStringArray = []
	var energy: float = 0.0
	var peak: float = 0.0
	for i: int in frames.size():
		energy += (frames[i].x * frames[i].x + frames[i].y * frames[i].y) * 0.5
		peak = maxf(peak, maxf(absf(frames[i].x), absf(frames[i].y)))
		if i % part == part - 1:
			parts.append("%d" % maxf(linear_to_db(sqrt(energy / part)), -99.0))
			energy = 0.0
	var peak_db: float = maxf(linear_to_db(peak), -99.0)
	print("CHK %-26s peak %6.1f | %s" % [label, peak_db, " ".join(parts)])
	return peak_db
