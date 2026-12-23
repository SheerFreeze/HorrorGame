extends Node3D
## Checks spare light bulbs and boxes of rounds as things to take: they go into the bag, a blown lamp
## takes a spare bulb with the use key and works again, and the TV takes none.
## Run headless: godot --headless --path . res://tests/light_bulb_check.tscn

var _failed: int = 0


func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(func() -> void: get_tree().quit(1))
	Inventory.clear()
	var lamp: LightFixture = _add("res://scenes/props/lights/table_lamp.tscn")
	var cellar: LightFixture = _add("res://scenes/props/lights/hanging_bulb.tscn")
	var tv_stand: Node = _add("res://scenes/props/furniture/living/tv_stand.tscn")
	var tv: LightFixture = tv_stand.find_children("*", "Television", true, false)[0] if not (tv_stand is LightFixture) else tv_stand
	var bulb: ItemPickup = _add("res://scenes/props/items/light_bulb.tscn")
	var second: ItemPickup = _add("res://scenes/props/items/light_bulb.tscn")
	var rounds: ItemPickup = _add("res://scenes/props/items/ammo_box.tscn")
	await get_tree().create_timer(0.3).timeout
	_check("a bulb and a box of rounds can be used and not walked into", bulb.collision_layer == 2 and rounds.collision_layer == 2 and bulb.get_prompt() == "Take light bulb")
	lamp.interact(null)
	lamp.pop()
	_check("a blown lamp without a spare says so and stays dark", lamp.get_prompt() == lamp.broken_message and not lamp.is_lit())
	lamp.interact(null)
	_check("using it changes nothing", lamp.is_broken)
	bulb.interact(null)
	second.interact(null)
	rounds.interact(null)
	await get_tree().process_frame
	_check("taken, they are in the bag and gone from the room", Inventory.bag.count_of(&"light_bulb") == 2 and Inventory.bag.count_of(&"ammo") == 8 and not is_instance_valid(bulb))
	_check("with a spare the lamp offers to take it", lamp.get_prompt() == lamp.bulb_prompt)
	var put_in: Array[int] = [0]
	lamp.bulb_put_in.connect(func() -> void: put_in[0] += 1)
	lamp.interact(null)
	_check("the use key puts it in: the lamp is lit again and one bulb is used up", not lamp.is_broken and lamp.is_lit() and Inventory.bag.count_of(&"light_bulb") == 1 and put_in[0] == 1)
	lamp.interact(null)
	_check("after that the use key is the switch again", not lamp.is_lit() and Inventory.bag.count_of(&"light_bulb") == 1)
	cellar.pop()
	cellar.interact(null)
	_check("the cellar's hanging bulb takes one too", not cellar.is_broken and Inventory.bag.count_of(&"light_bulb") == 0)
	Inventory.pick_up(load("res://resources/items/light_bulb.tres") as Item)
	tv.pop()
	tv.interact(null)
	_check("a dead TV takes none", tv.is_broken and Inventory.bag.count_of(&"light_bulb") == 1 and tv.get_prompt() != tv.bulb_prompt)
	Inventory.clear()
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _add(scene: String) -> Node:
	var node: Node = (load(scene) as PackedScene).instantiate()
	add_child(node)
	return node


func _check(what: String, is_good: bool, note: String = "") -> void:
	if not is_good:
		_failed += 1
	print("%s  %s%s" % ["ok  " if is_good else "FAIL", what, "" if is_good or note == "" else "  [%s]" % note])
