class_name LightSounds
extends Node3D
## The sounds of one house light: its own switch, and the bulb blowing.
## Scene: scenes/audio/light_sounds.tscn, inside the scenes of the lights.

## One recorded lamp for each place in the lists. Every light keeps the same one.
@export var on_clicks: Array[AudioStream] = []
@export var off_clicks: Array[AudioStream] = []
@export_group("Loudness")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var click_db: float = -4.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var pop_db: float = 0.0

var _light: LightFixture
var _kind: int = 0

@onready var _click: AudioStreamPlayer3D = $Click
@onready var _pop: AudioStreamPlayer3D = $Pop


func _ready() -> void:
	_light = get_parent() as LightFixture
	if _light == null:
		push_warning("LightSounds has to be a child of a LightFixture.")
		return
	# From where it stands, so it is the same every time the game starts.
	_kind = absi(hash(Vector3i(_light.global_position * 10.0)))
	# Not switch_used: the wall switch sends that too, and has its own click.
	_light.used_by_hand.connect(_on_used_by_hand)
	_light.popped.connect(_on_popped)


## Comes just before the light changes, so this is still how it was.
func _on_used_by_hand() -> void:
	var clicks: Array[AudioStream] = off_clicks if _light.is_on else on_clicks
	if clicks.is_empty():
		return
	_click.stream = clicks[_kind % clicks.size()]
	_click.pitch_scale = randf_range(0.98, 1.02)
	_click.volume_db = click_db
	_click.play()


func _on_popped() -> void:
	_pop.volume_db = pop_db
	_pop.play()
