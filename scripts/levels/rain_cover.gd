class_name RainCover
extends Node
## Stops the rain being drawn while the player is underground: in the cellar, on the stairs below it
## and in the realm. It only hides it; the rain's sound is not touched (that is `RainSound` and its zones).
## Scene use: the node `RainCover` in scenes/levels/descent/descent.tscn. It finds the rain by itself:
## whatever the player's `RainFollow` keeps around them.

signal covered
signal uncovered

## The rain is hidden while the player's feet are lower than this, in world metres.
## The ground floor is at 0 and the cellar floor at -2.7, so -1.2 is halfway down the cellar stairs.
@export_range(-50.0, 10.0, 0.05, "suffix:m") var below_height: float = -1.2
## The node on the player that keeps the rain around them.
@export var follow_name: String = "RainFollow"

var is_covered: bool = false

var _player: PlayerController
var _rain: Node3D


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = Progress.find_player(Progress.level_of(self))
		if _player == null:
			return
	if _rain == null or not is_instance_valid(_rain):
		var follow: RemoteTransform3D = _player.get_node_or_null(follow_name) as RemoteTransform3D
		_rain = follow.get_node_or_null(follow.remote_path) as Node3D if follow != null else null
		if _rain == null:
			return
		is_covered = not _rain.visible
	var wanted: bool = _player.global_position.y < below_height
	if wanted == is_covered:
		return
	is_covered = wanted
	_rain.visible = not wanted
	if wanted:
		covered.emit()
	else:
		uncovered.emit()
