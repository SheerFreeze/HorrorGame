extends Node
## Checks the hand at the door (scenes/enemies/door_hand.tscn) on a real door of the house
## and by itself, without an Entity.
## Run: godot --headless --fixed-fps 60 --path . res://tests/door_hand_check.tscn
## With a window and -- --out=<folder> it saves pictures instead, from about 3 m in the
## dark with the flashlight on. It stops by itself after 55 seconds.

const HALF_DOOR: float = 0.0225
## The wall beside the door is 0.15 m thick.
const HALF_WALL: float = 0.075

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


func _make_hand(parent: Node3D, at: Transform3D, mirrored: bool) -> DoorHand:
	var hand: DoorHand = (load("res://scenes/enemies/door_hand.tscn") as PackedScene).instantiate()
	hand.transform = at
	hand.mirrored = mirrored
	parent.add_child(hand)
	hand.reached_in.connect(func() -> void: _log.append("reached_in"))
	hand.gripped.connect(func() -> void: _log.append("gripped"))
	hand.pulled_back.connect(func() -> void: _log.append("pulled_back"))
	return hand


func _set_door(door: Door, degrees: float) -> void:
	door._angle = degrees
	door._target_angle = degrees
	(door.get_node("Hinge") as Node3D).rotation_degrees.y = degrees


func _wait(what: String, seconds: float) -> float:
	for frame: int in int(seconds * 60.0):
		if _log.has(what):
			return frame / 60.0
		await get_tree().process_frame
	return INF


func _run() -> void:
	# A door like those upstairs, opening to either side.
	for side: float in [1.0, -1.0]:
		var door: Door = (load("res://scenes/props/door.tscn") as PackedScene).instantiate()
		door.width = 1.3716
		door.height = 2.5
		door.position = Vector3(3, 1, 2)
		door.rotation.y = 0.7
		add_child(door)
		# Positive angles swing to local -Z, so then the room is there and +Z points out.
		var hand: DoorHand = _make_hand(door.get_node("Hinge"), Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(door.width - 0.01, 1.05, 0.0)), side < 0.0)
		await _check_calls(hand)
		await _check_shape(door, hand, side)
		door.queue_free()
	# By itself: no door, no entity.
	var alone: DoorHand = _make_hand(_add_room(), Transform3D.IDENTITY, false)
	_log.clear()
	alone.reach_in(0.2)
	await _wait("reached_in", 1.0)
	alone.pull_back(0.2)
	await _wait("pulled_back", 1.0)
	_say(_log == ["reached_in", "pulled_back"] and not alone.is_out(), "by itself, let go without a grip %s" % [_log])
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(int(_failed > 0))


func _add_room() -> Node3D:
	var room := Node3D.new()
	add_child(room)
	return room


func _check_calls(hand: DoorHand) -> void:
	var look: Node3D = hand.get_node("Look")
	_log.clear()
	_say(not look.visible and not hand.is_out(), "hidden at first")
	hand.grip()
	hand.pull_back(0.1)
	await get_tree().create_timer(0.3).timeout
	_say(_log.is_empty() and not look.visible, "grip and pull_back do nothing while it is away")
	hand.reach_in(0.8)
	var shown: bool = look.visible
	hand.grip()
	var took: float = await _wait("reached_in", 2.0)
	_say(shown and absf(took - 0.8) < 0.06 and _log == ["reached_in"], "reach_in(0.8): there after %.2f s" % took)
	await get_tree().create_timer(0.5).timeout
	hand.grip()
	took = await _wait("gripped", 2.0)
	_say(absf(took - hand.grip_seconds) < 0.06, "grip(): closed after %.2f s" % took)
	hand.reach_in(0.1)
	await get_tree().create_timer(0.5).timeout
	_say(_log == ["reached_in", "gripped"] and look.visible, "then it holds on until it is told")
	hand.pull_back(0.6)
	took = await _wait("pulled_back", 2.0)
	_say(absf(took - 0.6) < 0.06 and not look.visible and _log.size() == 3, "pull_back(0.6): gone after %.2f s, each signal once" % took)
	hand.reach_in(0.5)
	await get_tree().process_frame
	hand.vanish()
	await get_tree().create_timer(0.6).timeout
	_say(not look.visible and _log.size() == 3, "vanish(): gone, with no signal")


## The fingers are round the door and nothing goes through the door or the wall.
func _check_shape(door: Door, hand: DoorHand, side: float) -> void:
	_set_door(door, 60.0 * side)
	hand.reach_in(0.1)
	await get_tree().create_timer(0.3).timeout
	hand.grip()
	await get_tree().create_timer(0.7).timeout
	var worst_door: float = INF
	var worst_wall: float = INF
	var worst_wall_at: float = 0.0
	var tips: float = 0.0
	for degrees: int in range(100, 11, -4):
		_set_door(door, degrees * side)
		await get_tree().process_frame
		await get_tree().process_frame
		var shape: Array = _measure(door, hand, side)
		worst_door = minf(worst_door, shape[0])
		if shape[1] < worst_wall:
			worst_wall = shape[1]
			worst_wall_at = degrees
		tips = maxf(tips, shape[2])
	_say(tips < 0.025, "holding: four fingertips on the room side of the door, at most %.1f cm off it" % (tips * 100.0))
	_say(worst_door > -0.004, "holding, 100 to 12 degrees open: clear of the door by %.1f cm" % (worst_door * 100.0))
	_say(worst_wall > -0.004, "holding, 100 to 12 degrees open: clear of the wall by %.1f cm (at %.0f)" % [worst_wall * 100.0, worst_wall_at])
	# On its way in and out.
	_set_door(door, 35.0 * side)
	hand.vanish()
	worst_door = INF
	worst_wall = INF
	hand.reach_in(1.0)
	for leg: int in 3:
		for _i: int in 66:
			await get_tree().process_frame
			if hand.is_out():
				var shape: Array = _measure(door, hand, side)
				worst_door = minf(worst_door, shape[0])
				worst_wall = minf(worst_wall, shape[1])
		if leg == 0:
			hand.grip()
		elif leg == 1:
			hand.pull_back(1.0)
	_say(worst_door > -0.006 and worst_wall > -0.004, "coming and going: clear of the door by %.1f cm, of the wall by %.1f cm" % [worst_door * 100.0, worst_wall * 100.0])


## Least room to the door and to the wall beside the doorway, and the farthest fingertip.
func _measure(door: Door, hand: DoorHand, side: float) -> Array:
	var look: Node3D = hand.get_node("Look")
	var hinge: Node3D = door.get_node("Hinge")
	var to_door: float = INF
	var to_wall: float = INF
	var tips: float = 0.0
	var spots: Array[Vector4] = []
	for i: int in range(1, hand._path.size()):
		for part: int in 4:
			var at: Vector3 = look.to_global(hand._path[i - 1].lerp(hand._path[i], part / 4.0))
			spots.append(Vector4(at.x, at.y, at.z, 0.022))
	for bone: Node in hand.find_children("Bone", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = bone
		if not mesh.is_visible_in_tree():
			continue
		for part: float in [-0.028, 0.0, 0.028]:
			var at: Vector3 = mesh.to_global(Vector3(0, part, 0))
			spots.append(Vector4(at.x, at.y, at.z, 0.0105 * mesh.global_basis.x.length()))
	for spot: Vector4 in spots:
		var at := Vector3(spot.x, spot.y, spot.z)
		var on_door: Vector3 = hinge.to_local(at)
		to_door = minf(to_door, _gap(on_door.x - (door.width - 0.01), absf(on_door.z) - HALF_DOOR) - spot.w)
		var on_wall: Vector3 = door.to_local(at)
		to_wall = minf(to_wall, _gap(door.width - on_wall.x, absf(on_wall.z) - HALF_WALL) - spot.w)
	if OS.get_cmdline_user_args().has("--where") and (to_door < -0.004 or to_wall < -0.004):
		for i: int in spots.size():
			var at := Vector3(spots[i].x, spots[i].y, spots[i].z)
			var d: Vector3 = hinge.to_local(at) - Vector3(door.width - 0.01, 1.05, 0)
			var w: Vector3 = door.to_local(at) - Vector3(door.width, 1.05, 0)
			var gd: float = _gap(d.x, absf(d.z) - HALF_DOOR) - spots[i].w
			var gw: float = _gap(-w.x, absf(w.z) - HALF_WALL) - spots[i].w
			if gd < -0.004 or gw < -0.004:
				print("WHERE phase %d angle %.0f reach %.2f spot %d/%d door %.3f %s wall %.3f %s" % [hand.phase, hinge.rotation_degrees.y, hand._reach, i, spots.size(), gd, d, gw, w])
	for finger: String in ["Index", "Middle", "Ring", "Little"]:
		var tip: Node3D = hand.get_node("Look/Hand/Wrist/Fingers/%s/Joint2/Joint3/Joint4/Nail" % finger)
		var at: Vector3 = hinge.to_local(tip.global_position)
		# The room is on the side the door swings to.
		tips = maxf(tips, -at.z * side - HALF_DOOR if -at.z * side > 0.0 and at.x < door.width - 0.01 else INF)
	return [to_door, to_wall, tips]


## Distance from a corner that fills everything where both are below 0.
func _gap(x: float, z: float) -> float:
	if x < 0.0 and z < 0.0:
		return maxf(x, z)
	return Vector2(maxf(x, 0.0), maxf(z, 0.0)).length()


## At the door from the left hall to the first bedroom, seen from inside the room.
func _take_pictures(out: String) -> void:
	var level: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var entity: Node = level.get_node_or_null("Entity")
	if entity != null:
		level.remove_child(entity)
		entity.free()
	get_tree().root.add_child(level)
	var player: PlayerController = level.get_node("Player")
	var door: Door = level.find_child("Door_LeftHall_to_Bedroom1", true, false)
	var hand: DoorHand = _make_hand(door.get_node("Hinge"), Transform3D(Basis(Vector3.UP, PI), Vector3(door.width - 0.01, 1.05, 0.0)), true)
	# Past the edge of the door, so the doorway shows.
	for shot: Array in [["1_reaching", 40.0, Vector3(0.2, 0, 3.0)], ["2_there", 40.0, Vector3(0.2, 0, 3.0)], ["3_grip", 40.0, Vector3(0.2, 0, 3.0)],
			["4_nearly_shut", 16.0, Vector3(0.2, 0, 3.0)], ["5_wide", 80.0, Vector3(-0.6, 0, 3.0)], ["6_from_the_side", 40.0, Vector3(1.6, 0, 2.2)], ["7_close", 40.0, Vector3(0.1, 0, 1.6)]]:
		_set_door(door, -(shot[1] as float))
		player.velocity = Vector3.ZERO
		player.global_position = door.to_global(Vector3(door.width, 0.05, 0)) + (shot[2] as Vector3)
		player.flashlight._set_on(true)
		if shot[0] == "1_reaching":
			for _i: int in 90:
				_aim(player, hand.global_position)
				await get_tree().process_frame
			hand.reach_in(1.2)
		if shot[0] == "3_grip":
			hand.grip()
		var began: int = Time.get_ticks_msec()
		var wait: float = 0.65 if shot[0] != "4_nearly_shut" else 0.8
		while Time.get_ticks_msec() - began < wait * 1000.0:
			_aim(player, hand.global_position + Vector3(0.12, 0.1, 0.0))
			await get_tree().process_frame
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/d_%s.png" % [out, shot[0]])
		print("saved ", shot[0], " phase ", hand.phase)
	get_tree().quit()


func _aim(player: PlayerController, point: Vector3) -> void:
	var head: Node3D = player.get_node("Head")
	var gap: Vector3 = point - head.global_position
	player.rotation.y = atan2(-gap.x, -gap.z)
	head.rotation.x = atan2(gap.y, Vector2(gap.x, gap.z).length())
