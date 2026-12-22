extends Node
## Autoload "Progress": what the player has done and carries, and the last checkpoint.
## Everything is a name in one list (a key taken, a note read, a thing that happened),
## so steps can be added, moved or taken out without renumbering anything.
## Dying never undoes them. What the player carries does go back to the last checkpoint:
## the Route in the level brings that back when the level starts again.

## Something was taken, read or happened for the first time.
signal added(id: StringName)
signal checkpoint_reached(id: StringName)
## The level was put back to the last checkpoint.
signal checkpoint_restored(id: StringName)
## A short line for the player, such as what they picked up.
signal message_shown(text: String)

var _done: Dictionary[StringName, bool] = {}
## Where things ended up, such as a body on the floor.
var _places: Dictionary[StringName, Transform3D] = {}
## Things rolled once a game, such as the number of a lock.
var _values: Dictionary[StringName, Variant] = {}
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
	_places.clear()
	_values.clear()
	_checkpoint.clear()


func remember_place(id: StringName, place: Transform3D) -> void:
	_places[id] = place


func place_of(id: StringName) -> Transform3D:
	return _places.get(id, Transform3D.IDENTITY)


## Kept for the whole game, also after dying.
func remember_value(id: StringName, value: Variant) -> void:
	_values[id] = value


## Null when nothing was kept under that name.
func value_of(id: StringName) -> Variant:
	return _values.get(id)


## Everything as plain values, for the save file.
func to_data() -> Dictionary:
	var checkpoint: Dictionary = _checkpoint.duplicate()
	if has_checkpoint() and Inventory.has_method(&"to_plain"):
		checkpoint["carried"] = Inventory.call(&"to_plain", _checkpoint["carried"])
	return {"done": _done.keys(), "places": _places.duplicate(), "values": _values.duplicate(), "checkpoint": checkpoint}


## Puts back what to_data() gave. Nothing is told to the level: load it afterwards.
func from_data(data: Dictionary) -> void:
	clear()
	for id: Variant in data.get("done", []):
		_done[StringName(id)] = true
	for id: Variant in data.get("places", {}):
		_places[StringName(id)] = data["places"][id]
	for id: Variant in data.get("values", {}):
		_values[StringName(id)] = data["values"][id]
	_checkpoint = (data.get("checkpoint", {}) as Dictionary).duplicate()
	if has_checkpoint() and Inventory.has_method(&"from_plain"):
		_checkpoint["carried"] = Inventory.call(&"from_plain", _checkpoint["carried"])


## Keeps what the player carries and where they come back. What they have done is not
## part of it: that stays done, also after dying.
func save_checkpoint(id: StringName, place: Transform3D, level: Node) -> void:
	var player: PlayerController = find_player(level)
	if player == null:
		return
	var pickups: Dictionary[NodePath, int] = {}
	for pickup: ItemPickup in _pickups(level):
		pickups[level.get_path_to(pickup)] = pickup.count
	_checkpoint = {
		"id": id, "place": place, "pickups": pickups, "charge": player.flashlight.charge,
		"carried": Inventory.snapshot(),
	}
	checkpoint_reached.emit(id)


func checkpoint_id() -> StringName:
	return _checkpoint.get("id", &"")


## Gives back what the player carried at the checkpoint, and puts them there.
## Things taken since then lie in the level again.
func restore(level: Node) -> void:
	var player: PlayerController = find_player(level)
	if player == null or not has_checkpoint():
		return
	var pickups: Dictionary = _checkpoint["pickups"]
	for pickup: ItemPickup in _pickups(level):
		var path: NodePath = level.get_path_to(pickup)
		if pickups.has(path):
			pickup.count = pickups[path]
		else:
			pickup.queue_free()
	Inventory.restore(_checkpoint["carried"])
	player.flashlight.charge = _checkpoint["charge"]
	player.global_transform = _checkpoint["place"]
	player.velocity = Vector3.ZERO
	checkpoint_restored.emit(_checkpoint["id"])


func _pickups(level: Node) -> Array[ItemPickup]:
	var found: Array[ItemPickup] = []
	for node: Node in level.find_children("*", "ItemPickup", true, false):
		found.append(node as ItemPickup)
	return found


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
