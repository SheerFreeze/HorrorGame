class_name TapeSounds
extends Node3D
## The sound of the old tape recorder: what is on the tape, slowing down with the reels until it
## cuts off, with the wobble and the small speaker of a worn machine, and the machine's own
## button, motor and click. Scene: scenes/audio/tape_sounds.tscn, inside scenes/progression/tape_player.tscn.
## The recording is bounced clean, at normal speed: everything else happens here and on the bus `Tape`.

## What is on the tape. It goes on the recorder's own `Tape` player.
@export var recording: AudioStream
## On while `recording` is not the real thing yet: the recorder's test lines, which say in words what
## will be on the tape, are still shown.
@export var still_a_stand_in: bool = false
@export_group("The machine")
## Empty slots are silent.
@export var button: AudioStream
## A loop: the motor and the hiss while it runs.
@export var motor: AudioStream
@export var stop: AudioStream
## The small click it makes to be found by.
@export var click: AudioStream
@export_group("Loudness")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var tape_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var button_db: float = -6.0
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var motor_db: float = -18.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var stop_db: float = -6.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var click_db: float = -10.0
@export_group("Slowing down")
## The speed it has reached when it cuts off, as a part of full speed. The reels end at 0.15.
@export_range(0.05, 1.0, 0.01) var final_speed: float = 0.15
## Above 1 it holds its speed longer and then drops; below 1 it sags early.
@export_range(0.2, 4.0, 0.05) var slowing_curve: float = 1.0
@export_group("Wobble")
## Slow drift of the speed, up and down by this much.
@export_range(0.0, 5.0, 0.05, "suffix:%") var wow: float = 0.3
@export_range(0.1, 4.0, 0.05, "suffix:Hz") var wow_rate: float = 0.7
## Fast shake of the speed.
@export_range(0.0, 2.0, 0.01, "suffix:%") var flutter: float = 0.1
@export_range(3.0, 20.0, 0.1, "suffix:Hz") var flutter_rate: float = 7.0
## How many times stronger the wobble is when it cuts off.
@export_range(1.0, 10.0, 0.1) var wobble_at_the_end: float = 4.0

var _time: float = 0.0
var _length: float = 1.0
var _recorder: TapePlayer
var _tape: AudioStreamPlayer3D
var _noise := FastNoiseLite.new()

@onready var _button: AudioStreamPlayer3D = $Button
@onready var _motor: AudioStreamPlayer3D = $Motor


func _ready() -> void:
	_recorder = get_parent() as TapePlayer
	if _recorder == null:
		push_warning("TapeSounds: its parent is not a tape recorder.")
		set_process(false)
		return
	_tape = _recorder.get_node("Tape")
	if recording != null:
		_tape.stream = recording
	_tape.bus = &"Tape"
	_tape.unit_size = 4.0
	_tape.max_distance = 40.0
	_tape.attenuation_filter_cutoff_hz = 20500.0
	_noise.seed = randi()
	_noise.frequency = 1.0
	_recorder.play_pressed.connect(_on_play_pressed)
	_recorder.cut_off.connect(_on_cut_off)
	_recorder.slowing_down.connect(_say.bind(1))
	_recorder.clicked.connect(_one_shot.bind(&"click", &"click_db"))


## The speed of the tape right now: 1 is full speed.
func get_speed() -> float:
	if _recorder == null or not _recorder.is_playing:
		return 0.0
	var done: float = _time / _length
	if done < _recorder.slows_from:
		return 1.0
	return lerpf(1.0, final_speed, pow(clampf((done - _recorder.slows_from) / (1.0 - _recorder.slows_from), 0.0, 1.0), slowing_curve))


func _on_play_pressed() -> void:
	_time = 0.0
	_length = _tape.stream.get_length() if _tape.stream != null else _recorder.stand_in_seconds
	_tape.volume_db = tape_db
	_tape.pitch_scale = 1.0
	_one_shot(&"button", &"button_db")
	_say(0)
	if motor != null:
		_motor.stream = motor
		_motor.volume_db = motor_db
		_motor.pitch_scale = 1.0
		_motor.play()


func _say(line: int) -> void:
	if still_a_stand_in and recording != null and line < _recorder.stand_in.size():
		Progress.message_shown.emit(_recorder.stand_in[line])


func _on_cut_off() -> void:
	_motor.stop()
	_tape.pitch_scale = 1.0
	_one_shot(&"stop", &"stop_db")


func _one_shot(slot: StringName, loudness: StringName) -> void:
	var stream: AudioStream = get(slot)
	if stream == null:
		return
	_button.stream = stream
	_button.volume_db = get(loudness)
	_button.play()


func _process(delta: float) -> void:
	if not _recorder.is_playing:
		return
	_time += delta
	var speed: float = get_speed()
	var worn: float = lerpf(1.0, wobble_at_the_end, inverse_lerp(1.0, final_speed, speed)) if final_speed < 1.0 else 1.0
	var wobble: float = (_noise.get_noise_1d(_time * wow_rate) * wow + sin(_time * TAU * flutter_rate) * flutter) * 0.01 * worn
	_tape.pitch_scale = maxf(speed * (1.0 + wobble), 0.01)
	_motor.pitch_scale = maxf(speed, 0.01)
