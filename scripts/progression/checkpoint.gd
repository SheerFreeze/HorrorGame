class_name Checkpoint
extends Area3D
## Walking into it saves the game's state once. Scene: scenes/progression/checkpoint.tscn.
## The player comes back at `ReturnPoint`, facing where its arrow (-Z) points.

signal reached

@export var id: StringName = &"checkpoint"
## Only works once this has been done. Empty: always.
@export var needs: StringName = &""

@onready var _return_point: Marker3D = $ReturnPoint


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if not body is PlayerController or Progress.has(id):
		return
	if needs != &"" and not Progress.has(needs):
		return
	Progress.add(id)
	Progress.save_checkpoint(id, _return_point.global_transform, Progress.level_of(self))
	reached.emit()
