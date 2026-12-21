extends Node
## Autoload "Progress": what the player has done and carries, and the last checkpoint.
## Everything is a name in one list (a key taken, a note read, a thing that happened),
## so steps can be added, moved or taken out without renumbering anything.
## The Route in the level brings the last checkpoint back when the level starts again.

## Something was taken, read or happened for the first time.
signal added(id: StringName)
signal checkpoint_reached(id: StringName)
## The level was put back to the last checkpoint.
signal checkpoint_restored(id: StringName)
## A note is being read. The note page shows it.
signal note_opened(title: String, text: String)
## A short line for the player, such as what they picked up.
signal message_shown(text: String)

var _done: Dictionary[StringName, bool] = {}
## Empty until the first checkpoint.
var _checkpoint: Dictionary = {}


func has(id: StringName) -> bool:
	return _done.has(id)


func add(id: StringName) -> void:
	if id == &"" or has(id):
		return
	_done[id] = true
	added.emit(id)


func has_checkpoint() -> bool:
	return not _checkpoint.is_empty()


## A new game.
func clear() -> void:
	_done.clear()
	_checkpoint.clear()


## Keeps everything as it is now. The player comes back at `place`.
func save_checkpoint(id: StringName, place: Transform3D, level: Node) -> void:
	var player: PlayerController = find_player(level)
	if player == null:
		return
	var doors: Dictionary[NodePath, Array] = {}
	for node: Node in level.find_children("*", "Door", true, false):
		var door: Door = node as Door
		doors[level.get_path_to(door)] = [door.target_degrees(), door.locked]
	var batteries: Array[NodePath] = []
	for node: Node in level.find_children("*", "Battery", true, false):
		batteries.append(level.get_path_to(node))
	_checkpoint = {
		"id": id, "place": place, "done": _done.duplicate(), "doors": doors,
		"batteries": batteries, "charge": player.flashlight.charge,
	}
	checkpoint_reached.emit(id)


## Forgets what happened after the checkpoint. Called before the level's own nodes are ready.
func roll_back() -> void:
	_done.clear()
	if has_checkpoint():
		_done.merge(_checkpoint["done"])


## Puts the level's doors, batteries and player back to the checkpoint.
func restore(level: Node) -> void:
	var player: PlayerController = find_player(level)
	if player == null or not has_checkpoint():
		return
	var doors: Dictionary = _checkpoint["doors"]
	for path: NodePath in doors:
		var door: Door = level.get_node_or_null(path) as Door
		if door != null:
			door.place(doors[path][0], doors[path][1])
	var batteries: Array = _checkpoint["batteries"]
	for node: Node in level.find_children("*", "Battery", true, false):
		if not batteries.has(level.get_path_to(node)):
			node.queue_free()
	player.global_transform = _checkpoint["place"]
	player.velocity = Vector3.ZERO
	player.flashlight.charge = _checkpoint["charge"]
	checkpoint_restored.emit(_checkpoint["id"])


static func find_player(level: Node) -> PlayerController:
	var found: Array[Node] = level.find_children("*", "PlayerController", true, false)
	return null if found.is_empty() else found[0] as PlayerController


## Doors have their own names in the house scenes, so the story finds them by name.
static func find_door(level: Node, door_name: String) -> Door:
	var door: Door = level.find_child(door_name, true, false) as Door
	if door == null:
		push_warning("No door named %s in this level." % door_name)
	return door


## The top node of the level a node is in.
static func level_of(node: Node) -> Node:
	while node.get_parent() != null and node.get_parent() != node.get_tree().root:
		node = node.get_parent()
	return node
