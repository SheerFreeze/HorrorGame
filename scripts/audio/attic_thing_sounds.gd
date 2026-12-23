class_name AtticThingSounds
extends Node3D
## The sounds of an attic creature: the sheet it comes out from under, its joints as it gets up, bare feet
## dragged over the boards, its breath, a rattle in the throat when the light stops it, cries and its death.
## Under its sheet it is silent, so nothing tells which sheets are lived in.
## Scene: scenes/audio/attic_thing_sounds.tscn, inside attic_thing.tscn. It only listens to the AtticThing.

@export_group("Loudness")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var sheet_db: float = -2.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var joints_db: float = -6.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var shuffle_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var breath_db: float = -6.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var rattle_db: float = -4.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var cry_db: float = -4.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var death_db: float = -3.0
@export_group("Timing")
## One dragged step for each stretch this long.
@export_range(0.3, 3.0, 0.05, "suffix:m") var step_metres: float = 0.95
## A hit within this long of the last cry only cracks its joints.
@export_range(0.0, 10.0, 0.1, "suffix:s") var cry_every: float = 2.0
## Its breath stops this fast when it stands still, and comes back three times slower.
@export_range(0.02, 2.0, 0.01, "suffix:s") var breath_stops_in: float = 0.12
## Each creature has a voice of its own, up to this much lower or higher.
@export_range(0.0, 6.0, 0.1, "suffix:semitones") var voice_spread: float = 2.0

const SILENT_DB: float = -60.0

var _thing: AtticThing
var _last_place: Vector3
var _walked: float = 0.0
var _still: float = 0.0
var _since_cry: float = 100.0
var _since_hit: float = 100.0
## Whether it was stopped by the light and has not rattled yet.
var _may_rattle: bool = false

@onready var _breath: AudioStreamPlayer3D = $Breath


func _ready() -> void:
	_thing = get_parent() as AtticThing
	if _thing == null:
		push_warning("AtticThingSounds has to be a child of the AtticThing.")
		set_physics_process(false)
		return
	_last_place = _thing.global_position
	var random := RandomNumberGenerator.new()
	random.seed = hash(String(_thing.name))
	var voice: float = pow(2.0, random.randf_range(-voice_spread, voice_spread) / 12.0)
	for kind: String in ["Breath", "Rattle", "Cry", "Death"]:
		(get_node(kind) as AudioStreamPlayer3D).pitch_scale = voice
	_thing.stirred.connect(_on_stirred)
	_thing.rushed.connect(func() -> void: _may_rattle = true)
	_thing.was_hit.connect(_on_hit)
	_thing.died.connect(_on_died)
	_thing.caught_player.connect(_go_quiet)
	_thing.hid_again.connect(_on_hid_again)


func _physics_process(delta: float) -> void:
	_since_cry += delta
	_since_hit += delta
	var moved: Vector3 = _thing.global_position - _last_place
	_last_place = _thing.global_position
	var is_up: bool = _thing.state in [AtticThing.State.SNEAKING, AtticThing.State.RUSHING, AtticThing.State.RETURNING]
	# Only steps of its own: being knocked back is none, and it may be put somewhere else at once.
	var forward: float = moved.dot(-_thing.global_basis.z)
	var walks: bool = is_up and forward > 0.2 * delta and forward < 0.5
	_still = 0.0 if walks else _still + delta
	if walks:
		_walked += forward
		_may_rattle = false
		if _walked >= step_metres:
			_walked = 0.0
			_play(&"Shuffle", shuffle_db)
	elif is_up and _may_rattle and _still > 0.1:
		_may_rattle = false
		if _since_hit > 0.5:
			_play(&"Rattle", rattle_db)
	_breathe(is_up and _still < 0.1, delta)


func _breathe(wanted: bool, delta: float) -> void:
	if wanted and not _breath.playing:
		_breath.volume_db = SILENT_DB
		# Not all of them in step.
		_breath.play(randf() * _breath.stream.get_length())
	if not _breath.playing:
		return
	var full: float = db_to_linear(breath_db)
	var now: float = db_to_linear(_breath.volume_db)
	var seconds: float = breath_stops_in * 3.0 if wanted else breath_stops_in
	now = move_toward(now, full if wanted else 0.0, full * delta / seconds)
	_breath.volume_db = maxf(linear_to_db(now), SILENT_DB)
	if not wanted and now <= 0.0:
		_breath.stop()


func _on_stirred() -> void:
	_play(&"Sheet", sheet_db)
	# Its joints, as it comes up off the floor.
	for part: float in [0.5, 0.8]:
		get_tree().create_timer(_thing.crawl_seconds * part, false, true).timeout.connect(_crack)


func _crack() -> void:
	if _thing.state != AtticThing.State.DEAD and _thing.state != AtticThing.State.HIDDEN:
		_play(&"Joints", joints_db)


func _on_hit(hits_left: int) -> void:
	_since_hit = 0.0
	if hits_left <= 0:
		return
	if _since_cry >= cry_every:
		_since_cry = 0.0
		($Rattle as AudioStreamPlayer3D).stop()
		_play(&"Cry", cry_db)
	else:
		_play(&"Joints", joints_db)


func _on_died() -> void:
	_go_quiet()
	_play(&"Death", death_db)


func _on_hid_again() -> void:
	_go_quiet()
	_play(&"Sheet", sheet_db - 6.0)


func _go_quiet() -> void:
	_may_rattle = false
	for kind: String in ["Breath", "Rattle", "Cry"]:
		(get_node(kind) as AudioStreamPlayer3D).stop()


func _play(kind: StringName, loudness: float) -> void:
	var player: AudioStreamPlayer3D = get_node(NodePath(kind))
	player.volume_db = loudness
	player.play()
