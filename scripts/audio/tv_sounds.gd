class_name TvSounds
extends Node3D
## The sounds of a television, heard from where it stands. Scene: scenes/audio/tv_sounds.tscn,
## already inside tv_stand.tscn. The static plays whenever the TV is lit, whoever switched it on,
## and sinks as the picture calms. It knows nothing about scares, so it cannot give one away.

## The hit when a picture comes up. Drop a sound in here; empty is silent.
@export var scare: AudioStream
@export_group("Loudness")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var static_db: float = 0.0
## How far the static sinks in the hush before a picture.
@export_range(0.0, 60.0, 0.5, "suffix:dB") var hush_db: float = 30.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var switch_db: float = -6.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var scare_db: float = 0.0
@export_group("Timing")
## How long the static takes to swell up when the TV comes on.
@export_range(0.0, 2.0, 0.01, "suffix:s") var swell: float = 0.12

const SILENT_DB: float = -60.0
## Long enough not to click.
const CUT_SECONDS: float = 0.02

var _tv: Television
## 0 is silent, 1 is full. Follows the TV being lit.
var _amount: float = 0.0

@onready var _static: AudioStreamPlayer3D = $Static
@onready var _on: AudioStreamPlayer3D = $SwitchOn
@onready var _off: AudioStreamPlayer3D = $SwitchOff
@onready var _scare: AudioStreamPlayer3D = $Scare


func _ready() -> void:
	_tv = get_parent() as Television
	if _tv == null:
		push_warning("TvSounds has to be a child of a Television.")
		set_process(false)
		return
	_tv.lit_changed.connect(_on_lit_changed)
	_tv.picture_shown.connect(_on_picture_shown)
	set_process(false)
	# The TV gets ready after its children, so wait to see if it starts switched on.
	await _tv.ready
	if _tv.is_lit():
		_start_static()


func _process(delta: float) -> void:
	var is_lit: bool = _tv.is_lit()
	_amount = move_toward(_amount, 1.0 if is_lit else 0.0, delta / maxf(swell if is_lit else CUT_SECONDS, 0.001))
	_static.volume_db = maxf(static_db - hush_db * _tv.calm + linear_to_db(_amount), SILENT_DB)
	if _amount <= 0.0 and not is_lit:
		_static.stop()
		set_process(false)


func _on_lit_changed(is_lit: bool) -> void:
	if not is_lit:
		_off.volume_db = switch_db
		_off.play()
		return
	_on.volume_db = switch_db
	_on.play()
	_start_static()


func _start_static() -> void:
	if not _static.playing:
		_amount = 0.0
		_static.volume_db = SILENT_DB
		# Somewhere else in the loop each time.
		_static.play(randf() * _static.stream.get_length())
	set_process(true)


func _on_picture_shown() -> void:
	if scare == null:
		return
	_scare.stream = scare
	_scare.volume_db = scare_db
	_scare.play()
