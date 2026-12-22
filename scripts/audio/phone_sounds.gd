class_name PhoneSounds
extends Node3D
## The sounds of one telephone: ringing, the handset, the dead line, and what is on the line.
## Scene: scenes/audio/phone_sounds.tscn, inside the phone scenes.
## The ring and the handset come from the phone; the line is heard at the ear.

## What is heard on the line when something called. Empty: silence.
@export var growl: AudioStream
## The handset going back. Picking it up is the sound on Handset.
@export var hang_up: AudioStream
@export_group("Loudness")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var ring_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var handset_db: float = -12.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var line_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var growl_db: float = 0.0
## Seconds the bell takes to die when the ring is cut off.
@export_range(0.02, 1.0, 0.01, "suffix:s") var choke_seconds: float = 0.25

var _choke: Tween

@onready var _ring: AudioStreamPlayer3D = $Ring
@onready var _handset: AudioStreamPlayer3D = $Handset
@onready var _line: AudioStreamPlayer = $Line
@onready var _growl: AudioStreamPlayer = $Growl
@onready var _pick_up: AudioStream = _handset.stream


func _ready() -> void:
	var phone: Phone = get_parent() as Phone
	if phone == null:
		push_warning("PhoneSounds has to be a child of a Phone.")
		return
	phone.ring_started.connect(_on_ring_started)
	phone.ring_stopped.connect(_on_ring_stopped)
	phone.picked_up.connect(_use_handset.bind(_pick_up))
	phone.put_down.connect(_on_put_down)
	phone.dead_tone_started.connect(_on_dead_tone_started)
	phone.growl_started.connect(_on_growl_started)
	phone.growl_ended.connect(_growl.stop)


func _on_ring_started() -> void:
	if _choke != null:
		_choke.kill()
	_ring.volume_db = ring_db
	_ring.play()


func _on_ring_stopped() -> void:
	_choke = create_tween()
	_choke.tween_property(_ring, "volume_db", -60.0, choke_seconds)
	_choke.tween_callback(_ring.stop)


func _use_handset(sound: AudioStream) -> void:
	_handset.stream = sound
	_handset.volume_db = handset_db
	_handset.play()


func _on_dead_tone_started() -> void:
	_line.volume_db = line_db
	_line.play()


func _on_growl_started() -> void:
	if growl == null:
		return
	_growl.stream = growl
	_growl.volume_db = growl_db
	_growl.play()


func _on_put_down() -> void:
	_line.stop()
	_growl.stop()
	_use_handset(hang_up)
