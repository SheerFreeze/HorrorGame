class_name ArrivalSounds
extends Node
## The sounds of the beginning: the drive up in the rain, the engine off, the car door, the keys on
## their hook, the bag put down, the bed and a tired breath. Scene: scenes/audio/arrival_sounds.tscn,
## inside the Arrival; it listens to that node's signals. An empty slot is silent.
## Skipping stops all of it at once. In the car the game's own rain is held down and the rain on
## the car's roof plays instead.

@export_group("Loudness")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var drive_db: float = -6.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var car_rain_db: float = -4.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var engine_off_db: float = -6.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var car_door_db: float = -3.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var keys_db: float = -6.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var bag_db: float = -3.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var sheets_db: float = -8.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var sigh_db: float = -10.0
## How far the game's own rain is held down while he sits in the car.
@export_range(-40.0, 0.0, 0.5, "suffix:dB") var rain_in_the_car_db: float = -18.0
@export_group("Times")
## The drive and the rain on the roof come up with the picture.
@export_range(0.0, 10.0, 0.1, "suffix:s") var fade_in: float = 1.5
## Into the scene Parking: the engine recording starts (it idles 2 s, then dies), and the drive fades under it.
@export_range(0.0, 20.0, 0.1, "suffix:s") var engine_off_after: float = 1.6
## Into the scene Parking: the car door opens, and the rain outside comes back.
@export_range(0.0, 20.0, 0.1, "suffix:s") var door_after: float = 3.7
## Into the scene Bed: he lies down.
@export_range(0.0, 20.0, 0.1, "suffix:s") var sheets_after: float = 1.4
## Into the scene Bed: the breath out.
@export_range(0.0, 20.0, 0.1, "suffix:s") var sigh_after: float = 2.8
## Everything fades with his eyes.
@export_range(0.0, 10.0, 0.1, "suffix:s") var eyes_fade: float = 2.6

const SILENT_DB: float = -60.0

var _run: int = 0
var _rain: RainSound
var _rain_db: float = 0.0
var _fades: Array[Tween] = []


func _ready() -> void:
	var arrival: Node = get_parent()
	if not arrival.has_signal(&"scene_began"):
		return
	arrival.scene_began.connect(_on_scene_began)
	arrival.keys_hung.connect(_hit.bind(&"Keys", &"keys_db"))
	arrival.bag_put_down.connect(_hit.bind(&"Bag", &"bag_db"))
	arrival.eyes_closing.connect(_on_eyes_closing)
	arrival.finished.connect(_on_finished)


func _on_scene_began(scene_name: StringName) -> void:
	_run += 1
	match scene_name:
		&"Road":
			_hold_rain_down()
			_bring_up(&"Drive", drive_db)
			_bring_up(&"CarRain", car_rain_db)
		&"Parking":
			_later(engine_off_after, func() -> void:
				_hit(&"EngineOff", &"engine_off_db")
				_fade(&"Drive", SILENT_DB, 1.0, true))
			_later(door_after, func() -> void:
				_hit(&"CarDoor", &"car_door_db")
				_fade(&"CarRain", SILENT_DB, 0.5, true)
				_let_rain_back(0.5))
		&"Bed":
			_later(sheets_after, _hit.bind(&"Sheets", &"sheets_db"))
			_later(sigh_after, _hit.bind(&"Sigh", &"sigh_db"))
		_:
			# Indoors: nothing of the car is left.
			_fade(&"Drive", SILENT_DB, 0.3, true)
			_fade(&"CarRain", SILENT_DB, 0.3, true)
			_let_rain_back(0.3)


func _on_eyes_closing() -> void:
	for player: AudioStreamPlayer in _players():
		if player.playing:
			_fade(player.name, SILENT_DB, eyes_fade, true)


func _on_finished(_was_skipped: bool) -> void:
	_run += 1
	for fade: Tween in _fades:
		fade.kill()
	_fades.clear()
	for player: AudioStreamPlayer in _players():
		player.stop()
	_let_rain_back(0.0)


func _players() -> Array[AudioStreamPlayer]:
	var found: Array[AudioStreamPlayer] = []
	for child: Node in get_children():
		if child is AudioStreamPlayer:
			found.append(child)
	return found


## Calls it that many seconds from now, unless another scene has begun or it is over by then.
func _later(seconds: float, what: Callable) -> void:
	var run: int = _run
	await get_tree().create_timer(seconds, false).timeout
	if run == _run:
		what.call()


func _hit(player_name: StringName, level: StringName) -> void:
	var player: AudioStreamPlayer = get_node(NodePath(player_name))
	if player.stream == null:
		return
	player.volume_db = get(level)
	player.play()


func _bring_up(player_name: StringName, level: float) -> void:
	var player: AudioStreamPlayer = get_node(NodePath(player_name))
	if player.stream == null:
		return
	player.volume_db = SILENT_DB
	player.play()
	_fade(player_name, level, fade_in, false)


func _fade(player_name: StringName, level: float, seconds: float, stops: bool) -> void:
	var player: AudioStreamPlayer = get_node(NodePath(player_name))
	if not player.playing:
		return
	var fade: Tween = create_tween()
	fade.tween_property(player, ^"volume_db", level, maxf(seconds, 0.01))
	if stops:
		fade.tween_callback(player.stop)
	_fades.append(fade)


func _hold_rain_down() -> void:
	if _rain == null:
		for node: Node in get_tree().root.find_children("*", "Node3D", true, false):
			if node is RainSound:
				_rain = node
				_rain_db = _rain.volume_db
				break
	if _rain != null:
		_rain.volume_db = _rain_db + rain_in_the_car_db


func _let_rain_back(seconds: float) -> void:
	if _rain == null or not is_instance_valid(_rain):
		return
	if seconds <= 0.0:
		_rain.volume_db = _rain_db
		return
	var fade: Tween = create_tween()
	fade.tween_property(_rain, ^"volume_db", _rain_db, seconds)
	_fades.append(fade)
