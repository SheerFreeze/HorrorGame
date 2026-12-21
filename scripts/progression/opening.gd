class_name Opening
extends Node3D
## How the game starts: the player lies in bed, the bedroom door is open a crack.
## A noise wakes them. Once they look at the door, it creaks shut and locks.
## Move `BedView` to where the eyes are on the pillow and `StandPoint` to where the
## player ends up standing. Skipped when a checkpoint is brought back.

## The noise that wakes the player. The screen is still black.
signal noise_made
signal woke_up
signal door_started_closing
signal door_shut
signal door_locked
## The player can walk.
signal finished

@export var door_name: String = "Door_Bedroom2_to_Outside"
@export_range(1.0, 90.0, 1.0, "suffix:°") var door_crack: float = 28.0
@export_range(1.0, 60.0, 0.5, "suffix:°/s") var closing_speed: float = 7.0
@export_group("Timing")
## Black before the noise.
@export_range(0.0, 20.0, 0.1, "suffix:s") var asleep_seconds: float = 2.0
@export_range(0.0, 20.0, 0.1, "suffix:s") var noise_seconds: float = 1.5
@export_range(0.0, 20.0, 0.1, "suffix:s") var eyes_open_seconds: float = 2.5
## The player has to look at the door this long before it moves.
@export_range(0.0, 10.0, 0.1, "suffix:s") var look_seconds: float = 0.8
## It closes anyway after this long, so nobody gets stuck.
@export_range(1.0, 60.0, 0.5, "suffix:s") var longest_wait: float = 12.0
@export_range(0.0, 10.0, 0.1, "suffix:s") var lock_delay: float = 1.4
@export_range(0.0, 10.0, 0.1, "suffix:s") var get_up_delay: float = 1.2
@export_range(0.1, 10.0, 0.1, "suffix:s") var get_up_seconds: float = 1.8
@export_group("Looking")
## How close to the middle of the view the door has to be.
@export_range(1.0, 60.0, 1.0, "suffix:°") var look_angle: float = 22.0

var is_playing: bool = false

@onready var _bed_view: Marker3D = $BedView
@onready var _stand_point: Marker3D = $StandPoint
@onready var _hall_light: Light3D = $HallLight
@onready var _black: ColorRect = $Screen/Black


func _ready() -> void:
	_black.color.a = 0.0
	_hall_light.hide()
	if not Progress.has_checkpoint():
		_black.color.a = 1.0
		_play.call_deferred()


func _play() -> void:
	var level: Node = Progress.level_of(self)
	var player: PlayerController = Progress.find_player(level)
	var door: Door = Progress.find_door(level, door_name)
	if player == null or door == null:
		_black.color.a = 0.0
		return
	is_playing = true
	door.place(door_crack * signf(float(door.swing_direction)), false)
	_hall_light.show()
	# Lying down: the head can turn, the body stays.
	player.set_physics_process(false)
	var eyes: Node3D = player.get_node("Head")
	player.global_position = _bed_view.global_position - Vector3.UP * eyes.position.y
	player.global_rotation.y = _bed_view.global_rotation.y

	await _wait(asleep_seconds)
	noise_made.emit()
	await _wait(noise_seconds)
	var opening_eyes: Tween = create_tween()
	opening_eyes.tween_property(_black, "color:a", 0.0, eyes_open_seconds).set_trans(Tween.TRANS_SINE)
	await opening_eyes.finished
	woke_up.emit()

	await _until_door_is_seen(player, door)
	door_started_closing.emit()
	door.shut(closing_speed)
	await door.swing_ended
	door_shut.emit()
	_hall_light.hide()
	await _wait(lock_delay)
	door.set_locked(true)
	door_locked.emit()

	await _wait(get_up_delay)
	var getting_up: Tween = create_tween()
	getting_up.tween_property(player, "global_position", _stand_point.global_position, get_up_seconds).set_trans(Tween.TRANS_SINE)
	await getting_up.finished
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)
	is_playing = false
	Progress.add(&"woke_up")
	finished.emit()


func _until_door_is_seen(player: PlayerController, door: Door) -> void:
	var camera: Camera3D = player.get_node("Head/Camera")
	var middle: Vector3 = door.to_global(Vector3(door.width * 0.5, door.height * 0.5, 0.0))
	var waited: float = 0.0
	var looked: float = 0.0
	while waited < longest_wait and looked < look_seconds:
		await get_tree().physics_frame
		var step: float = get_physics_process_delta_time()
		waited += step
		var to_door: Vector3 = middle - camera.global_position
		var is_looking: bool = to_door.angle_to(-camera.global_basis.z) < deg_to_rad(look_angle)
		looked = looked + step if is_looking else 0.0


## Stops while the game is paused.
func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout
