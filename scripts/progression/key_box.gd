class_name KeyBox
extends StaticBody3D
## A small box on the wall with a three-number lock and the door key inside.
## Scene: scenes/progression/key_box.tscn: origin at its middle, back on the wall, front +Z.
## Using it opens the table with the note pieces and the lock's wheels
## (scenes/progression/torn_note.tscn). `Key` inside can be taken once it is open.

signal opened

@export var open_id: StringName = &"key_box_open"
@export var prompt: String = "Try the key box"
@export_range(10.0, 170.0, 1.0, "suffix:°") var lid_opens: float = 115.0

@onready var _lid: Node3D = $Lid
@onready var _key: KeyItem = get_node_or_null("Key")


func _ready() -> void:
	if Progress.has(open_id):
		collision_layer = 0
		_lid.rotation_degrees.y = lid_opens
	elif _key != null:
		_key.collision_layer = 0
		_key.hide()


func get_prompt() -> String:
	return prompt


func interact(_user: Node3D) -> void:
	var table: TornNoteScreen = get_tree().get_first_node_in_group(&"torn_note")
	if table == null or Progress.has(open_id):
		return
	if not table.code_entered.is_connected(_open):
		table.code_entered.connect(_open)
	table.open(true)


func _open() -> void:
	Progress.add(open_id)
	opened.emit()
	collision_layer = 0
	if _key != null:
		_key.show()
		_key.collision_layer = 2
	create_tween().tween_property(_lid, "rotation_degrees:y", lid_opens, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
