class_name DevPanel
extends CanvasLayer
## Sliders for tuning the game while it runs, for us and not for players: it removes
## itself from an exported release. Scene: scenes/dev/dev_panel.tscn, dropped in a level.
##
## F1 opens it with the mouse free. Click the game to walk on with it open, F1 for the
## mouse again, F1 once more to close. Changes are kept on this PC (user://dev_tuning.cfg)
## until undone, or until the same number is changed in the scene: then the scene wins.
## To add a slider, add a line to SLIDERS.

const FILE: String = "user://dev_tuning.cfg"
const ACTION: StringName = &"dev_panel"
const SLIDER_SCENE: PackedScene = preload("res://scenes/dev/dev_slider.tscn")
const ZONE_GROUP: String = "Rain where you are"
const SKY: String = "environment:sky:sky_material:shader_parameter/"
const MIST: String = "material:shader_parameter/density"
## Caption, node (found by name, then a path below it), property (with : into its resources), lowest, highest, step, unit.
const SLIDERS: Dictionary[String, Array] = {
	"Sound": [
		["Rain volume", "RainSound", "volume_db", -40.0, 12.0, 0.5, "dB"],
		["Rain in the open", "RainSound", "open_air_db", -60.0, 12.0, 0.5, "dB"],
		["Softness", "RainSound", "softness_db", 0.0, 24.0, 0.5, "dB"],
		["Softens above", "RainSound", "softness_above_hz", 1000.0, 10000.0, 50.0, "Hz"],
		["Time to change", "RainSound", "blend_time", 0.05, 6.0, 0.05, "s"],
		["Upstairs rain, heard downstairs", "RainSound/Zones/MainFloor", "blend", 0.0, 1.0, 0.01, ""],
		["Chase drone, near", "ChaseDrone", "near_db", -60.0, 12.0, 0.5, "dB"],
		["Chase drone, far", "ChaseDrone", "far_db", -60.0, 12.0, 0.5, "dB"],
		["Chase filter, far", "ChaseDrone", "far_hz", 20.0, 2000.0, 5.0, "Hz"],
		["Chase filter, near", "ChaseDrone", "near_hz", 200.0, 20000.0, 50.0, "Hz"],
		["Chase filter, opens early below 1", "ChaseDrone", "opening_curve", 0.2, 3.0, 0.05, ""],
		["Chase filter, peak", "ChaseDrone", "resonance", 0.1, 1.0, 0.01, ""],
		["Chase drone, near at", "ChaseDrone", "near_metres", 0.0, 20.0, 0.5, "m"],
		["Chase drone, far at", "ChaseDrone", "far_metres", 5.0, 80.0, 0.5, "m"],
	],
	# These belong to the rain zone the player stands in.
	ZONE_GROUP: [
		["Outdoor rain", "", "outside_db", -60.0, 12.0, 0.5, "dB"],
		["Indoor rain", "", "inside_db", -60.0, 12.0, 0.5, "dB"],
		["Rain on the roof", "", "roof_db", -60.0, 12.0, 0.5, "dB"],
		["Muffled above", "", "muffle_hz", 100.0, 20000.0, 50.0, "Hz"],
	],
	"Flashlight": [
		["Brightness", "Flashlight", "full_energy", 0.0, 40.0, 0.5, ""],
		["Reach", "Flashlight/Beam", "spot_range", 5.0, 100.0, 1.0, "m"],
		["Beam width", "Flashlight/Beam", "spot_angle", 10.0, 80.0, 1.0, "°"],
		["Battery lasts", "Flashlight", "battery_minutes", 0.5, 30.0, 0.5, "min"],
		["Dims below", "Flashlight", "low_charge", 0.05, 1.0, 0.05, ""],
		["Flicker rate", "Flashlight", "flicker_rate", 0.0, 5.0, 0.05, ""],
		["Darkest flicker", "Flashlight", "flicker_darkest", 0.0, 1.0, 0.01, ""],
	],
	"Player": [
		["Walk", "Player", "walk_speed", 0.2, 6.0, 0.1, "m/s"],
		["Run", "Player", "sprint_speed", 0.5, 10.0, 0.1, "m/s"],
		["Crouch", "Player", "crouch_speed", 0.1, 4.0, 0.1, "m/s"],
		["Crawl", "Player", "crawl_speed", 0.1, 3.0, 0.1, "m/s"],
		["Starts and stops", "Player", "acceleration", 1.0, 40.0, 0.5, "m/s²"],
		["Duck and rise", "Player", "stance_change_speed", 0.5, 10.0, 0.1, "m/s"],
	],
	"Night": [
		["Moonlight", "Night/Moon", "light_energy", 0.0, 2.0, 0.01, ""],
		["Moon in the sky", "Night/WorldEnvironment", SKY + "moon_brightness", 0.0, 8.0, 0.1, ""],
		["Cloud cover", "Night/WorldEnvironment", SKY + "cloud_cover", 0.0, 1.0, 0.01, ""],
		["Cloud thickness", "Night/WorldEnvironment", SKY + "cloud_thickness", 0.0, 1.0, 0.01, ""],
		["Light outside", "Night/WorldEnvironment", "environment:ambient_light_energy", 0.0, 2.0, 0.01, ""],
		["Whole picture", "Night/WorldEnvironment", "environment:tonemap_exposure", 0.2, 4.0, 0.05, ""],
		["Haze far away", "Night/WorldEnvironment", "environment:fog_density", 0.0, 0.05, 0.001, ""],
		["Mist in the woods", "Night/Mist/WoodsNorth", MIST, 0.0, 0.2, 0.001, ""],
		["Mist in the grass", "Night/Mist/TallGrass", MIST, 0.0, 0.2, 0.001, ""],
		["Mist on the lawn", "Night/Mist/FrontLawn", MIST, 0.0, 0.2, 0.001, ""],
		["Rain amount", "Night/Rain", "heaviness", 0.1, 2.0, 0.05, "x"],
	],
}

@export var open_key: Key = KEY_F1

## "node path:property" to [the scene's own value, the tuned value].
var _changes: Dictionary[String, Array] = {}
var _zone: Node
var _open_groups: Array[String] = []
var _zone_rows: VBoxContainer
var _zone_box: FoldableContainer

@onready var _level: Node = get_parent()
@onready var _stats: Label = $Panel/Lines/Stats
@onready var _groups: VBoxContainer = $Panel/Lines/Scroll/Groups
@onready var _copy_button: Button = $Panel/Lines/Buttons/Copy
@onready var _undo_all_button: Button = $Panel/Lines/Buttons/UndoAll


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	hide()
	if not InputMap.has_action(ACTION):
		var key := InputEventKey.new()
		key.physical_keycode = open_key
		InputMap.add_action(ACTION)
		InputMap.action_add_event(ACTION, key)
	_copy_button.pressed.connect(_copy_changes)
	_undo_all_button.pressed.connect(_undo_all)
	# Wait until everything in the level has read its own values.
	_level.ready.connect(_start, CONNECT_ONE_SHOT)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(ACTION):
		return
	if visible and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		hide()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		show()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_viewport().set_input_as_handled()


func _physics_process(_delta: float) -> void:
	if not visible:
		return
	_stats.text = "%d FPS   %.1f ms   %s draw calls   %s triangles" % [
		roundi(Performance.get_monitor(Performance.TIME_FPS)),
		1000.0 / maxf(Performance.get_monitor(Performance.TIME_FPS), 1.0),
		_with_commas(roundi(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))),
		_with_commas(roundi(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))),
	]
	_follow_zone()


func _start() -> void:
	_load()
	for group: String in SLIDERS:
		var box := FoldableContainer.new()
		box.title = group
		box.folded = not _open_groups.has(group)
		box.focus_mode = Control.FOCUS_NONE
		box.add_theme_font_size_override("font_size", 20)
		box.folding_changed.connect(_on_folded.bind(group))
		_groups.add_child(box)
		var rows := VBoxContainer.new()
		box.add_child(rows)
		if group == ZONE_GROUP:
			_zone_box = box
			_zone_rows = rows
			_fill_zone()
		else:
			_fill(rows, SLIDERS[group], null)


## Adds a group's sliders. Without a node of its own each line looks up its node by name.
func _fill(rows: VBoxContainer, lines: Array, node: Node) -> void:
	for line: Array in lines:
		var target: Node = node if node != null else _find(line[1])
		if target == null or target.get_indexed(String(line[2])) == null:
			var missing := Label.new()
			missing.text = "%s: no %s in this level" % [line[0], line[1]]
			missing.modulate.a = 0.5
			rows.add_child(missing)
			continue
		var row: DevSlider = SLIDER_SCENE.instantiate()
		rows.add_child(row)
		row.setup(line[0], line[3], line[4], line[5], line[6])
		var id: String = "%s:%s" % [_level.get_path_to(target), line[2]]
		row.moved.connect(_on_moved.bind(row, target, String(line[2]), id))
		row.undone.connect(_undo.bind(row, target, String(line[2]), id))
		row.show_value(target.get_indexed(String(line[2])), _changes.has(id))


func _find(path: String) -> Node:
	var first: Node = _level.find_child(path.get_slice("/", 0), true, false)
	if first == null or not path.contains("/"):
		return first
	return first.get_node_or_null(path.substr(path.find("/") + 1))


func _on_folded(is_folded: bool, group: String) -> void:
	if is_folded:
		_open_groups.erase(group)
	else:
		_open_groups.append(group)


func _follow_zone() -> void:
	var rain: RainSound = _level.find_child("RainSound", false, false) as RainSound
	var zone: Node = rain.current_zone() if rain != null else null
	if zone != _zone:
		_zone = zone
		_fill_zone()


func _fill_zone() -> void:
	for row: Node in _zone_rows.get_children():
		row.queue_free()
	_zone_box.title = "%s: %s" % [ZONE_GROUP, _zone.name.capitalize() if _zone != null else "in the open"]
	if _zone != null:
		_fill(_zone_rows, SLIDERS[ZONE_GROUP], _zone)


func _on_moved(value: float, row: DevSlider, target: Node, property: String, id: String) -> void:
	if not _changes.has(id):
		_changes[id] = [target.get_indexed(property), value]
	_changes[id][1] = value
	target.set_indexed(property, value)
	if is_equal_approx(value, _changes[id][0]):
		_changes.erase(id)
	row.show_value(value, _changes.has(id))
	_save()


func _undo(row: DevSlider, target: Node, property: String, id: String) -> void:
	target.set_indexed(property, _changes[id][0])
	_changes.erase(id)
	row.show_value(target.get_indexed(property), false)
	_save()


func _undo_all() -> void:
	for id: String in _changes:
		var parts: PackedStringArray = id.split(":", true, 1)
		var target: Node = _level.get_node_or_null(parts[0])
		if target != null:
			target.set_indexed(parts[1], _changes[id][0])
	_changes.clear()
	_save()
	for child: Node in _groups.get_children():
		child.queue_free()
	_start()


## A list to paste to Claude, who puts the numbers in the scenes.
func _copy_changes() -> void:
	var lines: PackedStringArray = ["Dev panel changes to put in the scenes:"]
	for id: String in _changes:
		lines.append("- %s: %s to %s" % [id, String.num(_changes[id][0], 4), String.num(_changes[id][1], 4)])
	if _changes.is_empty():
		lines = ["Dev panel: nothing changed"]
	DisplayServer.clipboard_set("\n".join(lines))
	_copy_button.text = "Copied %d" % _changes.size()
	await get_tree().create_timer(1.5).timeout
	_copy_button.text = "Copy changes"


func _load() -> void:
	var file := ConfigFile.new()
	if file.load(FILE) != OK:
		return
	for id: String in file.get_section_keys("changes") if file.has_section("changes") else PackedStringArray():
		var change: Array = file.get_value("changes", id)
		var parts: PackedStringArray = id.split(":", true, 1)
		var target: Node = _level.get_node_or_null(parts[0])
		# The scene was changed since, or the node is gone: the scene wins.
		var now: Variant = target.get_indexed(parts[1]) if target != null else null
		if now == null or not is_equal_approx(now, change[0]):
			continue
		_changes[id] = change
		target.set_indexed(parts[1], change[1])


func _save() -> void:
	var file := ConfigFile.new()
	for id: String in _changes:
		file.set_value("changes", id, _changes[id])
	file.save(FILE)


func _with_commas(number: int) -> String:
	var text: String = str(number)
	for i: int in range(text.length() - 3, 0, -3):
		text = text.insert(i, ",")
	return text
