extends Node
## Autoload "Inventory": what the player carries, holds and has stored.
## Every storage chest shows the same things, so nothing needed gets left behind.

signal weapon_changed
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
