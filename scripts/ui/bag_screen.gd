class_name BagScreen
extends CanvasLayer
## The bag, and the chest beside it when one is open. Scene: scenes/ui/bag_screen.tscn,
## part of the player. The game keeps running behind it, on purpose.

## The chest closes when the player is further away than this.
@export_range(1.0, 10.0, 0.1, "suffix:m") var chest_reach: float = 3.0

const FULL_CHARGE: float = 0.99
## The item that holds loose rounds for the gun.
const AMMO: StringName = &"ammo"

var _chest: StorageChest

@onready var _player: PlayerController = owner as PlayerController
@onready var _hand: Control = $Screen/Sides/Hand
@onready var _hand_slot: ItemSlot = $Screen/Sides/Hand/Slot
@onready var _bag_slots: GridContainer = $Screen/Sides/Bag/Slots
@onready var _chest_side: Control = $Screen/Sides/Chest
@onready var _chest_slots: GridContainer = $Screen/Sides/Chest/Slots
@onready var _about: Label = $Screen/About


func _ready() -> void:
	hide()
	Inventory.chest_opened.connect(_open_chest)
	Inventory.bag.changed.connect(_refresh)
	Inventory.chest.changed.connect(_refresh)
	Inventory.weapon_changed.connect(_refresh)
	_hand_slot.pressed.connect(_on_hand_pressed)
	_hand_slot.focus_entered.connect(_describe)
	for slot: ItemSlot in _bag_slots.get_children():
		slot.pressed.connect(_on_bag_pressed.bind(slot.get_index()))
		slot.focus_entered.connect(_describe)
	for slot: ItemSlot in _chest_slots.get_children():
		slot.pressed.connect(_on_chest_pressed.bind(slot.get_index()))
		slot.focus_entered.connect(_describe)
	_refresh()


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("bag") or event.is_action_pressed("interact")):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed("bag") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		get_viewport().set_input_as_handled()
		open()


func _process(_delta: float) -> void:
	if _chest != null and _chest.global_position.distance_to(_player.global_position) > chest_reach:
		close()


func open() -> void:
	_hand.visible = _chest == null
	_chest_side.visible = _chest != null
	show()
	_player.get_node("HUD").hide()
	# The pause key closes screens in this group before it pauses.
	add_to_group(&"open_screen")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(_bag_slots.get_child(0) as ItemSlot).grab_focus()
	_describe()


func close() -> void:
	hide()
	_player.get_node("HUD").show()
	remove_from_group(&"open_screen")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _chest != null:
		_chest.close()
		_chest = null


func _open_chest(chest: StorageChest) -> void:
	_chest = chest
	open()


func _refresh() -> void:
	_hand_slot.show_item(Inventory.weapon, 1)
	for slot: ItemSlot in _bag_slots.get_children():
		slot.show_item(Inventory.bag.items[slot.get_index()], Inventory.bag.counts[slot.get_index()])
	for slot: ItemSlot in _chest_slots.get_children():
		slot.show_item(Inventory.chest.items[slot.get_index()], Inventory.chest.counts[slot.get_index()])
	_describe()


## Says what the marked thing is and what a click does with it.
func _describe() -> void:
	var slot: ItemSlot = get_viewport().gui_get_focus_owner() as ItemSlot
	if not visible or slot == null or slot.item == null:
		_about.text = ""
		return
	var action: String = ""
	if slot == _hand_slot:
		action = "Click to put it in your bag."
	elif _chest != null:
		action = "Click to take it." if slot.get_parent() == _chest_slots else "Click to store it."
	elif slot.item.is_weapon:
		action = "Click to hold it."
	elif slot.item.charge > 0.0:
		action = "Click to put them in the flashlight."
	elif slot.item.sanity > 0.0:
		action = "Click to drink it."
	elif slot.item.id == AMMO:
		action = "%s loads them, one by one." % Settings.key_name("reload")
	var about: String = slot.item.description
	if slot.item.rounds > 0:
		about = "%d of %d rounds left." % [Inventory.rounds, slot.item.rounds]
	_about.text = "%s  %s" % [about, action]


func _on_hand_pressed() -> void:
	if Inventory.weapon != null and not Inventory.put_away():
		_about.text = ItemPickup.NO_ROOM


func _on_bag_pressed(index: int) -> void:
	var item: Item = Inventory.bag.items[index]
	if item == null:
		return
	if _chest != null:
		if not Inventory.bag.move_to(index, Inventory.chest):
			_about.text = "No room in the chest"
	elif item.is_weapon:
		Inventory.hold(index)
	elif item.sanity > 0.0:
		if _player.drink.start(item):
			close()
	elif item.charge > 0.0:
		if _player.flashlight.charge >= FULL_CHARGE:
			_about.text = "The flashlight is already full"
			return
		_player.flashlight.add_charge(item.charge)
		Inventory.bag.remove(index)


func _on_chest_pressed(index: int) -> void:
	if Inventory.chest.items[index] != null and not Inventory.chest.move_to(index, Inventory.bag):
		_about.text = ItemPickup.NO_ROOM
