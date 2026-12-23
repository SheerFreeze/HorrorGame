class_name Footsteps
extends Node3D
## The player's footsteps. Scene: scenes/audio/footsteps.tscn, placed under the Player.
## Plays one short step each time the player has moved one step length, so the rhythm
## always follows the real speed. The surface comes from the FootstepZone the player is
## in, or else from the material of the floor, or else it is Default Surface.

## A step was heard. `loudness_db` is its level, so louder steps can carry further.
signal stepped(point: Vector3, gait: PlayerController.Gait, loudness_db: float)

@export_group("Surfaces")
@export var default_surface: FootstepSurface
## Surfaces that are recognised by the material of the floor.
@export var surfaces: Array[FootstepSurface] = []
@export_group("Loudness")
## All footsteps, on top of the values below.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var volume_db: float = -6.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var walk_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var sprint_db: float = 4.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var crouch_db: float = -11.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var crawl_db: float = -9.0
@export_group("Low-pass (12 dB per octave)")
@export_range(200.0, 20000.0, 10.0, "exp", "suffix:Hz") var walk_lowpass_hz: float = 20000.0
@export_range(200.0, 20000.0, 10.0, "exp", "suffix:Hz") var crouch_lowpass_hz: float = 2500.0
@export_range(200.0, 20000.0, 10.0, "exp", "suffix:Hz") var crawl_lowpass_hz: float = 6000.0
@export_group("Step length")
@export_range(0.2, 3.0, 0.01, "suffix:m") var walk_step: float = 0.85
@export_range(0.2, 3.0, 0.01, "suffix:m") var sprint_step: float = 1.15
@export_range(0.2, 3.0, 0.01, "suffix:m") var crouch_step: float = 0.6
@export_range(0.2, 3.0, 0.01, "suffix:m") var crawl_step: float = 0.55
@export_group("Landing")
## Falling faster than this makes a landing sound.
@export_range(0.5, 10.0, 0.1, "suffix:m/s") var landing_speed: float = 2.5
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var landing_db: float = 5.0

const BUS: StringName = &"Footsteps"
## Slower than this counts as standing still.
const STILL_SPEED: float = 0.15

var _distance: float = 0.0
var _next_player: int = 0
var _was_on_floor: bool = true
var _fall_speed: float = 0.0
var _players: Array[AudioStreamPlayer] = []
var _lowpass: AudioEffectLowPassFilter
var _reverb: AudioEffectReverb
var _zone_query := PhysicsPointQueryParameters3D.new()

@onready var _body: PlayerController = get_parent() as PlayerController


func _ready() -> void:
	for child: Node in get_children():
		if child is AudioStreamPlayer:
			_players.append(child)
	var bus: int = AudioServer.get_bus_index(BUS)
	if bus >= 0:
		_lowpass = AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter
		_reverb = AudioServer.get_bus_effect(bus, 1) as AudioEffectReverb
	_zone_query.collide_with_areas = true
	_zone_query.collide_with_bodies = false
	# Physics layer 12: FootstepZone boxes.
	_zone_query.collision_mask = 1 << 11
	if _body == null:
		push_warning("Footsteps has to be a child of the Player.")
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	var on_floor: bool = _body.is_on_floor()
	if on_floor and not _was_on_floor and _fall_speed > landing_speed:
		_play(landing_db, true)
		_distance = 0.0
	_was_on_floor = on_floor
	_fall_speed = -_body.velocity.y if not on_floor else 0.0
	if not on_floor:
		return
	# The real speed, so walking against a wall makes no steps.
	var real: Vector3 = _body.get_real_velocity()
	var speed: float = Vector2(real.x, real.z).length()
	if speed < STILL_SPEED:
		# The first step comes after half a step length.
		_distance = _step_length() * 0.5
		return
	_distance += speed * delta
	if _distance >= _step_length():
		_distance = 0.0
		_play(0.0)


## What the player stands on.
func current_surface() -> FootstepSurface:
	_zone_query.position = _body.global_position + Vector3.UP * 0.2
	var best: FootstepZone = null
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_point(_zone_query):
		var zone: FootstepZone = hit["collider"] as FootstepZone
		if zone != null and (best == null or zone.zone_priority > best.zone_priority):
			best = zone
	if best != null and best.surface != null:
		return best.surface
	var material: Material = _floor_material()
	if material != null:
		for surface: FootstepSurface in surfaces:
			if surface.materials.has(material):
				return surface
	return default_surface


func _play(extra_db: float, is_landing: bool = false) -> void:
	var surface: FootstepSurface = current_surface()
	if surface == null or _players.is_empty():
		return
	var gait: PlayerController.Gait = _body.current_gait()
	var level: float = extra_db
	var cutoff: float = walk_lowpass_hz
	var sounds: AudioStreamRandomizer = surface.steps
	match gait:
		PlayerController.Gait.CRAWL:
			level += crawl_db
			cutoff = crawl_lowpass_hz
			if surface.crawl != null:
				sounds = surface.crawl
		PlayerController.Gait.CROUCH:
			level += crouch_db
			cutoff = crouch_lowpass_hz
		PlayerController.Gait.SPRINT:
			level += sprint_db
			if surface.run != null:
				sounds = surface.run
		_:
			level += walk_db
	if is_landing:
		if surface.land != null:
			sounds = surface.land
		elif surface.run != null:
			sounds = surface.run
	if _reverb != null:
		_reverb.wet = surface.echo
	if _lowpass != null:
		_lowpass.cutoff_hz = cutoff
	# Take turns, so a step never cuts off the end of the one before it.
	var player: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = sounds
	player.volume_db = volume_db + level + surface.trim_db
	player.play()
	stepped.emit(_body.global_position, gait, level)


func _step_length() -> float:
	match _body.current_gait():
		PlayerController.Gait.CRAWL:
			return crawl_step
		PlayerController.Gait.CROUCH:
			return crouch_step
		PlayerController.Gait.SPRINT:
			return sprint_step
	return walk_step


func _floor_material() -> Material:
	var from: Vector3 = _body.global_position + Vector3.UP * 0.3
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.8, 1, [_body.get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return _material_of(hit["collider"] as Node) if not hit.is_empty() else null


## The material of a floor: its own, or that of the first part it is made of.
func _material_of(node: Node) -> Material:
	if node is CSGPrimitive3D and node.get("material") != null:
		return node.get("material") as Material
	if node is MeshInstance3D:
		return (node as MeshInstance3D).get_active_material(0)
	for child: Node in node.get_children():
		if child is CSGShape3D or child is MeshInstance3D:
			var found: Material = _material_of(child)
			if found != null:
				return found
	return null
