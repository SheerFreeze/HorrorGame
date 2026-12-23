class_name Descent
extends Node3D
## The stairs down from the cellar's hidden passage to the realm. Scene: scenes/levels/descent/descent.tscn.
## While the player walks down, the realm is loaded in parts and the house above is taken away bit by bit,
## so nothing has to happen in one frame. The areas under `Points` decide where each thing happens: move them.
##  - LoadPoint: the realm starts loading in the background.
##  - NoReturn: `Seal` closes the stairs behind the player, out of sight, the nodes in `Unload` start to go,
##    and the player's view takes the realm's air (`Realm Environment`) and sees `Realm View Distance` far.
##  - AttackPoint: only the signal `attack_point_reached`, for the creature.
##  - Arrival: the player is at the bottom.
## `EndWall` closes the bottom until every part of the realm is in place.

signal load_started
signal way_back_closed
signal attack_point_reached
## Every part of the realm is in the level.
signal realm_ready
signal arrived
## Everything in `Unload` is gone.
signal unload_finished
## The player has stepped into the cell at the end of the path, and the realm is being taken away.
signal realm_left

@export_group("Realm")
## The realm as one or more scenes. Each is loaded in the background and put in on a frame of its own,
## so split a heavy realm into several parts. They go under the node `Realm`: move that node to place them.
@export_file("*.tscn") var realm_parts: Array[String] = []
## Seconds to wait between putting in two parts.
@export_range(0.0, 5.0, 0.05, "suffix:s") var seconds_between_parts: float = 0.5

@export_group("The realm's air")
## The look of the air down there (haze, glow). The player's view takes it once the way back is closed. Empty: nothing changes.
@export var realm_environment: Environment
## How far the player can see from then on, in metres. The realm's floor is miles below.
@export_range(100.0, 500000.0, 100.0, "suffix:m") var realm_view_distance: float = 200000.0

@export_group("Taking the house away")
## What goes once the way back is closed, for example the house, the property and the room nodes.
@export var unload: Array[NodePath] = []
## How many pieces are taken away per frame. Fewer is smoother and slower.
@export_range(1, 50, 1) var pieces_per_frame: int = 3
## How deep a node is taken apart into pieces before it goes. Walls and floors cut from boxes always go whole.
@export_range(0, 4, 1) var piece_depth: int = 2

@export_group("Coming back after dying")
## Checkpoints that lie in the realm. When the level starts again at one of them, the realm is
## put in at once, the house is gone and nothing on the stairs happens.
@export var realm_checkpoints: Array[StringName] = [&"realm_path_start", &"realm_cell"]

@export_group("The stairs falling")
## What falls when the realm says the stairs have broken off (its `Escape` gives `stairs_fell`).
@export var stairs_nodes: Array[NodePath] = [^"Floors", ^"Walls", ^"Stairs", ^"Seal", ^"EndWall", ^"Ambush", ^"Checkpoint"]
@export_range(1.0, 30.0, 0.5, "suffix:s") var stairs_fall_seconds: float = 9.0
@export_range(50.0, 3000.0, 10.0, "suffix:m") var stairs_fall_distance: float = 700.0

var is_loading: bool = false
var is_realm_ready: bool = false
var is_way_back_closed: bool = false
var has_arrived: bool = false
var has_left_realm: bool = false

var _waiting_parts: Array[String] = []
var _part_wait: float = 0.0
var _pieces: Array[Node] = []
var _is_unloading: bool = false
var _attack_done: bool = false

@onready var _realm: Node3D = $Realm
@onready var _seal: Node3D = $Seal
@onready var _end_wall: Node3D = $EndWall


func _ready() -> void:
	_set_solid(_seal, false)
	($Points/LoadPoint as Area3D).body_entered.connect(_on_point.bind(start_loading))
	($Points/NoReturn as Area3D).body_entered.connect(_on_point.bind(close_way_back))
	($Points/AttackPoint as Area3D).body_entered.connect(_on_point.bind(_reach_attack_point))
	($Points/Arrival as Area3D).body_entered.connect(_on_point.bind(_arrive))
	if realm_checkpoints.has(Progress.checkpoint_id()):
		arrive_at_once.call_deferred()


func _process(delta: float) -> void:
	_put_in_parts(delta)
	_take_away_pieces()


## Starts loading the realm in the background. Safe to call twice.
func start_loading() -> void:
	if is_loading or is_realm_ready:
		return
	is_loading = true
	_waiting_parts = realm_parts.duplicate()
	for path: String in _waiting_parts:
		ResourceLoader.load_threaded_request(path)
	load_started.emit()
	if _waiting_parts.is_empty():
		_finish_realm()


## Everything the walk down does, at once: for a level that starts again with the player already in the realm.
func arrive_at_once() -> void:
	for path: String in realm_parts:
		var scene: PackedScene = load(path) as PackedScene
		if scene != null:
			_put_in(scene)
	_finish_realm()
	_attack_done = true
	has_arrived = true
	close_way_back()
	while not _pieces.is_empty():
		var piece: Node = _pieces.pop_front()
		if is_instance_valid(piece):
			piece.free()
	var ambush: Node = get_node_or_null("Ambush")
	if ambush != null and ambush.has_method(&"end"):
		ambush.call_deferred(&"end")
	_take_realm_air.call_deferred()
	# The story's `Route` puts the player back at the checkpoint. A level without one (a test level) gets it from here.
	var level: Node = Progress.level_of(self)
	if level.find_children("*", "Route", true, false).is_empty():
		Progress.restore(level)


## The stairs break off and fall away, with all that is on them.
func drop_stairs() -> void:
	for path: NodePath in stairs_nodes:
		var node: Node3D = get_node_or_null(path) as Node3D
		if node == null:
			continue
		var fall: Tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.tween_property(node, "position:y", node.position.y - stairs_fall_distance, stairs_fall_seconds)
		fall.tween_callback(node.hide)


## Closes the stairs behind the player and starts taking the house away.
func close_way_back() -> void:
	if is_way_back_closed:
		return
	is_way_back_closed = true
	start_loading()
	_set_solid(_seal, true)
	for path: NodePath in unload:
		var node: Node = get_node_or_null(path)
		if node != null:
			if node is Node3D:
				(node as Node3D).visible = false
			_collect_pieces(node, 0)
	_is_unloading = true
	_take_realm_air()
	way_back_closed.emit()


## The player's own view gets the realm's air and sees far. It lasts until the level starts again.
func _take_realm_air() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or has_left_realm:
		return
	camera.far = maxf(camera.far, realm_view_distance)
	if realm_environment != null:
		camera.environment = realm_environment


## How many parts of the realm are still to come.
func parts_left() -> int:
	return _waiting_parts.size()


## How many pieces of the house are still to go.
func pieces_left() -> int:
	return _pieces.size()


func _on_point(body: Node3D, action: Callable) -> void:
	if body is PlayerController:
		action.call()


func _reach_attack_point() -> void:
	if _attack_done:
		return
	_attack_done = true
	attack_point_reached.emit()


func _arrive() -> void:
	if has_arrived:
		return
	has_arrived = true
	close_way_back()
	arrived.emit()


func _put_in_parts(delta: float) -> void:
	if not is_loading or _waiting_parts.is_empty():
		return
	_part_wait -= delta
	if _part_wait > 0.0:
		return
	var path: String = _waiting_parts[0]
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	_waiting_parts.remove_at(0)
	_part_wait = seconds_between_parts
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		var scene: PackedScene = ResourceLoader.load_threaded_get(path) as PackedScene
		if scene != null:
			_put_in(scene)
	else:
		push_warning("Descent: could not load the realm part %s" % path)
	if _waiting_parts.is_empty():
		_finish_realm()


func _put_in(scene: PackedScene) -> void:
	var part: Node = scene.instantiate()
	_realm.add_child(part)
	var escape: Node = part.get_node_or_null("Escape")
	if escape != null and escape.has_signal(&"stairs_fell"):
		escape.connect(&"stairs_fell", drop_stairs)
	var cell: Node = part.get_node_or_null("Cell")
	if cell != null and cell.has_signal(&"entered"):
		cell.connect(&"entered", leave_realm.bind(cell))


## The player has stepped into `keep` (the cell): everything else of the realm goes out of sight at once
## and is then taken away a few pieces per frame. The cell keeps its own air.
func leave_realm(keep: Node) -> void:
	if has_left_realm:
		return
	has_left_realm = true
	for part: Node in _realm.get_children():
		for child: Node in part.get_children():
			if child == keep:
				continue
			if child is Node3D:
				(child as Node3D).visible = false
			_collect_pieces(child, piece_depth - 1)
	_is_unloading = true
	realm_left.emit()


func _finish_realm() -> void:
	is_loading = false
	is_realm_ready = true
	_set_solid(_end_wall, false)
	realm_ready.emit()


## Lists a node's pieces, deepest first, so parents go after what is in them.
func _collect_pieces(node: Node, depth: int) -> void:
	if depth < piece_depth and not node is CSGShape3D:
		for child: Node in node.get_children():
			_collect_pieces(child, depth + 1)
	_pieces.append(node)


func _take_away_pieces() -> void:
	if not _is_unloading:
		return
	for count: int in pieces_per_frame:
		if _pieces.is_empty():
			break
		var piece: Node = _pieces.pop_front()
		if is_instance_valid(piece):
			piece.free()
	if _pieces.is_empty():
		_is_unloading = false
		unload_finished.emit()


## Shows or hides a wall and switches what it blocks with it.
func _set_solid(wall: Node3D, is_solid: bool) -> void:
	wall.visible = is_solid
	for node: Node in wall.find_children("*", "CollisionShape3D", true, false):
		(node as CollisionShape3D).set_deferred("disabled", not is_solid)
