class_name RealmEscape
extends Node3D
## The run along the realm's path. Scene: the node `Escape` in scenes/levels/realm/realm_entry.tscn.
## At `StopPoint` the player is held, everything shakes, their view is turned back, and the rock the
## stairs came out of breaks off. Then the path falls away behind them, slab by slab in the order of
## the nodes under `Path`, until they reach `DoorReach`. The things to dodge are the nodes under
## `Hazards`: each has `start()` and `stop()` and works by itself. `FarFalls` are pieces of the roof
## that drop in the distance. After the first time (also after dying) there is no stop: the path
## starts to go as soon as the player has moved `Retry Start Metres`.

## The shaking has begun and the player is held.
signal shake_started
## The player's view has been turned back to the stairs.
signal looked_back
## The rock round the stairs has broken off. The stairs themselves go with it (the descent listens).
signal stairs_fell
## A slab trembles: it falls `Slab Warning Seconds` later.
signal slab_shook(slab: Node3D)
signal slab_fell(slab: Node3D)
## A piece of the roof far off has come down.
signal roof_piece_fell(piece: Node3D)
signal reached_door

@export_group("The stop")
## Seconds of shaking before the view turns.
@export_range(0.0, 10.0, 0.1, "suffix:s") var shake_before_turn: float = 1.2
## Seconds the view takes to turn back.
@export_range(0.1, 5.0, 0.1, "suffix:s") var turn_seconds: float = 0.9
## Seconds the player watches the stairs go before they can run.
@export_range(0.0, 10.0, 0.1, "suffix:s") var watch_seconds: float = 2.2
## Done once: the name `Progress` keeps it under.
@export var seen_id: StringName = &"realm_escape_seen"
## The second time on, the path starts to go once the player has moved this far.
@export_range(0.0, 30.0, 0.5, "suffix:m") var retry_start_metres: float = 3.0

@export_group("The path falling")
## How fast the falling catches up along the path. The player sprints at 3.2 m/s.
@export_range(0.5, 10.0, 0.05, "suffix:m/s") var crumble_speed: float = 2.5
## At first it rushes up to this far behind the player, then it follows at Crumble Speed.
@export_range(1.0, 40.0, 0.5, "suffix:m") var start_gap: float = 16.0
@export_range(1.0, 60.0, 0.5, "suffix:m/s") var rush_speed: float = 16.0
## How long a slab trembles before it drops.
@export_range(0.0, 3.0, 0.05, "suffix:s") var slab_warning_seconds: float = 0.4
@export_range(1.0, 60.0, 0.5, "suffix:m/s²") var fall_gravity: float = 14.0
## Pieces are taken out of the level once they have fallen this far.
@export_range(50.0, 5000.0, 10.0, "suffix:m") var gone_after: float = 900.0

@export_group("Shaking")
## How far the view is thrown about, as a share of a metre, while the path falls.
@export_range(0.0, 0.2, 0.001) var rumble: float = 0.012
## The jolt when a slab breaks off, and how fast it dies away.
@export_range(0.0, 0.3, 0.001) var jolt: float = 0.05
@export_range(0.1, 10.0, 0.1) var jolt_fade: float = 3.0
## Seconds between two pieces of the roof coming down far off, least and most.
@export var roof_piece_every: Vector2 = Vector2(1.5, 4.0)

var is_running: bool = false
var is_over: bool = false

var _slabs: Array[Node3D] = []
var _along: Array[float] = []
var _next: int = 0
var _front: float = 0.0
var _is_rushing: bool = true
var _falling: Array[Dictionary] = []
var _shake: float = 0.0
var _player: PlayerController
var _camera: Camera3D
var _retry_from: Vector3
var _is_waiting_for_retry: bool = false
var _roof_wait: float = 2.0

@onready var _path: Node3D = $"../Path"
@onready var _pillars: Node3D = $"../Pillars"
@onready var _stair_rock: Node3D = $"../StairRock"
@onready var _hazards: Node3D = $"../Hazards"
@onready var _far_falls: Node3D = $FarFalls


func _ready() -> void:
	for node: Node in _path.get_children():
		if node.name.begins_with("Slab_"):
			_slabs.append(node as Node3D)
	var total: float = 0.0
	for index: int in _slabs.size():
		if index > 0:
			total += _slabs[index].global_position.distance_to(_slabs[index - 1].global_position)
		_along.append(total)
	($StopPoint as Area3D).body_entered.connect(_on_stop_point)
	($DoorReach as Area3D).body_entered.connect(_on_door)
	var fall: Node = get_node_or_null("../Fall")
	if fall != null and fall.has_signal(&"player_fell"):
		fall.connect(&"player_fell", _end)
	_is_waiting_for_retry = Progress.has(seen_id)


func _process(delta: float) -> void:
	if _is_waiting_for_retry:
		_wait_for_retry()
	if is_running:
		_advance(delta)
		_drop_roof_pieces(delta)
	_move_falling(delta)
	_shake_view(delta)


## Starts the path falling at once, without the stop.
func start_falling() -> void:
	if is_running or is_over:
		return
	_find_player()
	is_running = true
	for hazard: Node in _hazards.get_children():
		if hazard.has_method(&"start"):
			hazard.call(&"start")
	_fall(_stair_rock)
	stairs_fell.emit()


## How far along the path the falling has come, in metres from the stairs.
func front() -> float:
	return _front


func _on_stop_point(body: Node3D) -> void:
	if not body is PlayerController or is_running or is_over or Progress.has(seen_id):
		return
	_player = body
	Progress.add(seen_id)
	_run_stop()


func _run_stop() -> void:
	_find_player()
	_player.hold_still(shake_before_turn + turn_seconds + watch_seconds)
	_shake = jolt
	shake_started.emit()
	await get_tree().create_timer(shake_before_turn, false).timeout
	if is_over:
		return
	var head: Node3D = _player.get_node("Head")
	var from: Vector2 = Vector2(_player.rotation.y, head.rotation.x)
	var to: Vector2 = _player.view_toward(_stair_rock.global_position + Vector3.DOWN * 4.0)
	var turn: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	turn.tween_method(func(share: float) -> void:
		_player.set_view(lerp_angle(from.x, to.x, share), lerpf(from.y, to.y, share)), 0.0, 1.0, turn_seconds)
	await turn.finished
	looked_back.emit()
	start_falling()
	await get_tree().create_timer(watch_seconds, false).timeout
	if not is_over:
		_player.let_go()


func _wait_for_retry() -> void:
	_find_player()
	if _player == null:
		return
	if _retry_from == Vector3.ZERO:
		_retry_from = _player.global_position
	elif _player.global_position.distance_to(_retry_from) >= retry_start_metres:
		_is_waiting_for_retry = false
		start_falling()


func _advance(delta: float) -> void:
	var lead: float = _along_of(_player.global_position) - _front
	if lead <= start_gap:
		_is_rushing = false
	_front += (rush_speed if _is_rushing else crumble_speed) * delta
	# A slab goes once the falling has passed all of it. The last one is the landing at the door: it stays.
	while _next < _slabs.size() - 1 and _front >= _along[_next + 1]:
		_loosen(_slabs[_next], _next + 1)
		_next += 1


func _loosen(slab: Node3D, number: int) -> void:
	slab_shook.emit(slab)
	var home: Vector3 = slab.position
	var tremble: Tween = create_tween()
	var steps: int = maxi(int(slab_warning_seconds / 0.05), 1)
	for step: int in steps:
		tremble.tween_property(slab, "position", home + Vector3(randf_range(-0.04, 0.04), randf_range(-0.03, 0.01), randf_range(-0.04, 0.04)), 0.05)
	await tremble.finished
	if not is_instance_valid(slab):
		return
	_shake = maxf(_shake, jolt)
	_fall(slab)
	var pillar: Node3D = _pillars.get_node_or_null("Pillar_%02d" % number) as Node3D
	if pillar != null:
		_fall(pillar)
	# What lay across the path here goes with it.
	for hazard: Node in _hazards.get_children():
		if hazard is RoofSlab and (hazard as Node3D).global_position.distance_to(slab.global_position) < 5.0:
			_fall(hazard as Node3D)
	slab_fell.emit(slab)


## Lets a piece drop: nothing can stand on it any more, and it tumbles out of sight.
func _fall(piece: Node3D) -> void:
	if piece == null or not is_instance_valid(piece):
		return
	for shape: Node in piece.find_children("*", "CollisionShape3D", true, false):
		(shape as CollisionShape3D).set_deferred("disabled", true)
	_falling.append({"piece": piece, "speed": 0.0, "fallen": 0.0, "spin": Vector3(randf_range(-0.35, 0.35), randf_range(-0.1, 0.1), randf_range(-0.35, 0.35))})


func _move_falling(delta: float) -> void:
	for index: int in range(_falling.size() - 1, -1, -1):
		var entry: Dictionary = _falling[index]
		var piece: Node3D = entry["piece"]
		if not is_instance_valid(piece):
			_falling.remove_at(index)
			continue
		entry["speed"] = float(entry["speed"]) + fall_gravity * delta
		var drop: float = float(entry["speed"]) * delta
		entry["fallen"] = float(entry["fallen"]) + drop
		piece.global_position.y -= drop
		var spin: Vector3 = entry["spin"]
		piece.rotate_x(spin.x * delta)
		piece.rotate_z(spin.z * delta)
		if float(entry["fallen"]) > gone_after:
			piece.queue_free()
			_falling.remove_at(index)


func _drop_roof_pieces(delta: float) -> void:
	_roof_wait -= delta
	if _roof_wait > 0.0 or _far_falls.get_child_count() == 0:
		return
	_roof_wait = randf_range(roof_piece_every.x, roof_piece_every.y)
	var left: Array[Node] = _far_falls.get_children().filter(func(node: Node) -> bool: return not node.has_meta(&"fell"))
	if left.is_empty():
		return
	var piece: Node3D = left.pick_random()
	piece.set_meta(&"fell", true)
	_fall(piece)
	roof_piece_fell.emit(piece)


func _shake_view(delta: float) -> void:
	if _camera == null or not is_instance_valid(_camera) or is_over:
		return
	_shake = move_toward(_shake, rumble if is_running else 0.0, jolt_fade * jolt * delta)
	_camera.h_offset = randf_range(-_shake, _shake)
	_camera.v_offset = randf_range(-_shake, _shake)


func _on_door(body: Node3D) -> void:
	if not body is PlayerController or is_over:
		return
	Progress.add(&"realm_door_reached")
	_end()
	reached_door.emit()


## Stops the falling and the things to dodge, and stills the view.
func _end() -> void:
	is_over = true
	is_running = false
	_is_waiting_for_retry = false
	for hazard: Node in _hazards.get_children():
		if hazard.has_method(&"stop"):
			hazard.call(&"stop")
	if _camera != null and is_instance_valid(_camera):
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0


## How far along the path a place is: the mark of the slab nearest to it.
func _along_of(place: Vector3) -> float:
	var best: float = INF
	var found: float = 0.0
	for index: int in _slabs.size():
		if not is_instance_valid(_slabs[index]):
			continue
		var gap: float = _slabs[index].global_position.distance_squared_to(place)
		if gap < best:
			best = gap
			found = _along[index]
	return found


func _find_player() -> void:
	if _player == null:
		_player = Progress.find_player(Progress.level_of(self))
	if _player != null and _camera == null:
		_camera = _player.get_node("Head/Camera")
