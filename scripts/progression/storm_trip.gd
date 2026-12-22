class_name StormTrip
extends Node
## The one time he goes out again after the run from the well: for the wrench in the
## garage, if he did not fetch it before. It begins once the outside doors are shut for the
## night and he has tried the pipe by hand: the doors take their key again. While he is out
## there he is hunted, again each time he loses it. Back inside with the wrench and every
## outside door shut, they lock for good. Only the mechanics: the storm itself and its
## sounds are others', on the signals here.

## The doors open to the key again.
signal started
signal went_out
signal came_in
## The entity was sent to hunt him.
signal hunt_sent
## The doors are shut for good.
signal ended

## The run from the well, whose doors and inside these are.
@export var storm_run: NodePath
## It begins once this has happened: he knows he needs what is out there.
@export var needs: StringName = &"pipe_tried"
## What he goes out for. With it already in hand the trip never happens.
@export var fetches: StringName = &"wrench"
@export var done_id: StringName = &"storm_trip_done"
## The key that opens the outside doors while it lasts.
@export var door_key: StringName = &"outside_key"
## Shown a moment after it begins. Empty shows nothing.
@export var begins_message: String = ""
@export_range(0.0, 20.0, 0.1, "suffix:s") var message_after: float = 3.0
@export var door_message: String = "Locked"
@export_group("Hunted")
@export var is_hunted: bool = true
## Outside this long before it first comes.
@export_range(0.0, 120.0, 0.5, "suffix:s") var first_hunt_after: float = 8.0
## It is sent again this often while he is out; nothing happens while it still hunts.
@export_range(1.0, 300.0, 0.5, "suffix:s") var hunt_every: float = 25.0

## It hears him from this far each time it is sent, so it comes to him.
@export_range(0.0, 200.0, 1.0, "suffix:m") var hears_from: float = 60.0

var is_running: bool = false

var _player: PlayerController
var _is_out: bool = false
var _hunt_left: float = 0.0
var _message_left: float = 0.0
## The run shuts the doors when the level starts; this waits for that.
var _settling: int = 4

@onready var _run: StormRun = get_node(storm_run)


func _physics_process(delta: float) -> void:
	if _settling > 0:
		_settling -= 1
		return
	if Progress.has(done_id):
		set_physics_process(false)
		return
	if not is_running:
		if Progress.has(_run.done_id) and Progress.has(needs) and not Progress.has(fetches):
			_begin()
		return
	if _message_left > 0.0:
		_message_left -= delta
		if _message_left <= 0.0 and begins_message != "":
			Progress.message_shown.emit(begins_message)
	if _player == null or not is_instance_valid(_player):
		return
	var is_out: bool = not _run.is_inside(_player)
	if is_out != _is_out:
		_is_out = is_out
		_hunt_left = first_hunt_after
		if is_out:
			went_out.emit()
		else:
			came_in.emit()
	if is_out and is_hunted:
		_hunt_left -= delta
		if _hunt_left <= 0.0:
			_hunt_left = hunt_every
			_send_hunt()
	if not is_out and Progress.has(fetches) and _run.are_doors_shut():
		_end()


func _begin() -> void:
	_player = Progress.find_player(Progress.level_of(self))
	is_running = true
	_is_out = false
	_message_left = message_after
	_run.open_doors_again(door_key, door_message)
	started.emit()


func _end() -> void:
	is_running = false
	_run.seal_doors()
	Progress.add(done_id)
	ended.emit()


func _send_hunt() -> void:
	for node: Node in Progress.level_of(self).find_children("*", "Entity", true, false):
		var entity: Entity = node as Entity
		# Nothing happens while it already hunts. Hearing him brings it to where he is
		# instead of searching the house first.
		entity.take_form()
		entity.hear(_player.global_position, hears_from)
	hunt_sent.emit()
