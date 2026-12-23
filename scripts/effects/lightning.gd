class_name Lightning
extends Node3D
## The look of lightning: a flash of light from the side of the strike, a glow in the
## clouds over it and, when it hits the ground near enough, a bolt down to that place.
## Put it in the level once, anywhere. It listens by itself to the node in the group
## "thunder" (the sound session's, signal lightning_struck), which decides when and
## where; without one it does nothing until flash() is called. Where the rain is silent
## altogether (far under the earth) the thunder's strikes are not shown.
## The nearer the strike, the brighter and more sudden: near is one hard flash, far is
## fainter, slower and flickers. Outdoors the light comes down from the strike's side.
## Indoors the rooms light up softly from their windows: the lights under WindowLights
## go to the windows nearest the player for the flash (a window is a node whose name
## starts with Window and that has a Glass, as in the house, or anything in the group
## "lightning_windows").

## Sent on the frame a flash begins, and when its last flicker has died away.
signal flashed(place: Vector3, metres: float)
signal flash_ended

## Listens to the node in the group "thunder". Off: only flash() makes lightning.
@export var listens_to_thunder: bool = true
## No lightning where the player cannot hear the storm at all: the stairs under the cellar
## and the realm, where the rain is silent. flash() by hand still works there.
@export var hidden_where_rain_is_silent: bool = true
@export_group("Flash")
## How bright the light of the nearest strike is. The moon is 0.2.
@export_range(0.0, 16.0, 0.05) var flash_energy: float = 3.0
## How bright the farthest strike is, as a part of the nearest.
@export_range(0.0, 1.0, 0.01) var far_strength: float = 0.3
## Strikes this far away or more are the faintest and slowest.
@export var far_metres: float = 1700.0
## How high above the ground the light seems to come from, in degrees, at the least.
## It is kept steep, so it does not throw a hard patch of light through a window:
## the rooms are lit by the window lights instead.
@export_range(5.0, 89.0, 1.0) var lowest_angle: float = 72.0
## And at the most.
@export_range(5.0, 89.0, 1.0) var highest_angle: float = 85.0
## Seconds a far flash takes to come up. A near one is there at once.
@export_range(0.0, 1.0, 0.01) var far_rise_seconds: float = 0.12
## How many flickers follow the first flash, at the most.
@export_range(0, 6) var most_flickers: int = 3
@export_group("Rooms")
## How bright a room lights up from its window at the nearest strike.
@export_range(0.0, 20.0, 0.05) var window_light: float = 1.2
## How far the light of one window reaches into the house, in metres.
@export var window_light_reach: float = 14.0
## Windows further than this from the player get no light.
@export var window_distance: float = 30.0
@export_group("Sky")
## How bright the glow in the clouds is. It fades less with distance than the light does,
## so a far strike is mostly this.
@export_range(0.0, 8.0, 0.05) var sky_glow: float = 1.6
## Metres above the ground where the clouds light up, and how wide the glow is.
@export var cloud_height: float = 450.0
@export var glow_width: float = 1600.0
@export_group("Bolt")
## Shows a bolt when the strike hits the ground. Off: flashes only.
@export var shows_bolt: bool = true
## How bright the bolt is.
@export_range(0.0, 40.0, 0.1) var bolt_brightness: float = 9.0
## Metres wide the bolt's sheet is: how far it may wander.
@export var bolt_width: float = 180.0
## How bright the ground lights up around the place it hits, and how far.
@export_range(0.0, 60.0, 0.1) var ground_glow: float = 12.0
@export var ground_glow_reach: float = 70.0

var _pulses: Array[Vector4] = []
var _time: float = 0.0
var _length: float = 0.0
var _strength: float = 0.0
var _has_bolt: bool = false
var _thunder: Node
var _random := RandomNumberGenerator.new()

@onready var _light: DirectionalLight3D = $Flash
@onready var _glow: MeshInstance3D = $SkyGlow
@onready var _bolt: MeshInstance3D = $Bolt
@onready var _ground: OmniLight3D = $Bolt/GroundGlow
@onready var _search: Timer = $Search
@onready var _window_lights: Node3D = $WindowLights

var _windows: Array[Node3D] = []
var _windows_found: bool = false


func _ready() -> void:
	_random.randomize()
	_bolt.mesh = _bolt.mesh.duplicate()
	(_bolt.mesh as QuadMesh).material = (_bolt.mesh as QuadMesh).material.duplicate()
	_glow.mesh = _glow.mesh.duplicate()
	(_glow.mesh as QuadMesh).material = (_glow.mesh as QuadMesh).material.duplicate()
	_search.timeout.connect(_find_thunder)
	_find_thunder.call_deferred()
	_show(0.0)
	set_process(false)


func _process(delta: float) -> void:
	_time += delta
	if _time >= _length:
		_show(0.0)
		set_process(false)
		flash_ended.emit()
		return
	_show(_level_at(_time))


## Makes lightning now at a place in the level, so many metres from the player.
## With hits_ground it shows the bolt there.
func flash(place: Vector3, metres: float, hits_ground: bool = false) -> void:
	var closeness: float = clampf(1.0 - metres / maxf(far_metres, 1.0), 0.0, 1.0)
	_strength = lerpf(far_strength, 1.0, closeness * closeness)
	_has_bolt = hits_ground and shows_bolt
	# Each flicker: when it starts, seconds to come up, seconds to die away, how bright.
	_pulses.clear()
	# From about 350 m in, it is there on the first frame.
	var rise: float = lerpf(far_rise_seconds, 0.0, clampf(closeness / 0.8, 0.0, 1.0))
	_pulses.append(Vector4(0.0, rise, lerpf(0.22, 0.07, closeness), 1.0))
	var at: float = rise
	for _i: int in _random.randi_range(mini(1, most_flickers), most_flickers):
		at += _random.randf_range(0.05, 0.16)
		_pulses.append(Vector4(at, lerpf(0.07, 0.01, closeness), _random.randf_range(0.04, 0.11), _random.randf_range(0.3, 0.85)))
	var last: Vector4 = _pulses[-1]
	_length = last.x + last.y + last.z * 5.0
	_time = 0.0
	_place(place)
	_show(_level_at(0.0))
	set_process(true)
	flashed.emit(place, metres)


## True while a flash or its flickers show.
func is_flashing() -> bool:
	return is_processing()


## How bright it is at this moment: 0 nothing, about 1 the full flash of this strike.
func get_level() -> float:
	return _level_at(_time) if is_processing() else 0.0


func _level_at(time: float) -> float:
	var level: float = 0.0
	for pulse: Vector4 in _pulses:
		var since: float = time - pulse.x
		if since < 0.0:
			continue
		if since < pulse.y:
			level += pulse.w * since / pulse.y
		else:
			level += pulse.w * exp(-(since - pulse.y) / pulse.z)
	return minf(level, 1.3)


## Turns the light, the glow and the bolt to this strike.
func _place(place: Vector3) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var viewer: Vector3 = camera.global_position if camera != null else Vector3.ZERO
	var source: Vector3 = place + Vector3(0, cloud_height, 0)
	var flat: Vector3 = Vector3(viewer.x - place.x, 0.0, viewer.z - place.z)
	if flat.length() < 1.0:
		flat = Vector3(0, 0, 1)
	# The light shines from over the strike toward the player, between Lowest Angle and Highest Angle.
	var angle: float = clampf(atan2(cloud_height, flat.length()), deg_to_rad(lowest_angle), deg_to_rad(maxf(highest_angle, lowest_angle)))
	var along: Vector3 = flat.normalized() * cos(angle) + Vector3.DOWN * sin(angle)
	_light.global_transform = Transform3D(Basis.looking_at(along, Vector3.UP), viewer)
	_glow.global_position = source
	(_glow.mesh as QuadMesh).size = Vector2(glow_width, glow_width)
	_bolt.global_position = Vector3(place.x, place.y, place.z)
	var sheet: QuadMesh = _bolt.mesh as QuadMesh
	sheet.size = Vector2(bolt_width, cloud_height)
	sheet.center_offset = Vector3(0, cloud_height * 0.5, 0)
	var look: ShaderMaterial = sheet.material as ShaderMaterial
	look.set_shader_parameter(&"shape", _random.randf_range(0.0, 100.0))
	look.set_shader_parameter(&"sheet_shape", bolt_width / maxf(cloud_height, 1.0))
	_ground.position = Vector3(0, 6.0, 0)
	_ground.omni_range = ground_glow_reach
	_place_window_lights(viewer)


## Puts the lights under WindowLights at the windows nearest the player, just on the
## player's side of the glass.
func _place_window_lights(viewer: Vector3) -> void:
	if not _windows_found:
		find_windows()
	var near: Array[Node3D] = []
	for window: Node3D in _windows:
		if is_instance_valid(window) and window.is_visible_in_tree() and window.global_position.distance_to(viewer) <= window_distance:
			near.append(window)
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(viewer) < b.global_position.distance_squared_to(viewer))
	var index: int = 0
	for child: Node in _window_lights.get_children():
		var light: OmniLight3D = child as OmniLight3D
		if light == null:
			continue
		light.set_meta(&"used", index < near.size())
		if index < near.size():
			var glass: Node3D = near[index]
			var face: Vector3 = glass.global_basis.z.normalized()
			var side: float = 1.0 if face.dot(viewer - glass.global_position) >= 0.0 else -1.0
			light.global_position = glass.global_position + face * side * 0.3
			light.omni_range = window_light_reach
		index += 1


## Looks for the windows again. Call it after windows were added or taken away.
func find_windows() -> void:
	_windows_found = true
	_windows.clear()
	for glass: Node in get_tree().root.find_children("Glass", "Node3D", true, false):
		if String(glass.get_parent().name).begins_with("Window"):
			_windows.append(glass as Node3D)
	for other: Node in get_tree().get_nodes_in_group(&"lightning_windows"):
		if other is Node3D and not _windows.has(other):
			_windows.append(other as Node3D)


func _show(level: float) -> void:
	var on: bool = level > 0.001
	_light.visible = on
	_light.light_energy = flash_energy * level * _strength
	_glow.visible = on
	((_glow.mesh as QuadMesh).material as ShaderMaterial).set_shader_parameter(&"strength", sky_glow * level * sqrt(_strength))
	_bolt.visible = on and _has_bolt
	((_bolt.mesh as QuadMesh).material as ShaderMaterial).set_shader_parameter(&"strength", bolt_brightness * level)
	_ground.light_energy = ground_glow * level
	for child: Node in _window_lights.get_children():
		var light: OmniLight3D = child as OmniLight3D
		if light != null:
			light.visible = on and bool(light.get_meta(&"used", false))
			light.light_energy = window_light * level * _strength


func _find_thunder() -> void:
	if _thunder != null and is_instance_valid(_thunder):
		return
	var found: Node = get_tree().get_first_node_in_group(&"thunder")
	if found == null or not found.has_signal(&"lightning_struck"):
		return
	_thunder = found
	found.connect(&"lightning_struck", _on_lightning_struck)
	_search.stop()


func _on_lightning_struck(place: Vector3, metres: float, _seconds_until_thunder: float, hits_ground: bool) -> void:
	if listens_to_thunder and not (hidden_where_rain_is_silent and is_storm_shut_out()):
		flash(place, metres, hits_ground)


## True where the player is so far under the earth that the rain is not heard at all
## (a rain zone with all three of its loudnesses silent). The thunder is silent there too.
func is_storm_shut_out() -> bool:
	if _thunder == null or not is_instance_valid(_thunder):
		return false
	var sound: Node = _thunder.get_parent()
	if sound == null or not sound.has_method(&"current_zone"):
		return false
	var zone: RainZone = sound.call(&"current_zone") as RainZone
	return zone != null and zone.energies() == Vector3.ZERO
