class_name SanityDrone
extends Node
## The drone of a mind that is going. Silent until the player's sanity falls under `starts_below`, then it
## comes up evenly and is at its loudest with no sanity left. When a hunt's drone plays and the entity comes
## near, it gives way: it goes down to a little under that drone.
## Scene: scenes/audio/sanity_drone.tscn, inside the entity, beside its ChaseDrone. Anything else can work it
## with `set_sanity()`. Its child `Heartbeat` goes by the same sanity.

## The drone itself: a loop. Empty is silent.
@export var stream: AudioStream:
	set(value):
		stream = value
		if is_node_ready():
			_drone.stream = value
## It starts under this much sanity (0.2 is 20 %) and is full at none.
@export_range(0.0, 1.0, 0.01) var starts_below: float = 0.2
@export_group("Loudness")
## With no sanity left and nothing near.
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var full_db: float = -10.0
## With the entity as near as it gets in a hunt, it sits at least this far under the chase drone's loudest
## (it never gets louder for it: a `full_db` that is already lower stays as it is).
## The two recordings differ by 2 dB (RMS -14 here, -12 there), so 2 here is 4 dB in what is heard.
@export_range(0.0, 40.0, 0.5, "suffix:dB") var under_drone_by_db: float = 2.0
@export_group("Change")
## How fast it follows the sanity.
@export_range(0.05, 20.0, 0.05, "suffix:s") var follow_time: float = 2.0
## The chase drone it gives way to.
@export var chase_drone_path: NodePath = ^"../ChaseDrone"

var _sanity_by_hand: float = -1.0
var _amount: float = 0.0
var _mind: Entity
var _chase: ChaseDrone

@onready var _drone: AudioStreamPlayer = $Drone


func _ready() -> void:
	_mind = get_parent() as Entity
	_chase = get_node_or_null(chase_drone_path) as ChaseDrone
	_drone.stream = stream
	_drone.volume_linear = 0.0


## Sets the sanity by hand, 0 to 1. Below 0 gives it back to the entity.
func set_sanity(value: float) -> void:
	_sanity_by_hand = value


## The sanity it goes by, 0 to 1.
func get_sanity() -> float:
	if _sanity_by_hand >= 0.0:
		return _sanity_by_hand
	return _mind.get_sanity() if _mind != null else 1.0


## 0 silent, 1 at its loudest: how far the sanity has brought it in.
func get_amount() -> float:
	return _amount


## What it plays at now, with the giving way in it.
func get_level_db() -> float:
	return linear_to_db(_drone.volume_linear)


func _process(delta: float) -> void:
	var sanity: float = get_sanity()
	var wanted: float = clampf(inverse_lerp(starts_below, 0.0, sanity), 0.0, 1.0) if starts_below > 0.0 else 0.0
	_amount = lerpf(_amount, wanted, 1.0 - exp(-delta / follow_time))
	if _amount < 0.001 and wanted == 0.0:
		_amount = 0.0
	if _amount > 0.0 and not _drone.playing and _drone.stream != null:
		_drone.play(randf() * _drone.stream.get_length())
	elif _amount == 0.0 and _drone.playing:
		_drone.stop()
	var top_db: float = full_db
	if _chase != null:
		var near: float = _chase.get_level() * _chase.get_closeness()
		top_db = lerpf(full_db, minf(full_db, _chase.near_db - under_drone_by_db), near)
	_drone.volume_linear = _amount * db_to_linear(top_db)
