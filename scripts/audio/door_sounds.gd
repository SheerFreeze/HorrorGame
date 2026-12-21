class_name DoorSounds
extends Node3D
## The sounds of one door, heard from where the door is. Scene: scenes/audio/door_sounds.tscn,
## already inside scenes/props/door.tscn, so every door has it.
## Opening: the knob, then the hinge while the door swings. Closing: the hinge, then the
## door meets its frame. Locked: one rattle for each try.

@export_group("Takes")
@export var knob_takes: AudioStreamRandomizer
@export var creak_takes: AudioStreamRandomizer
@export var close_takes: AudioStreamRandomizer
## Used when the door is set to Heavy.
@export var heavy_close_takes: AudioStreamRandomizer
@export var locked_takes: AudioStreamRandomizer
@export_group("Loudness")
## All sounds of the door, on top of the values below.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var volume_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var knob_db: float = -8.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var creak_db: float = -12.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var close_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var locked_db: float = -4.0
@export_group("Creak")
## How often the hinge creaks: 0 never, 1 every time.
@export_range(0.0, 1.0, 0.05) var creak_chance: float = 0.65
## The hinge starts this long after the knob.
@export_range(0.0, 1.0, 0.01, "suffix:s") var creak_delay: float = 0.1
## How fast the creak dies away once the door stops.
@export_range(0.01, 2.0, 0.01, "suffix:s") var creak_fade: float = 0.2
## Every door keeps its own creak pitch, up to this far from the recording.
@export_range(0.0, 12.0, 0.1, "suffix:semitones") var door_pitch_spread: float = 2.0

const SILENT_DB: float = -60.0

var _door: Door
var _creak_tween: Tween

@onready var _knob: AudioStreamPlayer3D = $Knob
@onready var _hinge: AudioStreamPlayer3D = $Hinge
@onready var _frame: AudioStreamPlayer3D = $Frame


func _ready() -> void:
	_door = get_parent() as Door
	if _door == null:
		push_warning("DoorSounds has to be a child of a Door.")
		return
	_knob.position.x = _door.width - 0.07
	_frame.position.x = _door.width * 0.5
	# The same every time the game starts, because it comes from where the door stands.
	var own_pitch: float = randf_from(_door.global_position) * door_pitch_spread
	_hinge.pitch_scale = pow(2.0, own_pitch / 12.0)
	_door.swing_started.connect(_on_swing_started)
	_door.swing_ended.connect(_on_swing_ended)
	_door.rattled.connect(func() -> void: _play(_knob, locked_takes, locked_db))


## A fixed number from -1 to 1 for a place.
static func randf_from(point: Vector3) -> float:
	var generator := RandomNumberGenerator.new()
	generator.seed = hash(Vector3i(point * 10.0))
	return generator.randf_range(-1.0, 1.0)


func _on_swing_started(from_shut: bool) -> void:
	if from_shut:
		_play(_knob, knob_takes, knob_db)
	_stop_creak_tween()
	_hinge.stop()
	if randf() > creak_chance:
		return
	_creak_tween = create_tween()
	_creak_tween.tween_interval(creak_delay if from_shut else 0.0)
	_creak_tween.tween_callback(_play.bind(_hinge, creak_takes, creak_db))


func _on_swing_ended(is_shut: bool) -> void:
	_stop_creak_tween()
	if _hinge.playing:
		_creak_tween = create_tween()
		_creak_tween.tween_property(_hinge, "volume_db", SILENT_DB, creak_fade).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		_creak_tween.tween_callback(_hinge.stop)
	if is_shut:
		_play(_frame, heavy_close_takes if _door.heavy else close_takes, close_db)


func _stop_creak_tween() -> void:
	if _creak_tween != null:
		_creak_tween.kill()


func _play(player: AudioStreamPlayer3D, takes: AudioStreamRandomizer, level_db: float) -> void:
	player.stream = takes
	player.volume_db = volume_db + level_db
	player.play()
