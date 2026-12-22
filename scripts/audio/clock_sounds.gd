class_name ClockSounds
extends Node3D
## The sounds of the grandfather clock, heard from where it stands.
## Scene: scenes/audio/clock_sounds.tscn, already inside grandfather_clock.tscn.
## The clock decides when; this only plays. Any sound left empty is silent.

@export_group("Sounds")
@export var tick_takes: AudioStream
@export var tock_takes: AudioStream
## One stroke of the bell, with its whole tail.
@export var bell: AudioStream
## The works jamming when it stops dead.
@export var stopping: AudioStream
## Just before it ticks again. The next tick may be enough.
@export var starting: AudioStream
@export_group("Loudness")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var tick_db: float = -4.0
## The recorded tock is softer than the tick.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var tock_db: float = -7.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var bell_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var stop_db: float = -4.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var start_db: float = -8.0
@export_group("Bell")
## When the clock stops dead, a bell that still rings is choked this fast.
@export_range(0.01, 5.0, 0.01, "suffix:s") var choke: float = 0.12

const SILENT_DB: float = -60.0

var _choke_tween: Tween

@onready var _tick: AudioStreamPlayer3D = $Tick
@onready var _bell: AudioStreamPlayer3D = $Bell
@onready var _works: AudioStreamPlayer3D = $Works


func _ready() -> void:
	var clock: GrandfatherClock = get_parent() as GrandfatherClock
	if clock == null:
		push_warning("ClockSounds has to be a child of a GrandfatherClock.")
		return
	clock.ticked.connect(_on_ticked)
	clock.struck.connect(_on_struck)
	clock.stopped.connect(_on_stopped)
	clock.started.connect(_on_started)


func _on_ticked(is_tock: bool) -> void:
	_play(_tick, tock_takes if is_tock else tick_takes, tock_db if is_tock else tick_db)


## Strokes ring over each other: the Bell player has room for several.
func _on_struck(_strokes_left: int) -> void:
	if _choke_tween != null and _choke_tween.is_running():
		_choke_tween.kill()
		_bell.stop()
	_play(_bell, bell, bell_db)


func _on_stopped() -> void:
	_play(_works, stopping, stop_db)
	if not _bell.playing:
		return
	_choke_tween = create_tween()
	_choke_tween.tween_property(_bell, "volume_db", SILENT_DB, choke)
	_choke_tween.tween_callback(_bell.stop)


func _on_started() -> void:
	_play(_works, starting, start_db)


func _play(player: AudioStreamPlayer3D, sound: AudioStream, level_db: float) -> void:
	if sound == null:
		return
	# Setting the stream again would cut off what still rings.
	if player.stream != sound:
		player.stream = sound
	player.volume_db = level_db
	player.play()
