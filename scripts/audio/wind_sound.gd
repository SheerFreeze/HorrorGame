class_name WindSound
extends Node
## Wind that rises and falls by itself. Scene: scenes/audio/ambience.tscn.
## It uses the rain's zones: where the outdoor rain is heard, the outdoor wind is too,
## and where the rain is muffled, the wind howling round the house takes over.

@export_group("Volume")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var outside_db: float = -3.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var inside_db: float = -6.0
@export_group("Gusts")
## How much quieter the lulls are than the strongest gusts.
@export_range(0.0, 40.0, 0.5, "suffix:dB") var lull_db: float = 14.0
## About how long one gust and one lull take together.
@export_range(2.0, 120.0, 0.5, "suffix:s") var gust_seconds: float = 22.0
@export_group("Change")
@export_range(0.05, 6.0, 0.05, "suffix:s") var blend_time: float = 1.2

var _rain: RainSound
var _outside_level: float = 0.0
var _inside_level: float = 0.0
var _time: float = 0.0
var _pause_level: float = 1.0
var _energies := Vector3.ZERO
var _noise := FastNoiseLite.new()

@onready var _outside: AudioStreamPlayer = $Outside
@onready var _inside: AudioStreamPlayer = $Inside


func _ready() -> void:
	# Keeps blowing while the game is paused, quieter, like the rain.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_noise.seed = randi()
	_noise.frequency = 1.0
	_noise.fractal_octaves = 2
	for player: AudioStreamPlayer in [_outside, _inside]:
		player.volume_linear = 0.0
		if player.stream != null:
			player.play(randf() * player.stream.get_length())
	# The rain may come later in the level.
	await get_tree().process_frame
	_rain = find_rain(self)


func _process(delta: float) -> void:
	_time += delta
	var step: float = 1.0 - exp(-3.0 * delta / blend_time)
	var is_paused: bool = get_tree().paused
	if not is_paused:
		_energies = zone_energies(_rain)
	var paused_db: float = _rain.paused_db if is_instance_valid(_rain) else -10.0
	_pause_level = lerpf(_pause_level, db_to_linear(paused_db) if is_paused else 1.0, 1.0 - exp(-7.0 * delta))
	var level: float = sqrt(_energies.x + _energies.y + _energies.z)
	# On a porch some of both rains is heard, but the wind there is the outdoor one.
	var is_outdoors: bool = _energies.x > 0.0
	_outside_level = lerpf(_outside_level, level if is_outdoors else 0.0, step)
	_inside_level = lerpf(_inside_level, 0.0 if is_outdoors else level, step)
	var gust: float = db_to_linear(-lull_db * (1.0 - get_gust())) * _pause_level
	_outside.volume_linear = _outside_level * gust * db_to_linear(outside_db)
	_inside.volume_linear = _inside_level * gust * db_to_linear(inside_db)


## 0 in a lull, 1 in the strongest gust.
func get_gust() -> float:
	# The noise seldom goes past 0.5 either way.
	return smoothstep(-0.45, 0.45, _noise.get_noise_1d(_time / gust_seconds))


## Outdoor, muffled and roof rain where the player is, as energy. All outdoors without rain.
static func zone_energies(rain: RainSound) -> Vector3:
	var zone: RainZone = rain.current_zone() if is_instance_valid(rain) else null
	return Vector3(1.0, 0.0, 0.0) if zone == null else zone.energies()


static func find_rain(from: Node) -> RainSound:
	for node: Node in from.get_tree().root.find_children("*", "RainSound", true, false):
		return node as RainSound
	push_warning("No RainSound in this level, so everywhere counts as outdoors.")
	return null
