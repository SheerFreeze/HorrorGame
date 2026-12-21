class_name ItemSlot
extends Button
## One slot on the bag screen. Scene: scenes/ui/item_slot.tscn.

var item: Item

@onready var _icon: TextureRect = $Icon
@onready var _title: Label = $Title
@onready var _count: Label = $Count


func _ready() -> void:
	mouse_entered.connect(grab_focus)


func show_item(new_item: Item, count: int) -> void:
	item = new_item
	_icon.texture = item.icon if item != null else null
	_title.text = item.title if item != null else ""
	_count.text = str(count) if count > 1 else ""
