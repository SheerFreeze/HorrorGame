class_name CrawlerBody
extends Node3D
## The look of the Crawler: the Blender model (assets/models/creatures/crawler.glb) with its
## twitchy crawl. Scene: scenes/enemies/crawler_body.tscn. Only looks: it hits nothing, makes
## no sound and does not move by itself. Whoever uses it moves its parent.
##
## The origin is on the floor under its hips and it faces -Z. Call crawl() and hold_still(),
## and set floor_speed to how fast its parent moves so the hands and feet keep to the floor.

## Metres a second the crawl covers when it plays at its own speed.
@export_range(0.1, 3.0, 0.01, "suffix:m/s") var crawl_covers: float = 0.42
## How fast its parent moves over the floor. The crawl plays faster or slower to match.
@export_range(0.0, 6.0, 0.01, "suffix:m/s") var floor_speed: float = 0.42:
	set(value):
		floor_speed = value
		_match_speed()
## Off: nothing moves it but advance(), for pictures taken frame by frame.
@export var plays_by_itself: bool = true

@onready var _player: AnimationPlayer = $Model/AnimationPlayer


func _ready() -> void:
	_player.get_animation(&"crawl").loop_mode = Animation.LOOP_LINEAR
	if not plays_by_itself:
		_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	crawl()


func crawl() -> void:
	_player.play(&"crawl")
	_match_speed()


## Stops where it is, mid-step.
func hold_still() -> void:
	_player.pause()


## Moves the crawl on by this many seconds. Only needed with Plays By Itself off.
func advance(seconds: float) -> void:
	_player.advance(seconds)


func _match_speed() -> void:
	if _player != null:
		_player.speed_scale = floor_speed / maxf(crawl_covers, 0.01)
