class_name FootstepSurface
extends Resource
## The footstep sounds of one kind of ground. The files are in resources/audio/footsteps/.

## Single steps. One is picked at random each time, never the same twice in a row.
## Open it to change the random pitch and volume, or to add and remove takes.
@export var steps: AudioStreamRandomizer
## Sounds for sprinting. Empty: the steps are used, only louder.
@export var run: AudioStreamRandomizer
## Sounds for coming down from a jump or a fall. Empty: the running ones, or the steps.
@export var land: AudioStreamRandomizer
## Sounds for crawling. Empty: the steps are used for crawling too.
@export var crawl: AudioStreamRandomizer
## Balances this surface against the others.
@export_range(-24.0, 12.0, 0.5, "suffix:dB") var trim_db: float = 0.0
## How much the room rings with it: the reverb on the bus Footsteps. 0 is none.
@export_range(0.0, 1.0, 0.01) var echo: float = 0.0
## Ground with any of these materials sounds like this surface.
@export var materials: Array[Material] = []
