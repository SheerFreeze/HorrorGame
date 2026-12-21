class_name FlashlightSounds
extends Node
## The clicks of the player's flashlight, and the battery going in.
## Scene: scenes/audio/flashlight_sounds.tscn, inside flashlight.tscn.

@export_range(-40.0, 12.0, 0.5, "suffix:dB") var button_db: float = -8.0
## Off is the same button, a little lower.
@export_range(-12.0, 12.0, 0.1, "suffix:semitones") var off_pitch: float = -2.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var battery_db: float = -8.0

@onready var _button: AudioStreamPlayer = $Button
## Also heard while the bag has the game paused.
@onready var _battery: AudioStreamPlayer = $Battery


func _ready() -> void:
	var flashlight: Flashlight = get_parent() as Flashlight
	if flashlight == null:
		push_warning("FlashlightSounds has to be a child of the Flashlight.")
		return
	flashlight.toggled.connect(_on_toggled)
	flashlight.charged.connect(_on_charged)


func _on_toggled(is_on: bool) -> void:
	_button.pitch_scale = 1.0 if is_on else pow(2.0, off_pitch / 12.0)
	_button.volume_db = button_db
	_button.play()


func _on_charged() -> void:
	_battery.volume_db = battery_db
	_battery.play()
