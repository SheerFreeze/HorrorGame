extends Node3D
## Opens and shuts a drawer, a metal drawer, a small door, the fridge and the attic hatch from 1.5 m away,
## and says which takes play and how loud. Also counts what the real level has.
## Run headless, in real time: godot --headless --path . res://tests/opener_sounds_check.tscn

var _failed: int = 0
var _heard := AudioEffectCapture.new()
var _sounds: OpenerSounds
var _kinds: Array[String] = []
var _was: Dictionary[Node, String] = {}


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(70.0).timeout.connect(func() -> void: get_tree().quit(1))
	Progress.clear()
	_heard.buffer_length = 4.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"), _heard)
	var player: PlayerController = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	player.position = Vector3(0.0, -0.6, 1.5)
	add_child(player)
	player.set_physics_process(false)
	_sounds = player.get_node("OpenerSounds")
	# Added after the player, so they are found as they come.
	var dresser: Node3D = _put("bedroom/dresser")
	var drawer: Drawer = dresser.find_children("*", "Drawer", true, false)[0]
	await _hear("drawer out", drawer.open, 0.8, ["drawer_slide", "drawer_stop"])
	await _hear("drawer in", drawer.close, 0.8, ["drawer_slide", "drawer_shut"])
	await _hear("drawer thrown open", drawer.open.bind(0.12), 0.6, ["drawer_slide", "drawer_stop"])
	drawer.close()
	await _wait(0.7)
	await _hear("drawer in no time", drawer.open.bind(0.0), 0.6, [])
	await _hear("and back in no time", drawer.close.bind(0.0), 0.6, [])
	await _hear("a normal one after it", drawer.open, 0.8, ["drawer_slide", "drawer_stop"])
	drawer.close()
	await _wait(0.7)
	drawer.key_id = &"no_such_key"
	await _hear("locked drawer", drawer.interact.bind(null), 0.6, ["rattle"])
	dresser.queue_free()

	var filing: Node3D = _put("office/filing_cabinet")
	drawer = filing.find_children("*", "Drawer", true, false)[0]
	await _hear("metal drawer out", drawer.open, 0.8, ["metal_slide", "drawer_stop"])
	await _hear("metal drawer in", drawer.close, 0.8, ["metal_slide", "metal_shut"])
	filing.queue_free()

	var counter: Node3D = _put("kitchen/counter")
	var door: CabinetDoor = counter.find_children("*", "CabinetDoor", true, false)[0]
	_sounds.creaking_doors = 0.0
	await _hear("small door open", door.open, 0.8, ["door_catch"])
	await _hear("small door shut", door.close, 0.8, ["door_shut"])
	_sounds.creaking_doors = 1.0
	await _hear("door in no time", door.open.bind(0.0), 0.6, [])
	await _hear("door back in no time", door.close.bind(0.0), 0.6, [])
	await _hear("a creaking one", door.open, 0.8, ["door_catch", "door_creak"])
	counter.queue_free()

	var fridge: Fridge = _put("kitchen/fridge")
	await _hear("fridge open", fridge.open_door, 1.2, ["fridge_open"])
	await _hear("fridge shut", fridge.close_door, 1.6, ["fridge_shut"])
	fridge.queue_free()

	var hatch: AtticHatch = (load("res://scenes/props/attic_hatch.tscn") as PackedScene).instantiate()
	hatch.open_id = &""
	hatch.position = Vector3(0.0, 2.4, -1.0)
	add_child(hatch)
	hatch.key_id = &"no_such_key"
	await _hear("hatch locked", hatch.interact.bind(null), 0.9, ["hatch_locked"])
	await _hear("hatch down", hatch.open, 3.2, ["hatch_swing", "hatch_ladder", "hatch_drop"])
	await _hear("hatch up", hatch.close, 2.9, ["hatch_ladder", "hatch_swing", "hatch_shut"])
	hatch.queue_free()

	var level: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var found: Array[int] = []
	for kind: String in ["Drawer", "CabinetDoor", "Fridge", "AtticHatch"]:
		found.append(level.find_children("*", kind, true, false).size())
	level.free()
	print("      in the level: %d drawers, %d small doors, %d fridges, %d hatches" % found)
	Progress.clear()
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _process(_delta: float) -> void:
	if _sounds == null:
		return
	for voice: Node in _sounds.get_children():
		var player: AudioStreamPlayer3D = voice as AudioStreamPlayer3D
		var kind: String = player.stream.resource_path.get_file().trim_suffix("_takes.tres") if player.playing else ""
		if kind != "" and _was.get(voice, "") != kind:
			_kinds.append(kind)
		_was[voice] = kind


func _put(piece: String) -> Node3D:
	var thing: Node3D = (load("res://scenes/props/furniture/%s.tscn" % piece) as PackedScene).instantiate()
	add_child(thing)
	return thing


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _hear(label: String, use: Callable, seconds: float, wanted: Array) -> void:
	await _wait(0.7)
	_kinds.clear()
	_heard.clear_buffer()
	use.call()
	await _wait(seconds)
	var best: float = 0.000001
	for frame: Vector2 in _heard.get_buffer(_heard.get_frames_available()):
		best = maxf(best, maxf(absf(frame.x), absf(frame.y)))
	var peak: float = linear_to_db(best)
	if label == "a creaking one":
		# These two start in the same moment, in either order.
		_kinds.sort()
		wanted.sort()
	var good: bool = _kinds == wanted and (peak < -80.0 if wanted.is_empty() else peak > -36.0 and peak < -1.0)
	print("%s %-20s %6.1f dBFS  %s" % ["CHK " if good else "FAIL", label, peak, ", ".join(_kinds)])
	if not good:
		_failed += 1
