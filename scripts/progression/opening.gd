class_name Opening
extends Node3D
## How the game starts: the player lies in bed, the bedroom door is open a crack, and it
## is dark. A noise wakes them. He sits up, reaches into the bag beside the bed for his
## flashlight. Then the player has the light and looks round the room with it, still
## sitting. Once it finds the door the view is taken and held there: a hand comes round its edge,
## pulls it shut, and it locks. He gets up at once and takes the gun out of the bag.
## Move `BedView` to where the eyes are on the pillow, `SitPoint` to where they are when he
## sits on the edge of the bed, and `StandPoint` to where the player ends up standing, next
## to `Bag`. The first checkpoint is here: after dying the
## player wakes up in bed again, without the hand.
## Before all that the `Arrival` plays, when there is one and this is not a check. He wakes
## looking at `Clock`, and every clock in the level says `Wake Hour` and `Wake Minute`.
## While the light is on the hand the view is held on it: `Staring` has the numbers.

## The noise that wakes the player. The screen is still black.
signal noise_made
signal woke_up
## The hand starts to come round the door, in the light.
signal hand_reached_in
signal hand_touched_door
signal door_started_closing
signal hand_let_go
signal door_shut
signal door_locked
## He takes the flashlight out of the bag and switches it on. Until then he has none.
signal flashlight_taken
signal gun_taken
## Waking up again after dying.
signal woke_again
## The player can walk.
signal finished

@export var door_name: String = "Door_Bedroom2_to_Outside"
@export_range(1.0, 90.0, 1.0, "suffix:°") var door_crack: float = 28.0
@export_range(1.0, 60.0, 0.5, "suffix:°/s") var closing_speed: float = 7.0
## The cutscene of arriving, played before the night. Empty: none.
@export var arrival: NodePath
## What every clock says when he wakes.
@export_range(1, 12) var wake_hour: int = 2
@export_range(0, 59) var wake_minute: int = 30
## A light in the hall behind the door while the hand is there. Off: nothing shows the hand
## but his flashlight.
@export var hall_light_on: bool = false
@export_group("Timing")
## Black before the noise.
@export_range(0.0, 20.0, 0.1, "suffix:s") var asleep_seconds: float = 2.0
@export_range(0.0, 20.0, 0.1, "suffix:s") var noise_seconds: float = 1.5
@export_range(0.0, 20.0, 0.1, "suffix:s") var eyes_open_seconds: float = 2.5
## Awake, looking at the clock, before he moves.
@export_range(0.0, 20.0, 0.1, "suffix:s") var wakes_seconds: float = 1.8
## Sitting up on the edge of the bed, toward the bag.
@export_range(0.1, 10.0, 0.1, "suffix:s") var sit_seconds: float = 1.3
## The door has to be in the light this long before the view is taken.
@export_range(0.0, 10.0, 0.1, "suffix:s") var look_seconds: float = 0.35
## The view turns to the door by itself after this long, so nobody gets stuck.
@export_range(1.0, 120.0, 0.5, "suffix:s") var longest_wait: float = 25.0
## How close to the middle of the view the door has to be.
@export_range(1.0, 60.0, 1.0, "suffix:°") var look_angle: float = 16.0
## The light is on the empty door this long before the hand comes.
@export_range(0.0, 10.0, 0.1, "suffix:s") var seen_seconds: float = 1.1
@export_range(0.0, 10.0, 0.1, "suffix:s") var lock_delay: float = 1.4
@export_range(0.0, 10.0, 0.1, "suffix:s") var get_up_delay: float = 0.2
@export_range(0.1, 10.0, 0.1, "suffix:s") var get_up_seconds: float = 1.1
## Reaching into the bag before the flashlight comes out.
@export_range(0.0, 10.0, 0.1, "suffix:s") var bag_seconds: float = 0.6
## Looking into the bag again before the gun comes out.
@export_range(0.0, 10.0, 0.1, "suffix:s") var gun_seconds: float = 0.6
@export_group("In the bag")
@export var gun: Item
@export var ammo: Item
## Loose rounds given with the gun.
@export var spare_rounds: int = 13
@export_group("The hand")
@export var hand_scene: PackedScene
## Where on the edge of the door it takes hold.
@export_range(0.5, 1.8, 0.05, "suffix:m") var hand_height: float = 1.3
## How long the hand takes to come round the edge of the door.
@export_range(0.2, 6.0, 0.1, "suffix:s") var hand_reach_seconds: float = 1.8
## It rests on the edge this long before the fingers close.
@export_range(0.0, 5.0, 0.05, "suffix:s") var hand_waits_seconds: float = 0.4
## It lets go when the door is open less than this.
@export_range(12.0, 45.0, 0.5, "suffix:°") var hand_lets_go_at: float = 14.0
@export_range(0.1, 2.0, 0.05, "suffix:s") var hand_leaves_seconds: float = 0.5
@export_group("Staring")
## The eyes narrow on the door while the hand is there. Smaller is closer.
@export_range(20.0, 75.0, 1.0, "suffix:°") var stare_fov: float = 20.0
## How far from the hand the mouse can turn the view while it is at the door.
@export_range(0.0, 30.0, 0.1, "suffix:°") var stare_reach: float = 3.5
## How fast the view is pulled back onto the hand, per second.
@export_range(0.0, 10.0, 0.1) var stare_pull: float = 1.2
## How much the view moves by itself.
@export_range(0.0, 3.0, 0.05, "suffix:°") var stare_sway: float = 0.3
## How long the view takes to lock onto the hand.
@export_range(0.05, 3.0, 0.05, "suffix:s") var stare_lock_seconds: float = 0.7

const CHECKPOINT: StringName = &"start"

var is_playing: bool = false
## True while the view is held on the hand.
var is_staring: bool = false

var _stare_player: PlayerController
var _stare_door: Door
var _stare_aside: Vector2 = Vector2.ZERO
var _stare_from: Vector2 = Vector2.ZERO
var _stare_time: float = 0.0

@onready var _bed_view: Marker3D = $BedView
@onready var _stand_point: Marker3D = $StandPoint
@onready var _hall_light: Light3D = $HallLight
@onready var _sit_point: Marker3D = $SitPoint
@onready var _bag: Node3D = $Bag
@onready var _black: ColorRect = $Screen/Black
@onready var _clock: Node3D = get_node_or_null("Clock")


func _ready() -> void:
	_black.color.a = 0.0
	_hall_light.hide()
	Arrival.set_clocks.call_deferred(Progress.level_of(self), wake_hour, wake_minute)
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
	var before: Arrival = get_node_or_null(arrival) as Arrival
	if before != null and before.is_wanted():
		# Its own screen does the fades; this one would hide all of it.
		_black.color.a = 0.0
		await before.play(player)
		_black.color.a = 1.0
		Arrival.set_clocks(level, wake_hour, wake_minute)
	_hall_light.visible = hall_light_on
	_lie_down(player)
	# His flashlight is still in the bag.
	player.flashlight.set_process_unhandled_input(false)
	# He fell asleep looking at the clock, and that is what he wakes to.
	if _clock != null:
		var at_clock: Vector2 = player.view_toward(_clock.to_global(Vector3(0.0, 0.06, 0.0)))
		player.set_view(at_clock.x, at_clock.y)

	await _wait(asleep_seconds)
	noise_made.emit()
	await _wait(noise_seconds)
	var opening_eyes: Tween = create_tween()
	opening_eyes.tween_property(_black, "color:a", 0.0, eyes_open_seconds).set_trans(Tween.TRANS_SINE)
	await opening_eyes.finished
	woke_up.emit()

	await _wait(wakes_seconds)
	# From here the story has the player's head.
	player.set_process_unhandled_input(false)
	# He sits up and reaches down into the bag for the flashlight.
	await _go_to(player, _sit_point.global_position - Vector3.UP * (player.get_node("Head") as Node3D).position.y,
			_bag.to_global(Vector3(0.0, 0.15, 0.0)), sit_seconds)
	await _wait(bag_seconds)
	player.flashlight.turn_on()
	flashlight_taken.emit()
	# The light is the player's now: they look round the room with it, sitting where they are.
	player.set_process_unhandled_input(true)
	await _until_door_is_seen(player, door)
	# The light has found the door, and the view locks onto what is there.
	var camera: Camera3D = player.get_node("Head/Camera")
	var fov: float = camera.fov
	create_tween().tween_property(camera, "fov", stare_fov, 1.8).set_trans(Tween.TRANS_SINE)
	_stare_at(player, door)
	# Nothing is at the door yet. With the light on it, a hand comes round its edge.
	await _wait(stare_lock_seconds + seen_seconds)
	var hand: DoorHand = hand_scene.instantiate()
	hand.position = Vector3(door.width - 0.01, hand_height, 0.0)
	door.get_node("Hinge").add_child(hand)
	hand.reach_in(hand_reach_seconds)
	hand_reached_in.emit()
	await hand.reached_in
	await _wait(hand_waits_seconds)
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
	create_tween().tween_property(camera, "fov", fov, 0.4)
	await _wait(lock_delay)
	door.lock_door()
	door_locked.emit()

	await _wait(get_up_delay)
	is_staring = false
	# A little past it, so the flashlight in the right hand falls on the bag.
	await _go_to(player, _stand_point.global_position, _bag.to_global(Vector3(-0.17, 0.15, -0.17)), get_up_seconds)
	await _wait(gun_seconds)
	Inventory.pick_up(gun)
	Inventory.pick_up(ammo, spare_rounds)
	gun_taken.emit()
	await _turn_to(player, player.view_toward(door.to_global(Vector3(door.width * 0.5, 1.3, 0.0))), 0.6)
	Progress.add(&"woke_up")
	_stand_point.global_rotation.y = player.rotation.y
	Progress.save_checkpoint(CHECKPOINT, _stand_point.global_transform, level)
	_give_back(player)


## The view locks onto the hand: the mouse turns it only a little way off, and it is pulled
## back. The player's own looking is off until they are given back.
func _stare_at(player: PlayerController, door: Door) -> void:
	player.set_process_unhandled_input(false)
	_stare_player = player
	_stare_door = door
	_stare_aside = Vector2.ZERO
	_stare_from = Vector2(player.rotation.y, (player.get_node("Head") as Node3D).rotation.x)
	_stare_time = 0.0
	is_staring = true


## Turns the held view by this much of a mouse move, in pixels.
func look_aside(pixels: Vector2) -> void:
	if not is_staring:
		return
	var turn: float = _stare_player.mouse_sensitivity * Settings.mouse_scale
	_stare_aside = (_stare_aside - pixels * turn).limit_length(deg_to_rad(stare_reach))


func _unhandled_input(event: InputEvent) -> void:
	if is_staring and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look_aside((event as InputEventMouseMotion).screen_relative)


func _process(delta: float) -> void:
	if not is_staring:
		return
	_stare_time += delta
	_stare_aside = _stare_aside.lerp(Vector2.ZERO, clampf(stare_pull * delta, 0.0, 1.0))
	var hinge: Node3D = _stare_door.get_node("Hinge")
	var at_hand: Vector2 = _stare_player.view_toward(hinge.to_global(Vector3(_stare_door.width - 0.05, hand_height, 0.0)))
	var sway: Vector2 = Vector2(sin(_stare_time * 0.9), sin(_stare_time * 1.37 + 1.0) * 0.6) * deg_to_rad(stare_sway)
	var wanted: Vector2 = at_hand + _stare_aside + sway
	var locked: float = smoothstep(0.0, 1.0, _stare_time / stare_lock_seconds)
	_stare_player.set_view(lerp_angle(_stare_from.x, wanted.x, locked), lerpf(_stare_from.y, wanted.y, locked))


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
	await _go_to(player, _stand_point.global_position, player.global_position + _stand_point.global_basis * Vector3(0.0, 1.0, -6.0), get_up_seconds)
	_give_back(player)


## The head can turn, the body stays.
func _lie_down(player: PlayerController) -> void:
	player.set_physics_process(false)
	var eyes: Node3D = player.get_node("Head")
	player.global_position = _bed_view.global_position - Vector3.UP * eyes.position.y
	player.set_view(_bed_view.global_rotation.y, 0.0)
	player.pistol.can_shoot = false


## Moves the player there (where the feet are) while turning to look at a point.
func _go_to(player: PlayerController, place: Vector3, looking_at: Vector3, seconds: float) -> void:
	var moving: Tween = create_tween()
	moving.tween_property(player, "global_position", place, seconds).set_trans(Tween.TRANS_SINE)
	await _wait(seconds * 0.6)
	await _turn_to(player, player.view_toward(looking_at), seconds * 0.4)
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
	player.flashlight.set_process_unhandled_input(true)
	player.pistol.can_shoot = true
	is_playing = false
	finished.emit()


func _until_door_is_seen(player: PlayerController, door: Door) -> void:
	var camera: Camera3D = player.get_node("Head/Camera")
	var hinge: Node3D = door.get_node("Hinge")
	var waited: float = 0.0
	var looked: float = 0.0
	while waited < longest_wait and looked < look_seconds:
		await get_tree().physics_frame
		var step: float = get_physics_process_delta_time()
		waited += step
		var to_hand: Vector3 = hinge.to_global(Vector3(door.width - 0.05, hand_height, 0.0)) - camera.global_position
		var is_looking: bool = to_hand.angle_to(-camera.global_basis.z) < deg_to_rad(look_angle)
		looked = looked + step if is_looking else 0.0


## Stops while the game is paused.
func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout
