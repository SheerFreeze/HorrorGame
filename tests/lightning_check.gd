extends Node
## Checks the look of lightning (scenes/effects/lightning.tscn) by itself, with a
## stand-in for the sound session's thunder node.
## Run: godot --headless --fixed-fps 60 --path . res://tests/lightning_check.tscn
## With a window and -- --out=<folder> it saves pictures instead: from the yard and from
## inside the great room, near and far, and prints what a flash costs.
## It stops by itself after 55 seconds.

const LIGHTNING: String = "res://scenes/effects/lightning.tscn"

var _failed: int = 0
var _log: Array[String] = []


## What the sound session's node gives: the group and the signal.
class FakeThunder:
	extends Node
	signal lightning_struck(place: Vector3, metres: float, seconds_until_thunder: float, hits_ground: bool)

	func _init() -> void:
		add_to_group(&"thunder")


func _ready() -> void:
	get_tree().create_timer(55.0).timeout.connect(get_tree().quit.bind(1))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_take_pictures.call_deferred(argument.trim_prefix("--out="))
			return
	_run.call_deferred()


func _say(passed: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if passed else "FAIL", what])
	_failed += int(not passed)


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


## Seconds until the light is at its brightest, and how bright that is.
func _watch(light: DirectionalLight3D, lightning: Lightning) -> Vector2:
	var best: float = light.light_energy
	var when: float = 0.0
	var frame: int = 0
	while lightning.is_flashing() and frame < 300:
		await get_tree().process_frame
		frame += 1
		if light.light_energy > best:
			best = light.light_energy
			when = frame / 60.0
	return Vector2(when, best)


func _run() -> void:
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.6, 0)
	add_child(camera)
	camera.make_current()
	# Two windows as the house has them: one 3 m from the player, one too far away.
	var glasses: Array[Node3D] = []
	for at: Vector3 in [Vector3(3, 1.5, 0), Vector3(80, 1.5, 0)]:
		var window := StaticBody3D.new()
		window.name = "Window_Test"
		window.position = at
		window.rotation.y = PI / 2.0
		var glass := MeshInstance3D.new()
		glass.name = "Glass"
		window.add_child(glass)
		add_child(window, true)
		glasses.append(glass)
	var lightning: Lightning = (load(LIGHTNING) as PackedScene).instantiate()
	add_child(lightning)
	lightning.flashed.connect(func(_place: Vector3, _metres: float) -> void: _log.append("flashed"))
	lightning.flash_ended.connect(func() -> void: _log.append("ended"))
	var light: DirectionalLight3D = lightning.get_node("Flash")
	var bolt: MeshInstance3D = lightning.get_node("Bolt")
	var glow: MeshInstance3D = lightning.get_node("SkyGlow")
	await _frames(2)
	_say(not light.visible and not bolt.visible and not glow.visible and not lightning.is_processing(), "nothing shows and no work is done before a strike")
	_say(light.shadow_enabled and light.sky_mode == DirectionalLight3D.SKY_MODE_LIGHT_ONLY, "the light casts shadows and is not taken for the moon")
	# The thunder node comes later than the lightning: it is still found.
	var thunder := FakeThunder.new()
	add_child(thunder)
	await get_tree().create_timer(2.3).timeout
	# Without flickers after it, so the first flash can be timed.
	lightning.most_flickers = 0
	thunder.lightning_struck.emit(Vector3(-120, 0, 0), 120.0, 0.35, true)
	_say(light.visible and light.light_energy > 0.0 and _log == ["flashed"], "a near strike flashes on the same frame (%.2f)" % light.light_energy)
	_say(bolt.visible and bolt.global_position.is_equal_approx(Vector3(-120, 0, 0)), "its bolt stands where it hits the ground")
	_say(glow.visible and glow.global_position.is_equal_approx(Vector3(-120, lightning.cloud_height, 0)), "the clouds glow over that place")
	var way: Vector3 = -light.global_basis.z
	_say(way.x > 0.05 and way.y < -0.9, "the light comes steeply down, from the strike's side (%.2f, %.2f, %.2f)" % [way.x, way.y, way.z])
	var first: OmniLight3D = lightning.get_node("WindowLights/Window1")
	var second: OmniLight3D = lightning.get_node("WindowLights/Window2")
	_say(first.visible and first.light_energy > 0.0 and first.shadow_enabled and first.global_position.is_equal_approx(Vector3(2.7, 1.5, 0)),
			"the nearest window lights the room from just inside the glass %s" % [first.global_position])
	_say(not second.visible, "a window 80 m away gets no light")
	_say((load("res://resources/effects/lightning_glow.gdshader") as Shader).code.contains("CAMERA_POSITION_WORLD - origin"), "the glow in the clouds faces the player's place, so it cannot cut through a room")
	var near: Vector2 = await _watch(light, lightning)
	_say(not first.visible and first.light_energy == 0.0, "the window light goes out with the flash")
	_say(not light.visible and not bolt.visible and not glow.visible and _log == ["flashed", "ended"] and not lightning.is_processing(), "it ends by itself and leaves nothing on")
	_log.clear()
	thunder.lightning_struck.emit(Vector3(0, 0, 1600), 1600.0, 4.66, false)
	_say(not bolt.visible, "a far strike has no bolt")
	var far: Vector2 = await _watch(light, lightning)
	_say(near.x == 0.0 and far.x > 0.05, "near is there at once, far comes up slowly (%.2f s, %.2f s)" % [near.x, far.x])
	_say(near.y > far.y * 2.0 and far.y > 0.0, "near is much brighter than far (%.2f, %.2f)" % [near.y, far.y])
	lightning.most_flickers = 3
	# Two on top of each other: the second takes over, and it still ends.
	lightning.flash(Vector3(50, 0, 50), 70.0, true)
	await _frames(3)
	lightning.flash(Vector3(0, 0, -900), 900.0, false)
	_say(not bolt.visible and lightning.is_flashing(), "a second strike takes over from the first")
	await _watch(light, lightning)
	_say(not light.visible, "and it ends too")
	lightning.shows_bolt = false
	lightning.flash(Vector3(30, 0, 0), 30.0, true)
	_say(not bolt.visible and light.visible, "Shows Bolt off: the flash without the bolt")
	await _watch(light, lightning)
	lightning.listens_to_thunder = false
	thunder.lightning_struck.emit(Vector3(-120, 0, 0), 120.0, 0.35, true)
	_say(not lightning.is_flashing(), "Listens To Thunder off: it leaves the thunder alone")
	await _check_real_thunder()
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(int(_failed > 0))


## With the sound session's own thunder, in the main scene.
func _check_real_thunder() -> void:
	for child: Node in get_children():
		child.queue_free()
	await _frames(2)
	var level: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for gone: String in ["Entity", "Route"]:
		if level.has_node(gone):
			var node: Node = level.get_node(gone)
			level.remove_child(node)
			node.free()
	var lightning: Lightning = (load(LIGHTNING) as PackedScene).instantiate()
	level.add_child(lightning)
	get_tree().root.add_child(level)
	await _frames(5)
	var thunder: Node = get_tree().get_first_node_in_group(&"thunder")
	_say(thunder != null and thunder.has_signal(&"lightning_struck") and thunder.has_method(&"strike"), "the main scene has the real thunder")
	if thunder == null:
		return
	var struck: Array = []
	thunder.connect(&"lightning_struck", func(place: Vector3, metres: float, _wait: float, hits: bool) -> void: struck.assign([place, metres, hits]))
	thunder.call(&"strike", 120.0)
	_say(struck.size() == 3 and lightning.is_flashing(), "its strike(120) makes the lightning flash on the same frame")
	if struck.size() == 3:
		var bolt: MeshInstance3D = lightning.get_node("Bolt")
		_say(bolt.visible == (struck[2] as bool) and (not bolt.visible or bolt.global_position.is_equal_approx(struck[0])), "the bolt stands where the thunder says (%s, bolt %s)" % [struck[0], struck[2]])
	var lit: int = 0
	for light: Node in lightning.get_node("WindowLights").get_children():
		lit += int((light as OmniLight3D).visible)
	_say(lightning._windows.size() >= 30 and lit == 4, "it found the house's windows (%d) and lit the 4 nearest the player" % lightning._windows.size())
	await _watch(lightning.get_node("Flash"), lightning)
	# Where the storm is not heard at all (far under the earth), it is not seen either.
	var player: PlayerController = level.get_node("Player")
	var silent: Array[String] = []
	var flashed_in: Array[String] = []
	for zone: Node in level.find_children("*", "RainZone", true, false):
		if (zone as RainZone).energies() != Vector3.ZERO:
			continue
		var shape: CollisionShape3D = zone.find_child("*", true, false) as CollisionShape3D
		if shape == null:
			continue
		silent.append(String(zone.name))
		player.velocity = Vector3.ZERO
		player.global_position = shape.global_position - Vector3(0, 1.0, 0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var sound: RainSound = thunder.get_parent() as RainSound
		if sound.current_zone() != zone:
			silent[-1] += " (not reached)"
			continue
		thunder.call(&"strike", 120.0)
		if lightning.is_flashing():
			flashed_in.append(String(zone.name))
		await _watch(lightning.get_node("Flash"), lightning)
		if zone.name == &"Realm":
			lightning.flash(player.global_position + Vector3(50, 0, 0), 50.0, true)
			_say(lightning.is_flashing(), "flash() by hand still works there")
			await _watch(lightning.get_node("Flash"), lightning)
	_say(not silent.is_empty() and flashed_in.is_empty(), "no lightning where the rain is silent %s, flashed in %s" % [silent, flashed_in])
	# Back where the rain is heard, it shows again.
	player.global_position = Vector3(-28, 0.05, 16)
	await get_tree().physics_frame
	await get_tree().physics_frame
	thunder.call(&"strike", 120.0)
	_say(lightning.is_flashing() and not lightning.is_storm_shut_out(), "out in the yard it flashes again")
	level.queue_free()
	await _frames(2)


func _take_pictures(out: String) -> void:
	var level: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for gone: String in ["Entity", "Route"]:
		if level.has_node(gone):
			var node: Node = level.get_node(gone)
			level.remove_child(node)
			node.free()
	get_tree().root.add_child(level)
	var player: PlayerController = level.get_node("Player")
	var lightning: Lightning = (load(LIGHTNING) as PackedScene).instantiate()
	level.add_child(lightning)
	lightning.most_flickers = 0
	# West of the house, and in the great room by its west window.
	var yard := Vector3(-28, 0.05, 16)
	var room := Vector3(6, 0.05, 20)
	# Where the player stands, the point they look at, the strike, its distance, a bolt or not.
	var shots: Array = [
		["1_yard_before", yard, Vector3(-100, 25, 16), Vector3.ZERO, -1.0, false],
		["2_yard_bolt_90m", yard, Vector3(-100, 25, 16), Vector3(-118, 0, 30), 90.0, true],
		["3_yard_bolt_250m", yard, Vector3(-100, 25, 16), Vector3(-270, 0, -30), 250.0, true],
		["4_yard_far_1200m", yard, Vector3(-100, 25, 16), Vector3(-1200, 0, 200), 1200.0, false],
		["5_yard_house_lit", yard, Vector3(10, 4, 16), Vector3(-140, 0, 40), 115.0, true],
		["6_room_before", room, Vector3(0, 1.8, 17.5), Vector3.ZERO, -1.0, false],
		["7_room_near", room, Vector3(0, 1.8, 17.5), Vector3(-110, 0, 22), 116.0, true],
		["8_room_far", room, Vector3(0, 1.8, 17.5), Vector3(-1200, 0, 200), 1200.0, false],
		["9_room_floor_near", room + Vector3(4, 0, 2), Vector3(3, 0, 18), Vector3(-110, 0, 22), 120.0, true],
		["10_room_across_before", Vector3(12, 0.05, 27), Vector3(4, 1.2, 20), Vector3.ZERO, -1.0, false],
		["11_room_across_near", Vector3(12, 0.05, 27), Vector3(4, 1.2, 20), Vector3(-110, 0, 22), 120.0, true],
		["12_room_across_far", Vector3(12, 0.05, 27), Vector3(4, 1.2, 20), Vector3(-1200, 0, 200), 1200.0, false],
	]
	for shot: Array in shots:
		var stand: Vector3 = shot[1]
		var began: int = Time.get_ticks_msec()
		while Time.get_ticks_msec() - began < 1500:
			_aim(player, stand, shot[2] as Vector3)
			await get_tree().process_frame
		var before: float = Performance.get_monitor(Performance.TIME_PROCESS)
		if (shot[4] as float) >= 0.0:
			lightning.flash(shot[3], shot[4], shot[5])
			# The picture is taken on the second frame of the flash, near its brightest.
			await get_tree().process_frame
			_aim(player, stand, shot[2] as Vector3)
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/l_%s.png" % [out, shot[0]])
		print("saved %s  level %.2f  frame before %.1f ms, at the flash %.1f ms" % [shot[0], lightning.get_level(), before * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	# What a flash costs: the longest frame without one, and during one.
	lightning.most_flickers = 3
	var longest: Array[float] = [0.0, 0.0]
	for with_flash: int in 2:
		if with_flash == 1:
			lightning.flash(Vector3(-110, 0, 22), 116.0, true)
		var last: int = Time.get_ticks_usec()
		for _frame: int in 40:
			await get_tree().process_frame
			var now: int = Time.get_ticks_usec()
			longest[with_flash] = maxf(longest[with_flash], (now - last) / 1000.0)
			last = now
	print("longest frame without a flash %.1f ms, during one %.1f ms" % longest)
	get_tree().quit()


func _point(text: String) -> Vector3:
	var parts: PackedStringArray = text.split(",")
	return Vector3(float(parts[0]), float(parts[1]), float(parts[2]))


func _aim(player: PlayerController, stand: Vector3, point: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = stand
	var head: Node3D = player.get_node("Head")
	var gap: Vector3 = point - head.global_position
	player.rotation.y = atan2(-gap.x, -gap.z)
	head.rotation.x = atan2(gap.y, Vector2(gap.x, gap.z).length())
