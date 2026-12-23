class_name MonsterSounds
extends Node3D
## The crash in a room that is about to change, the slow one, and the Crawler on the ceiling.
## Scene: scenes/audio/monster_sounds.tscn, inside the entity; it listens to the entity's signals.
## The takes of the crash already sound as if heard through walls: the player is never in that room.
## After the Crawler has landed there is on purpose nothing until it comes.

@export_group("Loudness")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var crash_db: float = -1.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var slow_come_db: float = 2.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var slow_step_db: float = -3.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var slow_breath_db: float = -8.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var slow_hit_db: float = -3.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var slow_die_db: float = -2.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var slow_catch_db: float = -7.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var climb_db: float = -4.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var scratch_db: float = -4.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var land_db: float = -5.0
@export_group("The slow one")
## It breathes once in so many steps.
@export_range(1, 20) var steps_per_breath: int = 3

var _steps: int = 0
var _last_place: Vector3

@onready var _step_players: Array[AudioStreamPlayer3D] = [$SlowStep1, $SlowStep2]


func _ready() -> void:
	# The entity moves about; the sounds stay where they were made.
	top_level = true
	var entity: Entity = get_parent() as Entity
	if entity == null:
		push_warning("MonsterSounds has to be a child of the Entity.")
		return
	entity.room_crashed.connect(func(_room: Node3D, place: Vector3) -> void: _play($Crash, place, crash_db))
	entity.slow_one_came.connect(_on_slow_one_came)
	entity.slow_one_stepped.connect(_on_slow_one_stepped)
	entity.slow_one_hit.connect(_on_slow_one_hit)
	entity.slow_one_died.connect(_on_slow_one_died)
	entity.slow_one_caught.connect(_on_slow_one_caught)
	entity.climbed_ceiling.connect(func(place: Vector3) -> void: _play($Climb, place + Vector3.UP * 1.5, climb_db))
	entity.ceiling_scratched.connect(func(place: Vector3) -> void: _play($Scratch, place, scratch_db))
	entity.dropped_from_ceiling.connect(_on_dropped)


func _on_slow_one_came(place: Vector3) -> void:
	_steps = 0
	_last_place = place
	_play($SlowVoice, place + Vector3.UP * 1.6, slow_come_db, &"SlowCome")


func _on_slow_one_stepped(place: Vector3) -> void:
	_last_place = place
	_play(_step_players[_steps % 2], place + Vector3.UP * 0.1, slow_step_db)
	_steps += 1
	if _steps % steps_per_breath == 0:
		_play($SlowBreath, place + Vector3.UP * 1.6, slow_breath_db)


func _on_slow_one_hit(place: Vector3, health_left: float) -> void:
	# The one that kills it is followed by its death at once.
	if health_left > 0.0:
		_play($SlowHit, place + Vector3.UP * 1.2, slow_hit_db)


func _on_slow_one_died(place: Vector3) -> void:
	_quiet()
	_play($SlowHit, place + Vector3.UP * 1.2, slow_hit_db)
	_play($SlowVoice, place + Vector3.UP * 1.2, slow_die_db, &"SlowDie")


func _on_slow_one_caught() -> void:
	_quiet()
	_play($SlowVoice, _last_place + Vector3.UP * 1.6, slow_catch_db, &"SlowCatch")


func _on_dropped(place: Vector3) -> void:
	($Scratch as AudioStreamPlayer3D).stop()
	($Climb as AudioStreamPlayer3D).stop()
	_play($Land, place + Vector3.UP * 0.1, land_db)


func _quiet() -> void:
	($SlowBreath as AudioStreamPlayer3D).stop()
	for player: AudioStreamPlayer3D in _step_players:
		player.stop()


## `voice` picks one of the takes kept on SlowVoice, which has one mouth for all of them.
func _play(player: AudioStreamPlayer3D, place: Vector3, loudness: float, voice: StringName = &"") -> void:
	if voice != &"":
		player.stream = player.get_meta(voice) as AudioStream
	player.global_position = place
	player.volume_db = loudness
	player.play()
