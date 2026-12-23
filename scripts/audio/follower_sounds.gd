class_name FollowerSounds
extends Node3D
## The footsteps that follow the player, and the board that creaks where they stopped.
## Scene: scenes/audio/follower_sounds.tscn, inside the entity; it listens to the entity's signals.
## The steps have takes of their own for each ground (heavier than the player's: Follower Steps on the surface),
## through the same bus. The user's choice: they need not pass for the player's.
## There is on purpose no sound for its coming, its going or for turning round: nothing may hint at the rule.

## Used where the ground is not known.
@export var default_surface: FootstepSurface
## Ground that has boards in it. Anywhere else nothing creaks.
@export var creaking_surfaces: Array[FootstepSurface] = []
## From this loudness on it runs, and takes the running steps: the entity walks at up to 0.6 and runs at 0.75 to 1.
@export_range(0.0, 1.0, 0.05) var run_from_loudness: float = 0.7
@export_group("Loudness")
## A step of loudness 1 at `Unit Size` metres (set on the Step players). The player's own walk is at -6,
## but not placed in the room, which makes it 3 dB louder than these at the same number.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var step_db: float = 0.0
## However near it comes, a step is never louder than this. -3 is as loud as the player's own walk.
@export_range(-40.0, 6.0, 0.5, "suffix:dB") var loudest_step_db: float = -3.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var creak_db: float = -6.0

var _next_player: int = 0
var _ground: FootstepSurface

@onready var _steps: Array[AudioStreamPlayer3D] = [$Step1, $Step2, $Step3]
@onready var _creak: AudioStreamPlayer3D = $Creak


func _ready() -> void:
	# The entity moves about; the sounds stay where they were made.
	top_level = true
	var entity: Node = get_parent()
	if entity.has_signal(&"follower_stepped"):
		entity.connect(&"follower_stepped", _on_stepped)
		entity.connect(&"follower_creaked", _on_creaked)


func _on_stepped(place: Vector3, loudness: float, surface: FootstepSurface) -> void:
	_ground = surface if surface != null else default_surface
	if _ground == null or loudness <= 0.0:
		return
	# Take turns, so a step never cuts off the end of the one before it.
	var player: AudioStreamPlayer3D = _steps[_next_player]
	_next_player = (_next_player + 1) % _steps.size()
	player.global_position = place + Vector3.UP * 0.1
	player.stream = _takes_for(_ground, loudness >= run_from_loudness)
	player.volume_db = step_db + linear_to_db(loudness) + _ground.trim_db
	player.max_db = loudest_step_db + _ground.trim_db
	player.play()


func _takes_for(ground: FootstepSurface, runs: bool) -> AudioStreamRandomizer:
	if runs and ground.follower_run != null:
		return ground.follower_run
	return ground.follower_steps if ground.follower_steps != null else ground.steps


func _on_creaked(place: Vector3) -> void:
	if not creaking_surfaces.has(_ground):
		return
	_creak.global_position = place
	_creak.volume_db = creak_db
	_creak.play()
