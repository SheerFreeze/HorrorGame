extends Node3D
## Plays the tape recorder once and checks that the tape slows down with the reels and cuts off.
## Run headless: godot --headless --path . res://tests/tape_check.tscn

var _failed: int = 0
var _capture := AudioEffectCapture.new()

@onready var _recorder: TapePlayer = $TapePlayer
@onready var _sounds: TapeSounds = $TapePlayer/TapeSounds
@onready var _tape: AudioStreamPlayer3D = $TapePlayer/Tape


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(60.0).timeout.connect(func() -> void: get_tree().quit(1))
	_capture.buffer_length = 3.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"), _capture)
	_sounds.wow = 0.0
	_sounds.flutter = 0.0
	var length: float = _tape.stream.get_length()
	_say(_tape.bus == &"Tape" and length > 5.0, "the recording is on the recorder, on the bus Tape (%.1f s)" % length)
	_say(await _hear(0.5) < -70.0, "silent before play")
	var lines: Array[String] = []
	Progress.message_shown.connect(func(text: String) -> void: lines.append(text))
	_sounds.still_a_stand_in = true
	_recorder.click()
	_say(await _hear(0.4) > -60.0, "its click to be found by is heard")
	_capture.clear_buffer()
	_recorder.interact(null)
	_say(await _hear(0.4) > -45.0, "the play button is heard")
	_say(($TapePlayer/TapeSounds/Motor as AudioStreamPlayer3D).playing, "the motor runs")
	await get_tree().create_timer(length * 0.25 - 0.4).timeout
	_say(is_equal_approx(_tape.pitch_scale, 1.0), "full speed in the first half (%.2f)" % _tape.pitch_scale)
	_say(await _hear(1.0) > -50.0, "the tape is heard")
	await get_tree().create_timer(length * 0.5 - 1.0).timeout
	var expected: float = lerpf(1.0, _sounds.final_speed, 0.5)
	_say(absf(_tape.pitch_scale - expected) < 0.05, "three quarters in it runs at %.2f (wanted about %.2f)" % [_tape.pitch_scale, expected])
	_sounds.wow = 2.0
	await get_tree().create_timer(length * 0.2).timeout
	_say(_tape.pitch_scale > 0.1 and _tape.pitch_scale < 0.45, "near the end, with wobble, it runs at %.2f" % _tape.pitch_scale)
	_capture.clear_buffer()
	await get_tree().create_timer(length * 0.05 + 0.5).timeout
	_say(not _recorder.is_playing and not _tape.playing and not ($TapePlayer/TapeSounds/Motor as AudioStreamPlayer3D).playing, "it has cut off, the motor too")
	await get_tree().create_timer(1.0).timeout
	_say(await _hear(0.5) < -70.0, "silent after the cut-off")
	_say(lines.size() == 2 and lines[0].contains("family") and lines[1].contains("slows"), "both test lines about the family were shown (%d)" % lines.size())
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _say(good: bool, what: String) -> void:
	print("%s %s" % ["CHK " if good else "FAIL", what])
	if not good:
		_failed += 1


## RMS in dBFS over these seconds.
func _hear(seconds: float) -> float:
	_capture.clear_buffer()
	await get_tree().create_timer(seconds).timeout
	var frames: PackedVector2Array = _capture.get_buffer(_capture.get_frames_available())
	var energy: float = 0.0
	for frame: Vector2 in frames:
		energy += (frame.x * frame.x + frame.y * frame.y) * 0.5
	var level: float = maxf(linear_to_db(sqrt(energy / maxi(frames.size(), 1))), -199.0)
	print("    heard %.1f dBFS RMS" % level)
	return level
