class_name EntityMind
extends Node
## How far the player's mind has slipped. There is no meter in the game: it only
## shows in what happens. When it is gone, the entity takes form and hunts.
## Numbers come from entity.gd.

## The mind just gave way.
signal slipped

## 1 is steady, 0 is gone.
var sanity: float = 1.0


## `gaze` is how squarely the player is looking at the entity, 0 to 1. `in_light`: they
## have any light at all, their flashlight too. `by_lamp`: they stand in the light of a
## lit house light. The flashlight only stops the loss; a house light gives sanity back.
func update(delta: float, gaze: float, in_light: bool, by_lamp: bool, entity: Entity) -> void:
	var change: float = 0.0
	if gaze > 0.0:
		change = -entity.sanity_lost_looking * gaze
	elif by_lamp:
		change = entity.sanity_regained_in_light
	elif not in_light:
		change = -entity.sanity_lost_in_dark
	shift(change * delta)


## Takes sanity away at once, or gives it back. For frights and story moments.
func shift(amount: float) -> void:
	var before: float = sanity
	sanity = clampf(sanity + amount, 0.0, 1.0)
	if before > 0.0 and sanity <= 0.0:
		slipped.emit()


func is_gone() -> bool:
	return sanity <= 0.0
