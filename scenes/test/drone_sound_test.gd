extends Node3D
## For listening to the chase drone in the real house, without the story: the entity comes for the player
## `first_after` seconds in, and again `again_after` seconds after each chase ends. The corner of the
## screen shows how far it is and where the filter stands. F1 has the drone's sliders.

@export var first_after: float = 5.0
@export var again_after: float = 15.0

var _was: Entity.State = Entity.State.WAITING

@onready var _entity: Entity = $Main/Entity
@onready var _drone: ChaseDrone = $Main/Entity/ChaseDrone
@onready var _readout: Label = $Screen/Readout


func _enter_tree() -> void:
	# Before the level starts: the story's opening would hold the player in bed.
	var route: Node = get_node_or_null("Main/Route")
	if route != null:
		route.free()


func _ready() -> void:
	await get_tree().create_timer(first_after, false).timeout
	while true:
		# It is told to come, and where the player is, until it has found them.
		while _entity.state != Entity.State.CHASE:
			_entity.take_form()
			var camera: Camera3D = get_viewport().get_camera_3d()
			if camera != null:
				_entity.hear(camera.global_position, 200.0)
			await get_tree().create_timer(1.0, false).timeout
		while _entity.state == Entity.State.CHASE:
			await get_tree().create_timer(0.5, false).timeout
		await get_tree().create_timer(again_after, false).timeout


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	if _entity.state != _was:
		_was = _entity.state
		print("Drone test: %s at %.1f m, low-pass %d Hz" % [Entity.State.keys()[_was], _entity.global_position.distance_to(camera.global_position), roundi(_drone.get_cutoff_hz())])
	_readout.text = "%s   %.1f m   low-pass %d Hz   drone %s" % [
		Entity.State.keys()[_entity.state], _entity.global_position.distance_to(camera.global_position), roundi(_drone.get_cutoff_hz()),
		"on" if ($Main/Entity/ChaseDrone/Drone as AudioStreamPlayer).playing else "off"]
