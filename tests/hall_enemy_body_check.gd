extends Node
## Checks the look of the first enemy (scenes/enemies/hall_enemy_body.tscn) by itself:
## walks it, lets it scream, runs it at 7 m/s and lets it fall.
## Run: godot --headless --fixed-fps 60 --path . res://tests/hall_enemy_body_check.tscn
## With a window and -- --out=<folder> it saves pictures instead.
## It stops by itself after 55 seconds.

const BODY: String = "res://scenes/enemies/hall_enemy_body.tscn"

var _failed: int = 0
var _mover: Node3D
var _body: HallEnemyBody


func _ready() -> void:
	get_tree().create_timer(55.0).timeout.connect(get_tree().quit.bind(1))
	_mover = Node3D.new()
	add_child(_mover)
	_body = (load(BODY) as PackedScene).instantiate()
	_mover.add_child(_body)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_take_pictures.call_deferred(argument.trim_prefix("--out="))
			return
	_run.call_deferred()


func _say(passed: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if passed else "FAIL", what])
	_failed += int(not passed)


func _run() -> void:
	await _frames(5)
	_say(_joined() < 0.002, "standing: every bone meets the next, gaps at most %.1f mm" % (_joined() * 1000.0))
	var knee: float = (_body.get_node("LegLeft/Lower") as Node3D).global_position.y
	var tip: float = _lowest("ArmLeft")
	_say(tip < knee + 0.05 and tip > 0.15, "its fingers reach its knees (%.2f m, knee %.2f m)" % [tip, knee])
	_say(_highest() > 1.88 and _highest() < 2.02, "it is %.2f m tall" % _highest())
	_body.walk()
	await _go(1.7, 3.0, "walking")
	_body.scream()
	await _frames(30)
	_say((_body.get_node("Head/Jaw") as Node3D).rotation_degrees.x < -45.0, "screaming: its jaw drops")
	_say(_head_bottom() > 1.63, "screaming: its head stays up, from %.2f m" % _head_bottom())
	_body.run()
	await _go(7.0, 3.0, "running")
	_body.flinch()
	await _frames(3)
	_say(_joined() < 0.002, "hit: it stays in one piece")
	_body.fall()
	var deepest: float = INF
	var widest: float = 0.0
	for i: int in 90:
		await _frames(1)
		deepest = minf(deepest, _lowest())
		widest = maxf(widest, _joined())
	_say(widest < 0.002, "falling: every bone meets the next")
	_say(deepest > -0.06, "falling: at most %.1f cm into the floor" % maxf(-deepest * 100.0, 0.0))
	_say(_highest() < 0.4, "it lies flat, %.2f m high" % _highest())
	_say(_reach() < 1.45, "lying, it reaches %.2f m from its middle" % _reach())
	var places: Array[Vector3] = _places()
	var dead: HallEnemyBody = (load(BODY) as PackedScene).instantiate()
	dead.lie_down()
	_mover.add_child(dead)
	_body = dead
	await _frames(2)
	var off: float = 0.0
	for i: int in places.size():
		off = maxf(off, places[i].distance_to(_places()[i]))
	_say(off < 0.001, "lie_down() before it is in the level ends in the same place")
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(_failed)


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


## Moves it forward and watches its feet, head and joints.
func _go(speed: float, seconds: float, what: String) -> void:
	var slide: float = 0.0
	var deepest: float = INF
	var head: float = INF
	var gap: float = 0.0
	var falls: int = 0
	var was: Array[Vector3] = [Vector3.INF, Vector3.INF]
	var lifted: Array[bool] = [false, false]
	var walked: float = 0.0
	var step: float = _body.run_step if speed > 3.0 else _body.walk_step
	for frame: int in int(seconds * 60.0):
		_mover.position.z -= speed / 60.0
		walked += speed / 60.0
		if walked >= step:
			walked -= step
			_body.foot_down()
		await _frames(1)
		if frame < 45:
			continue
		deepest = minf(deepest, _lowest())
		head = minf(head, _head_bottom())
		gap = maxf(gap, _joined())
		for side: int in 2:
			var foot: Vector3 = (_body.get_node(["LegLeft/Foot", "LegRight/Foot"][side]) as Node3D).global_position
			if foot.y < HallEnemyBody.ANKLE + 0.004:
				falls += int(lifted[side])
				lifted[side] = false
				if was[side] != Vector3.INF:
					slide = maxf(slide, absf(foot.z - was[side].z) * 60.0)
				was[side] = foot
			else:
				lifted[side] = true
				was[side] = Vector3.INF
	var expected: float = speed * (seconds - 0.75) / step
	_say(gap < 0.002, "%s: every bone meets the next" % what)
	_say(slide < speed * 0.15, "%s: a foot on the floor slides at most %.2f m/s" % [what, slide])
	_say(absf(falls - expected) <= 1.5, "%s: %d footfalls, %.1f expected" % [what, falls, expected])
	_say(deepest > -0.02, "%s: at most %.1f cm into the floor" % [what, maxf(-deepest * 100.0, 0.0)])
	_say(head > 1.6, "%s: its head stays above %.2f m" % [what, head])


func _parts(under: String = "") -> Array[Node]:
	var from: Node = _body if under == "" else _body.get_node(under)
	return from.find_children("*", "MeshInstance3D", true, false).filter(func(part: Node) -> bool: return (part as Node3D).is_visible_in_tree())


## How far a part goes that way, as if it were a stretched ball: near enough for all.
func _edge(part: Node, way: Vector3) -> float:
	var mesh: MeshInstance3D = part as MeshInstance3D
	var box: AABB = mesh.mesh.get_aabb()
	var turned: Vector3 = (mesh.global_basis.transposed() * way) * box.size * 0.5
	return (mesh.global_transform * box.get_center()).dot(way) + turned.length()


func _lowest(under: String = "") -> float:
	var lowest: float = INF
	for part: Node in _parts(under):
		# Its hair may lie in the floor.
		if part.get_parent().name != &"Hair":
			lowest = minf(lowest, -_edge(part, Vector3.DOWN))
	return lowest


func _highest() -> float:
	var highest: float = -INF
	for part: Node in _parts():
		highest = maxf(highest, _edge(part, Vector3.UP))
	return highest


func _head_bottom() -> float:
	return -_edge(_body.get_node("Head/Face"), Vector3.DOWN)


func _reach() -> float:
	var furthest: float = 0.0
	for part: Node in _parts():
		var gap: Vector3 = (part as Node3D).global_position - _body.global_position
		furthest = maxf(furthest, Vector2(gap.x, gap.z).length())
	return furthest


func _places() -> Array[Vector3]:
	var places: Array[Vector3] = []
	for part: Node in _parts():
		places.append((part as Node3D).global_position)
	return places


## The widest gap between two bones that belong together.
func _joined() -> float:
	var widest: float = 0.0
	for limb: Array in [["ArmLeft", "Hand", 0.44, 0.43], ["ArmRight", "Hand", 0.44, 0.43], ["LegLeft", "Foot", 0.49, 0.47], ["LegRight", "Foot", 0.49, 0.47]]:
		var upper: Node3D = _body.get_node("%s/Upper" % limb[0])
		var lower: Node3D = _body.get_node("%s/Lower" % limb[0])
		var end: Node3D = _body.get_node("%s/%s" % [limb[0], limb[1]])
		widest = maxf(widest, (upper.global_transform * Vector3(0.0, -limb[2], 0.0)).distance_to(lower.global_position))
		widest = maxf(widest, (lower.global_transform * Vector3(0.0, -limb[3], 0.0)).distance_to(end.global_position))
	return widest


# Pictures.

func _take_pictures(folder: String) -> void:
	_add_box(Vector3(60.0, 0.1, 60.0), Vector3(0.0, -0.05, 0.0), Color(0.25, 0.2, 0.16), self)
	_add_box(Vector3(60.0, 3.6, 0.1), Vector3(0.0, 1.8, 2.2), Color(0.5, 0.48, 0.44), _mover)
	var surroundings := WorldEnvironment.new()
	surroundings.environment = Environment.new()
	surroundings.environment.background_mode = Environment.BG_COLOR
	surroundings.environment.background_color = Color.BLACK
	add_child(surroundings)
	var camera := Camera3D.new()
	camera.fov = 45.0
	_mover.add_child(camera)
	var light := SpotLight3D.new()
	light.position = Vector3(0.2, -0.2, 0.0)
	light.light_energy = 6.0
	light.spot_range = 20.0
	light.spot_angle = 30.0
	light.shadow_enabled = true
	camera.add_child(light)
	var front := Vector3(0.7, 1.55, -3.4)
	var face := Vector3(0.12, 1.75, -0.95)
	await _shot(camera, folder, "01_stand_front", front, Vector3(0.0, 0.95, 0.0))
	await _shot(camera, folder, "02_stand_back", Vector3(-0.9, 1.6, 2.05), Vector3(0.0, 1.1, 0.0))
	await _shot(camera, folder, "03_face", face, Vector3(0.0, 1.76, 0.0))
	_body.walk()
	await _move(1.7, 1.2)
	await _shot(camera, folder, "04_walk_side", Vector3(-3.3, 1.4, -0.6), Vector3(0.0, 0.95, 0.0))
	_body.scream()
	await get_tree().create_timer(0.6).timeout
	await _shot(camera, folder, "05_scream", front, Vector3(0.0, 1.0, 0.0))
	await _shot(camera, folder, "06_scream_face", face, Vector3(0.0, 1.76, 0.0))
	_body.run()
	await _move(7.0, 1.0)
	await _shot(camera, folder, "07_run_front", front, Vector3(0.0, 1.0, 0.0))
	for i: int in 4:
		await _move(7.0, 0.07)
		await _shot(camera, folder, "08_run_side_%d" % i, Vector3(-3.6, 1.3, -0.4), Vector3(0.0, 0.95, 0.0))
	_body.fall()
	for i: int in 4:
		await get_tree().create_timer(0.2).timeout
		await _shot(camera, folder, "09_fall_%d" % i, Vector3(-3.4, 1.5, -1.2), Vector3(0.0, 0.6, 0.0))
	await get_tree().create_timer(0.5).timeout
	await _shot(camera, folder, "10_body", Vector3(1.0, 1.65, -2.4), Vector3(0.0, 0.1, -0.1))
	get_tree().quit()


func _add_box(size: Vector3, at: Vector3, color: Color, parent: Node) -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	var box := BoxMesh.new()
	box.size = size
	box.material = paint
	var node := MeshInstance3D.new()
	node.mesh = box
	node.position = at
	parent.add_child(node)


func _move(speed: float, seconds: float) -> void:
	for i: int in int(seconds * 60.0):
		await get_tree().process_frame
		_mover.position.z -= speed / 60.0


## The body holds still while the picture is taken.
func _shot(camera: Camera3D, folder: String, picture: String, from: Vector3, target: Vector3) -> void:
	camera.position = from
	camera.look_at(_mover.global_position + target)
	_body.set_process(false)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, picture])
	_body.set_process(true)
