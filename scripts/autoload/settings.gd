extends Node
## Autoload "Settings": the player's settings. Every change works at once and is
## kept in user://settings.cfg, on this PC only.

signal changed(group: String, key: String)

enum Quality { LOW, MEDIUM, HIGH }

const FILE: String = "user://settings.cfg"
## Seconds after the last change before it is written, so dragging a slider saves once.
const SAVE_DELAY: float = 0.5
const DEFAULTS: Dictionary[String, Dictionary] = {
	"sound": {"master": 100.0, "music": 100.0, "ambience": 100.0, "effects": 100.0},
	"display": {"fullscreen": false, "resolution": Vector2i(1920, 1080), "quality": Quality.HIGH, "brightness": 50.0},
	"controls": {"mouse_sensitivity": 50.0},
}
## Actions the player can give another key. Their normal keys are in the project's Input Map.
## Pause is left out on purpose, so the menu can always be reached.
const ACTIONS: Array[String] = [
	"move_forward", "move_back", "move_left", "move_right", "sprint", "crouch", "crawl", "interact", "flashlight", "bag",
	"fire", "aim", "reload",
]
const BUSES: Dictionary[String, StringName] = {
	"master": &"Master", "music": &"Music", "ambience": &"Ambience", "effects": &"Effects",
}
## The brightest end of the slider; the darkest is as far the other way, the middle is 1.
## Kept small on purpose: it must never replace the flashlight.
const BRIGHTEST: float = 1.4
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160),
]

## Multiplies the player's own mouse sensitivity. The middle of the slider is 1.
var mouse_scale: float = 1.0

## DEFAULTS plus the normal key of each action, under "controls".
var _defaults: Dictionary[String, Dictionary] = DEFAULTS.duplicate(true)
var _values: Dictionary[String, Dictionary] = {}
## Every normal key of an action: some have a second one (Ctrl also crouches).
var _normal_keys: Dictionary[String, Array] = {}
## Volumes set in the bus layout. The sliders work on top of that mix.
var _mix_db: Dictionary[StringName, float] = {}
var _unsaved: bool = false
var _save_timer: Timer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for action: String in ACTIONS:
		_normal_keys[action] = InputMap.action_get_events(action).map(key_code)
		_defaults["controls"][action] = _normal_keys[action][0]
	_values = _defaults.duplicate(true)
	get_tree().node_added.connect(_on_node_added)
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.timeout.connect(_save)
	add_child(_save_timer)
	for i: int in AudioServer.bus_count:
		_mix_db[AudioServer.get_bus_name(i)] = AudioServer.get_bus_volume_db(i)
	_load()
	for group: String in _values:
		for key: String in _values[group]:
			_apply(group, key)


func _exit_tree() -> void:
	_save()


func get_value(group: String, key: String) -> Variant:
	return _values[group][key]


func set_value(group: String, key: String, value: Variant) -> void:
	if _values[group][key] == value:
		return
	_values[group][key] = value
	if key == "fullscreen":
		# Fullscreen starts sharp, at the screen's own size; a window at the normal one.
		_values["display"]["resolution"] = screen_size() if value else DEFAULTS["display"]["resolution"]
		changed.emit("display", "resolution")
	_apply(group, key)
	changed.emit(group, key)
	_unsaved = true
	_save_timer.start(SAVE_DELAY)


func reset(group: String) -> void:
	for key: String in _defaults[group]:
		set_value(group, key, _defaults[group][key])


## Gives an action another key. If another action has that key, the two swap.
func rebind(action: String, code: int) -> void:
	var old: int = _values["controls"][action]
	for other: String in ACTIONS:
		if other != action and _values["controls"][other] == code:
			set_value("controls", other, old)
	set_value("controls", action, code)


## A key or mouse button as one number: mouse buttons are negative, 0 is neither.
func key_code(event: InputEvent) -> int:
	if event is InputEventKey:
		return (event as InputEventKey).physical_keycode
	if event is InputEventMouseButton:
		return -(event as InputEventMouseButton).button_index
	return 0


## The name of an action's key, for hints on screen such as "E   Open".
func key_name(action: String) -> String:
	return _code_name(_values["controls"][action])


## Like key_name, with the second key too if there is one: "C or Ctrl".
func key_names(action: String) -> String:
	return " or ".join(InputMap.action_get_events(action).map(func(event: InputEvent) -> String: return _code_name(key_code(event))))


func screen_size() -> Vector2i:
	return DisplayServer.screen_get_size(get_window().current_screen)


## The sizes this screen can show, always with its own size among them.
func resolutions() -> Array[Vector2i]:
	var screen: Vector2i = screen_size()
	var sizes: Array[Vector2i] = []
	for size: Vector2i in RESOLUTIONS:
		if size.x < screen.x and size.y < screen.y:
			sizes.append(size)
	sizes.append(screen)
	return sizes


func _apply(group: String, key: String) -> void:
	match group:
		"sound":
			_apply_volume(BUSES[key], _values[group][key])
		"display":
			if key == "quality":
				_apply_quality(_values[group][key])
			elif key == "brightness":
				for world: Node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
					_apply_brightness(world as WorldEnvironment)
			else:
				_apply_display()
		"controls":
			if key == "mouse_sensitivity":
				mouse_scale = _values[group][key] / 50.0
			else:
				_apply_keys()


## A second key only counts while the action has its normal key and nothing else took it.
func _apply_keys() -> void:
	var taken: Array = ACTIONS.map(func(action: String) -> int: return _values["controls"][action])
	for action: String in ACTIONS:
		var code: int = _values["controls"][action]
		var codes: Array = [code]
		if code == _normal_keys[action][0]:
			codes.append_array(_normal_keys[action].slice(1).filter(func(extra: int) -> bool: return extra not in taken))
		InputMap.action_erase_events(action)
		for each: int in codes:
			InputMap.action_add_event(action, _event_for(each))


func _event_for(code: int) -> InputEvent:
	if code < 0:
		var button := InputEventMouseButton.new()
		button.button_index = -code as MouseButton
		return button
	var key := InputEventKey.new()
	key.physical_keycode = code as Key
	return key


func _code_name(code: int) -> String:
	match code:
		-MOUSE_BUTTON_LEFT:
			return "Left mouse"
		-MOUSE_BUTTON_RIGHT:
			return "Right mouse"
		-MOUSE_BUTTON_MIDDLE:
			return "Middle mouse"
	if code < 0:
		# The side buttons come after the four wheel directions.
		return "Mouse %d" % (-code - 4)
	# Test runs without a display cannot ask which keyboard this is.
	if DisplayServer.get_name() == "headless":
		return OS.get_keycode_string(code as Key)
	# What is printed on that key on this keyboard.
	return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(code as Key))


## A bus that does not exist (yet) is skipped.
func _apply_volume(bus: StringName, percent: float) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, percent <= 0.0)
	if percent > 0.0:
		AudioServer.set_bus_volume_db(index, float(_mix_db.get(bus, 0.0)) + linear_to_db(percent / 100.0))


## In a window the resolution is the window's size. Fullscreen always fills the
## screen, so there it is how finely the 3D game is drawn; the words stay sharp.
func _apply_display() -> void:
	var window: Window = get_window()
	var fullscreen: bool = _values["display"]["fullscreen"]
	var resolution: Vector2i = _values["display"]["resolution"]
	window.scaling_3d_scale = clampf(float(resolution.y) / screen_size().y, 0.25, 1.0) if fullscreen else 1.0
	# The game shown inside the Godot editor cannot change its own window.
	if Engine.is_embedded_in_editor():
		return
	if fullscreen:
		window.mode = Window.MODE_FULLSCREEN
		return
	if window.mode != Window.MODE_WINDOWED:
		window.mode = Window.MODE_WINDOWED
	var size: Vector2i = resolution.min(screen_size())
	if window.size != size:
		window.size = size
		window.move_to_center()


## High is the look as set in the project settings. The lower levels only change how
## finely things are drawn, never the light itself: buildings stay just as dark.
## The rain thins itself out (scripts/effects/rain_quality.gd).
func _apply_quality(quality: Quality) -> void:
	var window: Window = get_window()
	var shadow_size: int = ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size")
	var soft_moon: int = ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality")
	var soft_lamps: int = ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/soft_shadow_filter_quality")
	var smoothing: int = ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d")
	var mist_size: int = ProjectSettings.get_setting("rendering/environment/volumetric_fog/volume_size")
	var mist_depth: int = ProjectSettings.get_setting("rendering/environment/volumetric_fog/volume_depth")
	var screen_smoothing: Viewport.ScreenSpaceAA = Viewport.SCREEN_SPACE_AA_DISABLED
	match quality:
		Quality.MEDIUM:
			shadow_size = 4096
			smoothing = Viewport.MSAA_2X
			soft_moon = RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW
		Quality.LOW:
			shadow_size = 2048
			smoothing = Viewport.MSAA_DISABLED
			screen_smoothing = Viewport.SCREEN_SPACE_AA_FXAA
			soft_moon = RenderingServer.SHADOW_QUALITY_HARD
			soft_lamps = RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW
			mist_size = 48
			mist_depth = 48
	RenderingServer.directional_shadow_atlas_set_size(shadow_size, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(soft_moon)
	RenderingServer.positional_soft_shadow_filter_set_quality(soft_lamps)
	RenderingServer.environment_set_volumetric_fog_volume_size(mist_size, mist_depth)
	window.msaa_3d = smoothing as Viewport.MSAA
	window.screen_space_aa = screen_smoothing


## Every level has its own light and sky, so each gets the player's brightness as it loads.
func _on_node_added(node: Node) -> void:
	if node is WorldEnvironment:
		_apply_brightness(node as WorldEnvironment)


## Multiplies the finished picture, so what is truly black stays black.
func _apply_brightness(world: WorldEnvironment) -> void:
	if world.environment == null:
		return
	var scale: float = pow(BRIGHTEST, (float(_values["display"]["brightness"]) - 50.0) / 50.0)
	world.environment.adjustment_enabled = not is_equal_approx(scale, 1.0)
	world.environment.adjustment_brightness = scale


func _load() -> void:
	var file := ConfigFile.new()
	if file.load(FILE) != OK:
		return
	for group: String in _defaults:
		for key: String in _defaults[group]:
			var value: Variant = file.get_value(group, key, _defaults[group][key])
			# A damaged or hand-edited file must not break the game.
			if typeof(value) == typeof(_defaults[group][key]):
				_values[group][key] = value
	_values["display"]["quality"] = clampi(_values["display"]["quality"], Quality.LOW, Quality.HIGH)
	_values["display"]["brightness"] = clampf(_values["display"]["brightness"], 0.0, 100.0)
	for action: String in ACTIONS:
		if _values["controls"][action] == 0:
			_values["controls"][action] = _defaults["controls"][action]


func _save() -> void:
	if not _unsaved:
		return
	var file := ConfigFile.new()
	for group: String in _values:
		for key: String in _values[group]:
			file.set_value(group, key, _values[group][key])
	var error: Error = file.save(FILE)
	if error != OK:
		push_warning("Settings could not be saved: %s" % error_string(error))
		return
	_unsaved = false
