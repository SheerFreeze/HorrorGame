class_name ItemStore
extends RefCounted
## A row of slots with things in them: the bag or the chest.

signal changed

var items: Array[Item] = []
var counts: Array[int] = []


func _init(size: int) -> void:
	items.resize(size)
	counts.resize(size)


## Puts things in, on top of the same kind first. Returns how many did not fit.
func add(item: Item, count: int = 1) -> int:
	var left: int = count
	for wants_empty: bool in [false, true]:
		for slot: int in items.size():
			if left > 0 and items[slot] == (null if wants_empty else item):
				var moved: int = mini(left, item.stack_size - counts[slot])
				if moved > 0:
					items[slot] = item
					counts[slot] += moved
					left -= moved
	if left != count:
		changed.emit()
	return left


func remove(slot: int, count: int = 1) -> void:
	counts[slot] = maxi(counts[slot] - count, 0)
	if counts[slot] == 0:
		items[slot] = null
	changed.emit()


## Moves a slot's things to another store. What does not fit stays.
func move_to(slot: int, other: ItemStore) -> bool:
	var left: int = other.add(items[slot], counts[slot])
	var has_moved: bool = left < counts[slot]
	remove(slot, counts[slot] - left)
	return has_moved


func count_of(id: StringName) -> int:
	var total: int = 0
	for slot: int in items.size():
		if items[slot] != null and items[slot].id == id:
			total += counts[slot]
	return total


## Uses things up, for example a fuse in the breaker box. False if there are not enough.
func take(id: StringName, count: int = 1) -> bool:
	if count_of(id) < count:
		return false
	for slot: int in items.size():
		if count > 0 and items[slot] != null and items[slot].id == id:
			var used: int = mini(count, counts[slot])
			count -= used
			remove(slot, used)
	return true


func snapshot() -> Dictionary:
	return {"items": items.duplicate(), "counts": counts.duplicate()}


func restore(saved: Dictionary) -> void:
	items.assign(saved["items"])
	counts.assign(saved["counts"])
	changed.emit()
