extends Node3D
## Checks spare light bulbs: picked up, stacked, fitted in a blown light with the use key,
## broken off by walking away, and which bulbs are blown kept when the level starts again.
## A tiny level of its own, without the entity.
## Run headless: godot --headless --fixed-fps 60 --path . res://tests/bulb_fitting_check.tscn

var _failed: int = 0
var _level: Node3D
var _player: PlayerController
var _lamp: LightFixture
var _other: LightFixture
var _ceiling: LightFixture
var _tv: LightFixture
var _log: Array[String] = []


func _ready() -> void:
	get_tree().create_timer(120.0).timeout.connect(func() -> void: get_tree().quit(1))
	Progress.clear()
	Inventory.clear()
	_build(false)
	await _frames(10)
	_check("no bulb in the level, so nothing looks after bulbs yet", get_tree().get_first_node_in_group(BulbFitting.GROUP) == null)
	_lamp.pop()
	_check("without one, a blown lamp says what it always said", _lamp.get_prompt() == "The bulb is blown")
	_lamp.repair()
	_clear_level()
	await _frames(2)

	_build(true)
	await _frames(10)
	var fitting: BulbFitting = get_tree().get_first_node_in_group(BulbFitting.GROUP) as BulbFitting
	_check("a bulb in the level brings what looks after bulbs, once", fitting != null and get_tree().get_nodes_in_group(BulbFitting.GROUP).size() == 1)
	if fitting == null:
		_finish()
		return
	fitting.fitting_started.connect(func(_l: LightFixture) -> void: _log.append("started"))
	fitting.fitting_cancelled.connect(func(_l: LightFixture) -> void: _log.append("cancelled"))
	fitting.bulb_fitted.connect(func(_l: LightFixture) -> void: _log.append("fitted"))

	# No bulb yet.
	_lamp.set_on(true)
	_lamp.pop()
	await _frames(2)
	_check("no bulb in the bag: the blown lamp says the same as ever", _lamp.get_prompt() == "The bulb is blown")
	_check("no bulb in the bag: nothing to fit", not fitting.try_fit(_lamp, _player) and not fitting.is_fitting())
	await _aim_at(_lamp.global_position + Vector3.UP * 0.3)
	_press_use()
	await _frames(3)
	_check("no bulb in the bag: the use key does nothing new", not fitting.is_fitting() and _lamp.is_broken)

	# Picking up.
	var bulbs: Array[Node] = _level.find_children("Bulb*", "LightBulb", true, false)
	for bulb: Node in bulbs:
		(bulb as ItemPickup).interact(_player)
	await _frames(2)
	var slots: int = 0
	for slot: int in Inventory.bag.items.size():
		if Inventory.bag.items[slot] != null and Inventory.bag.items[slot].id == BulbFitting.ITEM_ID:
			slots += 1
	_check("three bulbs picked up lie in one slot of the bag (%d bulbs, %d slot)" % [fitting.bulbs_carried(), slots],
			fitting.bulbs_carried() == 3 and slots == 1)
	_check("picked up, they are gone from the level", _level.find_children("Bulb*", "LightBulb", true, false).is_empty() or not is_instance_valid(bulbs[0]) or bulbs[0].is_queued_for_deletion())
	_check("with a bulb in the bag the blown lamp offers to fit one", _lamp.get_prompt() == fitting.fit_prompt)
	_check("a working lamp offers its switch as ever", _other.get_prompt() == "Turn on")

	# Fitting with the use key.
	await _aim_at(_lamp.global_position + Vector3.UP * 0.3)
	_press_use()
	await _frames(2)
	_check("the use key on the blown lamp begins fitting", fitting.is_fitting() and _log == ["started"])
	_check("meanwhile the lamp says so", _lamp.get_prompt() == fitting.fitting_prompt)
	await _frames(roundi(fitting.fit_seconds * 60.0) - 12)
	_check("a little before the 2 s are over it is still blown and the bulb still carried", _lamp.is_broken and fitting.bulbs_carried() == 3)
	await _frames(20)
	_check("after 2 s the lamp works and is on", not _lamp.is_broken and _lamp.is_lit() and _log == ["started", "fitted"])
	_check("one bulb has left the bag", fitting.bulbs_carried() == 2)
	_check("it has its switch back", _lamp.get_prompt() == "Turn off")

	# Walking away.
	_log.clear()
	_lamp.pop()
	await _frames(2)
	_check("it can blow again", _lamp.is_broken and _lamp.get_prompt() == fitting.fit_prompt)
	_check("fitting begins again", fitting.try_fit(_lamp, _player))
	_check("only one at a time", not fitting.try_fit(_other, _player))
	await _frames(30)
	_player.global_position += Vector3(0.0, 0.0, fitting.cancel_distance + 0.15)
	await _frames(3)
	_check("walking away breaks it off and keeps the bulb", not fitting.is_fitting() and _lamp.is_broken and fitting.bulbs_carried() == 2 and _log == ["started", "cancelled"])
	await _frames(roundi(fitting.fit_seconds * 60.0))
	_check("and nothing is fitted later", _lamp.is_broken and fitting.bulbs_carried() == 2)

	# A light that works takes none; a TV takes none.
	_check("a working lamp takes no bulb", not fitting.try_fit(_other, _player))
	_tv.pop()
	await _frames(2)
	_check("a TV takes no bulb", not fitting.try_fit(_tv, _player) and _tv.get_prompt() != fitting.fit_prompt)

	# The ceiling light, which has nothing to point at.
	_log.clear()
	_check("a working ceiling light has no reach of its own", _ceiling.get_node_or_null("BulbReach") == null)
	_ceiling.set_on(true)
	_ceiling.pop()
	await _frames(3)
	var reach: Node = _ceiling.get_node_or_null("BulbReach")
	_check("a blown ceiling light gets something to point at", reach != null)
	_player.global_position = Vector3(_ceiling.global_position.x + 0.1, 0.0, _ceiling.global_position.z + 0.1)
	_player.velocity = Vector3.ZERO
	await _aim_at(_ceiling.global_position)
	var ray: RayCast3D = _player.get_node("Head/Camera/InteractRay")
	_check("standing under it and looking up, the use key finds it", ray.is_colliding() and ray.get_collider() == reach)
	_check("and it offers to fit a bulb", reach != null and String(reach.call("get_prompt")) == fitting.fit_prompt)
	_press_use()
	await _frames(roundi(fitting.fit_seconds * 60.0) + 10)
	_check("the ceiling light works again and is on", not _ceiling.is_broken and _ceiling.is_lit() and _log == ["started", "fitted"] and fitting.bulbs_carried() == 1)
	await _frames(3)
	_check("and what it was pointed at by is gone", _ceiling.get_node_or_null("BulbReach") == null)

	# The level starts again.
	_check("what is blown is kept by name (%s)" % ", ".join(fitting.blown()), Array(fitting.blown()) == ["Level/Lamp", "Level/Tv"])
	_clear_level()
	fitting.free()
	await _frames(2)
	_build(true)
	await _frames(10)
	fitting = get_tree().get_first_node_in_group(BulbFitting.GROUP) as BulbFitting
	_check("after the level starts again the blown lamp is still blown, dark and without a flash",
			_lamp.is_broken and not _lamp.light.visible and _lamp.get("_flash_left") == 0.0)
	_check("the fitted ceiling light still works", not _ceiling.is_broken)
	_check("the lamp nobody touched still works", not _other.is_broken)
	_check("it still offers a bulb", fitting != null and _lamp.get_prompt() == fitting.fit_prompt)
	_check("and can be fitted", fitting != null and fitting.try_fit(_lamp, _player))
	await _frames(roundi(2.0 * 60.0) + 10)
	_check("fitted after the restart", not _lamp.is_broken and Array(fitting.blown()) == ["Level/Tv"])
	_other.pop()
	await _frames(2)

	# A new game.
	Progress.clear()
	Inventory.clear()
	_clear_level()
	fitting.free()
	await _frames(2)
	_build(true)
	await _frames(10)
	_check("a new game: every bulb works again", not _lamp.is_broken and not _other.is_broken and not _tv.is_broken and not _ceiling.is_broken)
	_finish()


func _finish() -> void:
	Progress.clear()
	Inventory.clear()
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _build(with_bulbs: bool) -> void:
	_level = Node3D.new()
	_level.name = "Level"
	add_child(_level)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30.0, 1.0, 30.0)
	shape.shape = box
	ground.add_child(shape)
	ground.position = Vector3(0.0, -0.5, 0.0)
	_level.add_child(ground)
	_lamp = _add("res://scenes/props/lights/table_lamp.tscn", "Lamp", Vector3(0.0, 0.8, -1.2))
	_other = _add("res://scenes/props/lights/table_lamp.tscn", "Other", Vector3(4.0, 0.8, -1.2))
	_ceiling = _add("res://scenes/props/lights/ceiling_light.tscn", "Ceiling", Vector3(-5.0, 4.5, 3.0))
	_tv = _add("res://scenes/props/furniture/living/tv_stand.tscn", "Tv", Vector3(8.0, 0.0, 6.0))
	if with_bulbs:
		for index: int in 3:
			_add("res://scenes/props/items/light_bulb.tscn", "Bulb%d" % index, Vector3(-2.0 + index * 0.3, 0.0, 2.0))
	_player = _add("res://scenes/player/player.tscn", "Player", Vector3(0.0, 0.0, 0.0))


func _clear_level() -> void:
	remove_child(_level)
	_level.free()


func _add(path: String, node_name: String, at: Vector3) -> Node:
	var node: Node3D = (load(path) as PackedScene).instantiate()
	node.name = node_name
	node.position = at
	_level.add_child(node)
	return node


func _aim_at(point: Vector3) -> void:
	var head: Node3D = _player.get_node("Head")
	await _frames(2)
	var gap: Vector3 = point - head.global_position
	_player.rotation.y = atan2(-gap.x, -gap.z)
	head.rotation.x = atan2(gap.y, Vector2(gap.x, gap.z).length())
	await _frames(3)


func _press_use() -> void:
	var press := InputEventAction.new()
	press.action = "interact"
	press.pressed = true
	Input.parse_input_event(press)


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame


func _check(what: String, is_good: bool) -> void:
	if not is_good:
		_failed += 1
	print("%s  %s" % ["ok  " if is_good else "FAIL", what])
