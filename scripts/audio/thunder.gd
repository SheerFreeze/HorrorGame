class_name Thunder
extends Node
## Lightning and its thunder. Every one to three minutes it strikes somewhere, up to 1.7 km off. The flash is
## the signal `lightning_struck`; the thunder follows as late as sound takes to get here (343 m a second, so
## at once to 5 s). Near ones are sudden, loud and sharp; far ones are a late, low roll.
## Scene: inside scenes/audio/rain_sound.tscn (its parent must be the RainSound: it reads where the player's
## ears are from the rain's zones). Indoors it is duller, but less than the rain: walls stop a crack, not a rumble.
## In a zone where the rain is silent altogether (far under the earth) it is not heard at all.
## Only the sound: the look of the flash and the bolt is made by whoever listens to the signals.

## The moment of the flash. `place` is where it strikes, on the ground. `hits_ground` is for a near one that
## may be shown as a bolt on the map.
signal lightning_struck(place: Vector3, metres: float, seconds_until_thunder: float, hits_ground: bool)
## The sound starts.
signal thundered(metres: float)

const SOUND_SPEED: float = 343.0
const CLEAR_HZ: float = 20000.0
const BUS: StringName = &"Thunder"
const NONE_DB: float = -80.0

@export_group("How often")
@export_range(1.0, 600.0, 1.0, "suffix:s") var shortest_wait: float = 60.0
@export_range(1.0, 900.0, 1.0, "suffix:s") var longest_wait: float = 180.0
@export_group("How far")
## The farthest one: 1715 m is 5 s between flash and thunder.
@export_range(100.0, 5000.0, 5.0, "suffix:m") var farthest: float = 1715.0
## Under 1 more of them are far; 1 spreads them evenly; over 1 more are near.
@export_range(0.2, 3.0, 0.05) var far_more_often: float = 0.75
## Nearer than this it is one of the close takes: a crack first.
@export_range(0.0, 2000.0, 5.0, "suffix:m") var close_within: float = 350.0
## Nearer than this, and not close, it is one of the middle takes. Beyond it, a far roll.
@export_range(0.0, 5000.0, 5.0, "suffix:m") var medium_within: float = 1000.0
## A strike this near is said to hit the ground where it can be seen.
@export_range(0.0, 2000.0, 5.0, "suffix:m") var ground_strike_within: float = 300.0
@export_group("Takes")
@export var close_takes: Array[AudioStream] = []
@export var medium_takes: Array[AudioStream] = []
@export var distant_takes: Array[AudioStream] = []
@export_group("Loudness")
## A strike right here.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var near_db: float = 0.0
## The farthest one.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var far_db: float = -14.0
@export_group("Tone by distance")
## The farthest one has lost everything above this on the way. A strike right here is clear.
@export_range(200.0, 20000.0, 10.0, "exp", "suffix:Hz") var far_hz: float = 3000.0
@export_group("Indoors")
## Under the roof: upstairs, the attic.
@export_range(100.0, 20000.0, 10.0, "exp", "suffix:Hz") var roof_hz: float = 1200.0
@export_range(-40.0, 0.0, 0.5, "suffix:dB") var roof_db: float = -3.0
## A floor between: downstairs, the garage, the barn.
@export_range(100.0, 20000.0, 10.0, "exp", "suffix:Hz") var indoor_hz: float = 700.0
@export_range(-40.0, 0.0, 0.5, "suffix:dB") var indoor_db: float = -5.0
## Underground: the cellar and the passage. Mostly felt.
@export_range(40.0, 20000.0, 10.0, "exp", "suffix:Hz") var deep_hz: float = 180.0
@export_range(-40.0, 0.0, 0.5, "suffix:dB") var deep_db: float = -9.0
## Seconds it takes to change when the player walks into another place.
@export_range(0.05, 6.0, 0.05, "suffix:s") var blend_time: float = 1.2
@export_group("Side")
## How far to one side a strike from that side is heard. 0 is the middle, 1 all the way.
@export_range(0.0, 1.0, 0.05) var side_amount: float = 0.6
## The same, with walls round the player.
@export_range(0.0, 1.0, 0.05) var side_amount_indoors: float = 0.25

var _wait: float = 0.0
var _place_hz: float = CLEAR_HZ
var _place_level: float = 1.0
var _distance_hz: float = CLEAR_HZ
var _is_indoors: bool = false
var _is_first_update: bool = true
var _last_take: AudioStream
var _next_player: int = 0
var _arrivals: Array[Node] = []
var _has_looked_for_arrivals: bool = false
var _muffle: AudioEffectLowPassFilter
var _panner: AudioEffectPanner

@onready var _players: Array[AudioStreamPlayer] = [$First, $Second]


func _ready() -> void:
	# The thunder waits while the game is paused, though the rain plays on.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group(&"thunder")
	var bus: int = AudioServer.get_bus_index(BUS)
	if bus >= 0:
		_muffle = AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter
		_panner = AudioServer.get_bus_effect(bus, 1) as AudioEffectPanner
	else:
		push_warning("Thunder: there is no audio bus called Thunder.")
	_wait = next_wait()


func _process(delta: float) -> void:
	_follow_the_place(delta)
	_wait -= delta
	if _wait <= 0.0:
		_wait = next_wait()
		if _is_arriving():
			# Not over the drive up: try again shortly.
			_wait = 5.0
		else:
			strike()


## Seconds until the next one.
func next_wait() -> float:
	return randf_range(shortest_wait, maxf(longest_wait, shortest_wait))


## How far off the next one is.
func roll_metres() -> float:
	return farthest * pow(randf(), far_more_often)


## Lightning now, that far away (a random distance when left out), in a random direction. The thunder follows.
func strike(metres: float = -1.0) -> void:
	if metres < 0.0:
		metres = roll_metres()
	var ears: Vector3 = _ears()
	var toward := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	var place := Vector3(ears.x, 0.0, ears.z) + toward * metres
	var seconds: float = metres / SOUND_SPEED
	lightning_struck.emit(place, metres, seconds, metres <= ground_strike_within)
	if seconds > 0.0:
		await get_tree().create_timer(seconds, false).timeout
	_sound(place, metres)


func get_cutoff_hz() -> float:
	return minf(_place_hz, _distance_hz)


func _sound(place: Vector3, metres: float) -> void:
	var takes: Array[AudioStream] = close_takes if metres < close_within else (medium_takes if metres < medium_within else distant_takes)
	if takes.is_empty():
		return
	var take: AudioStream = takes.pick_random()
	if take == _last_take and takes.size() > 1:
		take = takes[(takes.find(take) + 1) % takes.size()]
	_last_take = take
	var far: float = clampf(metres / maxf(farthest, 1.0), 0.0, 1.0)
	_distance_hz = exp(lerpf(log(CLEAR_HZ), log(far_hz), far))
	if _panner != null:
		var camera: Camera3D = get_viewport().get_camera_3d()
		var side: float = 0.0
		if camera != null and metres > 1.0:
			side = camera.global_basis.x.dot((place - camera.global_position).normalized())
		_panner.pan = clampf(side, -1.0, 1.0) * (side_amount_indoors if _is_indoors else side_amount)
	var player: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = take
	player.volume_db = lerpf(near_db, far_db, far)
	player.play()
	thundered.emit(metres)


## Where the player's ears are decides how much of it comes through.
func _follow_the_place(delta: float) -> void:
	var wanted_hz: float = CLEAR_HZ
	var wanted_db: float = 0.0
	var rain: RainSound = get_parent() as RainSound
	var zone: RainZone = rain.current_zone() if rain != null else null
	_is_indoors = zone != null and zone.outside_db < -30.0
	if _is_indoors and zone.inside_db <= RainZone.SILENT_DB and zone.roof_db <= RainZone.SILENT_DB:
		# Where no rain at all is heard, far under the earth, there is no thunder either.
		wanted_hz = deep_hz
		wanted_db = NONE_DB
	elif _is_indoors:
		if zone.muffle_hz < 500.0:
			wanted_hz = deep_hz
			wanted_db = deep_db
		elif zone.roof_db > -30.0:
			wanted_hz = roof_hz
			wanted_db = roof_db
		else:
			wanted_hz = indoor_hz
			wanted_db = indoor_db
	var step: float = 1.0 if _is_first_update else 1.0 - exp(-3.0 * delta / blend_time)
	_is_first_update = false
	_place_hz = exp(lerpf(log(_place_hz), log(wanted_hz), step))
	_place_level = lerpf(_place_level, db_to_linear(wanted_db), step)
	if _muffle != null:
		_muffle.cutoff_hz = get_cutoff_hz()
	var bus: int = AudioServer.get_bus_index(BUS)
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(_place_level))


func _ears() -> Vector3:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera.global_position if camera != null else Vector3.ZERO


func _is_arriving() -> bool:
	if not _has_looked_for_arrivals:
		_has_looked_for_arrivals = true
		for node: Node in get_tree().root.find_children("*", "Node3D", true, false):
			if node is Arrival:
				_arrivals.append(node)
	for arrival: Node in _arrivals:
		if is_instance_valid(arrival) and (arrival as Arrival).is_playing:
			return true
	return false
