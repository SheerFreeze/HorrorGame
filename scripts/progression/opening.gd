class_name Opening
extends Node3D
## How the game starts: the player lies in bed, the bedroom door is open a crack.
## A noise wakes them. Once they look at the door, a hand reaches in and pulls it shut, and
## it locks. They get up at once and take the gun out of the bag beside the bed.
## Move `BedView` to where the eyes are on the pillow and `StandPoint` to where the
## player ends up standing, next to `Bag`. The first checkpoint is here: after dying the
## player wakes up in bed again, without the hand.

## The noise that wakes the player. The screen is still black.
signal noise_made
signal woke_up
signal hand_touched_door
signal door_started_closing
signal hand_let_go
signal door_shut
signal door_locked
signal gun_taken
## Waking up again after dying.
signal woke_again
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
@export_range(0.0, 10.0, 0.1, "suffix:s") var get_up_delay: float = 0.2
@export_range(0.1, 10.0, 0.1, "suffix:s") var get_up_seconds: float = 1.1
## Looking into the bag before the gun comes out.
@export_range(0.0, 10.0, 0.1, "suffix:s") var bag_seconds: float = 0.6
@export_group("In the bag")
@export var gun: Item
@export var ammo: Item
## Loose rounds given with the gun.
@export var spare_rounds: int = 13
@export_group("Looking")
## How close to the middle of the view the door has to be.
@export_range(1.0, 60.0, 1.0, "suffix:°") var look_angle: float = 22.0
## The eyes narrow on the door while the hand is there. Smaller is closer.
@export var hand_scene: PackedScene
## Where on the edge of the door it takes hold.
@export_range(0.5, 1.8, 0.05, "suffix:m") var hand_height: float = 1.3
@export_range(0.2, 6.0, 0.1, "suffix:s") var hand_reach_seconds: float = 1.8
## It lets go when the door is open less than this.
@export_range(12.0, 45.0, 0.5, "suffix:°") var hand_lets_go_at: float = 14.0
@export_range(0.1, 2.0, 0.05, "suffix:s") var hand_leaves_seconds: float = 0.5
@export_range(20.0, 75.0, 1.0, "suffix:°") var stare_fov: float = 20.0

const CHECKPOINT: StringName = &"start"

var is_playing: bool = false

@onready var _bed_view: Marker3D = $BedView
@onready var _stand_point: Marker3D = $StandPoint
@onready var _hall_light: Light3D = $HallLight
@onready var _hand_light: Light3D = $HandLight
@onready var _bag: Node3D = $Bag
@onready var _black: ColorRect = $Screen/Black


func _ready() -> void:
	_black.color.a = 0.0
	_hall_light.hide()
	_hand_light.hide()
	Progress.checkpoint_restored.connect(func(id: StringName) -> void:
		if id == CHECKPOINT:
			_wake_again())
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
	_hand_light.show()
	_lie_down(player)

	await _wait(asleep_seconds)
	noise_made.emit()
	await _wait(noise_seconds)
	var opening_eyes: Tween = create_tween()
	opening_eyes.tween_property(_black, "color:a", 0.0, eyes_open_seconds).set_trans(Tween.TRANS_SINE)
	await opening_eyes.finished
	woke_up.emit()

	await _until_door_is_seen(player, door)
	var camera: Camera3D = player.get_node("Head/Camera")
	var fov: float = camera.fov
	create_tween().tween_property(camera, "fov", stare_fov, 1.8).set_trans(Tween.TRANS_SINE)
	var hand: DoorHand = hand_scene.instantiate()
	hand.position = Vector3(door.width - 0.01, hand_height, 0.0)
	door.get_node("Hinge").add_child(hand)
	hand.reach_in(hand_reach_seconds)
	await hand.reached_in
	hand.grip()
	await hand.gripped
	hand_touched_door.emit()
	await _wait(0.5)
	door_started_closing.emit()
	door.shut(closing_speed)
	_let_go(hand, door)
	await door.swing_ended
	hand.queue_free()
	door_shut.emit()
	_hall_light.hide()
	_hand_light.hide()
	create_tween().tween_property(camera, "fov", fov, 0.4)
	await _wait(lock_delay)
	door.lock_door()
	door_locked.emit()

	await _wait(get_up_delay)
	# From here the story has the player's head too.
	player.set_process_unhandled_input(false)
	player.flashlight.turn_on()
	# A little past it, so the flashlight in the right hand falls on the bag.
	await _get_up(player, _bag.to_global(Vector3(-0.17, 0.15, -0.17)))
	await _wait(bag_seconds)
	Inventory.pick_up(gun)
	Inventory.pick_up(ammo, spare_rounds)
	gun_taken.emit()
	await _turn_to(player, player.view_toward(door.to_global(Vector3(door.width * 0.5, 1.3, 0.0))), 0.6)
	Progress.add(&"woke_up")
	_stand_point.global_rotation.y = player.rotation.y
	Progress.save_checkpoint(CHECKPOINT, _stand_point.global_transform, level)
	_give_back(player)


## Before the door is shut on its fingers.
func _let_go(hand: DoorHand, door: Door) -> void:
	while door.degrees_left() > hand_lets_go_at:
		await get_tree().physics_frame
	hand.pull_back(hand_leaves_seconds)
	hand_let_go.emit()


## After dying: the same bed, but the door is shut and the gun is already there.
func _wake_again() -> void:
	var player: PlayerController = Progress.find_player(Progress.level_of(self))
	is_playing = true
	_black.color.a = 1.0
	_lie_down(player)
	player.set_process_unhandled_input(false)
	player.pistol.can_shoot = false
	await _wait(0.6)
	woke_again.emit()
	create_tween().tween_property(_black, "color:a", 0.0, 0.5)
	player.flashlight.turn_on()
	await _get_up(player, player.global_position + _stand_point.global_basis * Vector3(0.0, 1.0, -6.0))
	_give_back(player)


## The head can turn, the body stays.
func _lie_down(player: PlayerController) -> void:
	player.set_physics_process(false)
	var eyes: Node3D = player.get_node("Head")
	player.global_position = _bed_view.global_position - Vector3.UP * eyes.position.y
	player.set_view(_bed_view.global_rotation.y, 0.0)
	player.pistol.can_shoot = false


func _get_up(player: PlayerController, looking_at: Vector3) -> void:
	var getting_up: Tween = create_tween()
	getting_up.tween_property(player, "global_position", _stand_point.global_position, get_up_seconds).set_trans(Tween.TRANS_SINE)
	await _wait(get_up_seconds * 0.6)
	await _turn_to(player, player.view_toward(looking_at), get_up_seconds * 0.4)
	# Once more from where the eyes really end up.
	await _turn_to(player, player.view_toward(looking_at), 0.25)


func _turn_to(player: PlayerController, view: Vector2, seconds: float) -> void:
	var from: Vector2 = Vector2(player.rotation.y, (player.get_node("Head") as Node3D).rotation.x)
	var tween: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_method(func(done: float) -> void:
		player.set_view(lerp_angle(from.x, view.x, done), lerpf(from.y, view.y, done)), 0.0, 1.0, seconds)
	await tween.finished


func _give_back(player: PlayerController) -> void:
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)
	player.set_process_unhandled_input(true)
	player.pistol.can_shoot = true
	is_playing = false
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
