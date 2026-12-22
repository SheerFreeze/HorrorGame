extends Label
## The dot in the middle of the screen. It goes while the gun is aimed: the gun's own
## sights show where the shot goes then.

@export_range(1.0, 40.0, 0.5) var fade_speed: float = 14.0

@onready var _player: PlayerController = owner


func _process(delta: float) -> void:
	var is_aiming: bool = _player.pistol != null and _player.pistol.is_aiming
	modulate.a = move_toward(modulate.a, 0.0 if is_aiming else 1.0, fade_speed * delta)
