class_name StairAmbush
extends Node3D
## What happens on the stairs down: some force disturbs the flashlight until it fails, and then
## something comes slowly up out of the dark. It is the node `Ambush` in scenes/levels/descent/descent.tscn.
##  - FlickerPoint (an area, move it): from here the flashlight flickers more and more.
##  - `fail_flashlight()`: the flashlight goes dark and stays dark. `Glow` comes up so the stairs can just be made out.
##  - `send_creature()`: `Creature` appears at the start of the path `Climb` and walks up it.
##  - `end()`: the creature goes and the flashlight works again.
## The descent calls the last three: see the signal connections on the node `Descent`.

signal flicker_started
signal flashlight_failed
signal creature_sent
## One footstep of the creature, for sounds.
signal creature_stepped(place: Vector3)
## The creature is as near as `Catch Distance`. It stops there; what happens next is not built yet.
signal reached_player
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

var is_flickering: bool = false
var has_flashlight_failed: bool = false
var is_creature_coming: bool = false
var has_reached_player: bool = false

var _player: PlayerController
var _flicker_time: float = 0.0
var _step_left: float = 0.0
var _climbed: float = 0.0
## The flashlight's own settings, to put back.
var _own_flicker_always: bool = false
var _own_flicker_rate: float = 1.0

@onready var _creature: Node3D = $Creature
@onready var _climb: Path3D = $Climb
@onready var _glow: Light3D = $Glow


func _ready() -> void:
	_creature.visible = false
	_glow.light_energy = 0.0
	_glow.visible = false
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
	if is_creature_coming and not has_reached_player:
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
	_climbed = 0.0
	_step_left = step_seconds
	_place_creature()
	_creature.visible = true
	creature_sent.emit()


## The creature goes and the flashlight works again.
func end() -> void:
	is_creature_coming = false
	has_reached_player = false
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


func _climb_on(delta: float) -> void:
	if creature_distance() <= catch_distance:
		has_reached_player = true
		reached_player.emit()
		return
	_climbed = minf(_climbed + climb_speed * delta, _climb.curve.get_baked_length())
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
