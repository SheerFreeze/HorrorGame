class_name PickupSounds
extends Node
## The sound of taking something: keys, paper, the gun, the bat, the wire hanger, or anything else going into the bag.
## Scene: scenes/audio/pickup_sounds.tscn, inside the player. Heard at the hand, not in the room.
## It listens to the bag (`Inventory.picked_up`) and to every key item, note and note piece in the level.

@export_group("Loudness")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var keys_db: float = -5.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var paper_db: float = -5.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var bag_db: float = -4.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var gun_db: float = -6.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var wire_db: float = -6.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var bat_db: float = -6.0

var _gun_frame: int = -1


func _ready() -> void:
	Inventory.picked_up.connect(_on_picked_up)
	get_tree().node_added.connect(_watch)
	for node: Node in get_tree().root.find_children("*", "", true, false):
		_watch(node)


func _watch(node: Node) -> void:
	if node is KeyItem:
		if not node.taken.is_connected(_on_key_item_taken):
			node.taken.connect(_on_key_item_taken.bind(node))
	elif node is NotePiece:
		if not node.taken.is_connected(_play):
			node.taken.connect(_play.bind(&"Paper"))
	elif node is Note:
		if not node.opened.is_connected(_play):
			node.opened.connect(_play.bind(&"Paper"))


func _on_picked_up(item: Item, _count: int) -> void:
	if item.id == &"bat":
		_play(&"Bat")
	elif item.is_weapon:
		_gun_frame = Engine.get_process_frames()
		_play(&"Gun")
	elif _gun_frame != Engine.get_process_frames():
		# Not on top of the gun: its ammo comes with it.
		_play(&"Bag")


func _on_key_item_taken(thing: KeyItem) -> void:
	var id: String = String(thing.id)
	if id.contains("key"):
		_play(&"Keys")
	elif id.contains("hanger"):
		_play(&"Wire")
	else:
		_play(&"Bag")


func _play(kind: StringName) -> void:
	var player: AudioStreamPlayer = get_node(NodePath(kind))
	player.volume_db = get(String(kind).to_lower() + "_db")
	player.play()
