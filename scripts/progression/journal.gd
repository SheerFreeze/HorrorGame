class_name Journal
extends CanvasLayer
## The journal: every note that was read, to read again (and the things that are looked
## at: the torn note on its table, the watch), and his thoughts, which are the
## vague hints of where to go. Scene: scenes/progression/journal.tscn, once in the route.
## The thoughts are the `JournalLine` nodes under `Lines`. The key for it opens and shuts
## it; the game keeps running behind it. What it knows is kept in `Progress`, so it comes
## back after dying and with a saved game.
## The screen is a plain stand-in for now.

## Something new is in it: "note", "thought" or "clearer".
signal written(kind: StringName)
signal opened
signal closed

const NOTES: StringName = &"journal_notes"
const TIMES: StringName = &"journal_times"

## How long the small sign for something new stays.
@export_range(0.0, 20.0, 0.5, "suffix:s") var sign_seconds: float = 4.0
@export var no_notes_text: String = "Nothing yet."

var is_open: bool = false

var _player: PlayerController
var _was_written: Dictionary[StringName, bool] = {}
var _sign_left: float = 0.0

@onready var _lines: Node = $Lines
@onready var _screen: Control = $Screen
@onready var _note_list: VBoxContainer = $Screen/Margin/Columns/Notes/Scroll/List
@onready var _thoughts: RichTextLabel = $Screen/Margin/Columns/Thoughts/Text
@onready var _hint: Label = $Screen/Hint
@onready var _sign: Label = $Sign


## Keeps a note that was read, once. Anything that shows a note calls this.
static func keep_note(id: StringName, title: String, text: String) -> void:
	var notes: Array = Progress.value_of(NOTES) if Progress.value_of(NOTES) is Array else []
	for note: Dictionary in notes:
		if note["id"] == String(id):
			return
	notes.append({"id": String(id), "title": title, "text": text})
	Progress.remember_value(NOTES, notes)
	Progress.remember_value(&"journal_new_note", true)


## Keeps something that is looked at rather than read, once: the torn note, the watch.
## Reading it again calls open() on the first node in `group`.
static func keep_thing(id: StringName, title: String, group: StringName) -> void:
	var notes: Array = Progress.value_of(NOTES) if Progress.value_of(NOTES) is Array else []
	for note: Dictionary in notes:
		if note["id"] == String(id):
			return
	notes.append({"id": String(id), "title": title, "text": "", "group": String(group)})
	Progress.remember_value(NOTES, notes)
	Progress.remember_value(&"journal_new_note", true)


## The notes read so far, oldest first: each has "id", "title" and "text"; a thing to look
## at has "group" as well.
static func notes() -> Array:
	return Progress.value_of(NOTES) if Progress.value_of(NOTES) is Array else []


func _ready() -> void:
	_screen.hide()
	_sign.hide()
	for line: JournalLine in _all_lines():
		_was_written[line.name] = line.is_written()
	Progress.added.connect(_on_progress)
	Progress.checkpoint_restored.connect(func(_id: StringName) -> void: close())


func _exit_tree() -> void:
	if is_open:
		close()


func _unhandled_input(event: InputEvent) -> void:
	if is_open or not event.is_action_pressed("journal") or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var player: PlayerController = _find_player()
	# Not while the story has him: in bed, in a cutscene.
	if player != null and player.is_physics_processing() and player.is_processing_unhandled_input():
		get_viewport().set_input_as_handled()
		open()


func _input(event: InputEvent) -> void:
	if is_open and (event.is_action_pressed("journal") or event.is_action_pressed("interact")):
		get_viewport().set_input_as_handled()
		close()


func _process(delta: float) -> void:
	if _sign_left > 0.0:
		_sign_left -= delta
		if _sign_left <= 0.0:
			_sign.hide()
	if get_tree().paused:
		return
	var times: Dictionary = _times()
	var has_changed: bool = false
	for line: JournalLine in _all_lines():
		if line.clearer_text == "" or not line.is_written() or line.is_done():
			continue
		var before: float = times.get(String(line.name), 0.0)
		if before >= line.clearer_after:
			continue
		times[String(line.name)] = before + delta
		has_changed = true
		if before + delta >= line.clearer_after:
			_tell(&"clearer")
	if has_changed:
		Progress.remember_value(TIMES, times)


## Adds play time to every open thought, as if the player had been on them that long.
func add_time(seconds: float) -> void:
	_process(seconds)


## The thoughts as they stand: each has "name", "text", "clearer" (empty until it is
## written) and "done".
func thoughts() -> Array[Dictionary]:
	var times: Dictionary = _times()
	var list: Array[Dictionary] = []
	for line: JournalLine in _all_lines():
		if not line.is_written():
			continue
		var is_clear: bool = line.clearer_text != "" and times.get(String(line.name), 0.0) >= line.clearer_after
		list.append({"name": line.name, "text": line.text, "clearer": line.clearer_text if is_clear else "", "done": line.is_done()})
	return list


func open() -> void:
	if is_open:
		return
	_player = _find_player()
	is_open = true
	_fill()
	_sign.hide()
	_sign_left = 0.0
	_hint.text = "%s   Close" % Settings.key_names("journal")
	if _player != null:
		_player.get_node("HUD").hide()
	# The pause key closes screens in this group before it pauses.
	add_to_group(&"open_screen")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_screen.show()
	opened.emit()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_screen.hide()
	if _player != null and is_instance_valid(_player):
		_player.get_node("HUD").show()
	remove_from_group(&"open_screen")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


## Shuts the journal and holds that note up again.
func read_again(index: int) -> void:
	var list: Array = notes()
	if index < 0 or index >= list.size():
		return
	var player: PlayerController = _player if _player != null else _find_player()
	close()
	var group: String = list[index].get("group", "")
	if group != "":
		var thing: Node = get_tree().get_first_node_in_group(group)
		if thing != null:
			thing.call(&"open")
		return
	(player.get_node("NotePage") as NotePage).open(list[index]["title"], list[index]["text"])


func _fill() -> void:
	for old: Node in _note_list.get_children():
		old.queue_free()
	var list: Array = notes()
	for index: int in list.size():
		var button: Button = Button.new()
		var title: String = list[index]["title"]
		button.text = title if title != "" else String(list[index]["text"]).split("\n")[0].left(40)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.flat = true
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(read_again.bind(index))
		_note_list.add_child(button)
	if list.is_empty():
		var nothing: Label = Label.new()
		nothing.text = no_notes_text
		nothing.modulate.a = 0.5
		_note_list.add_child(nothing)
	var written_lines: PackedStringArray = []
	for thought: Dictionary in thoughts():
		var words: String = String(thought["text"]).replace("[", "[lb]")
		if thought["clearer"] != "":
			words += "\n      " + String(thought["clearer"]).replace("[", "[lb]")
		written_lines.append("[color=#ffffff66][s]%s[/s][/color]" % words if thought["done"] else words)
	_thoughts.text = "\n\n".join(written_lines) if not written_lines.is_empty() else "[color=#ffffff80]%s[/color]" % no_notes_text


func _on_progress(_id: StringName) -> void:
	if Progress.value_of(&"journal_new_note") == true:
		Progress.remember_value(&"journal_new_note", false)
		_tell(&"note")
	for line: JournalLine in _all_lines():
		if line.is_written() and not _was_written.get(line.name, false):
			_was_written[line.name] = true
			if not line.is_done():
				_tell(&"thought")
	if is_open:
		_fill()


func _tell(kind: StringName) -> void:
	written.emit(kind)
	if is_open:
		_fill()
		return
	_sign.text = "%s   Journal" % Settings.key_names("journal")
	_sign.show()
	_sign_left = sign_seconds


func _times() -> Dictionary:
	return Progress.value_of(TIMES) if Progress.value_of(TIMES) is Dictionary else {}


func _all_lines() -> Array[JournalLine]:
	var list: Array[JournalLine] = []
	for node: Node in _lines.get_children():
		if node is JournalLine:
			list.append(node as JournalLine)
	return list


func _find_player() -> PlayerController:
	return Progress.find_player(Progress.level_of(self))
