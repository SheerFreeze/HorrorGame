class_name LatchSounds
extends Node
## The sounds of working the closet latch with the bent hanger: the wire, the hook on the latch,
## the latch falling back, and the hand that takes the hanger and tears it away.
## The hand coming up out of the dark makes no sound: the grab is the first there is of it.
## Scene: scenes/audio/latch_sounds.tscn, inside scenes/progression/latch_pick.tscn.
## All of it is heard at the ear: the player is bent over the crack.

@export_group("Loudness")
## Taking hold of the hanger.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var wire_db: float = -9.0
## The wire scraping back out along the door.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var slip_db: float = -5.0
## The hook taking the weight of the latch.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var caught_db: float = -7.0
## The latch falling back.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var dropped_db: float = -4.0
## The hand closing round the wire, and its tugging.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var grab_db: float = -4.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var tug_db: float = -5.0
## The hanger torn away: the scrape, then the latch slamming down.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var pulled_db: float = 0.0
## How long after the scrape the latch slams down.
@export_range(0.0, 1.0, 0.01, "suffix:s") var slam_after: float = 0.09


func _ready() -> void:
	var game: LatchGameScreen = get_parent().get_node_or_null("Game") as LatchGameScreen
	if game == null:
		push_warning("LatchSounds: its parent has no latch game called Game.")
		return
	game.picked_up.connect(_play.bind($Wire, &"wire_db"))
	game.slipped.connect(_play.bind($Slip, &"slip_db"))
	game.latch_caught.connect(_play.bind($Caught, &"caught_db"))
	game.latch_dropped.connect(_play.bind($Dropped, &"dropped_db"))
	game.hand_gripped.connect(_on_hand_gripped)
	game.pulled_away.connect(_on_pulled_away)


func _play(player: AudioStreamPlayer, loudness: StringName) -> void:
	player.volume_db = get(loudness)
	player.play()


func _on_hand_gripped() -> void:
	_play($Grab, &"grab_db")
	_play($Tug, &"tug_db")


func _on_pulled_away() -> void:
	# It may be torn away early, or without the hand ever having gripped it.
	($Tug as AudioStreamPlayer).stop()
	_play($Yank, &"pulled_db")
	await get_tree().create_timer(slam_after, false).timeout
	_play($Clack, &"pulled_db")
