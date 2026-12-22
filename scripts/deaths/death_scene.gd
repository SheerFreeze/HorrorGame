class_name DeathScene
extends Node3D
## One way of being killed, seen through the player's own eyes.
## Its origin is at the player's feet and -Z points at the killer. The animation `kill`
## moves `Killer`, `Victim` (the player's body) and `Victim/Eyes`, which the player's
## camera follows. Everything in it is a stand-in: put the real models under `Killer` and
## `Victim` and redo the animation, and nothing else has to change.
## `Death` on the player picks one and plays it.

## A moment in the kill a sound can hang on, such as "grab", "slam" or "stab".
signal beat(what: StringName)
signal finished

## Who kills this way: names of entity forms ("Crawler", "TallOne", "StillOne") or
## "HallThing". Empty: anyone.
@export var killers: PackedStringArray = []
## How long the view takes to go from where the player looked to the first frame.
@export_range(0.0, 1.0, 0.01, "suffix:s") var blend_seconds: float = 0.18

var _camera: Camera3D
var _from: Transform3D
var _time: float = 0.0

@onready var _eyes: Node3D = $Victim/Eyes
@onready var _animation: AnimationPlayer = $Animation


func fits(killer_kind: StringName) -> bool:
	return killers.is_empty() or killers.has(String(killer_kind))


## Takes the camera and plays the kill. `finished` comes at the end, with the screen black.
func play(camera: Camera3D) -> void:
	_camera = camera
	_from = camera.global_transform
	_time = 0.0
	_animation.mixer_applied.connect(_follow)
	_animation.play(&"kill")
	await _animation.animation_finished
	finished.emit()


func _process(delta: float) -> void:
	_time += delta


## After the animation has moved the eyes, so the view is never a frame behind.
func _follow() -> void:
	var weight: float = 1.0 if blend_seconds <= 0.0 else smoothstep(0.0, 1.0, _time / blend_seconds)
	_camera.global_transform = _from.interpolate_with(_eyes.global_transform, weight)


## Called by the animation at each moment a sound can hang on.
func mark(what: StringName) -> void:
	beat.emit(what)
