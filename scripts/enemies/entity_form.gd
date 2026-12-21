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

@export_group("Speed (metres per second)")
## The player walks 1.8 and sprints 3.2.
@export var wander_speed: float = 1.0
@export var investigate_speed: float = 1.8
@export var chase_speed: float = 2.8
@export var retreat_speed: float = 3.6

@export_group("Sight")
## How far it sees a standing player. Crouching and crawling shorten this.
@export var sight_distance: float = 14.0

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

@export_group("Doors, searching and catching")
## Seconds a closed door holds it.
@export var door_seconds: float = 3.0
## Seconds it searches near the place it lost the player.
@export var search_seconds: float = 20.0
## How close it has to be to catch the player.
@export var catch_distance: float = 0.9


## It just took this form.
func begin(_entity: Entity) -> void:
	pass


## Every physics step while it has this form, before it moves.
func update(_delta: float, _entity: Entity) -> void:
	pass


## How fast it comes at the player right now.
func chase_speed_now() -> float:
	return chase_speed


## Shown on screen when Show State is on.
func describe() -> String:
	return ""
