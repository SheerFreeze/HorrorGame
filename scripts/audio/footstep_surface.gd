class_name FootstepSurface
extends Resource
## The footstep sounds of one kind of ground. The files are in resources/audio/footsteps/.

## Single steps. One is picked at random each time, never the same twice in a row.
## Open it to change the random pitch and volume, or to add and remove takes.
@export var steps: AudioStreamRandomizer
## Sounds for crawling. Empty: the steps are used for crawling too.
@export var crawl: AudioStreamRandomizer
## Balances this surface against the others.
@export_range(-24.0, 12.0, 0.5, "suffix:dB") var trim_db: float = 0.0
## Ground with any of these materials sounds like this surface.
@export var materials: Array[Material] = []
@export_group("What follows the player")
## The steps of the one behind the player on this ground: not the player's own. Empty: the player's.
@export var follower_steps: AudioStreamRandomizer
## The same, running. Empty: its walking steps.
@export var follower_run: AudioStreamRandomizer
