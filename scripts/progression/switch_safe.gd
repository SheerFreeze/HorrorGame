class_name SwitchSafe
extends StaticBody3D
## A wall safe with no dial and no keyhole. It opens by itself once the wall switches of
## its rooms stand as the photos show: some rooms switched on, the others off. Only where
## the switches stand counts: a blown bulb, or no power, changes nothing.
## Scene: scenes/progression/switch_safe.tscn (origin at its middle, back on the wall,
## front +Z). The pattern is rolled once a game and stays the same after dying.
## Open, E takes what is in it.

## He pulled at it while it was shut.
signal rattled
signal opened
signal emptied

## The rooms whose switches count: names of the room nodes the lights stand under.
@export var room_names: Array[StringName] = [&"Study", &"DiningRoom", &"Kitchen", &"Bedroom1", &"Bedroom3", &"Bedroom4"]
## How many of them have to be switched on. The rest have to be off.
@export_range(1, 12) var rooms_on: int = 3
## The pattern is kept in Progress under this name.
@export var pattern_id: StringName = &"switch_safe_pattern"
@export var open_id: StringName = &"switch_safe_open"
@export var emptied_id: StringName = &"switch_safe_emptied"
## Remembered once he has tried it shut. Empty: nothing is kept.
@export var tried_id: StringName = &"switch_safe_tried"
@export var prompt: String = "Try the safe"
@export var prompt_take: String = "Take what is inside"
@export var shut_message: String = ""
@export var taken_message: String = ""
@export var no_room_message: String = "No room in your bag"
@export_group("Inside")
## Names added to Progress: keys.
@export var gives_ids: Array[StringName] = [&"attic_hatch_key"]
@export var ammo: Item
@export_range(0, 99) var rounds: int = 6
@export var battery: Item
@export_range(0, 9) var batteries: int = 1
@export_group("Door")
@export_range(0.0, 170.0, 1.0, "suffix:°") var open_angle: float = 110.0
@export_range(0.0, 5.0, 0.05, "suffix:s") var open_seconds: float = 0.8
## Seconds between looks at the switches.
@export_range(0.1, 5.0, 0.1, "suffix:s") var looks_every: float = 0.5

var is_open: bool = false

var _look_left: float = 0.0

@onready var _door: Node3D = $Door
@onready var _things: Node3D = $Inside


## Which of the rooms have to be on, in the order of `rooms`.
static func pattern_for(id: StringName, rooms: Array[StringName], on_count: int) -> Array[bool]:
	var kept: Variant = Progress.value_of(id)
	if not (kept is Array and (kept as Array).size() == rooms.size()):
		var order: Array = range(rooms.size())
		order.shuffle()
		var rolled: Array = []
		rolled.resize(rooms.size())
		rolled.fill(false)
		for index: int in order.slice(0, on_count):
			rolled[index] = true
		Progress.remember_value(id, rolled)
		kept = rolled
	var pattern: Array[bool] = []
	pattern.assign(kept)
	return pattern


## Whether the wall switch of that room stands at on: any light it works is switched on,
## lit or not.
static func is_room_on(level: Node, room_name: StringName) -> bool:
	var room: Node = level.get_node_or_null("Rooms/%s" % room_name)
	if room == null:
		return false
	for node: Node in room.get_children():
		var light: LightFixture = node as LightFixture
		# The same lights a wall switch works by itself.
		if light != null and (light is CeilingFan or not light.can_switch or light.on_wall_switch) and light.is_on:
			return true
	return false


func _ready() -> void:
	add_to_group(&"switch_safe")
	_things.visible = not Progress.has(emptied_id)
	if Progress.has(open_id):
		is_open = true
		_door.rotation_degrees.y = -open_angle


func _process(delta: float) -> void:
	if is_open:
		return
	_look_left -= delta
	if _look_left > 0.0:
		return
	_look_left = looks_every
	if matches():
		_open()


## The pattern, room by room.
func pattern() -> Array[bool]:
	return pattern_for(pattern_id, room_names, rooms_on)


## Whether that room has to be on. Rooms that do not count are never on.
func wants_on(room_name: StringName) -> bool:
	var index: int = room_names.find(room_name)
	return index >= 0 and pattern()[index]


func matches() -> bool:
	var level: Node = Progress.level_of(self)
	var wanted: Array[bool] = pattern()
	for index: int in room_names.size():
		if is_room_on(level, room_names[index]) != wanted[index]:
			return false
	return true


func get_prompt() -> String:
	if not is_open:
		return prompt
	return prompt_take if not Progress.has(emptied_id) else ""


func interact(_user: Node3D) -> void:
	if not is_open:
		if shut_message != "":
			Progress.message_shown.emit(shut_message)
		if tried_id != &"":
			Progress.add(tried_id)
		rattled.emit()
		return
	if Progress.has(emptied_id):
		return
	for id: StringName in gives_ids:
		Progress.add(id)
	# What does not fit in the bag stays in the safe.
	var left: Array = _left()
	if ammo != null and left[0] > 0:
		left[0] = Inventory.pick_up(ammo, left[0])
	if battery != null and left[1] > 0:
		left[1] = Inventory.pick_up(battery, left[1])
	Progress.remember_value(_left_id(), left)
	if left[0] > 0 or left[1] > 0:
		Progress.message_shown.emit(no_room_message)
		return
	_things.hide()
	Progress.add(emptied_id)
	if taken_message != "":
		Progress.message_shown.emit(taken_message)
	emptied.emit()


## Rounds and batteries still in it.
func _left() -> Array:
	var kept: Variant = Progress.value_of(_left_id())
	return kept if kept is Array else [rounds, batteries]


func _left_id() -> StringName:
	return StringName("%s_left" % emptied_id)


func _open() -> void:
	is_open = true
	Progress.add(open_id)
	opened.emit()
	create_tween().tween_property(_door, "rotation_degrees:y", -open_angle, open_seconds).set_trans(Tween.TRANS_SINE)
