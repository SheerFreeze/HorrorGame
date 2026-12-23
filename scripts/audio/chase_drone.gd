class_name ChaseDrone
extends Node
## The drone of a chase. It is dark and quiet while the entity is far and opens up as it comes close:
## a low-pass on the bus `Chase` follows the distance. Scene: scenes/audio/chase_drone.tscn, inside the entity.
## It plays while its parent, the entity, has a body and is after the player. Anything else can work it with `start()`, `stop()`
## and `set_distance()`.

## The drone itself: a loop. Empty is silent.
@export var stream: AudioStream:
	set(value):
		stream = value
		if is_node_ready():
			_drone.stream = value
## On: it plays from the moment the entity has taken form, also while it still wanders and searches.
## Off: only while it chases.
@export var before_it_sees_you: bool = true
@export_group("Loudness")
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var near_db: float = -1.5
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var far_db: float = -16.0
@export_group("Filter")
## Low-pass cutoff while the entity is far, and while it is near. In between it moves in octaves, not in Hz.
@export_range(20.0, 20000.0, 1.0, "exp", "suffix:Hz") var far_hz: float = 150.0
@export_range(20.0, 20000.0, 1.0, "exp", "suffix:Hz") var near_hz: float = 20000.0
## How early the filter opens on the way in: 1 is even, lower opens sooner, higher keeps it dark until the end.
@export_range(0.2, 3.0, 0.05) var opening_curve: float = 0.6
## The peak at the cutoff: 0.5 is flat, 1 rings.
@export_range(0.1, 1.0, 0.01) var resonance: float = 0.7
@export_group("Distance")
@export_range(0.0, 100.0, 0.5, "suffix:m") var near_metres: float = 2.0
@export_range(0.0, 100.0, 0.5, "suffix:m") var far_metres: float = 25.0
@export_group("Change")
@export_range(0.05, 20.0, 0.05, "suffix:s") var fade_in: float = 1.5
@export_range(0.05, 20.0, 0.05, "suffix:s") var fade_out: float = 4.0
## How fast the filter follows the distance.
@export_range(0.02, 5.0, 0.01, "suffix:s") var follow_time: float = 0.4

const HUNTING: Array[Entity.State] = [Entity.State.WANDER, Entity.State.INVESTIGATE, Entity.State.SEARCH]

var _on: bool = false
var _level: float = 0.0
var _closeness: float = 0.0
var _distance: float = -1.0
var _filter: AudioEffectLowPassFilter
var _hunter: Entity
var _listener: Node3D

@onready var _drone: AudioStreamPlayer = $Drone


func _ready() -> void:
	_hunter = get_parent() as Entity
	_drone.stream = stream
	_drone.volume_linear = 0.0
	var bus: int = AudioServer.get_bus_index(_drone.bus)
	for i: int in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectLowPassFilter:
			_filter = AudioServer.get_bus_effect(bus, i)


func start() -> void:
	_on = true


func stop() -> void:
	_on = false


## Sets how far the danger is by hand. Below 0 gives it back to the entity.
func set_distance(metres: float) -> void:
	_distance = metres


## 0 when far, 1 when near.
func get_closeness() -> float:
	return _closeness


## How much of it is on: 0 with no hunt, 1 in one. The fades in and out are in it.
func get_level() -> float:
	return _level


func get_cutoff_hz() -> float:
	return far_hz * pow(near_hz / far_hz, pow(_closeness, opening_curve))


func _process(delta: float) -> void:
	if _hunter != null:
		_on = _hunter.state == Entity.State.CHASE or (before_it_sees_you and _hunter.state in HUNTING)
	_level = move_toward(_level, 1.0 if _on else 0.0, delta / (fade_in if _on else fade_out))
	var wanted: float = clampf(inverse_lerp(far_metres, near_metres, _metres()), 0.0, 1.0)
	_closeness = lerpf(_closeness, wanted, 1.0 - exp(-delta / follow_time))
	if _level > 0.0 and not _drone.playing and _drone.stream != null:
		_closeness = wanted
		_drone.play(randf() * _drone.stream.get_length())
	elif _level == 0.0 and _drone.playing:
		_drone.stop()
	_drone.volume_linear = _level * db_to_linear(lerpf(far_db, near_db, _closeness))
	if _filter != null and _drone.playing:
		_filter.cutoff_hz = get_cutoff_hz()
		_filter.resonance = resonance


func _metres() -> float:
	if _distance >= 0.0 or _hunter == null:
		return maxf(_distance, 0.0)
	if _listener == null or not is_instance_valid(_listener):
		_listener = get_viewport().get_camera_3d()
		if _listener == null:
			return far_metres
	return _hunter.global_position.distance_to(_listener.global_position)
