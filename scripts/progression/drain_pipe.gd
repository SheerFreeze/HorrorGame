class_name DrainPipe
extends StaticBody3D
## The pipe under the bathroom sink with the watch in it. By hand it does not turn; with
## the wrench it comes apart and the watch is his. Part of scenes/progression/drain_watch.tscn,
## which goes where the sink stands, turned the same way.

## He tried it without the wrench.
signal tried
## The pipe came apart and the watch is out.
signal opened

@export var wrench_id: StringName = &"wrench"
@export var watch_id: StringName = &"drain_watch"
## Remembered once he has tried it by hand: from then on he knows he needs a wrench.
@export var tried_id: StringName = &"pipe_tried"
@export var prompt: String = "Try the pipe"
@export var prompt_with_wrench: String = "Open the pipe"
@export var message_without: String = ""
@export var message_opened: String = ""
## How the watch is named in the journal, where it can be looked at again.
@export var journal_title: String = "The watch"
## The look down the drain from above, which goes once the watch is out.
@export var drain: NodePath
## The piece of pipe that comes off.
@export var comes_off: NodePath


func _ready() -> void:
	if Progress.has(watch_id):
		_show_open()


func get_prompt() -> String:
	if Progress.has(watch_id):
		return ""
	return prompt_with_wrench if Progress.has(wrench_id) else prompt


func interact(_user: Node3D) -> void:
	if Progress.has(watch_id):
		return
	if not Progress.has(wrench_id):
		if message_without != "":
			Progress.message_shown.emit(message_without)
		Progress.add(tried_id)
		tried.emit()
		return
	Journal.keep_thing(watch_id, journal_title, &"watch_screen")
	Progress.add(watch_id)
	_show_open()
	opened.emit()
	if message_opened != "":
		Progress.message_shown.emit(message_opened)
	var screen: Node = get_tree().get_first_node_in_group(&"watch_screen")
	if screen != null:
		screen.call(&"open")


func _show_open() -> void:
	var look: Node = get_node_or_null(drain)
	if look != null:
		look.queue_free()
	var piece: Node3D = get_node_or_null(comes_off) as Node3D
	if piece != null:
		piece.hide()
	# Nothing left to do here.
	collision_layer = 0
