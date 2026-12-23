extends Node
## For listening, not a check: the level without its story and without the entity, to walk on every ground.
## Keys 1 to 7 go to a ground; G lets something follow: one step 0.12 s after each of yours, 3 m behind.
## Run with a window: godot --path . res://tests/footsteps_listen.tscn

const GROUNDS: Array[Array] = [
	["1 house, wood", Vector3(6, 0.1, 22)], ["2 upstairs, old boards", Vector3(12.44, 4.85, 6)],
	["3 cellar, damp stone", Vector3(28, -2.6, 16)], ["4 garage, concrete", Vector3(-38, 0.1, 52)],
	["5 driveway, gravel", Vector3(28, 0.1, 60)], ["6 lawn", Vector3(28, 0.1, -12)],
	["7 attic, old boards", Vector3(28, 8.7, 16)],
]
const DELAY: float = 0.12
const BEHIND: float = 3.0

var _player: PlayerController
var _feet: Footsteps
var _label := Label.new()
var _place: int = 0
var _is_followed: bool = false
## Stands in for the entity: it only has the signals.
var _follower := Node3D.new()


func _ready() -> void:
	var level: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for unwanted: String in ["Route", "Entity"]:
		var node: Node = level.get_node_or_null(unwanted)
		if node != null:
			node.free()
	add_child(level)
	_follower.add_user_signal("follower_stepped")
	_follower.add_user_signal("follower_creaked")
	_follower.add_child((load("res://scenes/audio/follower_sounds.tscn") as PackedScene).instantiate())
	add_child(_follower)
	_player = level.get_node("Player")
	_feet = _player.get_node("Footsteps")
	_feet.stepped.connect(_on_stepped)
	var layer := CanvasLayer.new()
	add_child(layer)
	_label.position = Vector2(24, 20)
	layer.add_child(_label)
	_go(0)


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo:
		return
	var number: int = key.physical_keycode - KEY_1
	if number >= 0 and number < GROUNDS.size():
		_go(number)
	elif key.physical_keycode == KEY_G:
		_is_followed = not _is_followed
		_tell()


func _on_stepped(point: Vector3, gait: PlayerController.Gait, _loudness_db: float) -> void:
	if not _is_followed:
		return
	var behind: Vector3 = _player.global_basis.z.normalized() * BEHIND
	var loudness: float = 0.9 if gait == PlayerController.Gait.SPRINT else 0.55
	var surface: FootstepSurface = _feet.current_surface()
	await get_tree().create_timer(DELAY).timeout
	_follower.emit_signal("follower_stepped", point + behind, loudness, surface)


func _go(number: int) -> void:
	_place = number
	_player.global_position = GROUNDS[number][1]
	_player.velocity = Vector3.ZERO
	_tell()


func _tell() -> void:
	_label.text = "%s   -   %s\nkeys 1 to 7: another ground    G: with or without something behind you" % [GROUNDS[_place][0], "SOMETHING FOLLOWS" if _is_followed else "only your own steps"]
