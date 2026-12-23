extends Node
## For listening, not a check: the level without its story and without the entity, to walk on every ground.
## Keys 1 to 7 go to a ground, T switches between the old and the new footsteps.
## Run with a window: godot --path . res://tests/footsteps_listen.tscn

const GROUNDS: Array[Array] = [
	["1 house, boots on wood", Vector3(6, 0.1, 22)], ["2 upstairs, old boards", Vector3(12.44, 4.85, 6)],
	["3 cellar, wet rock", Vector3(28, -2.6, 16)], ["4 garage, concrete", Vector3(-38, 0.1, 52)],
	["5 driveway, gravel", Vector3(28, 0.1, 60)], ["6 lawn, mud", Vector3(28, 0.1, -12)],
	["7 attic, old boards", Vector3(28, 8.7, 16)],
]
const OLD: Dictionary[String, String] = {
	"wood": "wood", "old_wood": "wood", "stone": "stone", "damp": "stone", "gravel": "gravel", "grass": "grass",
}

var _player: PlayerController
var _label := Label.new()
var _place: int = 0
var _is_old: bool = false
var _new: Dictionary[String, Array] = {}


func _ready() -> void:
	var level: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for unwanted: String in ["Route", "Entity"]:
		var node: Node = level.get_node_or_null(unwanted)
		if node != null:
			node.free()
	add_child(level)
	_player = level.get_node("Player")
	for ground: String in OLD:
		var surface: FootstepSurface = _surface(ground)
		_new[ground] = [surface.steps, surface.run, surface.land, surface.echo]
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
	elif key.physical_keycode == KEY_T:
		_is_old = not _is_old
		for ground: String in OLD:
			var surface: FootstepSurface = _surface(ground)
			surface.steps = load("res://resources/audio/footsteps/%s_takes.tres" % OLD[ground]) if _is_old else _new[ground][0]
			surface.run = null if _is_old else _new[ground][1]
			surface.land = null if _is_old else _new[ground][2]
			surface.echo = 0.0 if _is_old else _new[ground][3]
		_tell()


func _go(number: int) -> void:
	_place = number
	_player.global_position = GROUNDS[number][1]
	_player.velocity = Vector3.ZERO
	_tell()


func _tell() -> void:
	_label.text = "%s   -   %s footsteps\nkeys 1 to 7: another ground    T: old or new" % [GROUNDS[_place][0], "OLD" if _is_old else "NEW"]


func _surface(ground: String) -> FootstepSurface:
	return load("res://resources/audio/footsteps/%s.tres" % ground)
