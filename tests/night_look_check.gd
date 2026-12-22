extends Node
## Checks the evening setting of the night look: it turns toward dusk and comes back to exactly the night.
## Run headless: godot --headless --path . res://tests/night_look_check.tscn

var _failed: int = 0


func _ready() -> void:
	get_tree().create_timer(30.0).timeout.connect(func() -> void: get_tree().quit(1))
	var scene: PackedScene = load("res://scenes/levels/property/night.tscn")
	var night: NightLook = scene.instantiate()
	add_child(night)
	var environment: Environment = (night.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sky: ShaderMaterial = environment.sky.sky_material
	var moon: DirectionalLight3D = night.get_node("Moon")
	var probe: ReflectionProbe = night.get_node("IndoorDark/House")
	var before: Array = _state(environment, sky, moon, probe)
	_check("it can be found by its group", get_tree().get_first_node_in_group(&"night_look") == night)
	_check("at 0 nothing differs from the scene", night.evening == 0.0 and probe.ambient_color_energy == 0.0)
	night.set_evening(1.0)
	_check("at 1 it is dusk: more light outdoors, some indoors, a paler sky", is_equal_approx(environment.ambient_light_energy, night.evening_ambient) and is_equal_approx(moon.light_energy, night.evening_sun) and is_equal_approx(probe.ambient_color_energy, night.evening_indoors) and str(sky.get_shader_parameter(&"horizon_color")) != before[6], "%s %s %s %s" % [environment.ambient_light_energy, moon.light_energy, probe.ambient_color_energy, sky.get_shader_parameter(&"horizon_color")])
	night.set_evening(0.5)
	_check("halfway is in between", environment.ambient_light_energy > before[0] and environment.ambient_light_energy < night.evening_ambient)
	night.set_evening(0.0)
	_check("back at 0 it is exactly the night again", _state(environment, sky, moon, probe) == before, "%s / %s" % [_state(environment, sky, moon, probe), before])
	night.set_evening(1.0)
	night.fade_to(0.0, 0.5)
	await get_tree().create_timer(0.25).timeout
	_check("fade_to lets the night fall over time", night.evening > 0.05 and night.evening < 0.95)
	await get_tree().create_timer(0.5).timeout
	_check("and it ends as the night", night.evening == 0.0 and _state(environment, sky, moon, probe) == before)
	night.set_evening(1.0)
	night.free()
	var again: NightLook = scene.instantiate()
	add_child(again)
	var environment_again: Environment = (again.get_node("WorldEnvironment") as WorldEnvironment).environment
	_check("a level started again in the evening still has the night as its night", _state(environment_again, environment_again.sky.sky_material, again.get_node("Moon"), again.get_node("IndoorDark/House")) == before)
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _state(environment: Environment, sky: ShaderMaterial, moon: DirectionalLight3D, probe: ReflectionProbe) -> Array:
	return [environment.ambient_light_energy, environment.fog_light_color, moon.light_energy, moon.light_color, probe.ambient_color_energy,
		str(sky.get_shader_parameter(&"zenith_color")), str(sky.get_shader_parameter(&"horizon_color")), str(sky.get_shader_parameter(&"cloud_color")), str(sky.get_shader_parameter(&"cloud_dark_color"))]


func _check(what: String, is_good: bool, note: String = "") -> void:
	if not is_good:
		_failed += 1
	print("%s  %s%s" % ["ok  " if is_good else "FAIL", what, "" if is_good or note == "" else "  [%s]" % note])
