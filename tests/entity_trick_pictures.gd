extends Node
## Saves pictures of the entity's newer tricks in the real level: the eyes far off in the
## dark and the frame after the beam is on them, a room before and after each stage of
## changing, the slow one in a doorway, the Crawler on the ceiling, and the flashlight's lies.
## Run with a window: godot --max-fps 60 --path . res://tests/entity_trick_pictures.tscn -- --out=<folder>
## With --only=eyes, rooms, slow, ceiling or lies, just that. Headless it only tries it out.
## It always stops by itself after 200 seconds, so a fault never leaves it drawing.

const PARTS: Array[String] = ["eyes", "rooms", "slow", "ceiling", "lies"]

var _out: String = "user://"
var _level: Node3D
var _entity: Entity
var _player: PlayerController
var _camera: Camera3D
var _lamp: OmniLight3D


func _ready() -> void:
	get_tree().create_timer(200.0, true, false, true).timeout.connect(get_tree().quit.bind(1))
	_run.call_deferred()


func _run() -> void:
	var parts: Array[String] = PARTS.duplicate()
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
		if argument.begins_with("--only="):
			parts.assign(argument.trim_prefix("--only=").split(","))
	_level = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_entity = _level.get_node("Entity")
	var route: Node = _level.get_node_or_null("Route")
	if route != null:
		# The story would hold the player in bed and lock the doors.
		_level.remove_child(route)
		route.free()
	_entity.restart_when_caught = false
	_entity.first_form_seconds = 100000.0
	# The house itself keeps still; switched off, no room would change either.
	_entity.house_sanity_below = 0.0
	for trick: String in ["uses_figure", "uses_follower", "uses_stalker", "uses_bulb_bursts", "uses_flashlight_lies"]:
		_entity.set(trick, false)
	get_tree().current_scene = null
	get_tree().root.add_child(_level)
	get_tree().current_scene = _level
	_player = _level.get_node("Player")
	await _entity.get_node("Navigation").ready_to_walk
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0
	_camera = Camera3D.new()
	_camera.fov = 70.0
	_level.add_child(_camera)
	_lamp = OmniLight3D.new()
	_lamp.omni_range = 9.0
	_lamp.visible = false
	_level.add_child(_lamp)
	for part: String in parts:
		await call("_%s_pictures" % part)
		_players_view()
	print("fps %d" % Performance.get_monitor(Performance.TIME_FPS))
	get_tree().quit()


func _eyes_pictures() -> void:
	_player.flashlight._set_on(false)
	for _try: int in 60:
		_stand(_hall_spot(), randf() * TAU)
		await _frames(3)
		if not _entity._presence._show_eyes():
			continue
		var at: Vector3 = _entity._presence.global_position
		_entity._presence._blink_left = 100.0
		_aim(at)
		await _frames(30)
		print("eyes: %.1f m off, shown %s" % [at.distance_to(_entity._senses.player_eyes()), _entity._presence.place == EntityPresence.Place.EYES])
		if _entity._presence.place != EntityPresence.Place.EYES:
			continue
		await _save("eyes_1_dark")
		_player.flashlight.charge = 1.0
		_player.flashlight._set_on(true)
		await _frames(2)
		print("eyes: the beam is on them, still there %s" % (_entity._presence.place == EntityPresence.Place.EYES))
		await _save("eyes_2_beam")
		break
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0


func _rooms_pictures() -> void:
	var rooms: EntityRooms = _entity._changed_rooms
	await _frames(120)
	var tried: Array[Node3D] = []
	for room: Node in _level.get_node("Rooms").get_children():
		if room is Node3D and rooms.box_of(room as Node3D).has_volume():
			tried.append(room as Node3D)
	tried.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.get_child_count() > b.get_child_count())
	for room: Node3D in tried:
		if await _room_pictures(rooms, room):
			return


## False when it could not go through all three stages.
func _room_pictures(rooms: EntityRooms, room: Node3D) -> bool:
	var box: AABB = rooms.box_of(room)
	var middle: Vector3 = box.get_center()
	# The player is as far off as the house allows.
	var farthest: Vector3 = _indoor_spot()
	for _try: int in 60:
		var away: Vector3 = _indoor_spot()
		if away.distance_to(middle) > farthest.distance_to(middle):
			farthest = away
	_stand(farthest, 0.0)
	var eye := Vector3(box.position.x + 0.6, box.position.y + 2.4, box.position.z + 0.6)
	_look_from(eye, Vector3(middle.x, box.position.y + 0.6, middle.z), middle + Vector3.UP * 0.8, 2.0)
	await _frames(20)
	await _save("room_%s_0" % room.name)
	for stage: int in [1, 2, 3]:
		# Once the last change has been looked over.
		while rooms.is_checking() or _entity._navigation.is_working():
			await get_tree().physics_frame
		rooms._queue.clear()
		rooms._try_left = 0.0
		_entity.change_room(stage, room.name)
		for _frame: int in roundi((_entity.room_crash_seconds + 4.0) * 60.0):
			await get_tree().physics_frame
			if _entity.room_stage(room) >= stage:
				break
		while rooms.is_checking() or _entity._navigation.is_working():
			await get_tree().physics_frame
		await _frames(30)
		print("rooms: %s asked for stage %d, is %d" % [room.name, stage, _entity.room_stage(room)])
		if _entity.room_stage(room) < stage:
			rooms.forget()
			return false
		await _save("room_%s_%d" % [room.name, stage])
	return true


func _slow_pictures() -> void:
	_player.flashlight._set_on(true)
	for door: Door in _entity._navigation.doors:
		if door.locked or absf(door.global_position.y) > 0.5:
			continue
		var middle: Vector3 = door.to_global(Vector3(door.width * 0.5, 0.0, 0.0))
		var out: Vector3 = door.global_basis.z
		var here: Vector3 = _entity._navigation.closest(middle + out * 4.0)
		if here.distance_to(middle + out * 4.0) > 0.5 or _entity._navigation.is_on_outdoor_map(here) or _entity._navigation.is_on_outdoor_map(middle - out * 1.5):
			continue
		if not _entity._senses.first_hit(here + Vector3.UP * 1.2, middle + out * 0.4 + Vector3.UP * 1.2, []).is_empty():
			continue
		door.open_from(here) if door.has_method(&"open_from") else door.interact(_player)
		_stand(here, 0.0)
		await _frames(90)
		_entity._slow._start(_entity._navigation.closest(middle - out * 0.2))
		_entity._slow.thing.speed = 0.02
		_aim(middle + Vector3.UP * 1.1)
		await _frames(50)
		print("slow: in the doorway %s, %.1f m off" % [door.name, _entity._slow.thing.global_position.distance_to(_player.global_position)])
		await _save("slow_doorway")
		break
	_entity._slow.vanish()


func _ceiling_pictures() -> void:
	_player.flashlight._set_on(false)
	var ceiling: EntityCeiling = _entity._ceiling
	(_entity.get_node("Forms/Crawler") as EntityCrawler).ceiling_seconds = 200.0
	_entity.only_form = &"Crawler"
	for _try: int in 6:
		_stand(_hall_spot(), 0.0)
		await _frames(3)
		_entity.take_form("Crawler")
		for _frame: int in 60 * 14:
			await get_tree().physics_frame
			if _entity.state != Entity.State.GONE and _entity.state != Entity.State.WAITING:
				if _entity.state != Entity.State.SEARCH:
					_entity._last_seen = _entity.global_position
					_entity._change_state(Entity.State.SEARCH)
				_entity._state_time = 0.0
				if ceiling.phase == EntityCeiling.Phase.NONE:
					ceiling.ask()
			if ceiling.phase == EntityCeiling.Phase.HANGING:
				break
		if ceiling.phase == EntityCeiling.Phase.HANGING:
			await _frames(40)
			var body: Vector3 = _entity._body.global_position
			_look_from(_entity.global_position + Vector3(1.6, 1.5, 1.6), body, body + Vector3(1.0, -1.2, 0.4), 1.2)
			await _frames(4)
			print("ceiling: its body hangs %.1f m over the floor" % (body.y - _entity.global_position.y))
			await _save("ceiling_from_below")
			break
		_entity.fade_away()
		await _frames(120)
	_entity.fade_away()
	await _frames(60)


## Each lie with the light on it, and then the same view without it.
func _lies_pictures() -> void:
	var lies: EntityLies = _entity._lies
	_player.flashlight.charge = 1.0
	_player.flashlight._set_on(true)
	for kind: StringName in EntityLies.KINDS:
		for _try: int in 70:
			_stand(_hall_spot() if kind == &"Wall" else _indoor_spot(), randf() * TAU)
			lies.phase = EntityLies.Phase.NONE
			lies.ask(kind)
			for _frame: int in 60:
				await get_tree().physics_frame
				if lies.is_on():
					break
			if lies.is_on():
				break
			lies.vanish()
		if not lies.is_on():
			print("lies: no place for %s" % kind)
			continue
		# Held where it is: only for the picture may the beam rest on it.
		_entity.set_physics_process(false)
		_aim(lies.box.get_center())
		await _frames(50)
		print("lies: %s, %.1f m off" % [kind, lies._distance()])
		await _save("lie_%s_1_there" % kind)
		lies._take_away()
		await _frames(4)
		await _save("lie_%s_2_gone" % kind)
		lies.phase = EntityLies.Phase.NONE
		_entity.set_physics_process(true)


# --- helpers ------------------------------------------------------------------------------

func _players_view() -> void:
	_lamp.visible = false
	(_player.find_children("*", "Camera3D", true, false)[0] as Camera3D).make_current()


func _look_from(eye: Vector3, at: Vector3, lamp_at: Vector3, energy: float) -> void:
	_camera.look_at_from_position(eye, at)
	_camera.make_current()
	_lamp.global_position = lamp_at
	_lamp.light_energy = energy
	_lamp.visible = true


func _stand(at: Vector3, yaw: float) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = at + Vector3.UP * 0.05
	_player.rotation.y = yaw
	(_player.get_node("Head") as Node3D).rotation.x = 0.0


func _aim(point: Vector3) -> void:
	var head: Node3D = _player.get_node("Head")
	var gap: Vector3 = point - head.global_position
	_player.rotation.y = atan2(-gap.x, -gap.z)
	head.rotation.x = atan2(gap.y, Vector2(gap.x, gap.z).length())


func _indoor_spot() -> Vector3:
	var spot: Vector3 = _entity._navigation.random_point()
	for _try: int in 100:
		if not _entity._navigation.is_on_outdoor_map(spot) and not _entity._navigation.is_up(spot):
			break
		spot = _entity._navigation.random_point()
	return spot


## Walls close on both sides and a long way to go.
func _hall_spot() -> Vector3:
	var spot: Vector3 = _indoor_spot()
	for _try: int in 300:
		var eyes: Vector3 = spot + Vector3.UP * 1.4
		for way: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			var side: Vector3 = way.cross(Vector3.UP) * 4.0
			if not _entity._lies._wall_hit(eyes, side).is_empty() and not _entity._lies._wall_hit(eyes, -side).is_empty() \
					and _entity._senses.first_hit(eyes, eyes + way * 12.0, []).is_empty():
				return spot
		spot = _indoor_spot()
	return spot


func _frames(count: int) -> void:
	for _frame: int in count:
		await get_tree().physics_frame


func _save(picture: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, picture])
