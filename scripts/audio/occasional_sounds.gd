class_name OccasionalSounds
extends Node
## Now and then one sound from somewhere around the player, for example a creak in the
## house or an animal in the woods. Used in scenes/audio/ambience.tscn.

signal sounded(place: Vector3)

@export var takes: AudioStream
## The chance each time that nothing comes, so it never becomes a rhythm.
@export_range(0.0, 1.0, 0.05) var skip_chance: float = 0.15
@export_range(1.0, 600.0, 0.5, "suffix:s") var shortest_wait: float = 25.0
@export_range(1.0, 600.0, 0.5, "suffix:s") var longest_wait: float = 80.0
@export_group("Loudness")
## -60 means never, when the player is in the open or on a porch.
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var outdoors_db: float = -60.0
## -60 means never, when the player is in a building.
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var indoors_db: float = 0.0
## Each one is up to this much quieter.
@export_range(0.0, 24.0, 0.5, "suffix:dB") var quieter_db: float = 6.0
@export_group("Place")
@export_range(0.0, 200.0, 0.5, "suffix:m") var nearest: float = 5.0
@export_range(0.0, 200.0, 0.5, "suffix:m") var farthest: float = 14.0
## Height above the player's ears.
@export_range(-20.0, 20.0, 0.5, "suffix:m") var lowest: float = -2.0
@export_range(-20.0, 20.0, 0.5, "suffix:m") var highest: float = 4.0

const NEVER_DB: float = -60.0

var _rain: RainSound
var _wait_left: float = 0.0

@onready var _player: AudioStreamPlayer3D = $Player


func _ready() -> void:
	_wait_again()
	await get_tree().process_frame
	_rain = WindSound.find_rain(self)


func _process(delta: float) -> void:
	_wait_left -= delta
	if _wait_left > 0.0:
		return
	_wait_again()
	if randf() >= skip_chance:
		sound_now()


## Nothing for this long, for moments that must stay silent.
func hush(seconds: float) -> void:
	_wait_left = maxf(_wait_left, seconds)


## Plays one straight away. False if nothing may be heard here.
func sound_now() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var level_db: float = outdoors_db if is_outdoors() else indoors_db
	if camera == null or takes == null or level_db <= NEVER_DB or _player.playing:
		return false
	var away: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(nearest, farthest)
	_player.global_position = camera.global_position + away + Vector3.UP * randf_range(lowest, highest)
	_player.stream = takes
	_player.volume_db = level_db - randf() * quieter_db
	_player.play()
	sounded.emit(_player.global_position)
	return true


func is_outdoors() -> bool:
	return WindSound.zone_energies(_rain).x > 0.0


func _wait_again() -> void:
	_wait_left = randf_range(shortest_wait, maxf(shortest_wait, longest_wait))
