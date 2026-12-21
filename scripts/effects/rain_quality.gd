extends Node3D
## Thins the rain on lower graphics quality. On High every layer keeps the Amount
## set in the Inspector.

## Share of the drops on Low, Medium and High.
@export var share: Array[float] = [0.4, 0.7, 1.0]
## How heavy the rain is, on every quality. 2 is twice the drops. Changing it restarts the rain.
@export_range(0.1, 2.0, 0.05) var heaviness: float = 1.0:
	set(value):
		heaviness = value
		_apply()

var _full_amount: Dictionary[GPUParticles3D, int] = {}


func _ready() -> void:
	for child: Node in get_children():
		var layer: GPUParticles3D = child as GPUParticles3D
		if layer != null:
			_full_amount[layer] = layer.amount
	Settings.changed.connect(_on_setting_changed)
	_apply()


func _on_setting_changed(group: String, key: String) -> void:
	if group == "display" and key == "quality":
		_apply()


func _apply() -> void:
	var quality: int = Settings.get_value("display", "quality")
	for layer: GPUParticles3D in _full_amount:
		var amount: int = roundi(_full_amount[layer] * share[quality] * heaviness)
		# Setting it restarts the rain, so only when it really changes.
		if layer.amount != amount:
			layer.amount = amount
