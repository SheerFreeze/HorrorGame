class_name WallSwitchSounds
extends AudioStreamPlayer3D
## The click of a wall switch. Scene: scenes/audio/wall_switch_sounds.tscn, inside wall_switch.tscn.

@export var on_takes: AudioStreamRandomizer
## Also when it does nothing.
@export var off_takes: AudioStreamRandomizer


func _ready() -> void:
	var wall_switch: WallSwitch = get_parent() as WallSwitch
	if wall_switch == null:
		push_warning("WallSwitchSounds has to be a child of a WallSwitch.")
		return
	wall_switch.flipped.connect(_on_flipped)


func _on_flipped(lights_came_on: bool) -> void:
	stream = on_takes if lights_came_on else off_takes
	play()
