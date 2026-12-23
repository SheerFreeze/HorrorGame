class_name Health
extends Node
## How much the player can still take. It is the node `Health` on the player.
## A creature that wounds calls `hurt(amount, by)`; at 0 the node `Death` takes over, so every
## death ends the same way. What kills in one catch (the entity) goes straight to `Death`.
## Health never comes back by itself. The level starting again after a death gives it back whole.

## Something hit the player. `left` is what they have left; at 0 `Death` begins right after.
signal was_hurt(amount: float, by: Node3D, left: float)

@export_range(1.0, 500.0, 1.0) var full: float = 100.0
## After a hit nothing else can hurt the player for this long.
@export_range(0.0, 10.0, 0.1, "suffix:s") var safe_seconds: float = 1.5

var left: float

var _safe_left: float = 0.0

@onready var _death: Death = get_parent().get_node("Death")


func _ready() -> void:
	left = full


func _physics_process(delta: float) -> void:
	_safe_left = maxf(_safe_left - delta, 0.0)


## False: nothing happened, because the last hit was too short ago or the player is dying.
func hurt(amount: float, by: Node3D) -> bool:
	if amount <= 0.0 or _safe_left > 0.0 or left <= 0.0 or _death.is_dying:
		return false
	left = maxf(left - amount, 0.0)
	_safe_left = safe_seconds
	was_hurt.emit(amount, by, left)
	if left <= 0.0:
		if by != null:
			_death.kill(by, by.name)
		else:
			_death.kill(null, Death.UNSEEN)
	return true
