class_name StairAmbush
extends Node3D
## What happens on the stairs down: some force disturbs the flashlight until it fails, and then
## something comes slowly up out of the dark. It is the node `Ambush` in scenes/levels/descent/descent.tscn.
##  - FlickerPoint (an area, move it): from here the flashlight flickers more and more.
##  - `fail_flashlight()`: the flashlight goes dark and stays dark. `Glow` comes up so the stairs can just be made out.
##  - `send_creature()`: `Creature` appears at the start of the path `Climb` and walks up it.
##  - The pistol is the way through: each hit knocks it back down, and enough hits drive it off. Then the flashlight comes back.
##  - If it reaches the player it takes hold, and the keys shown on screen must be pressed in time to tear free. A wrong key or too slow, and it kills.
##  - `end()`: the creature goes and the flashlight works again.
## It listens to the `Descent` it is a child of: `way_back_closed` fails the flashlight and `attack_point_reached` sends the creature.

signal flicker_started
signal flashlight_failed
signal creature_sent
## One footstep of the creature, for sounds.
signal creature_stepped(place: Vector3)
## The creature is as near as `Catch Distance` and takes hold.
signal reached_player
## A bullet hit it. `hits` counts them.
signal creature_hit(hits: int)
## Enough hits: it goes back down into the dark.
signal driven_off
## The struggle shows a key to press. `action` is its input action.
signal key_asked(action: StringName)
signal key_pressed_right
## The player tore free and the creature is thrown back down.
signal broke_free
signal killed_player
signal ended

@export_group("Flashlight")
## Seconds over which the flicker gets worse.
@export_range(0.5, 60.0, 0.5, "suffix:s") var flicker_seconds: float = 8.0
## How often it flickers at the worst (the flashlight's own Flicker Rate goes up to this).
@export_range(0.0, 5.0, 0.05) var worst_flicker_rate: float = 5.0

@export_group("Glow from below")
## How bright `Glow` gets once the flashlight has failed. Low keeps it hard to see.
@export_range(0.0, 2.0, 0.005) var glow_energy: float = 0.06
@export_range(0.1, 20.0, 0.1, "suffix:s") var glow_seconds: float = 4.0

@export_group("Creature")
## Metres a second up the path.
@export_range(0.05, 3.0, 0.05, "suffix:m/s") var climb_speed: float = 0.4
@export_range(0.1, 3.0, 0.05, "suffix:s") var step_seconds: float = 1.1
## It stops this far from the player.
@export_range(0.3, 5.0, 0.1, "suffix:m") var catch_distance: float = 1.2

@export_group("Pistol fight")
## Hits that drive it off for good.
@export_range(1, 30, 1) var hits_to_drive_off: int = 5
## Metres a hit knocks it back down the path.
@export_range(0.0, 10.0, 0.1, "suffix:m") var knockback: float = 2.0
## Seconds it stands still after a hit.
@export_range(0.0, 5.0, 0.05, "suffix:s") var stagger_seconds: float = 0.8
## It comes this much faster after each hit.
@export_range(0.0, 1.0, 0.01, "suffix:m/s") var faster_per_hit: float = 0.1
## Seconds after it is driven off until the flashlight works again.
@export_range(0.0, 20.0, 0.1, "suffix:s") var flashlight_back_seconds: float = 2.5

@export_group("Struggle")
## Keys to press in a row to tear free.
@export_range(1, 10, 1) var presses: int = 3
## Seconds for each key the first time.
@export_range(0.2, 5.0, 0.05, "suffix:s") var press_seconds: float = 1.1
## Each later struggle allows this share of the time before (1 = always the same).
@export_range(0.3, 1.0, 0.01) var shorter_each_time: float = 0.8
## The input actions it can ask for.
@export var asked_actions: Array[StringName] = [&"move_left", &"move_right", &"interact"]
## Metres it is thrown back when the player tears free.
@export_range(0.0, 15.0, 0.1, "suffix:m") var thrown_back: float = 5.0
## Off: dying only gives the signal `killed_player`, for a death scene of its own.
@export var restart_when_killed: bool = true

var is_flickering: bool = false
var has_flashlight_failed: bool = false
var is_creature_coming: bool = false
var has_reached_player: bool = false
var is_struggling: bool = false
var is_driven_off: bool = false
var has_killed: bool = false
var hits: int = 0
## The action the struggle wants now.
var asked_action: StringName = &""

var _player: PlayerController
var _flicker_time: float = 0.0
var _step_left: float = 0.0
var _climbed: float = 0.0
## The flashlight's own settings, to put back.
var _own_flicker_always: bool = false
var _own_flicker_rate: float = 1.0
var _stagger_left: float = 0.0
var _press_left: float = 0.0
var _presses_left: int = 0
var _struggles: int = 0
var _move: Tween

@onready var _creature: Node3D = $Creature
@onready var _climb: Path3D = $Climb
@onready var _glow: Light3D = $Glow
@onready var _hit_shape: CollisionShape3D = $Creature/HitBody/Collision
@onready var _key_label: Label = $Screen/Key
@onready var _time_bar: ProgressBar = $Screen/Time
@onready var _black: ColorRect = $Screen/Black


func _ready() -> void:
	_listen_to_descent()
	_creature.visible = false
	_glow.light_energy = 0.0
	_glow.visible = false
	_hit_shape.disabled = true
	_key_label.hide()
	_time_bar.hide()
	_black.hide()
	($FlickerPoint as Area3D).body_entered.connect(func(body: Node3D) -> void:
		if body is PlayerController:
			disturb_flashlight())


func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	var flashlight: Flashlight = _player.flashlight
	if has_flashlight_failed:
		flashlight.black_out(1.0)
	elif is_flickering:
		_flicker_time += delta
		flashlight.flicker_rate = lerpf(_own_flicker_rate, worst_flicker_rate, clampf(_flicker_time / flicker_seconds, 0.0, 1.0))
	if is_struggling:
		_struggle_on(delta)
	elif is_creature_coming and not is_driven_off and not has_killed:
		_stagger_left = maxf(_stagger_left - delta, 0.0)
		if _stagger_left <= 0.0 and (_move == null or not _move.is_running()):
			_climb_on(delta)


## The flashlight starts to flicker, worse and worse.
func disturb_flashlight() -> void:
	if is_flickering or has_flashlight_failed or not _find_player():
		return
	is_flickering = true
	_own_flicker_always = _player.flashlight.flicker_always
	_own_flicker_rate = _player.flashlight.flicker_rate
	_player.flashlight.flicker_always = true
	flicker_started.emit()


## The flashlight goes dark and stays dark until `end()`.
## Made here and not saved in the scene, so a level that is packed again or loaded twice never holds them double.
func _listen_to_descent() -> void:
	var descent: Descent = get_parent() as Descent
	if descent == null:
		return
	if not descent.way_back_closed.is_connected(fail_flashlight):
		descent.way_back_closed.connect(fail_flashlight)
	if not descent.attack_point_reached.is_connected(send_creature):
		descent.attack_point_reached.connect(send_creature)


func fail_flashlight() -> void:
	if has_flashlight_failed or not _find_player():
		return
	disturb_flashlight()
	has_flashlight_failed = true
	_glow.visible = true
	create_tween().tween_property(_glow, "light_energy", glow_energy, glow_seconds)
	flashlight_failed.emit()


## The creature starts up the path from its lowest point.
func send_creature() -> void:
	if is_creature_coming:
		return
	fail_flashlight()
	is_creature_coming = true
	is_driven_off = false
	has_killed = false
	hits = 0
	_struggles = 0
	_hit_shape.set_deferred("disabled", false)
	_climbed = 0.0
	_step_left = step_seconds
	_place_creature()
	_creature.visible = true
	creature_sent.emit()


## The creature goes and the flashlight works again.
func end() -> void:
	if _move != null:
		_move.kill()
	is_creature_coming = false
	has_reached_player = false
	_stop_struggle()
	_hit_shape.set_deferred("disabled", true)
	_creature.visible = false
	if is_instance_valid(_player) and (is_flickering or has_flashlight_failed):
		_player.flashlight.flicker_always = _own_flicker_always
		_player.flashlight.flicker_rate = _own_flicker_rate
	is_flickering = false
	has_flashlight_failed = false
	ended.emit()


## How far the creature is from the player, in metres. Very far when it is not there.
func creature_distance() -> float:
	if not is_creature_coming or not is_instance_valid(_player):
		return INF
	return _creature.global_position.distance_to(_player.global_position)


## A bullet from the pistol. It finds this through the creature's `HitBody`.
func take_shot(_point: Vector3, _direction: Vector3) -> void:
	if not is_creature_coming or is_driven_off or is_struggling or has_killed:
		return
	hits += 1
	creature_hit.emit(hits)
	if hits >= hits_to_drive_off:
		_drive_off()
		return
	_stagger_left = stagger_seconds
	_slide_to(_climbed - knockback, 0.25)


func _drive_off() -> void:
	is_driven_off = true
	_hit_shape.set_deferred("disabled", true)
	driven_off.emit()
	_slide_to(0.0, maxf(_climbed / 6.0, 0.3))
	_move.tween_callback(func() -> void: _creature.visible = false)
	_move.tween_interval(flashlight_back_seconds)
	_move.tween_callback(end)


## Moves it along the path to a place, quickly, for a knock back.
func _slide_to(climbed: float, seconds: float) -> void:
	if _move != null:
		_move.kill()
	_move = create_tween()
	_move.tween_method(func(value: float) -> void:
		_climbed = value
		_place_creature(), _climbed, clampf(climbed, 0.0, _climb.curve.get_baked_length()), seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _start_struggle() -> void:
	has_reached_player = true
	is_struggling = true
	_presses_left = presses
	_player.hold_still(600.0)
	var view: Vector2 = _player.view_toward(_creature.global_position + Vector3.UP * 1.9)
	_player.set_view(view.x, view.y)
	reached_player.emit()
	_ask_key()


func _ask_key() -> void:
	asked_action = asked_actions.pick_random()
	_press_left = press_seconds * pow(shorter_each_time, _struggles)
	_time_bar.max_value = _press_left
	_time_bar.value = _press_left
	_key_label.text = _key_name(asked_action)
	_key_label.show()
	_time_bar.show()
	key_asked.emit(asked_action)


func _struggle_on(delta: float) -> void:
	_press_left -= delta
	_time_bar.value = _press_left
	for action: StringName in asked_actions:
		if Input.is_action_just_pressed(action):
			if action != asked_action:
				_kill()
				return
			key_pressed_right.emit()
			_presses_left -= 1
			if _presses_left <= 0:
				_break_free()
			else:
				_ask_key()
			return
	if _press_left <= 0.0:
		_kill()


func _break_free() -> void:
	_struggles += 1
	_stop_struggle()
	has_reached_player = false
	_stagger_left = stagger_seconds
	_slide_to(_climbed - thrown_back, 0.4)
	broke_free.emit()


func _stop_struggle() -> void:
	if is_struggling and is_instance_valid(_player):
		_player.let_go()
	is_struggling = false
	asked_action = &""
	_key_label.hide()
	_time_bar.hide()


func _kill() -> void:
	_stop_struggle()
	has_killed = true
	killed_player.emit()
	if not restart_when_killed:
		return
	# The player's own death scene shows it and starts the level again, when the player has one.
	var death: Death = _player.get_node_or_null("Death") as Death
	if death != null:
		death.kill(_creature, &"StairCreature")
		return
	_black.show()
	_player.set_physics_process(false)
	await get_tree().create_timer(1.2).timeout
	get_tree().reload_current_scene()


## The key of an action as the player knows it, for example "E".
func _key_name(action: StringName) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			return event.as_text().split(" ")[0]
	return String(action)


func _climb_on(delta: float) -> void:
	if creature_distance() <= catch_distance:
		_start_struggle()
		return
	_climbed = minf(_climbed + (climb_speed + faster_per_hit * hits) * delta, _climb.curve.get_baked_length())
	_place_creature()
	_step_left -= delta
	if _step_left <= 0.0:
		_step_left = step_seconds
		creature_stepped.emit(_creature.global_position)


func _place_creature() -> void:
	var curve: Curve3D = _climb.curve
	var here: Vector3 = _climb.to_global(curve.sample_baked(_climbed))
	var ahead: Vector3 = _climb.to_global(curve.sample_baked(minf(_climbed + 0.5, curve.get_baked_length())))
	_creature.global_position = here
	var way: Vector3 = ahead - here
	if Vector2(way.x, way.z).length() > 0.01:
		# Its front is -Z.
		_creature.rotation.y = atan2(-way.x, -way.z)


func _find_player() -> bool:
	if not is_instance_valid(_player):
		var found: Array[Node] = get_tree().root.find_children("*", "PlayerController", true, false)
		_player = found[0] as PlayerController if not found.is_empty() else null
	return is_instance_valid(_player)
