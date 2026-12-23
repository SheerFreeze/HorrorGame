extends Node3D
## Checks what a wall switch works: the ceiling lights and fans of its room and the lamps there with
## On Wall Switch ticked, not the other lamps and nothing in another room.
## Run headless: godot --headless --path . res://tests/wall_switch_check.tscn

var _failed: int = 0


func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(func() -> void: get_tree().quit(1))
	var room := Node3D.new()
	add_child(room)
	var other_room := Node3D.new()
	add_child(other_room)
	var switch: WallSwitch = _add(room, "res://scenes/props/lights/wall_switch.tscn")
	var ceiling: LightFixture = _add(room, "res://scenes/props/lights/ceiling_light.tscn")
	var fan: CeilingFan = _add(room, "res://scenes/props/lights/ceiling_fan.tscn")
	var wired: LightFixture = _add(room, "res://scenes/props/lights/table_lamp.tscn")
	wired.on_wall_switch = true
	var loose: LightFixture = _add(room, "res://scenes/props/furniture/living/floor_lamp.tscn")
	var elsewhere: LightFixture = _add(other_room, "res://scenes/props/lights/table_lamp.tscn")
	elsewhere.on_wall_switch = true
	_add(room, "res://scenes/props/lights/outlet.tscn")
	await get_tree().create_timer(0.3).timeout
	_check("everything starts dark", not ceiling.is_lit() and not fan.is_lit() and not wired.is_lit() and not loose.is_lit())
	switch.interact(null)
	_check("the switch turns on the ceiling light, the fan and the lamp on its outlet", ceiling.is_lit() and fan.is_lit() and fan.is_fan_on and wired.is_lit())
	_check("a lamp that is not on the switch stays off", not loose.is_lit())
	_check("a lamp in another room stays off", not elsewhere.is_lit())
	_check("the switch now offers to turn off", switch.get_prompt() == "Turn off")
	wired.interact(null)
	_check("the lamp's own switch still works", not wired.is_lit() and ceiling.is_lit())
	switch.interact(null)
	_check("the switch turns them all off", not ceiling.is_lit() and not fan.is_lit() and not wired.is_lit())
	loose.interact(null)
	switch.interact(null)
	switch.interact(null)
	_check("a lamp not on the switch is left as it is", loose.is_lit())
	_check("the room counts as off", not switch.is_room_on() and not switch.is_room_lit())
	ceiling.pop()
	fan.pop()
	wired.pop()
	switch.interact(null)
	_check("with every bulb blown the switch still switches on", switch.is_room_on() and not switch.is_room_lit() and ceiling.is_on)
	_check("and offers to turn off", switch.get_prompt() == "Turn off" or switch.get_prompt() == switch.dead_message)
	switch.interact(null)
	_check("with every bulb blown the switch switches off again", not switch.is_room_on() and not ceiling.is_on and not fan.is_on and not wired.is_on)
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _add(to: Node, path: String) -> Node:
	var node: Node = (load(path) as PackedScene).instantiate()
	to.add_child(node)
	return node


func _check(what: String, is_good: bool) -> void:
	if not is_good:
		_failed += 1
	print("%s  %s" % ["ok  " if is_good else "FAIL", what])
