class_name RainSound
extends Node3D
## The sound of the rain, which changes with where the player is.
## Scene: scenes/audio/rain_sound.tscn. Three recordings loop all the time and blend
## into each other. Outside every zone the full outdoor rain plays; the RainZone
## boxes under Zones say how it sounds inside them.

@export_group("Volume")
## Overall loudness of the rain, on top of each zone's own levels.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var volume_db: float = 0.0
## Loudness of the outdoor rain when the player is in no zone.
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var open_air_db: float = 0.0
@export_group("While paused")
## How much quieter the rain is while the game is paused. It keeps playing.
@export_range(-60.0, 0.0, 0.5, "suffix:dB") var paused_db: float = -10.0
## Seconds it takes to drop when the game is paused, and to come back.
@export_range(0.05, 3.0, 0.05, "suffix:s") var paused_fade_time: float = 0.4
@export_group("Tone")
## Takes away more of the hissy top. 0 leaves the recordings as they are (already softened a little).
@export_range(0.0, 24.0, 0.5, "suffix:dB") var softness_db: float = 0.0
## Softness works on everything above this pitch.
@export_range(1000.0, 10000.0, 50.0, "suffix:Hz") var softness_above_hz: float = 3000.0
@export_group("Change")
## Seconds the rain takes to change when the player walks into another place.
@export_range(0.05, 6.0, 0.05, "suffix:s") var blend_time: float = 1.2

const BUS: StringName = &"Rain"
const CLEAR_HZ: float = 20000.0

var _outside_level: float = 0.0
var _inside_level: float = 0.0
var _roof_level: float = 0.0
var _muffle_hz: float = CLEAR_HZ
var _pause_level: float = 1.0
var _zone: RainZone
var _is_first_update: bool = true
var _muffle: AudioEffectLowPassFilter
var _softness: AudioEffectHighShelfFilter
var _query := PhysicsPointQueryParameters3D.new()

@onready var _outside: AudioStreamPlayer = $Outside
@onready var _inside: AudioStreamPlayer = $Inside
@onready var _roof: AudioStreamPlayer = $Roof


func _ready() -> void:
	# Keep playing while the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bus: int = AudioServer.get_bus_index(BUS)
	if bus >= 0:
		_muffle = AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter
		_softness = AudioServer.get_bus_effect(bus, 1) as AudioEffectHighShelfFilter
	else:
		push_warning("RainSound: there is no audio bus called Rain.")
	_query.collide_with_areas = true
	_query.collide_with_bodies = false
	for zone: Node in $Zones.get_children():
		if zone is RainZone:
			_query.collision_mask |= (zone as RainZone).collision_layer


func _physics_process(delta: float) -> void:
	var is_paused: bool = get_tree().paused
	if not is_paused:
		_zone = current_zone()
	var zone: RainZone = _zone
	# Jump straight to the right sound when the game starts, blend after that.
	var step: float = 1.0 if _is_first_update else 1.0 - exp(-3.0 * delta / blend_time)
	_is_first_update = false
	var wanted := Vector3(_level(open_air_db), 0.0, 0.0)
	if zone != null:
		var energies: Vector3 = zone.energies()
		wanted = Vector3(sqrt(energies.x), sqrt(energies.y), sqrt(energies.z))
	_outside_level = lerpf(_outside_level, wanted.x, step)
	_inside_level = lerpf(_inside_level, wanted.y, step)
	_roof_level = lerpf(_roof_level, wanted.z, step)
	# Pitch is heard in steps of doubling, so blend it that way.
	var wanted_hz: float = zone.blended_muffle_hz() if zone != null else CLEAR_HZ
	_muffle_hz = exp(lerpf(log(_muffle_hz), log(wanted_hz), step))

	_pause_level = lerpf(_pause_level, db_to_linear(paused_db) if is_paused else 1.0, 1.0 - exp(-3.0 * delta / paused_fade_time))
	var overall: float = db_to_linear(volume_db) * _pause_level
	_outside.volume_linear = _outside_level * overall
	_inside.volume_linear = _inside_level * overall
	_roof.volume_linear = _roof_level * overall
	if _muffle != null:
		_muffle.cutoff_hz = _muffle_hz
	if _softness != null:
		_softness.cutoff_hz = softness_above_hz
		# Godot's shelf filter cuts twice the decibels its gain says.
		_softness.gain = db_to_linear(-softness_db * 0.5)


## The zone the player's ears are in, or null in the open air.
func current_zone() -> RainZone:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return null
	_query.position = camera.global_position
	var best: RainZone = null
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_point(_query):
		var zone: RainZone = hit["collider"] as RainZone
		if zone != null and (best == null or zone.zone_priority > best.zone_priority):
			best = zone
	return best


func _level(decibels: float) -> float:
	return 0.0 if decibels <= RainZone.SILENT_DB else db_to_linear(decibels)
