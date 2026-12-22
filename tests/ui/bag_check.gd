extends "res://tests/ui/ui_check.gd"
## The bag, the weapon spot, the storage chest and copying them for a checkpoint.
## Run: godot --path . -s res://tests/ui/bag_check.gd

var bs: CanvasLayer
func _slot(side: String, n: int) -> Control: return bs.get_node("Screen/Sides/%s/Slots" % side).get_child(n)
func _at(c: Control) -> Vector2: return c.get_global_rect().get_center()
func _about() -> String: return bs.get_node("Screen/About").text
func _item(id: String, title: String) -> Resource:
	var i: Resource = load("res://scripts/items/item.gd").new()
	i.id = id; i.title = title; i.description = "A test thing."
	return i
func _run() -> void:
	await _begin()
	var inv: Node = root.get_node("Inventory")
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	menu = main.get_node("PauseMenu")
	var player: CharacterBody3D = main.get_node("Player")
	var fl: Node = player.get_node("Head/Camera/Flashlight")
	bs = player.get_node("BagScreen")
	var head: Node3D = player.get_node("Head")
	var hint: Label = player.get_node("HUD/Prompt")
	await _wait(40)
	var bat: Node3D = main.get_node("Rooms/Bedroom2/Battery")
	var bat_scene: PackedScene = load("res://scenes/props/items/battery.tscn")
	var home := player.global_transform
	player.set_physics_process(false)
	player.global_rotation = Vector3.ZERO
	for off in [Vector3(0, 0.35, 0.8), Vector3(0.8, 0.35, 0), Vector3(-0.8, 0.35, 0), Vector3(0, 0.35, -0.8)]:
		player.global_position = bat.global_position + off - (head.global_position - player.global_position)
		head.look_at(bat.global_position + Vector3(0, 0.02, 0))
		await _wait(6)
		if hint.text != "": break
	var full: Array = []
	for i in 8: inv.bag.add(_item("t%d" % i, "Thing %d" % i))
	await _tap(KEY_E)
	_check("full bag: battery stays, says so", is_instance_valid(bat) and hint.text.contains("No room"))
	inv.clear()
	await _tap(KEY_E)
	await _wait(3)
	_check("battery goes into the bag, not the flashlight", not is_instance_valid(bat) and inv.bag.count_of("battery") == 1)
	inv.pick_up(load("res://resources/items/battery.tres"), 1)
	inv.pick_up(load("res://resources/items/pistol.tres"))
	inv.pick_up(load("res://resources/items/ammo.tres"), 13)
	inv.pick_up(_item("fuse_pantry", "Fuse"))
	inv.pick_up(_item("hammer_head", "Hammer head"))
	_check("batteries share a slot; first weapon goes in the hand", inv.bag.counts[0] == 2 and inv.weapon != null and inv.bag.count_of("pistol") == 0)
	player.global_transform = home
	head.rotation = Vector3.ZERO
	player.set_physics_process(true)
	await _wait(10)
	await _tap(KEY_F)
	fl.charge = 0.3
	await _tap(KEY_TAB)
	_check("Tab opens, game runs, mouse free", bs.visible and not paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	var hand: Control = bs.get_node("Screen/Sides/Hand/Slot")
	_check("a new pistol shows 13", hand.get_node("Count").text == "13")
	inv.rounds = 8
	await _move(_at(hand))
	_check("after 5 shots it shows 8, and says so", hand.get_node("Count").text == "8" and _about().contains("8 of 13 rounds left"))
	await _wait(10)
	await _snap("i_gun")
	await _move(_at(_slot("Bag", 1)))
	_check("the box shows 13 and how to load", _slot("Bag", 1).get_node("Count").text == "13" and _about().contains("loads them"))
	await _wait(10)
	await _snap("i_ammo")
	await _move(_at(_slot("Bag", 0)))
	print("about: ", _about())
	await _wait(10)
	await _snap("i_bag")
	await _click(_at(_slot("Bag", 0)))
	_check("click: one battery into the flashlight", fl.charge > 0.75 and fl.charge < 0.81 and inv.bag.counts[0] == 1)
	fl.charge = 1.0
	await _click(_at(_slot("Bag", 0)))
	_check("full flashlight: battery kept", inv.bag.count_of("battery") == 1 and _about().contains("already full"))
	await _click(_at(bs.get_node("Screen/Sides/Hand/Slot")))
	_check("weapon put in the bag", inv.weapon == null and inv.bag.count_of("pistol") == 1)
	_check("the count goes with it", _slot("Bag", 4).get_node("Count").text == "8" and hand.get_node("Count").text == "")
	inv.rounds = 0
	_check("an empty gun shows 0", _slot("Bag", 4).get_node("Count").text == "0")
	inv.rounds = 8
	await _click(_at(_slot("Bag", 4)))
	_check("and held again", inv.weapon != null and inv.bag.count_of("pistol") == 0)
	var pos := player.global_position
	_key(KEY_S, true); await _wait(40); _key(KEY_S, false)
	_check("can walk with the bag open", player.global_position.distance_to(pos) > 0.1)
	await _click(Vector2(300, 200))
	_check("a click beside the slots does nothing", bs.visible and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	await _tap(KEY_ESCAPE)
	_check("Esc closes the bag, not pauses", not bs.visible and not paused and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	await _tap(KEY_ESCAPE)
	await _tap(KEY_TAB)
	_check("no bag while paused", paused and not bs.visible)
	await _tap(KEY_ESCAPE)
	var chest: Node3D = load("res://scenes/props/storage/storage_chest.tscn").instantiate()
	main.add_child(chest)
	player.global_transform = home
	var fwd := -player.global_basis.z
	chest.global_position = player.global_position + fwd * 1.35
	chest.look_at(chest.global_position - (-fwd) * 1.0)
	chest.rotate_y(0.0)
	head.rotation.x = -0.75
	player.set("_pitch", -0.75)
	await _wait(20)
	print("hint: ", hint.text)
	await _snap("i_chest_closed")
	await _tap(KEY_E)
	await _wait(60)
	_check("E opens the chest, lid up", bs.visible and bs.get_node("Screen/Sides/Chest").visible and chest.get_node("Hinge").rotation_degrees.x < -50.0)
	await _click(_at(_slot("Bag", 2)))
	await _click(_at(_slot("Bag", 1)))
	_check("things move to the chest, whole stack", inv.chest.count_of("ammo") == 13 and inv.chest.count_of("fuse_pantry") == 1 and inv.bag.count_of("ammo") == 0)
	await _snap("i_chest")
	await _click(_at(_slot("Chest", 0)))
	_check("and back", inv.bag.count_of("fuse_pantry") == 1)
	await _tap(KEY_E)
	await _wait(5)
	_check("E closes it", not bs.visible and player.get_node("HUD").visible)
	await _wait(10)
	await _tap(KEY_E)
	player.global_position += Vector3(0, 0, 0) - fwd * 0.0 + Vector3(6, 0, 0)
	await _wait(5)
	_check("walking off closes it", not bs.visible)
	var saved: Dictionary = inv.snapshot()
	inv.clear()
	_check("cleared", inv.bag.count_of("battery") == 0 and inv.weapon == null)
	inv.restore(saved)
	_check("checkpoint copy brings it all back", inv.bag.count_of("battery") == 1 and inv.weapon != null and inv.chest.count_of("ammo") == 13)
	_check("using up a part", inv.bag.take("fuse_pantry") and inv.bag.count_of("fuse_pantry") == 0 and not inv.bag.take("battery", 2))
	inv.restore(saved)
	_check("copy is not changed by later use", inv.bag.count_of("fuse_pantry") == 1)
	_finish()
