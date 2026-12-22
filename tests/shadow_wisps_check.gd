extends Node
## Checks the dark wisps left behind a monster (scenes/effects/shadow_wisps.tscn) by itself.
## Run: godot --headless --fixed-fps 60 --path . res://tests/shadow_wisps_check.tscn
## With a window and -- --out=<folder> it saves pictures instead: a stand-in body crossing
## the great room in the flashlight, with the wisps and the swirl on it.
## It stops by itself after 55 seconds.

const WISPS: String = "res://scenes/effects/shadow_wisps.tscn"
const SWIRL: String = "res://scenes/effects/shadow_swirl.tscn"

var _failed: int = 0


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


## Moves the body at a speed for some seconds, a frame at a time.
func _move(body: Node3D, speed: float, seconds: float) -> void:
	for _frame: int in int(seconds * 60.0):
		body.position.x += speed / 60.0
		await get_tree().process_frame


func _run() -> void:
	var body := Node3D.new()
	add_child(body)
	var wisps: ShadowWisps = (load(WISPS) as PackedScene).instantiate()
	body.add_child(wisps)
	var smoke: GPUParticles3D = wisps.get_node("Smoke")
	_say(not smoke.local_coords and smoke.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "wisps stay in the level and cast no shadow")
	var puff: ShaderMaterial = (smoke.draw_pass_1 as QuadMesh).material
	_say(not puff.shader.code.contains("EMISSION") and not puff.shader.code.contains("unshaded"), "gives off no light of its own")
	await _move(body, 0.0, 0.5)
	_say(wisps.get_amount() == 0.0 and smoke.amount_ratio == 0.0, "standing still leaves nothing")
	await _move(body, 0.2, 0.5)
	_say(wisps.get_amount() == 0.0, "creeping below Still Speed leaves nothing")
	await _move(body, 3.0, 0.5)
	_say(wisps.get_amount() > 0.99 and smoke.amount_ratio > 0.99, "at Full Speed the trail is at its thickest")
	await _move(body, 1.65, 0.6)
	_say(absf(wisps.get_amount() - 0.5) < 0.05, "half way between, half as thick (%.2f)" % wisps.get_amount())
	await _move(body, 0.0, 0.6)
	_say(wisps.get_amount() == 0.0, "stops leaving wisps when it stops")
	# A jump to another place is not a run.
	body.position = Vector3(40, 0, 40)
	await get_tree().process_frame
	await get_tree().process_frame
	_say(wisps.get_amount() == 0.0, "a jump to another place leaves no trail")
	wisps.stop_trailing()
	await _move(body, 3.0, 0.5)
	_say(wisps.get_amount() == 0.0 and not wisps.is_trailing(), "stop_trailing: nothing even at a run")
	wisps.start_trailing()
	await _move(body, 3.0, 0.5)
	_say(wisps.get_amount() > 0.99, "start_trailing: leaves wisps again")
	body.visible = false
	await _move(body, 3.0, 0.6)
	_say(wisps.get_amount() == 0.0, "a hidden body leaves nothing")
	body.visible = true
	# Settings reach the shaders while it runs, and a second one keeps its own.
	wisps.width = 1.0
	wisps.rise = 0.5
	var motion: ShaderMaterial = smoke.process_material
	_say(float(motion.get_shader_parameter(&"width")) == 1.0 and float(motion.get_shader_parameter(&"rise")) == 0.5, "settings changed while running are used")
	_say(float(puff.get_shader_parameter(&"strength")) == wisps.strength, "as thick as Strength says")
	var other: ShadowWisps = (load(WISPS) as PackedScene).instantiate()
	other.starts_trailing = false
	add_child(other)
	var other_motion: ShaderMaterial = (other.get_node("Smoke") as GPUParticles3D).process_material
	_say(float(other_motion.get_shader_parameter(&"width")) == 0.35 and not other.is_trailing(), "two trails do not share settings; Starts Trailing off works")
	# Together with the swirl under one body.
	var swirl: ShadowSwirl = (load(SWIRL) as PackedScene).instantiate()
	body.add_child(swirl)
	await _move(body, 3.0, 0.3)
	_say(swirl.is_gathered() and wisps.get_amount() > 0.99, "works beside the swirl under one body")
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
	# A stand-in body: a dark figure the height of a person, crossing in front of the far wall.
	var body := Node3D.new()
	body.position = Vector3(2.5, 0, 22.3)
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
	var wisps: ShadowWisps = (load(WISPS) as PackedScene).instantiate()
	body.add_child(wisps)
	var swirl: ShadowSwirl = null
	player.global_position = Vector3(5.0, 0.05, 27.0)
	player.flashlight._set_on(true)
	# A moment for the level to settle.
	await _hold(player, body, 3.0)
	var calls_before: float = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	# Each pass: speed in metres per second, with the swirl or not, and when to take pictures.
	for run: Array in [["walk", 1.5, false], ["run", 4.0, false], ["run_with_swirl", 4.0, true]]:
		body.position.x = 2.5
		if (run[2] as bool) and swirl == null:
			swirl = (load(SWIRL) as PackedScene).instantiate()
			body.add_child(swirl)
		await _hold(player, body, 0.5)
		var shot: int = 0
		var last: int = Time.get_ticks_usec()
		while body.position.x < 7.5:
			await get_tree().process_frame
			var now: int = Time.get_ticks_usec()
			body.position.x += (run[1] as float) * minf((now - last) / 1000000.0, 0.05)
			last = now
			_aim(player, body.position + Vector3(-0.6, 1.0, 0))
			if body.position.x > 4.3 + shot * 1.4 and shot < 2:
				shot += 1
				await _save(out, "%s_%d" % [run[0], shot])
				if shot == 1:
					print("draw calls before %d, with the trail %d" % [calls_before, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
				last = Time.get_ticks_usec()
		await _hold(player, body, 0.8)
		await _save(out, "%s_3_stopped" % [run[0]])
		await _hold(player, body, 2.5)
	await _save(out, "after_all_gone")
	get_tree().quit()


func _hold(player: PlayerController, body: Node3D, seconds: float) -> void:
	var began: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < seconds * 1000.0:
		_aim(player, body.position + Vector3(-0.6, 1.0, 0))
		await get_tree().process_frame


func _save(out: String, shot: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/w_%s.png" % [out, shot])
	print("saved %s  fps %d" % [shot, Performance.get_monitor(Performance.TIME_FPS)])


func _aim(player: PlayerController, point: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(5.0, 0.05, 27.0)
	var head: Node3D = player.get_node("Head")
	var gap: Vector3 = point - head.global_position
	player.rotation.y = atan2(-gap.x, -gap.z)
	head.rotation.x = atan2(gap.y, Vector2(gap.x, gap.z).length())
