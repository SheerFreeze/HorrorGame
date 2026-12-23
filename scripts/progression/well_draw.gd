class_name WellDraw
extends StaticBody3D
## The well: with a bucket and a rope to lower it on, something is drawn up.
## Scene: scenes/progression/well_draw.tscn, placed on the well. Drawing it up saves a
## checkpoint at `ReturnPoint`, so whatever follows starts again from here.

## The bucket went down.
signal lowered
## The bucket is back up with what was in the well.
signal drawn_up

@export var bucket_id: StringName = &"well_bucket"
## What it is lowered on. Empty: the bucket is enough.
@export var rope_id: StringName = &"well_rope"
## What comes up in the bucket.
@export var gives_id: StringName = &"cellar_key_well"
## Whatever else comes up with it.
@export var also_gives: Array[StringName] = []
## Remembered once the player has looked down the well without a bucket.
@export var seen_id: StringName = &"well_seen"
@export var checkpoint_id: StringName = &"well"
@export_range(0.5, 20.0, 0.1, "suffix:s") var draw_seconds: float = 4.0
## How far down the bucket goes.
@export_range(0.5, 10.0, 0.1, "suffix:m") var depth: float = 2.6
@export_group("Lines")
@export var look_prompt: String = "Look down the well"
@export var no_bucket_message: String = ""
@export var no_rope_message: String = ""
@export var lower_prompt: String = "Lower the bucket"
@export var drawn_message: String = ""

var _is_busy: bool = false

@onready var _bucket: Node3D = $Bucket
@onready var _return_point: Marker3D = $ReturnPoint


func _ready() -> void:
	_bucket.visible = Progress.has(gives_id)


func get_prompt() -> String:
	if _is_busy or Progress.has(gives_id):
		return ""
	return lower_prompt if Progress.has(bucket_id) and _has_rope() else look_prompt


func _has_rope() -> bool:
	return rope_id == &"" or Progress.has(rope_id)


func interact(_user: Node3D) -> void:
	if _is_busy or Progress.has(gives_id):
		return
	if not Progress.has(bucket_id):
		Progress.add(seen_id)
		if no_bucket_message != "":
			Progress.message_shown.emit(no_bucket_message)
		return
	if not _has_rope():
		Progress.add(seen_id)
		if no_rope_message != "":
			Progress.message_shown.emit(no_rope_message)
		return
	_is_busy = true
	lowered.emit()
	_bucket.show()
	var top: float = _bucket.position.y
	var rope: Tween = create_tween()
	rope.tween_property(_bucket, "position:y", top - depth, draw_seconds * 0.4)
	rope.tween_interval(draw_seconds * 0.15)
	rope.tween_property(_bucket, "position:y", top, draw_seconds * 0.45)
	await rope.finished
	_is_busy = false
	for other: StringName in also_gives:
		Progress.add(other)
	Progress.add(gives_id)
	if drawn_message != "":
		Progress.message_shown.emit(drawn_message)
	Progress.add(checkpoint_id)
	Progress.save_checkpoint(checkpoint_id, _return_point.global_transform, Progress.level_of(self))
	drawn_up.emit()
