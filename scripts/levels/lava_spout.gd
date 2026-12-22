class_name LavaSpout
extends Node3D
## Lava far below that rises out of the floor, turns and sinks back, over and over. Look only.
## Scene use: the nodes under `Spouts` in scenes/levels/realm/realm_far.tscn. The shape is its child
## `Shape`, at full size: this only grows it from nothing and turns it.

## Seconds to rise, stay up, sink and stay down.
@export var rise_seconds: float = 7.0
@export var up_seconds: float = 3.0
@export var sink_seconds: float = 9.0
@export var down_seconds: float = 6.0
## Turns per minute while it is up: what makes it coil.
@export var turns_per_minute: float = 1.2
## Starts this far into its round, 0 to 1, so they do not all move together.
@export_range(0.0, 1.0, 0.01) var starts_at: float = 0.0

var _time: float = 0.0


func _ready() -> void:
	_time = starts_at * (rise_seconds + up_seconds + sink_seconds + down_seconds)


func _process(delta: float) -> void:
	_time = fmod(_time + delta, rise_seconds + up_seconds + sink_seconds + down_seconds)
	var height: float = 0.0
	if _time < rise_seconds:
		height = smoothstep(0.0, 1.0, _time / rise_seconds)
	elif _time < rise_seconds + up_seconds:
		height = 1.0
	elif _time < rise_seconds + up_seconds + sink_seconds:
		height = 1.0 - smoothstep(0.0, 1.0, (_time - rise_seconds - up_seconds) / sink_seconds)
	scale = Vector3(1.0, maxf(height, 0.001), 1.0)
	rotate_y(turns_per_minute * TAU / 60.0 * delta * height)
