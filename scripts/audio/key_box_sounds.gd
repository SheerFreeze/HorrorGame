class_name KeyBoxSounds
extends Node3D
## The sounds of the key box on the wall: a click for each turn of a number wheel, the latch and the
## little door when the numbers are right, and a rattle when the shut door is pulled.
## Scene: scenes/audio/key_box_sounds.tscn, inside the key box; it listens to the box's signals.

@export_group("Loudness")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var dial_db: float = -10.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var latch_db: float = -4.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var door_db: float = -4.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var rattle_db: float = -4.0

var _open_delay: float = 0.35


func _ready() -> void:
	var box: Node = get_parent()
	if not box.has_signal(&"dial_turned"):
		return
	if "open_delay" in box:
		_open_delay = box.open_delay
	box.dial_turned.connect(_on_dial_turned)
	box.opened.connect(_on_opened)
	box.rattled.connect(_play.bind(&"Rattle", &"rattle_db"))


func _on_dial_turned(_dial: int, _digit: int) -> void:
	_play(&"Dial", &"dial_db")


func _on_opened() -> void:
	_play(&"Latch", &"latch_db")
	# The door moves a moment after the last number.
	await get_tree().create_timer(_open_delay, false).timeout
	_play(&"Door", &"door_db")


func _play(player_name: StringName, level: StringName) -> void:
	var player: AudioStreamPlayer3D = get_node(NodePath(player_name))
	player.volume_db = get(level)
	player.play()
