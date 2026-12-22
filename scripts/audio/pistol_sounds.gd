class_name PistolSounds
extends Node
## The sounds of the pistol: shot, dry click, the clip coming out, each round going in,
## the clip going back, and a bullet going into something that can be hurt.
## Scene: scenes/audio/pistol_sounds.tscn, inside pistol.tscn.

@export_group("Loudness")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var shot_db: float = 3.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var dry_db: float = -6.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var clip_db: float = -6.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var round_db: float = -8.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var hit_db: float = 0.0

@onready var _shot: AudioStreamPlayer = $Shot
@onready var _dry: AudioStreamPlayer = $Dry
@onready var _clip_out: AudioStreamPlayer = $ClipOut
@onready var _round: AudioStreamPlayer = $Round
@onready var _clip_in: AudioStreamPlayer = $ClipIn
@onready var _hit: AudioStreamPlayer3D = $Hit


func _ready() -> void:
	var pistol: Pistol = get_parent() as Pistol
	if pistol == null:
		push_warning("PistolSounds has to be a child of the Pistol.")
		return
	pistol.fired.connect(_play.bind(_shot, &"shot_db"))
	pistol.emptied.connect(_play.bind(_dry, &"dry_db"))
	pistol.reload_started.connect(_play.bind(_clip_out, &"clip_db"))
	pistol.round_loaded.connect(_play.bind(_round, &"round_db"))
	pistol.clip_going_in.connect(_play.bind(_clip_in, &"clip_db"))
	pistol.hit.connect(_on_hit)


func _play(player: AudioStreamPlayer, loudness: StringName) -> void:
	player.volume_db = get(loudness)
	player.play()


## Only things that take the shot sound of flesh. Walls and doors have no sound yet.
func _on_hit(point: Vector3, into: Node) -> void:
	var target: Node = into
	while target != null and not target.has_method("take_shot"):
		target = target.get_parent()
	if target == null:
		return
	_hit.global_position = point
	_hit.volume_db = hit_db
	_hit.play()
