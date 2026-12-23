extends Node
## For listening, not a check: the level without its story, where the steps follow the player at once and
## come back 5 seconds after they go, a little nearer each time. Walk about indoors, stop, walk on.
## Run with a window: godot --path . res://tests/follower_listen.tscn

var _entity: Entity


func _ready() -> void:
	var level: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	# The story's opening would hold the player in bed.
	var route: Node = level.get_node_or_null("Route")
	if route != null:
		route.free()
	_entity = level.get_node("Entity")
	_entity.can_hunt = false
	add_child(level)
	(level.get_node("Player") as Node3D).global_position = Vector3(6, 0.1, 22)
	_entity.follower_gone.connect(_on_gone)
	_entity.follow_player()


func _on_gone(_place: Vector3) -> void:
	await get_tree().create_timer(5.0).timeout
	_entity.follow_player()
