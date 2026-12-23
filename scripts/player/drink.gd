class_name Drink
extends Node3D
## Drinking something from the bag that gives sanity back: a beer. Under the player's camera;
## scene: scenes/player/drink.tscn. It takes a while, and meanwhile the player can neither
## shoot, swing nor sprint. A second one too soon after the first makes the view sway and blur.

signal opened
signal swallowed
signal finished
## The second one too soon: he feels it.
signal got_drunk
signal sobered

@export_range(0.5, 10.0, 0.1, "suffix:s") var seconds: float = 3.0
@export_group("Too many")
## A drink within this long of the last one is one too many.
@export_range(0.0, 600.0, 5.0, "suffix:s") var too_soon: float = 120.0
@export_range(1.0, 120.0, 1.0, "suffix:s") var drunk_seconds: float = 30.0
## How far the view tilts and drifts.
@export_range(0.0, 20.0, 0.5, "suffix:°") var tilt: float = 5.0
@export_range(0.0, 20.0, 0.5, "suffix:°/s") var drift: float = 4.0
@export_range(0.0, 6.0, 0.1) var blur: float = 2.2

var is_drinking: bool = false
## 1 is the worst of it, 0 is sober.
var drunk: float = 0.0

var _item: Item
var _time: float = 0.0
var _since_last: float = INF
var _drunk_left: float = 0.0
var _swallows: int = 0
var _clock: float = 0.0
var _rest: Vector3 = Vector3.ZERO
var _roll: float = 0.0

@onready var _player: PlayerController = _find_player()
@onready var _camera: Camera3D = get_parent() as Camera3D
@onready var _look: Node3D = $Bottle
@onready var _blur: ColorRect = $Screen/Blur


func _ready() -> void:
	_rest = _look.position
	_look.hide()
	_blur.hide()
	var death: Node = _player.get_node_or_null("Death")
	if death != null:
		death.connect(&"started", stop)


## Drops it, and clears the view at once: the player is dying.
func stop() -> void:
	if is_drinking:
		is_drinking = false
		_look.hide()
		_player.can_sprint = true
		_player.pistol.can_shoot = true
	_drunk_left = 0.0
	drunk = 0.0
	_roll = 0.0
	_blur.hide()


## Takes it out of the bag and drinks it. False while he drinks already, or has none.
func start(item: Item) -> bool:
	if is_drinking or item == null or not _player.pistol.can_shoot \
			or _player.pistol.process_mode == Node.PROCESS_MODE_DISABLED or not Inventory.bag.take(item.id):
		return false
	is_drinking = true
	_item = item
	_time = 0.0
	_swallows = 0
	_player.pistol.can_shoot = false
	_look.show()
	opened.emit()
	return true


func _physics_process(delta: float) -> void:
	_since_last += delta
	if is_drinking:
		_drink(delta)
	if _drunk_left > 0.0 or _roll != 0.0:
		_sway(delta)


func _drink(delta: float) -> void:
	_time += delta
	_player.can_sprint = false
	var part: float = clampf(_time / seconds, 0.0, 1.0)
	# Up to the mouth, held there, and down again.
	var raised: float = smoothstep(0.0, 0.22, part) * (1.0 - smoothstep(0.86, 1.0, part))
	_look.position = _rest + Vector3(-0.12, 0.2, 0.1) * raised
	_look.rotation_degrees = Vector3(105.0 * raised, 0.0, 10.0 * (1.0 - raised))
	if _swallows < 3 and part > 0.3 + 0.18 * _swallows:
		_swallows += 1
		swallowed.emit()
	if part < 1.0:
		return
	is_drinking = false
	_look.hide()
	_player.can_sprint = true
	_player.pistol.can_shoot = true
	_give(_item.sanity)
	if _since_last < too_soon:
		_drunk_left = drunk_seconds
		got_drunk.emit()
	_since_last = 0.0
	finished.emit()


func _give(amount: float) -> void:
	for node: Node in Progress.level_of(self).find_children("*", "Entity", true, false):
		var entity: Entity = node as Entity
		if entity.has_method(&"gain_sanity"):
			entity.call(&"gain_sanity", amount)
		else:
			entity.lose_sanity(-amount)


func _sway(delta: float) -> void:
	_clock += delta
	var was_drunk: bool = _drunk_left > 0.0
	_drunk_left = maxf(_drunk_left - delta, 0.0)
	drunk = smoothstep(0.0, 6.0, _drunk_left) * smoothstep(0.0, 4.0, drunk_seconds - _drunk_left)
	_roll = deg_to_rad(tilt) * sin(_clock * 0.9) * drunk
	_camera.rotation.z = _roll
	if not _player.is_physics_processing():
		drunk = 0.0
	_player.rotation.y += deg_to_rad(drift) * sin(_clock * 0.53 + 1.0) * drunk * delta
	(_blur.material as ShaderMaterial).set_shader_parameter(&"amount", blur * drunk * (0.75 + 0.25 * sin(_clock * 1.7)))
	_blur.visible = drunk > 0.01
	if was_drunk and _drunk_left <= 0.0:
		_roll = 0.0
		_camera.rotation.z = 0.0
		sobered.emit()


func _find_player() -> PlayerController:
	var node: Node = get_parent()
	while node != null and not node is PlayerController:
		node = node.get_parent()
	return node as PlayerController
