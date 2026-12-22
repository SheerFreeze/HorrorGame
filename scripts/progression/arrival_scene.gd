class_name ArrivalScene
extends Node3D
## One short scene of the arriving cutscene, seen through his eyes: the view goes from
## `From` to `To` (move and turn them), with a fade at each end. Lights put under it shine
## only while it plays.

enum Brings { NOTHING, KEYS, BAG }

## Still at `From` this long, then the move, then still at `To`.
@export_range(0.0, 30.0, 0.1, "suffix:s") var wait_before: float = 0.3
@export_range(0.1, 60.0, 0.1, "suffix:s") var move_seconds: float = 2.0
@export_range(0.0, 30.0, 0.1, "suffix:s") var wait_after: float = 1.0
@export_range(0.0, 10.0, 0.1, "suffix:s") var fade_in: float = 0.8
@export_range(0.0, 10.0, 0.1, "suffix:s") var fade_out: float = 0.8
## Seen from the driver's seat: the inside of the car comes along.
@export var in_car: bool = false
## The evening light outside is on.
@export var outdoors: bool = false
## What he puts down in this scene, and how long into it.
@export var brings: Brings = Brings.NOTHING
@export_range(0.0, 60.0, 0.1, "suffix:s") var brings_after: float = 1.5
## How narrow the view is at the end. 0 leaves it as it is.
@export_range(0.0, 90.0, 1.0, "suffix:°") var fov_at_end: float = 0.0

@onready var from: Marker3D = $From
@onready var to: Marker3D = $To


func _ready() -> void:
	hide()


func seconds() -> float:
	return wait_before + move_seconds + wait_after


## Where the eyes are this long into the scene.
func eyes_at(time: float) -> Transform3D:
	var done: float = smoothstep(0.0, 1.0, clampf((time - wait_before) / move_seconds, 0.0, 1.0))
	return from.global_transform.interpolate_with(to.global_transform, done)


## How far the move is, 0 to 1.
func moved_at(time: float) -> float:
	return smoothstep(0.0, 1.0, clampf((time - wait_before) / move_seconds, 0.0, 1.0))


## How black the screen is this long into the scene, 0 to 1.
func black_at(time: float) -> float:
	var black: float = 0.0
	if fade_in > 0.0:
		black = maxf(black, 1.0 - time / fade_in)
	if fade_out > 0.0:
		black = maxf(black, (time - (seconds() - fade_out)) / fade_out)
	return clampf(black, 0.0, 1.0)
