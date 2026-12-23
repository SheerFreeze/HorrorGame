extends Node
## Prints how loud each rain recording is in a few places, and with other blends downstairs.
## Run headless: godot --headless --path . res://tests/rain_check.tscn

const PLACES: Dictionary[String, Vector3] = {
	"lawn": Vector3(28, 0.1, -12), "great room": Vector3(6, 0.1, 22), "kitchen side": Vector3(50, 0.1, 22),
	"Bedroom 2": Vector3(12.44, 4.85, 6), "cellar": Vector3(28, -2.6, 16),
	# Standing: the ears are 1.65 m over the passage floor.
	"hidden passage": Vector3(68.78, -2.7, 22.3),
}

var _capture := AudioEffectCapture.new()


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(50.0).timeout.connect(func() -> void: get_tree().quit(1))
	var level: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	level.get_node("Entity").process_mode = Node.PROCESS_MODE_DISABLED
	# The story is taken out before the level starts: its opening holds the player in bed.
	var route: Node = level.get_node_or_null("Route")
	if route != null:
		route.free()
	add_child(level)
	_capture.buffer_length = 3.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Rain"), _capture)
	var rain: RainSound = level.get_node("RainSound")
	var player: PlayerController = level.get_node("Player")
	rain.blend_time = 0.1
	for place: String in PLACES:
		player.global_position = PLACES[place]
		await _tell(place, rain)
	player.global_position = PLACES["great room"]
	var ground: RainZone = rain.get_node("Zones/MainFloor")
	for blend: float in [0.0, 0.5, 1.0]:
		ground.blend = blend
		await _tell("great room, blend %.1f" % blend, rain)
	get_tree().quit()


func _tell(label: String, rain: RainSound) -> void:
	await get_tree().create_timer(0.8).timeout
	_capture.clear_buffer()
	await get_tree().create_timer(2.0).timeout
	var frames: PackedVector2Array = _capture.get_buffer(_capture.get_frames_available())
	var energy: float = 0.0
	for frame: Vector2 in frames:
		energy += (frame.x * frame.x + frame.y * frame.y) * 0.5
	var zone: RainZone = rain.current_zone()
	var parts: PackedStringArray = []
	for player: String in ["Outside", "Inside", "Roof"]:
		parts.append("%s %.1f" % [player.to_lower(), maxf((rain.get_node(player) as AudioStreamPlayer).volume_db, -99.0)])
	print("CHK %-22s %-10s %s | total %.1f dBFS" % [label, zone.name if zone != null else &"open air", ", ".join(parts), linear_to_db(sqrt(energy / maxi(frames.size(), 1)))])
