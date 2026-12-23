class_name OpenerSounds
extends Node
## The sounds of every drawer, small furniture door, fridge and attic hatch in the level, heard from where each one is.
## Scene: scenes/audio/opener_sounds.tscn, inside the player. It finds them by itself, also ones that come later,
## and listens to their signals, so a new piece of furniture needs nothing.
## The big doors and the wardrobe's have their own (door_sounds.tscn).

@export_group("Drawers and small doors")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var slide_db: float = -8.0
## Meeting the furniture again when it is pushed shut.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var shut_db: float = -8.0
## A drawer coming to the end of its way out.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var stop_db: float = -12.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var catch_db: float = -6.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var creak_db: float = -14.0
## How many of the small doors have a hinge that creaks. It is always the same ones.
@export_range(0.0, 1.0, 0.05) var creaking_doors: float = 0.4
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var rattle_db: float = -8.0
## Each piece sounds a little lower or higher than the next.
@export_range(0.0, 6.0, 0.1, "suffix:semitones") var pitch_spread: float = 1.5
## Drawers inside a scene with one of these in its file name are metal.
@export var metal_pieces: PackedStringArray = ["filing"]
@export_group("Fridge")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var fridge_db: float = -5.0
@export_group("Attic hatch")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var hatch_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var hatch_drop_db: float = 3.0

## Everything that sounds at once at most.
const VOICES: int = 8
const TAKES: String = "res://resources/audio/openers/%s_takes.tres"

var _voices: Array[AudioStreamPlayer3D] = []
var _next: int = 0
## The sliding or swinging sound of each piece that moves now.
var _moving: Dictionary[Node, AudioStreamPlayer3D] = {}
var _takes: Dictionary[String, AudioStream] = {}
## The drawers and small doors that started just now, each with the number of its move. Nothing is heard of them yet.
var _starting: Dictionary[Node, int] = {}
var _moves: int = 0


func _ready() -> void:
	for kind: String in ["drawer_slide", "drawer_stop", "drawer_shut", "metal_slide", "metal_shut", "door_catch", "door_creak", "door_shut", "rattle", "fridge_open", "fridge_shut", "hatch_swing", "hatch_ladder", "hatch_drop", "hatch_shut", "hatch_locked"]:
		_takes[kind] = load(TAKES % kind)
	for i: int in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.bus = &"Effects"
		voice.max_distance = 40.0
		voice.attenuation_filter_cutoff_hz = 9000.0
		add_child(voice)
		_voices.append(voice)
	get_tree().node_added.connect(_watch)
	for node: Node in get_tree().root.find_children("*", "Node3D", true, false):
		_watch(node)


func _watch(node: Node) -> void:
	if node is Drawer:
		if not node.slide_started.is_connected(_on_drawer_started):
			node.slide_started.connect(_on_drawer_started.bind(node))
			node.slide_ended.connect(_on_drawer_ended.bind(node))
			node.rattled.connect(_on_rattled.bind(node))
	elif node is CabinetDoor:
		if not node.swing_started.is_connected(_on_door_started):
			node.swing_started.connect(_on_door_started.bind(node))
			node.swing_ended.connect(_on_door_ended.bind(node))
			node.rattled.connect(_on_rattled.bind(node))
	elif node is Fridge:
		if not node.swing_started.is_connected(_on_fridge_started):
			node.swing_started.connect(_on_fridge_started.bind(node))
			node.swing_ended.connect(_on_fridge_ended.bind(node))
	elif node is AtticHatch:
		if not node.swing_started.is_connected(_on_hatch_started):
			node.swing_started.connect(_on_hatch_started.bind(node))
			node.ladder_dropped.connect(_on_hatch_dropped.bind(node))
			node.closed.connect(_on_hatch_closed.bind(node))
			node.rattled.connect(func() -> void: _play("hatch_locked", node, hatch_db - 4.0, 5.0))


## True once the piece is really moving. The entity rearranges rooms out of sight by opening things in no time at all
## (`open(0.0)`): those are over before two frames have passed, and must not be heard.
func _really_moves(piece: Node) -> bool:
	_moves += 1
	var move: int = _moves
	_starting[piece] = move
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(piece):
		return false
	if _starting.get(piece, 0) != move:
		return false
	_starting.erase(piece)
	return piece.is_inside_tree()


func _on_drawer_started(_is_opening: bool, drawer: Drawer) -> void:
	_stop_moving(drawer)
	if not await _really_moves(drawer):
		return
	# A slower drawer slides lower. One thrown open is simply cut off when it stops.
	var hurry: float = clampf(0.45 / maxf(drawer.slide_seconds, 0.05), 0.7, 1.5)
	_moving[drawer] = _play("metal_slide" if _is_metal(drawer) else "drawer_slide", drawer, slide_db, 3.0, _own_pitch(drawer) * hurry)


func _on_drawer_ended(is_shut: bool, drawer: Drawer) -> void:
	_stop_moving(drawer)
	if _starting.erase(drawer):
		return
	if is_shut:
		_play("metal_shut" if _is_metal(drawer) else "drawer_shut", drawer, shut_db, 3.0, _own_pitch(drawer))
	else:
		_play("drawer_stop", drawer, stop_db, 3.0, _own_pitch(drawer))


func _on_door_started(is_opening: bool, door: CabinetDoor) -> void:
	_stop_moving(door)
	if not await _really_moves(door):
		return
	if is_opening:
		_play("door_catch", door, catch_db, 3.0, _own_pitch(door))
	if _number_of(door) * 0.5 + 0.5 < creaking_doors:
		_moving[door] = _play("door_creak", door, creak_db, 3.0, _own_pitch(door))


func _on_door_ended(is_shut: bool, door: CabinetDoor) -> void:
	_stop_moving(door)
	if _starting.erase(door):
		return
	if is_shut:
		_play("door_shut", door, shut_db, 3.0, _own_pitch(door))


func _on_rattled(piece: Node3D) -> void:
	_play("rattle", piece, rattle_db, 3.0, _own_pitch(piece))


func _on_fridge_started(is_opening: bool, fridge: Fridge) -> void:
	if is_opening:
		_play("fridge_open", fridge, fridge_db, 4.0, 1.0, 1.0)


func _on_fridge_ended(is_shut: bool, fridge: Fridge) -> void:
	if is_shut:
		_play("fridge_shut", fridge, fridge_db, 4.0, 1.0, 1.0)


## Down: the panel swings, then the ladder runs out. Up: the other way round.
func _on_hatch_started(is_opening: bool, hatch: AtticHatch) -> void:
	var first: Array = ["hatch_swing", hatch.swing_seconds]
	var second: Array = ["hatch_ladder", hatch.ladder_seconds]
	if not is_opening:
		var other: Array = first
		first = second
		second = other
	_play_for(first, hatch)
	await get_tree().create_timer(first[1], false, true).timeout
	if is_instance_valid(hatch) and hatch.is_moving:
		_play_for(second, hatch)


func _on_hatch_dropped(hatch: AtticHatch) -> void:
	_play("hatch_drop", hatch, hatch_drop_db, 7.0, 1.0, -2.5)


func _on_hatch_closed(hatch: AtticHatch) -> void:
	_play("hatch_shut", hatch, hatch_db, 6.0)


## A sound of the hatch, as long as that part of its way takes.
func _play_for(what: Array, hatch: AtticHatch) -> void:
	var length: float = {"hatch_swing": 1.35, "hatch_ladder": 0.7}[what[0]]
	_play(what[0], hatch, hatch_db, 6.0, clampf(length / maxf(what[1], 0.05), 0.5, 2.0))


func _stop_moving(piece: Node) -> void:
	if _moving.has(piece):
		var voice: AudioStreamPlayer3D = _moving[piece]
		# It may have been given to something else since.
		if voice.get_meta(&"piece", null) == piece.get_instance_id():
			voice.stop()
		_moving.erase(piece)


func _play(kind: String, piece: Node3D, loudness: float, unit_size: float, pitch: float = 1.0, up: float = 0.0) -> AudioStreamPlayer3D:
	var voice: AudioStreamPlayer3D = _voices[_next]
	_next = (_next + 1) % _voices.size()
	voice.stop()
	voice.set_meta(&"piece", piece.get_instance_id())
	voice.stream = _takes[kind]
	voice.volume_db = loudness
	voice.unit_size = unit_size
	voice.pitch_scale = pitch
	voice.global_position = piece.global_position + Vector3.UP * up
	voice.play()
	return voice


func _own_pitch(piece: Node3D) -> float:
	return pow(2.0, _number_of(piece) * pitch_spread / 12.0)


## From -1 to 1, always the same for one piece: from its name and the place of what it is part of.
func _number_of(piece: Node3D) -> float:
	var generator := RandomNumberGenerator.new()
	generator.seed = hash([String(piece.name), Vector3i((piece.get_parent() as Node3D).global_position * 10.0)])
	return generator.randf_range(-1.0, 1.0)


func _is_metal(piece: Node) -> bool:
	var file: String = piece.owner.scene_file_path.get_file() if piece.owner != null else ""
	for part: String in metal_pieces:
		if file.contains(part):
			return true
	return false
