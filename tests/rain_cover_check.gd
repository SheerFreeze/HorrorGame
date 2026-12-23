extends Node
## Checks the rain underground in the real level: it is not drawn in the cellar, the hidden passage and
## on the stairs below, its sound stays (muffled) in the cellar, and both come back upstairs.
## Run headless: godot --headless --fixed-fps 60 --path . res://tests/rain_cover_check.tscn

var _failed: int = 0
var _player: PlayerController
var _rain: Node3D
var _sound: RainSound


func _ready() -> void:
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("FAIL  ran out of time")
		get_tree().quit(1))
	Progress.clear()
	var level: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	# Without the story and the entity: the opening would put a player who is moved about by hand back in bed.
	for other: String in ["Route", "Entity"]:
		var node: Node = level.get_node_or_null(other)
		if node != null:
			level.remove_child(node)
			node.free()
	add_child(level)
	_player = level.get_node("Player")
	(_player.get_node("Death") as Death).restart = false
	_rain = level.get_node("Night/Rain")
	_sound = level.get_node("RainSound")
	var descent: Descent = level.get_node("Descent")
	# Only where the rain is seen and heard is tried here: nothing on the stairs may start.
	for area: Node in descent.find_children("*", "Area3D", true, false):
		if not area is RainZone:
			(area as Area3D).set_deferred("monitoring", false)
	await _wait(1.0)

	await _stand(Vector3(28.5, 0.1, 16.0))
	_check("on the ground floor the rain is drawn", _rain.visible)
	await _stand(Vector3(20.0, 0.1, -20.0))
	_check("outside the rain is drawn", _rain.visible)

	await _stand(Vector3(28.5, -2.6, 16.0))
	var zone: RainZone = _sound.current_zone()
	_check("in the cellar the rain is not drawn", not _rain.visible)
	_check("in the cellar its sound still plays, muffled", zone != null and zone.name == "Cellar" and zone.inside_db > RainZone.SILENT_DB and zone.muffle_hz < 1000.0 and _playing() > 0.0, "%s, %.4f" % [zone.name if zone != null else "open air", _playing()])
	if zone != null:
		print("      cellar: indoor recording at %.1f dB, low-pass at %.0f Hz" % [zone.inside_db, zone.muffle_hz])

	await _stand(descent.to_global(Vector3(-6.0, 0.05, 0)))
	zone = _sound.current_zone()
	_check("in the hidden passage the rain is not drawn", not _rain.visible, zone.name if zone != null else "open air")

	await _stand(descent.to_global(Vector3(1.5, 0.05, 0)))
	zone = _sound.current_zone()
	_check("in the stairs' mouth the rain is not drawn, and is heard faintly, duller than in the cellar", not _rain.visible and zone != null and zone.name == "FirstFlight" and _playing() > 0.0 and _playing() < 0.05 and zone.muffle_hz <= 200.0, "%s, %.4f" % [zone.name if zone != null else "open air", _playing()])
	await _stand(descent.to_global(Vector3(12.6, -11.1, 6.0)))
	zone = _sound.current_zone()
	_check("on the second flight it is gone", not _rain.visible and zone != null and zone.name == "Stairs" and _playing() < 0.001, "%s, %.4f" % [zone.name if zone != null else "open air", _playing()])
	await _stand(descent.to_global(Vector3(-2.0, -18.3, 12.6)))
	zone = _sound.current_zone()
	_check("at the foot of the stairs it is still not the open air's sound", not _rain.visible and zone != null, zone.name if zone != null else "open air")
	await _stand(descent.to_global(Vector3(-40.0, -22.0, 12.6)))
	zone = _sound.current_zone()
	_check("in the realm there is no rain to see or hear", not _rain.visible and zone != null and zone.name == "Realm" and _playing() < 0.001, "%s, %.4f" % [zone.name if zone != null else "open air", _playing()])

	await _stand(Vector3(28.5, 0.1, 16.0))
	_check("back on the ground floor the rain is drawn again", _rain.visible)
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


## How loud the rain's three recordings are together right now.
func _playing() -> float:
	var total: float = 0.0
	for player: String in ["Outside", "Inside", "Roof"]:
		total += (_sound.get_node(player) as AudioStreamPlayer).volume_linear
	return total


## Puts the player somewhere and holds them there long enough for the sound to settle.
func _stand(place: Vector3) -> void:
	_player.set_physics_process(false)
	_player.velocity = Vector3.ZERO
	_player.global_position = place
	await _wait(7.0)


func _check(what: String, is_good: bool, note: String = "") -> void:
	if not is_good:
		_failed += 1
	print("%s  %s%s" % ["ok  " if is_good else "FAIL", what, "" if note == "" else "  [%s]" % note])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
