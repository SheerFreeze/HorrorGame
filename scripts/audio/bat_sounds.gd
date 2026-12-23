class_name BatSounds
extends Node
## The sounds of the bat: hands on the wood as it is drawn back, the swing, and what it meets.
## Scene: scenes/audio/bat_sounds.tscn, inside bat.tscn. A sound without a stream is silent.

@export_group("Loudness")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var grip_db: float = -16.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var swing_db: float = -4.0
## Into something that can be hurt.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var body_db: float = 1.0
## Into a wall, a door or furniture.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var knock_db: float = -7.0

@onready var _grip: AudioStreamPlayer = $Grip
@onready var _swing: AudioStreamPlayer = $Swing
@onready var _body: AudioStreamPlayer3D = $Body
@onready var _knock: AudioStreamPlayer3D = $Knock


func _ready() -> void:
	var bat: Bat = get_parent() as Bat
	if bat == null:
		push_warning("BatSounds has to be a child of the Bat.")
		return
	bat.swing_started.connect(_play.bind(_grip, &"grip_db"))
	bat.swung.connect(_play.bind(_swing, &"swing_db"))
	bat.landed.connect(_on_landed)


func _play(player: AudioStreamPlayer, loudness: StringName) -> void:
	if player.stream == null:
		return
	player.volume_db = get(loudness)
	player.play()


func _on_landed(point: Vector3, _into: Node, was_target: bool) -> void:
	var player: AudioStreamPlayer3D = _body if was_target else _knock
	player.global_position = point
	player.volume_db = body_db if was_target else knock_db
	player.play()
