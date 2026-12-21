class_name FootstepZone
extends Area3D
## A place with its own footstep surface, for example the concrete cellar.
## Move or resize its box in the editor. It wins over the floor's material.

@export var surface: FootstepSurface
## Where zones overlap, the highest wins.
@export var zone_priority: int = 0
