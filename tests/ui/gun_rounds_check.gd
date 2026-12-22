extends "res://tests/ui/ui_check.gd"
## The rounds left in the gun, as the inventory keeps them.
## Run: godot --path . -s res://tests/ui/gun_rounds_check.gd

func _run() -> void:
	await _begin()
	var inv: Node = root.get_node("Inventory")
	var gun: Resource = load("res://resources/items/pistol.tres")
	var ammo: Resource = load("res://resources/items/ammo.tres")
	_check("no gun, no rounds", inv.rounds == 0)
	inv.pick_up(ammo, 13)
	_check("ammo alone loads nothing", inv.rounds == 0)
	inv.pick_up(gun)
	_check("the gun comes with 13", inv.weapon == gun and inv.rounds == 13)
	var saved: Dictionary = inv.snapshot()
	inv.rounds -= 5
	inv.bag.take(&"ammo", 4)
	inv.put_away()
	_check("keeps its 8 in the bag", inv.weapon == null and inv.rounds == 8)
	inv.hold(1)
	_check("and back in the hand", inv.weapon == gun and inv.rounds == 8)
	inv.restore(saved)
	_check("going back gives the ammo back", inv.rounds == 13 and inv.bag.count_of(&"ammo") == 13)
	inv.rounds = -2
	_check("never below 0", inv.rounds == 0)
	inv.clear()
	_check("a new game is empty", inv.rounds == 0 and inv.weapon == null)
	var set_: Node = root.get_node("Settings")
	print("KEYS ", set_.key_name("fire"), " | ", set_.key_name("aim"), " | ", set_.key_name("reload"))
	_finish()
