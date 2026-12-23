class_name EntityHit
extends StaticBody3D
## What a bullet meets when it hits the entity's hunting body: one upright shape on
## physics layer 4, which the pistol shoots at and nothing walks into. It is only there
## while the entity has a body. Sizes come from the form; what a hit does is in entity.gd.

## A bullet went in here.
signal shot(point: Vector3, direction: Vector3)
## A weapon held in the hand struck here.
signal struck(point: Vector3, strength: float)

const SHOT_LAYER: int = 0b1000

@onready var _collision: CollisionShape3D = $Shape
@onready var _shape: CylinderShape3D = _collision.shape as CylinderShape3D


func _ready() -> void:
	collision_mask = 0
	set_on(false)


## The pistol calls this on whatever its bullet meets.
func take_shot(point: Vector3, direction: Vector3) -> void:
	shot.emit(point, direction)


## A weapon held in the hand calls this. `strength` 1 counts as much as a bullet.
func take_blow(point: Vector3, strength: float = 1.0) -> void:
	struck.emit(point, strength)


func set_on(value: bool) -> void:
	collision_layer = SHOT_LAYER if value else 0
	_collision.disabled = not value


func is_on() -> bool:
	return collision_layer != 0


## Stands on the entity's origin, this high and this wide.
func fit(height: float, radius: float) -> void:
	height = maxf(height, 0.2)
	if not is_equal_approx(_shape.height, height) or not is_equal_approx(_shape.radius, radius):
		_shape.height = height
		_shape.radius = radius
	_collision.position.y = height * 0.5
