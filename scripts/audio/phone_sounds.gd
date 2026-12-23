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

@export_group("Through a floor")
## The ring as heard from another floor: a low-pass (12 dB per octave) and this much quieter on top.
## The bell is nearly all above 4 kHz, so 4000 Hz alone already makes it about 10 dB quieter; 1200 all but silences it.
@export_range(200.0, 20000.0, 10.0, "exp", "suffix:Hz") var floor_lowpass_hz: float = 4000.0
@export_range(-40.0, 0.0, 0.5, "suffix:dB") var floor_db: float = 0.0
## Metres between the ears and the phone, up or down, where the floor begins to count and where it counts in full.
## On the stairs it is in between, so the ring opens up on the way.
@export_range(0.0, 10.0, 0.1, "suffix:m") var floor_begins: float = 1.5
@export_range(0.0, 10.0, 0.1, "suffix:m") var floor_full: float = 3.5

const BUS: StringName = &"Phone"
const OPEN_HZ: float = 20000.0

var _choke: Tween
var _choke_db: float = 0.0
var _lowpass: AudioEffectLowPassFilter

@onready var _ring: AudioStreamPlayer3D = $Ring
@onready var _handset: AudioStreamPlayer3D = $Handset
@onready var _line: AudioStreamPlayer = $Line
@onready var _growl: AudioStreamPlayer = $Growl
@onready var _pick_up: AudioStream = _handset.stream


func _ready() -> void:
	set_process(false)
	var bus: int = AudioServer.get_bus_index(BUS)
	if bus >= 0:
		_lowpass = AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter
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


## Only while it rings: one phone rings at a time, so they share the filter on the bus.
func _process(_delta: float) -> void:
	_place_ring()


func _place_ring() -> void:
	var amount: float = 0.0
	var ears: Camera3D = get_viewport().get_camera_3d()
	if ears != null:
		var apart: float = absf(ears.global_position.y - global_position.y)
		amount = smoothstep(floor_begins, maxf(floor_full, floor_begins + 0.01), apart)
	_ring.volume_db = ring_db + floor_db * amount + _choke_db
	if _lowpass != null:
		_lowpass.cutoff_hz = OPEN_HZ * pow(floor_lowpass_hz / OPEN_HZ, amount)


func _on_ring_started() -> void:
	if _choke != null:
		_choke.kill()
	_choke_db = 0.0
	_place_ring()
	set_process(true)
	_ring.play()


func _on_ring_stopped() -> void:
	_choke = create_tween()
	_choke.tween_property(self, "_choke_db", -60.0, choke_seconds)
	_choke.tween_callback(_end_ring)


func _end_ring() -> void:
	_ring.stop()
	set_process(false)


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
