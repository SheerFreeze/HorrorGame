class_name OpeningSounds
extends AudioStreamPlayer3D
## The noise that wakes the player at the start: a floorboard just outside the bedroom door.
## Scene: scenes/audio/opening_sounds.tscn, placed under the Opening. The door makes its own sounds.
## Then the sheets as he sits up (`SitUp`) and his hand in the bag before the flashlight comes out (`Rummage`),
## heard at the ear; their loudness is on those two nodes.

## How far outside the door, on the side away from the bed.
@export_range(0.0, 5.0, 0.1, "suffix:m") var behind_door: float = 1.0


func _ready() -> void:
	var opening: Opening = get_parent() as Opening
	if opening == null:
		push_warning("OpeningSounds has to be a child of the Opening.")
		return
	opening.noise_made.connect(_make_noise.bind(opening))
	opening.woke_up.connect(_on_woke_up.bind(opening))


func _make_noise(opening: Opening) -> void:
	var door: Door = Progress.find_door(Progress.level_of(self), opening.door_name)
	if door != null:
		var bed: Vector3 = (opening.get_node("BedView") as Node3D).global_position
		var side: float = -signf(door.to_local(bed).z)
		global_position = door.to_global(Vector3(door.width * 0.5, 0.0, side * behind_door))
	play()


func _on_woke_up(opening: Opening) -> void:
	# He lies awake a moment, sits up, then reaches into the bag.
	await get_tree().create_timer(opening.wakes_seconds, false).timeout
	($SitUp as AudioStreamPlayer).play()
	await get_tree().create_timer(opening.sit_seconds, false).timeout
	($Rummage as AudioStreamPlayer).play()
