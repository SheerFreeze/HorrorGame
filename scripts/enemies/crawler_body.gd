class_name CrawlerBody
extends Node3D
## The look of the Crawler: the Blender model (assets/models/creatures/crawler.glb) with its
## twitchy crawl. Scene: scenes/enemies/crawler_body.tscn. Only looks: it hits nothing, makes
## no sound and does not move by itself. Whoever uses it moves its parent.
##
## The origin is on the floor under its hips and it faces -Z. Call move_at(speed) with how fast its
## parent moves: it crawls or scuttles and keeps hands and feet to the floor. hold_still() stops it.

## Metres a second each loop covers when it plays at its own speed.
@export_range(0.1, 3.0, 0.01, "suffix:m/s") var crawl_covers: float = 0.53
@export_range(0.5, 6.0, 0.01, "suffix:m/s") var scuttle_covers: float = 3.0
## From this speed up it scuttles (the chase); below it, it crawls.
@export_range(0.5, 6.0, 0.01, "suffix:m/s") var scuttle_from: float = 1.6
## How fast its parent moves over the floor. The loop plays faster or slower to match.
@export_range(0.0, 6.0, 0.01, "suffix:m/s") var floor_speed: float = 0.53:
	set(value):
		floor_speed = value
		_match_speed()
## Off: nothing moves it but advance(), for pictures taken frame by frame.
@export var plays_by_itself: bool = true

@onready var _player: AnimationPlayer = $Model/AnimationPlayer


func _ready() -> void:
	for loop: StringName in [&"crawl", &"scuttle"]:
		_player.get_animation(loop).loop_mode = Animation.LOOP_LINEAR
	if not plays_by_itself:
		_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	move_at(floor_speed)


## Crawls or scuttles, whichever suits this speed over the floor.
func move_at(speed: float) -> void:
	floor_speed = speed
	if speed >= scuttle_from:
		scuttle()
	else:
		crawl()


## The slow, twitchy crawl.
func crawl() -> void:
	_player.play(&"crawl", 0.12)
	_match_speed()


## The chase: low, long, quick strides.
func scuttle() -> void:
	_player.play(&"scuttle", 0.12)
	_match_speed()


## Stops where it is, mid-step.
func hold_still() -> void:
	_player.pause()


## Moves the crawl on by this many seconds. Only needed with Plays By Itself off.
func advance(seconds: float) -> void:
	_player.advance(seconds)


func _match_speed() -> void:
	if _player == null:
		return
	var covers: float = scuttle_covers if _player.assigned_animation == &"scuttle" else crawl_covers
	_player.speed_scale = floor_speed / maxf(covers, 0.01)
