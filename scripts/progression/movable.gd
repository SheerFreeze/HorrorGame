class_name Movable
extends StaticBody3D
## Something the player pushes aside once to see what is behind or under it.
## Put how it looks under this node. It slides by `moves_by` and turns by `turns_by`.

signal moved

## Remembered under this name. Empty: back in place when the level starts again.
@export var id: StringName = &""
@export var prompt: String = "Move it aside"
@export var moves_by: Vector3 = Vector3(0.4, 0.0, 0.0)
## In degrees.
@export var turns_by: Vector3 = Vector3.ZERO
@export_range(0.1, 5.0, 0.1, "suffix:s") var seconds: float = 0.7

var is_moved: bool = false


func _ready() -> void:
	if id != &"" and Progress.has(id):
		is_moved = true
		collision_layer = 0
		position += moves_by
		rotation_degrees += turns_by


func get_prompt() -> String:
	return prompt


func interact(_user: Node3D) -> void:
	if is_moved:
		return
	is_moved = true
	collision_layer = 0
	Progress.add(id)
	moved.emit()
	var tween: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_property(self, "position", position + moves_by, seconds)
	tween.tween_property(self, "rotation_degrees", rotation_degrees + turns_by, seconds)
