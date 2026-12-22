class_name EntityForm
extends Node
## One hunting form of the entity: a node under Forms in entity.tscn. It picks one
## for each hunt. The numbers that make this form different are here; what all forms
## share is on the entity itself. A form that behaves in its own way has its own
## script that extends this one, such as entity_crawler.gd.

## Off: it never picks this form.
@export var enabled: bool = true
## How often it picks this form compared with the others.
@export_range(0.0, 10.0, 0.1) var chance: float = 1.0
## What this form looks like.
@export var body: EntityBody

## On: it works on doors without a sound of its own. Only the door itself is heard.
@export var silent: bool = false

@export_group("Speed (metres per second)")
## The player walks 1.8 and sprints 3.2.
@export var wander_speed: float = 1.0
@export var investigate_speed: float = 1.8
@export var chase_speed: float = 2.8
@export var retreat_speed: float = 3.6

@export_group("Sight")
## How far it sees a standing player. Crouching and crawling shorten this.
@export var sight_distance: float = 14.0
## How high its eyes are. High eyes see over furniture.
@export var eye_height: float = 1.1
## On: under a bed it only ever finds the player it saw going there, or by its own way of looking.
@export var misses_hidden_player: bool = false

@export_group("Hearing (how far each sound carries, metres)")
@export var hear_sprint: float = 20.0
@export var hear_walk: float = 7.0
@export var hear_crouch: float = 1.0
@export var hear_door: float = 15.0

@export_group("Light")
## The flashlight keeps it away within this distance.
@export var light_reach: float = 11.0
## Extra battery used while the beam holds it, times the normal use.
@export var light_extra_drain: float = 3.0
## Off: the light does not keep it away, but only slows it down.
@export var light_drives_back: bool = true
## Its speed in the light if that does not drive it back, times the normal speed.
@export_range(0.0, 1.0) var light_slowdown: float = 0.5

@export_group("Doors, searching and catching")
## Seconds a closed door holds it.
@export var door_seconds: float = 3.0
## Seconds it searches near the place it lost the player.
@export var search_seconds: float = 20.0
## How close it has to be to catch the player.
@export var catch_distance: float = 0.9

@export_group("Being shot")
## How high and how wide the part of it is that a bullet can hit, in metres.
@export var hit_height: float = 1.1
@export var hit_radius: float = 0.6
## Metres that part sits ahead of its middle, for a body that reaches far forward.
@export var hit_forward: float = 0.0
## The hits that stagger it (Shot Hits Needed on the entity), times this.
@export_range(0.1, 10.0, 0.1) var hits_needed_times: float = 1.0

@export_group("Shadow smoke")
## Dark smoke swirls around this form's body. Off: this form has none.
@export var shadow: bool = true
## Metres from its middle to the smoke: about half its width, and a bit.
@export_range(0.1, 5.0, 0.05) var shadow_radius: float = 0.7
## Metres from the floor to the top of the smoke.
@export_range(0.1, 6.0, 0.05) var shadow_height: float = 1.6
## It leaves dark wisps behind as it moves, thickest at its Chase Speed. They hang for
## 2.5 s, also after it has stopped.
@export var shadow_wisps: bool = true
## Metres from its middle within which the wisps are left, and how high they reach.
@export_range(0.05, 3.0, 0.05) var wisps_width: float = 0.35
@export_range(0.1, 6.0, 0.05) var wisps_height: float = 1.5


## It just took this form.
func begin(_entity: Entity) -> void:
	pass


## Its hunt is over.
func stop(_entity: Entity) -> void:
	pass


## True while it does something of its own that keeps it in place.
func is_busy() -> bool:
	return false


## True while it does not move at all, not even to turn.
func is_frozen() -> bool:
	return false


func can_catch() -> bool:
	return true


## Whether it can turn into another form right now.
func can_change() -> bool:
	return not is_busy()


## Something under a bed close by drew its attention. Only for forms that miss hidden players.
func notice_hidden_player(_entity: Entity) -> void:
	pass


## Where it searches next, or Vector3.INF to try a spot near the place it lost the player.
func next_search_spot(_entity: Entity) -> Vector3:
	return Vector3.INF


## Every physics step while it has this form, before it moves.
func update(_delta: float, _entity: Entity) -> void:
	pass


## How fast it comes at the player right now.
func chase_speed_now() -> float:
	return chase_speed


## Shown on screen when Show State is on.
func describe() -> String:
	return ""
