extends Node
## Takes things the way the game does and measures the pickup sounds.
## Run headless: godot --headless --path . res://tests/pickup_sounds_check.tscn

var _failed: int = 0
var _capture := AudioEffectCapture.new()


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(50.0).timeout.connect(func() -> void: get_tree().quit(1))
	_capture.buffer_length = 3.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"), _capture)
	Progress.clear()
	Inventory.clear()
	var gun: Item = load("res://resources/items/pistol.tres")
	var ammo: Item = load("res://resources/items/ammo.tres")
	var battery: Item = load("res://resources/items/battery.tres")
	await _hear("nothing", func() -> void: pass, false)
	await _hear("a battery into the bag", Inventory.pick_up.bind(battery), true)
	# Let each one ring out, so the next is judged by itself.
	await get_tree().create_timer(1.0).timeout
	($PickupSounds/Bag as AudioStreamPlayer).stop()
	var both: float = await _hear("the gun and its ammo together", func() -> void:
		Inventory.pick_up(gun)
		Inventory.pick_up(ammo, 6), true)
	_say(($PickupSounds/Gun as AudioStreamPlayer).playing and not ($PickupSounds/Bag as AudioStreamPlayer).playing, "only the gun sounds then, not the bag as well (%.1f)" % both)
	await get_tree().create_timer(1.0).timeout
	for found: Array in [["study_key", "Keys"], ["hanger", "Wire"], ["bucket", "Bag"]]:
		var thing: KeyItem = (load("res://scenes/progression/key_item.tscn") as PackedScene).instantiate()
		thing.id = found[0]
		add_child(thing)
		# Which sound it is, is read the moment it starts, so a slow computer changes nothing.
		for player: AudioStreamPlayer in $PickupSounds.get_children():
			player.stop()
		var started: Array[StringName] = []
		await _hear("taking the %s" % found[0], func() -> void:
			thing.interact(null)
			for player: AudioStreamPlayer in $PickupSounds.get_children():
				if player.playing:
					started.append(player.name), true)
		_say(started == [StringName(found[1])], "  that was the sound %s" % found[1])
	var note: Note = (load("res://scenes/progression/note.tscn") as PackedScene).instantiate()
	add_child(note)
	await _hear("a note", note.opened.emit, true)
	Inventory.clear()
	Progress.clear()
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _say(good: bool, what: String) -> void:
	print("%s %s" % ["CHK " if good else "FAIL", what])
	if not good:
		_failed += 1


## Peak in dBFS of the 0.3 s after `use`.
func _hear(label: String, use: Callable, wanted: bool) -> float:
	await get_tree().create_timer(0.05).timeout
	_capture.clear_buffer()
	use.call()
	await get_tree().create_timer(0.3).timeout
	var frames: PackedVector2Array = _capture.get_buffer(_capture.get_frames_available())
	var energy: float = 0.0
	var peak: float = 0.0
	for frame: Vector2 in frames:
		energy += (frame.x * frame.x + frame.y * frame.y) * 0.5
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	var peak_db: float = maxf(linear_to_db(peak), -99.0)
	var good: bool = (peak_db > -40.0) == wanted and peak_db < -1.0
	print("%s %-34s RMS %6.1f  peak %6.1f dBFS" % ["CHK " if good else "FAIL", label, maxf(linear_to_db(sqrt(energy / maxi(frames.size(), 1))), -99.0), peak_db])
	if not good:
		_failed += 1
	return peak_db
