extends ColorRect
## The edges of the view while the player is hurt: a red, veined haze that reaches further in the less they have left,
## and stronger for a moment at each hit. There is no health bar. It is `Health/Screen/Edges`.

## How long the edges take to settle after a change.
@export_range(0.05, 5.0, 0.05, "suffix:s") var settle_seconds: float = 0.8
## How long the red of a hit lasts.
@export_range(0.05, 5.0, 0.05, "suffix:s") var flash_seconds: float = 0.7

var _hurt: float = 0.0
var _flash: float = 0.0

@onready var _health: Health = get_node("../..")
@onready var _death: Death = _health.get_parent().get_node("Death")


func _ready() -> void:
	_health.was_hurt.connect(func(_amount: float, _by: Node3D, _left: float) -> void: _flash = 1.0)


func _process(delta: float) -> void:
	_hurt = move_toward(_hurt, 1.0 - _health.left / _health.full, delta / settle_seconds)
	_flash = move_toward(_flash, 0.0, delta / flash_seconds)
	# A death scene has its own red.
	visible = (_hurt > 0.0 or _flash > 0.0) and not _death.is_dying
	(material as ShaderMaterial).set_shader_parameter(&"hurt", _hurt)
	(material as ShaderMaterial).set_shader_parameter(&"flash", _flash * _flash)
