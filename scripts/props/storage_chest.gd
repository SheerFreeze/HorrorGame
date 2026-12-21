class_name StorageChest
extends StaticBody3D
## A chest to keep things in. Scene: scenes/props/storage/storage_chest.tscn. Its
## contents are in the Inventory, the same for every chest in the game.

@export var prompt: String = "Open the chest"
@export_range(10.0, 120.0, 1.0, "suffix:°") var open_angle: float = 75.0
@export_range(0.1, 3.0, 0.05, "suffix:s") var lid_time: float = 0.6

var _tween: Tween

@onready var _hinge: Node3D = $Hinge


func get_prompt() -> String:
	return prompt


func interact(_user: Node3D) -> void:
	_move_lid(-open_angle)
	Inventory.chest_opened.emit(self)


## The bag screen calls this when the player is done.
func close() -> void:
	_move_lid(0.0)


func _move_lid(degrees: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_tween.tween_property(_hinge, "rotation_degrees:x", degrees, lid_time)
