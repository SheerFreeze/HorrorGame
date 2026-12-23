class_name Heartbeat
extends AudioStreamPlayer
## The player's heart, heard as their sanity goes. Silent until it falls under `starts_below`; slow and soft
## there, faster and a little louder down to none. Scene: inside scenes/audio/sanity_drone.tscn; it reads the
## sanity from its parent, the SanityDrone. The sound in `stream` is one whole beat ("lub-dub").

signal beat

## It starts under this much sanity (0.5 is 50 %).
@export_range(0.0, 1.0, 0.01) var starts_below: float = 0.5
@export_group("Rate")
## Where it starts.
@export_range(20.0, 240.0, 1.0, "suffix:bpm") var slow_bpm: float = 60.0
## With no sanity left.
@export_range(20.0, 240.0, 1.0, "suffix:bpm") var fast_bpm: float = 120.0
@export_group("Loudness")
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var soft_db: float = -14.0
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var loud_db: float = -8.0
## Seconds it takes to come in and to go.
@export_range(0.05, 20.0, 0.05, "suffix:s") var fade_time: float = 3.0

var _presence: float = 0.0
var _until_next: float = 0.0


## How fast it beats now.
func get_bpm() -> float:
	return lerpf(slow_bpm, fast_bpm, _how_far())


func _process(delta: float) -> void:
	var is_on: bool = starts_below > 0.0 and _sanity() < starts_below
	_presence = move_toward(_presence, 1.0 if is_on else 0.0, delta / fade_time)
	if _presence == 0.0:
		_until_next = 0.0
		return
	_until_next -= delta
	if _until_next <= 0.0:
		_until_next += 60.0 / get_bpm()
		volume_linear = _presence * db_to_linear(lerpf(soft_db, loud_db, _how_far()))
		play()
		beat.emit()


## 0 where it starts, 1 with no sanity left.
func _how_far() -> float:
	return clampf(inverse_lerp(starts_below, 0.0, _sanity()), 0.0, 1.0) if starts_below > 0.0 else 0.0


func _sanity() -> float:
	var drone: SanityDrone = get_parent() as SanityDrone
	return drone.get_sanity() if drone != null else 1.0
