extends Node
## Autoload "Inventory": what the player carries, holds and has stored.
## Every storage chest shows the same things, so nothing needed gets left behind.

signal weapon_changed
## Something went into the bag or the hand. `count` is how many of them fitted.
signal picked_up(item: Item, count: int)
## A chest in the level was opened. The bag screen shows it.
signal chest_opened(chest: StorageChest)

const BAG_SLOTS: int = 8
const CHEST_SLOTS: int = 16

var bag := ItemStore.new(BAG_SLOTS)
var chest := ItemStore.new(CHEST_SLOTS)
## In the hand, and not in a slot. Empty (null) without one.
var weapon: Item:
	set(value):
		weapon = value
		weapon_changed.emit()
## Rounds left in the gun. There is only one gun in the game, so it keeps them wherever it lies.
var rounds: int = 0:
	set(value):
		rounds = maxi(value, 0)
		weapon_changed.emit()


## Picks something up. Returns how many did not fit.
func pick_up(item: Item, count: int = 1) -> int:
	var left: int = _put_in(item, count)
	if item.rounds > 0 and left < count:
		rounds = item.rounds
	if left < count:
		picked_up.emit(item, count - left)
	return left


func _put_in(item: Item, count: int) -> int:
	if item.is_weapon and weapon == null:
		weapon = item
		return count - 1
	return bag.add(item, count)


## Takes a weapon from the bag. One already in the hand goes to its slot.
func hold(slot: int) -> void:
	var taken: Item = bag.items[slot]
	bag.remove(slot)
	if weapon != null:
		bag.add(weapon)
	weapon = taken


## Puts the weapon in the bag. False if there is no room.
func put_away() -> bool:
	if weapon == null or bag.add(weapon) > 0:
		return false
	weapon = null
	return true


## A new game.
func clear() -> void:
	bag.restore(ItemStore.new(BAG_SLOTS).snapshot())
	chest.restore(ItemStore.new(CHEST_SLOTS).snapshot())
	weapon = null
	rounds = 0


## Everything as it is now, for a checkpoint.
func snapshot() -> Dictionary:
	return {"bag": bag.snapshot(), "chest": chest.snapshot(), "weapon": weapon, "rounds": rounds}


func restore(saved: Dictionary) -> void:
	bag.restore(saved["bag"])
	chest.restore(saved["chest"])
	weapon = saved["weapon"]
	rounds = saved["rounds"]


## A snapshot with file paths in place of the things themselves, so it can go in a save file.
func to_plain(snapshot: Dictionary) -> Dictionary:
	return {
		"bag": _store_to_plain(snapshot["bag"]), "chest": _store_to_plain(snapshot["chest"]),
		"weapon": _path_of(snapshot["weapon"]), "rounds": snapshot["rounds"],
	}


## The other way round. Something that no longer exists in the game leaves an empty slot.
func from_plain(plain: Dictionary) -> Dictionary:
	return {
		"bag": _store_from_plain(plain["bag"], BAG_SLOTS), "chest": _store_from_plain(plain["chest"], CHEST_SLOTS),
		"weapon": _item_at(plain["weapon"]), "rounds": int(plain["rounds"]),
	}


func _store_to_plain(store: Dictionary) -> Dictionary:
	var paths: Array[String] = []
	for item: Item in store["items"]:
		paths.append(_path_of(item))
	return {"items": paths, "counts": (store["counts"] as Array).duplicate()}


func _store_from_plain(plain: Dictionary, slots: int) -> Dictionary:
	var items: Array[Item] = []
	var counts: Array[int] = []
	items.resize(slots)
	counts.resize(slots)
	var paths: Array = plain["items"]
	for slot: int in mini(slots, paths.size()):
		items[slot] = _item_at(paths[slot])
		counts[slot] = 0 if items[slot] == null else int(plain["counts"][slot])
	return {"items": items, "counts": counts}


func _path_of(item: Item) -> String:
	return "" if item == null else item.resource_path


func _item_at(file: String) -> Item:
	if not file.begins_with("res://resources/items/") or not ResourceLoader.exists(file):
		return null
	return load(file) as Item
