class_name NightLook
extends Node3D
## On the root of scenes/levels/property/night.tscn. The night there is the look as it is set in the scene;
## this only lets a story moment turn it toward evening and back: 0 is that night, 1 is dusk under the same
## clouds and rain. Find it with get_tree().get_first_node_in_group("night_look").

## How far toward evening: 0 is the night as it is set, 1 is dusk. Change it while the game runs, or call fade_to().
@export_range(0.0, 1.0, 0.01) var evening: float = 0.0: set = set_evening

@export_group("Evening sky")
@export var evening_zenith: Color = Color(0.2, 0.22, 0.27)
@export var evening_horizon: Color = Color(0.5, 0.47, 0.46)
@export var evening_cloud: Color = Color(0.46, 0.47, 0.51)
@export var evening_cloud_dark: Color = Color(0.2, 0.21, 0.25)

@export_group("Evening light")
## The light from the sky on everything outdoors.
@export_range(0.0, 4.0, 0.01) var evening_ambient: float = 1.0
## The light with a direction (the node Moon stands in for the last light of the day).
@export_range(0.0, 4.0, 0.01) var evening_sun: float = 0.7
@export var evening_sun_color: Color = Color(0.86, 0.84, 0.86)
@export var evening_fog: Color = Color(0.3, 0.31, 0.35)
## Light inside the buildings, which is none at all at night.
@export_range(0.0, 2.0, 0.01) var evening_indoors: float = 0.3

var _night: Dictionary[StringName, Variant] = {}
var _sky: ShaderMaterial
var _environment: Environment
var _fade: Tween

@onready var _moon: DirectionalLight3D = $Moon
@onready var _indoor_dark: Node3D = $IndoorDark


func _ready() -> void:
	add_to_group(&"night_look")
	_environment = ($WorldEnvironment as WorldEnvironment).environment
	_sky = _environment.sky.sky_material as ShaderMaterial
	for parameter: StringName in [&"zenith_color", &"horizon_color", &"cloud_color", &"cloud_dark_color"]:
		_night[parameter] = _sky.get_shader_parameter(parameter)
	_night[&"ambient"] = _environment.ambient_light_energy
	_night[&"fog"] = _environment.fog_light_color
	_night[&"sun"] = _moon.light_energy
	_night[&"sun_color"] = _moon.light_color
	for probe: ReflectionProbe in _probes():
		_night[StringName("indoors_" + probe.name)] = probe.ambient_color_energy
	_apply()


func _exit_tree() -> void:
	# The sky and the environment are kept between starts of the level: leave them as the night.
	if _environment != null:
		evening = 0.0
		_apply()


func set_evening(amount: float) -> void:
	evening = clampf(amount, 0.0, 1.0)
	if is_node_ready():
		_apply()


## Turns it toward `amount` over some seconds: fade_to(0.0, 20.0) lets the night fall.
func fade_to(amount: float, seconds: float) -> void:
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "evening", clampf(amount, 0.0, 1.0), maxf(seconds, 0.01))


func _apply() -> void:
	var t: float = evening
	_blend_sky(&"zenith_color", evening_zenith, t)
	_blend_sky(&"horizon_color", evening_horizon, t)
	_blend_sky(&"cloud_color", evening_cloud, t)
	_blend_sky(&"cloud_dark_color", evening_cloud_dark, t)
	_environment.ambient_light_energy = lerpf(_night[&"ambient"], evening_ambient, t)
	_environment.fog_light_color = (_night[&"fog"] as Color).lerp(evening_fog, t)
	_moon.light_energy = lerpf(_night[&"sun"], evening_sun, t)
	_moon.light_color = (_night[&"sun_color"] as Color).lerp(evening_sun_color, t)
	for probe: ReflectionProbe in _probes():
		probe.ambient_color_energy = lerpf(_night[StringName("indoors_" + probe.name)], evening_indoors, t)


func _blend_sky(parameter: StringName, to: Color, t: float) -> void:
	_sky.set_shader_parameter(parameter, _as_color(_night[parameter]).lerp(to, t))


func _as_color(value: Variant) -> Color:
	if value is Vector3:
		var v: Vector3 = value
		return Color(v.x, v.y, v.z)
	return value


func _probes() -> Array[ReflectionProbe]:
	var found: Array[ReflectionProbe] = []
	for child: Node in _indoor_dark.get_children():
		if child is ReflectionProbe:
			found.append(child)
	return found
