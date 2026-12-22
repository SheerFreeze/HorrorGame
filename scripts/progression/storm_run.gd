class_name StormRun
extends Node3D
## The run back to the house: something rises from the well and comes after the player,
## faster and faster. It ends only when the player is inside (`Inside`) with every outside
## door shut; then those doors stay shut for the rest of the night.
## Scene: scenes/progression/storm_run.tscn, once in the route, after `Locks`.
## `Chaser` is a stand-in that goes straight through everything. The real one, the storm
## and the sounds hang on the signals.

signal started
## The stand-in has left the well and is coming.
signal chase_began
signal caught_player
## The last door shut with the player inside: something hits it from outside.
signal door_hit
signal ended

## It starts once this has happened, and again after dying until it is done.
@export var needs: StringName = &"cellar_key_well"
@export var done_id: StringName = &"storm_run_done"
## Where it rises from: the well.
@export var rises_from: NodePath
## The doors of the house that lead outside.
@export var door_names: Array[String] = ["Door_EntranceHall_to_Outside", "Door_Outside_to_BackHall", "Door_Mudroom_to_Outside"]
## Said by those doors afterwards.
@export var shut_message: String = "Locked"
## A new checkpoint the moment the run is over.
@export var checkpoint_id: StringName = &"after_storm"
@export var restart_when_caught: bool = true
@export_group("Chaser")
## How long it takes to rise before it comes.
@export_range(0.0, 20.0, 0.1, "suffix:s") var head_start: float = 2.5
@export_range(0.5, 10.0, 0.05, "suffix:m/s") var speed_at_first: float = 2.9
@export_range(0.5, 10.0, 0.05, "suffix:m/s") var speed_at_last: float = 3.6
## How long it takes to get from the first speed to the last.
@export_range(1.0, 180.0, 1.0, "suffix:s") var speeds_up_for: float = 40.0
@export_range(0.3, 4.0, 0.05, "suffix:m") var catch_distance: float = 1.1

var is_running: bool = false

var _time: float = 0.0
var _player: PlayerController

@onready var _chaser: Node3D = $Chaser
@onready var _inside: Area3D = $Inside
@onready var _black: ColorRect = $Black/Rect


func _ready() -> void:
	_chaser.hide()
	_black.hide()
	if Progress.has(done_id):
		_seal_doors.call_deferred(true)
		return
	Progress.added.connect(func(id: StringName) -> void:
		if id == needs:
			start())
	# After dying on the run the level starts at the well, and it comes again.
	if Progress.has(needs):
		start.call_deferred()


func start() -> void:
	if is_running or Progress.has(done_id):
		return
	_player = Progress.find_player(Progress.level_of(self))
	if _player == null:
		return
	var from: Node3D = get_node_or_null(rises_from) as Node3D
	_chaser.global_position = (from.global_position if from != null else global_position) + Vector3.DOWN * 2.5
	_chaser.show()
	_time = 0.0
	is_running = true
	_set_entity(false)
	started.emit()


## How fast it comes right now.
func speed() -> float:
	return lerpf(speed_at_first, speed_at_last, clampf((_time - head_start) / speeds_up_for, 0.0, 1.0))


func chaser_position() -> Vector3:
	return _chaser.global_position


func _physics_process(delta: float) -> void:
	if not is_running:
		return
	var was_rising: bool = _time < head_start
	_time += delta
	var place: Vector3 = _chaser.global_position
	if _time < head_start:
		place.y = move_toward(place.y, _player.global_position.y, 2.5 / maxf(head_start, 0.01) * delta)
	else:
		if was_rising:
			chase_began.emit()
		place = place.move_toward(_player.global_position, speed() * delta)
		if place.distance_to(_player.global_position) > 0.2:
			_chaser.look_at(Vector3(_player.global_position.x, place.y, _player.global_position.z))
	_chaser.global_position = place
	if _time >= head_start and place.distance_to(_player.global_position) <= catch_distance:
		_catch()
	elif _is_inside() and _doors().all(_is_shut):
		_end()


func _catch() -> void:
	is_running = false
	caught_player.emit()
	if not restart_when_caught:
		return
	_black.show()
	_player.set_physics_process(false)
	await get_tree().create_timer(1.2).timeout
	get_tree().reload_current_scene()


func _end() -> void:
	is_running = false
	_chaser.hide()
	Progress.add(done_id)
	_seal_doors(false)
	door_hit.emit()
	Progress.add(checkpoint_id)
	Progress.save_checkpoint(checkpoint_id, _player.global_transform, Progress.level_of(self))
	_set_entity(true)
	ended.emit()


## Whether the player stands in the box of `Inside`.
func _is_inside() -> bool:
	var box: BoxShape3D = (_inside.get_node("Zone") as CollisionShape3D).shape as BoxShape3D
	var place: Vector3 = _inside.to_local(_player.global_position).abs()
	return place.x <= box.size.x * 0.5 and place.y <= box.size.y * 0.5 and place.z <= box.size.z * 0.5


## No key opens them again tonight.
func _seal_doors(at_once: bool) -> void:
	for door: Door in _doors():
		door.key_id = &""
		door.free_side = 0
		door.locked_message = shut_message
		if at_once:
			door.place(0.0, true)
		else:
			door.lock_door()


func _doors() -> Array[Door]:
	var found: Array[Door] = []
	for door_name: String in door_names:
		var door: Door = Progress.find_door(Progress.level_of(self), door_name)
		if door != null:
			found.append(door)
	return found


func _is_shut(door: Door) -> bool:
	return not door.is_open and door.degrees_left() < 0.5


## The entity keeps out of this moment.
func _set_entity(is_there: bool) -> void:
	for node: Node in Progress.level_of(self).find_children("*", "Entity", true, false):
		node.set("can_hunt", is_there)
		node.set("can_haunt", is_there)
