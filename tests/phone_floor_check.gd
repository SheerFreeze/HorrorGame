extends Node
## In the real level: rings the phone in the upstairs bedroom and measures how it is heard from there, from the
## upstairs hall, on the way down and in the great room, with and without the floor counting.
## Run headless, in real time: godot --headless --path . res://tests/phone_floor_check.tscn

## Where the feet are.
const PLACES: Dictionary[String, Vector3] = {
	"beside it": Vector3(12.4, 4.85, 16.5), "8 m off, same floor": Vector3(19.2, 4.85, 16.5),
	"halfway down": Vector3(6, 1.5, 22), "great room": Vector3(6, 0.1, 22), "kitchen": Vector3(46, 0.1, 14),
}

var _failed: int = 0
var _heard := AudioEffectCapture.new()


func _ready() -> void:
	# Never leave a broken run going.
	get_tree().create_timer(80.0).timeout.connect(func() -> void: get_tree().quit(1))
	var level: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	level.get_node("Entity").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(level)
	var phone: Phone = level.get_node("Route/Phones/Bedroom1")
	var sounds: PhoneSounds = phone.get_node("PhoneSounds")
	var ring: AudioStreamPlayer3D = sounds.get_node("Ring")
	var ears := Camera3D.new()
	add_child(ears)
	_heard.buffer_length = 3.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Phone"), _heard)
	await get_tree().create_timer(1.0).timeout
	phone.ring()
	var with_floor: float = sounds.floor_db
	var hertz: float = sounds.floor_lowpass_hz
	var change: Dictionary[String, float] = {}
	for place: String in PLACES:
		var levels: Array[Vector2] = []
		for counts: bool in [false, true]:
			sounds.floor_db = with_floor if counts else 0.0
			sounds.floor_lowpass_hz = hertz if counts else PhoneSounds.OPEN_HZ
			ears.global_position = PLACES[place] + Vector3.UP * 1.6
			ears.make_current()
			ring.play(0.3)
			await get_tree().create_timer(0.4).timeout
			_heard.clear_buffer()
			await get_tree().create_timer(1.5).timeout
			levels.append(_measure())
		change[place] = levels[1].x - levels[0].x
		print("      %-20s before %6.1f dBFS RMS, now %6.1f   above 2 kHz %6.1f, now %6.1f" % [place, levels[0].x, levels[1].x, levels[0].y, levels[1].y])
		if place == "great room":
			_say(levels[1].x > -45.0, "downstairs it is still heard")
	_say(absf(change["beside it"]) < 1.0 and absf(change["8 m off, same floor"]) < 1.0, "on its own floor nothing changes")
	_say(change["great room"] < -5.0 and change["great room"] > -16.0, "in the great room it is quieter (%.1f dB)" % change["great room"])
	_say(change["halfway down"] < -0.5 and change["halfway down"] > change["great room"] + 1.0, "halfway down it is in between (%.1f dB)" % change["halfway down"])
	phone.stop_ringing()
	await get_tree().create_timer(0.6).timeout
	_say(not ring.playing, "it stops")
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


## All of it, and what is above 2 kHz.
func _measure() -> Vector2:
	var frames: PackedVector2Array = _heard.get_buffer(_heard.get_frames_available())
	var share: float = 1.0 - exp(-TAU * 2000.0 / AudioServer.get_mix_rate())
	var low := Vector2.ZERO
	var lower := Vector2.ZERO
	var all: float = 0.0
	var high: float = 0.0
	for frame: Vector2 in frames:
		all += frame.length_squared() * 0.5
		low += (frame - low) * share
		var rest: Vector2 = frame - low
		lower += (rest - lower) * share
		high += (rest - lower).length_squared() * 0.5
	var count: float = maxf(frames.size(), 1)
	return Vector2(maxf(linear_to_db(sqrt(all / count)), -99.0), maxf(linear_to_db(sqrt(high / count)), -99.0))


func _say(good: bool, what: String) -> void:
	print("%s %s" % ["CHK " if good else "FAIL", what])
	if not good:
		_failed += 1
