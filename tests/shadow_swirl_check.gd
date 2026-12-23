extends Node
## Checks the dark smoke around a monster (scenes/effects/shadow_swirl.tscn) by itself.
## Run: godot --headless --fixed-fps 60 --path . res://tests/shadow_swirl_check.tscn
## With a window and -- --out=<folder> it saves pictures instead: a stand-in body in the
## great room, in the flashlight and in the dark, and prints what the smoke costs.
## -- --at=x,y,z puts the body somewhere else. It stops by itself after 55 seconds.

const SWIRL: String = "res://scenes/effects/shadow_swirl.tscn"

var _failed: int = 0
var _log: Array[String] = []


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


func _make(parent: Node, gathered_at_start: bool) -> ShadowSwirl:
	var swirl: ShadowSwirl = (load(SWIRL) as PackedScene).instantiate()
	swirl.starts_gathered = gathered_at_start
	parent.add_child(swirl)
	swirl.gathered.connect(func() -> void: _log.append("gathered"))
	swirl.came_apart.connect(func() -> void: _log.append("came_apart"))
	return swirl


func _wait(what: String, seconds: float) -> float:
	for frame: int in int(seconds * 60.0):
		if _log.has(what):
			return frame / 60.0
		await get_tree().process_frame
	return INF


func _run() -> void:
	# Under a plain node that moves, as it would be under a monster.
	var body := Node3D.new()
	add_child(body)
	var swirl: ShadowSwirl = _make(body, true)
	var smoke: GPUParticles3D = swirl.get_node("Smoke")
	_say(swirl.is_gathered() and swirl.get_shown() == 1.0 and smoke.visible, "there at the start")
	_say(smoke.local_coords and smoke.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "follows its parent and casts no shadow")
	var puff: ShaderMaterial = (smoke.draw_pass_1 as QuadMesh).material
	var code: String = puff.shader.code
	_say(not code.contains("EMISSION") and not code.contains("unshaded"), "gives off no light of its own")
	var lit: Vector3 = puff.get_shader_parameter(&"smoke_color")
	_say(maxf(lit.x, maxf(lit.y, lit.z)) < 0.05, "very dark even in the light (%.3f)" % maxf(lit.x, maxf(lit.y, lit.z)))
	swirl.come_apart(0.5)
	_say(not swirl.is_gathered(), "come_apart: on its way out at once")
	var took: float = await _wait("came_apart", 2.0)
	_say(absf(took - 0.5) < 0.1 and not smoke.visible and swirl.get_shown() == 0.0, "come_apart(0.5): gone after %.2f s, nothing drawn" % took)
	_say(not swirl.is_processing(), "does no work while it is gone")
	_log.clear()
	swirl.gather(0.4)
	await get_tree().process_frame
	_say(smoke.visible, "gather: drawn again from the first frame")
	took = await _wait("gathered", 2.0)
	_say(absf(took - 0.4) < 0.1 and swirl.get_shown() == 1.0, "gather(0.4): there after %.2f s" % took)
	_say(float(puff.get_shader_parameter(&"strength")) == swirl.strength, "as thick as Strength says when gathered")
	# Turned round half way.
	_log.clear()
	swirl.come_apart(1.0)
	for _i: int in 30:
		await get_tree().process_frame
	swirl.gather(1.0)
	took = await _wait("gathered", 2.0)
	_say(not _log.has("came_apart") and took < 0.7, "called back half way: back after %.2f s, never gone" % took)
	swirl.come_apart(0.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_say(not smoke.visible, "come_apart(0): gone at once")
	swirl.change_seconds = 0.3
	_log.clear()
	swirl.gather()
	took = await _wait("gathered", 2.0)
	_say(absf(took - 0.3) < 0.1, "without a time it takes Change Seconds (%.2f s)" % took)
	# Settings reach the shaders while it runs.
	swirl.radius = 1.5
	swirl.swirl_speed = -0.5
	var motion: ShaderMaterial = smoke.process_material
	_say(float(motion.get_shader_parameter(&"radius")) == 1.5 and float(motion.get_shader_parameter(&"swirl_speed")) == -0.5, "settings changed while running are used")
	# A taller body gets more puffs, a short one never fewer.
	_say(swirl.get_puffs_now() == 40 and is_equal_approx(smoke.amount_ratio, 40.0 / smoke.amount), "40 puffs at 1.6 m")
	swirl.height = 3.2
	_say(swirl.get_puffs_now() == 80 and is_equal_approx(smoke.amount_ratio, 80.0 / smoke.amount), "twice as tall, twice the puffs (%d)" % swirl.get_puffs_now())
	swirl.height = 0.8
	_say(swirl.get_puffs_now() == 40, "a low body keeps its 40")
	swirl.height = 20.0
	_say(swirl.get_puffs_now() == swirl.most_puffs and smoke.amount_ratio == 1.0, "never more than Most Puffs (%d)" % swirl.get_puffs_now())
	swirl.height = 1.6
	var edge: String = "smoothstep(0.34, 0.49, length(centred))"
	_say(code.contains(edge), "a puff ends before the sides of its square")
	# A second one keeps its own settings and can start out gone.
	var other: ShadowSwirl = _make(self, false)
	var other_smoke: GPUParticles3D = other.get_node("Smoke")
	_say(not other_smoke.visible and not other.is_gathered(), "Starts Gathered off: nothing at first")
	_say(float((other_smoke.process_material as ShaderMaterial).get_shader_parameter(&"radius")) == 0.7, "two swirls do not share settings")
	body.position = Vector3(5, 0, 5)
	await get_tree().process_frame
	_say(swirl.global_position == Vector3(5, 0, 5), "moves with its parent")
	body.queue_free()
	await get_tree().process_frame
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(int(_failed > 0))


func _take_pictures(out: String) -> void:
	var level: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var entity: Node = level.get_node_or_null("Entity")
	if entity != null:
		level.remove_child(entity)
		entity.free()
	# Without the story, which would start with the player asleep in bed.
	if level.has_node("Route"):
		var route: Node = level.get_node("Route")
		level.remove_child(route)
		route.free()
	get_tree().root.add_child(level)
	var player: PlayerController = level.get_node("Player")
	var place := Vector3(8, 0, 24)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--at="):
			var parts: PackedStringArray = argument.trim_prefix("--at=").split(",")
			place = Vector3(float(parts[0]), float(parts[1]), float(parts[2]))
	# A stand-in body: a dark figure the height of a person.
	var body := Node3D.new()
	body.position = place
	level.add_child(body)
	var shape := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.25
	capsule.height = 1.8
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.07, 0.06, 0.06)
	skin.roughness = 1.0
	capsule.material = skin
	shape.mesh = capsule
	shape.position.y = 0.9
	body.add_child(shape)
	var swirl: ShadowSwirl = _make(body, true)
	var aim: Vector3 = place + Vector3(0, 1.0, 0)
	# A moment for the level to settle.
	player.global_position = place + Vector3(0, 0.05, 4)
	player.flashlight._set_on(true)
	var start: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 3000:
		_aim(player, aim)
		await get_tree().process_frame
	var calls_with: float = 0.0
	for shot: Array in [["1_light_4m", true, Vector3(0, 0, 4)], ["2_light_2m", true, Vector3(0.3, 0, 2)], ["3_dark_4m", false, Vector3(0, 0, 4)],
			["4_coming_apart", true, Vector3(0, 0, 4)], ["5_no_smoke", true, Vector3(0, 0, 4)], ["6_gathering", true, Vector3(0, 0, 4)],
			["7_light_7m", true, Vector3(0, 0, 7)]]:
		player.velocity = Vector3.ZERO
		player.global_position = place + (shot[2] as Vector3) + Vector3(0, 0.05, 0)
		player.flashlight._set_on(shot[1] as bool)
		if shot[0] == "4_coming_apart":
			swirl.come_apart(1.6)
		elif shot[0] == "5_no_smoke":
			swirl.come_apart(0.0)
		elif shot[0] == "6_gathering":
			swirl.gather(1.6)
		elif shot[0] == "7_light_7m":
			swirl.gather(0.0)
		var began: int = Time.get_ticks_msec()
		var wait: float = 0.8 if shot[0] in ["4_coming_apart", "6_gathering"] else 1.5
		while Time.get_ticks_msec() - began < wait * 1000.0:
			_aim(player, aim)
			await get_tree().process_frame
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/s_%s.png" % [out, shot[0]])
		var calls: float = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		if shot[0] == "1_light_4m":
			calls_with = calls
		elif shot[0] == "5_no_smoke":
			print("draw calls with smoke %d, without %d" % [calls_with, calls])
		print("saved %s  fps %d  shown %.2f" % [shot[0], Performance.get_monitor(Performance.TIME_FPS), swirl.get_shown()])
	get_tree().quit()


func _aim(player: PlayerController, point: Vector3) -> void:
	var head: Node3D = player.get_node("Head")
	var gap: Vector3 = point - head.global_position
	player.rotation.y = atan2(-gap.x, -gap.z)
	head.rotation.x = atan2(gap.y, Vector2(gap.x, gap.z).length())
