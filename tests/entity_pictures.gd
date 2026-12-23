extends Node
## Saves pictures of the entity in the real level, seen by the player's own camera.
## Run with a window: godot --max-fps 60 --path . res://tests/entity_pictures.tscn -- --out=<folder>
## With --copy after it, only the copy of a piece of furniture.
## With --tv instead, only the TV and every image on it.
## With --figure, only the figure in every kind of place. With --tv-cost no pictures, but
## how long the frames take with the TV on and with each of its images.
## With --follow, only what the player sees when the follower strikes, and the figure in
## the darkest place.
## With --house, only the house joining in: a door ajar, the fridge open in the dark, the lamps going out.
## With --outside, only what watches outside: by a trunk, in the grass, at the barn, and the end.
## With --smoke, only the dark smoke on each form; with --standoff, only the stand-off at a lamp.
## It always stops by itself after 55 seconds, so a fault never leaves it drawing.

var _out: String = "user://"
var _only_copy: bool = false
var _only_tv: bool = false
var _only_figure: bool = false
var _only_cost: bool = false
var _only_follow: bool = false
var _only_house: bool = false
var _only_lamp: bool = false
var _only_outside: bool = false
var _only_well: bool = false
var _only_crawler: bool = false
var _only_attic: bool = false
var _only_memory: bool = false
var _only_smoke: bool = false
var _only_standoff: bool = false


func _ready() -> void:
	get_tree().create_timer(55.0).timeout.connect(get_tree().quit.bind(1))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
		_only_copy = _only_copy or argument == "--copy"
		_only_tv = _only_tv or argument == "--tv"
		_only_figure = _only_figure or argument == "--figure"
		_only_cost = _only_cost or argument == "--tv-cost"
		_only_follow = _only_follow or argument == "--follow"
		_only_house = _only_house or argument == "--house"
		_only_lamp = _only_lamp or argument == "--lamp"
		_only_outside = _only_outside or argument == "--outside"
		_only_well = _only_well or argument == "--well"
		_only_crawler = _only_crawler or argument == "--crawler"
		_only_attic = _only_attic or argument == "--attic"
		_only_memory = _only_memory or argument == "--memory"
		_only_smoke = _only_smoke or argument == "--smoke"
		_only_standoff = _only_standoff or argument == "--standoff"
	if _only_attic or _only_memory or _only_smoke or _only_standoff:
		get_tree().create_timer(110.0).timeout.connect(get_tree().quit.bind(1))
	_run.call_deferred()


func _run() -> void:
	var level: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var entity: Entity = level.get_node("Entity")
	if _only_well:
		# These pictures were set up for the well behind the house, by the back hall door.
		var well_node: Node3D = level.find_child("Well", true, false) as Node3D
		if well_node != null:
			well_node.position = Vector3(22.0, 0.0, -20.0)
	if (_only_well or _only_crawler or _only_attic or _only_memory or _only_smoke or _only_standoff) and level.has_node("Route"):
		# The story would hold the player in bed and lock the doors.
		var route: Node = level.get_node("Route")
		level.remove_child(route)
		route.free()
	entity.restart_when_caught = false
	entity.show_state = true
	entity.first_form_seconds = 100000.0
	var lamp: LightFixture = (load("res://scenes/props/lights/table_lamp.tscn") as PackedScene).instantiate()
	lamp.position = Vector3(8, 0.8, 24)
	level.add_child(lamp)
	get_tree().current_scene = null
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	var player: PlayerController = level.get_node("Player")
	await entity.get_node("Navigation").ready_to_walk
	entity.uses_figure = false
	entity.uses_follower = false
	entity.uses_house = false
	entity.uses_stalker = false
	if _only_attic or _only_memory:
		entity.show_state = false
		if _only_attic:
			await _attic_pictures(level, entity, player)
		else:
			await _memory_pictures(level, entity, player)
		print("fps %d" % Performance.get_monitor(Performance.TIME_FPS))
		get_tree().quit()
		return
	if _only_smoke:
		await _smoke_pictures(level, entity, player)
		get_tree().quit()
		return
	if _only_standoff:
		await _standoff_pictures(lamp, entity, player)
		get_tree().quit()
		return
	if _only_crawler:
		await _crawler_pictures(level, entity, player)
		print("fps %d" % Performance.get_monitor(Performance.TIME_FPS))
		get_tree().quit()
		return
	if _only_well:
		await _well_pictures(level, entity, player)
		print("fps %d" % Performance.get_monitor(Performance.TIME_FPS))
		get_tree().quit()
		return
	if _only_outside:
		await _outside_pictures(entity, player)
		print("fps %d" % Performance.get_monitor(Performance.TIME_FPS))
		get_tree().quit()
		return
	if _only_copy or _only_tv or _only_figure or _only_cost or _only_follow or _only_house:
		if _only_house:
			await _house_pictures(level, entity, player)
		elif _only_copy:
			await _copy_pictures(level, entity, player)
		elif _only_figure:
			await _figure_pictures(entity, player)
		elif _only_follow:
			await _follow_pictures(level, entity, player)
		elif _only_cost:
			await _tv_cost(level, entity, player)
		else:
			await _tv_pictures(level, entity, player)
		print("fps %d" % Performance.get_monitor(Performance.TIME_FPS))
		get_tree().quit()
		return
	if _only_lamp:
		# The lamp before and while it hides in it.
		entity.uses_house = false
		lamp.set_on(true)
		player.global_position = Vector3(8, 0.05, 20.5)
		for frame: int in 40:
			_aim(player, lamp.light.global_position)
			await get_tree().process_frame
		await _save("50_lamp_before")
		entity._presence.hide_in(lamp)
		for frame: int in 150:
			_aim(player, lamp.light.global_position)
			await get_tree().process_frame
			if frame == 140:
				await _save("51_lamp_red")
		print("fps %d" % Performance.get_monitor(Performance.TIME_FPS))
		get_tree().quit()
		return
	# The lamp it hides in, then eyes in the dark, without the flashlight.
	lamp.set_on(true)
	player.global_position = Vector3(8, 0.05, 20.5)
	entity._presence.hide_in(lamp)
	for frame: int in 150:
		_aim(player, lamp.light.global_position)
		await get_tree().process_frame
		if frame == 60 or frame == 90:
			await _save("5_lamp_%d" % frame)
	entity._presence.leave()
	lamp.set_on(false)
	for _i: int in 300:
		if entity._presence._show_eyes():
			break
		await get_tree().process_frame
	for frame: int in 40:
		# A little to the side, so the aiming dot does not cover them.
		_aim(player, entity._presence.global_position + Vector3(0, 0.7, 0))
		await get_tree().process_frame
	await _save("6_eyes")
	entity._presence.leave()
	entity.set_physics_process(true)
	player.flashlight._set_on(true)
	entity.is_physical = true
	# Held in the beam in the upstairs hall, then coming, then lit only from the edge.
	await _shot(entity, player, Vector3(23.5, 4.85, 9), Vector3(28.5, 4.8, 9), 0.0, "1_lit_near")
	await _shot(entity, player, Vector3(8, 0.05, 18), Vector3(8, 0, 25), 0.0, "2_great_room")
	await _shot(entity, player, Vector3(8, 0.05, 18), Vector3(8, 0, 23), 24.0, "3_edge_of_light")
	await _shot(entity, player, Vector3(23.4, 4.85, 10.5), Vector3(23.4, 2.2, 17), 0.0, "4_on_the_stairs")
	# The Tall One: standing straight, on the stairs and in a doorway.
	entity._use_form(entity.get_node("Forms/TallOne"))
	await _shot(entity, player, Vector3(8, 0.05, 18), Vector3(8, 0, 24), 0.0, "7_tall")
	await _shot(entity, player, Vector3(23.4, 4.85, 10.5), Vector3(23.4, 2.2, 17), 0.0, "8_tall_stairs")
	# The Still One: across the room, close by, and by lamplight.
	entity._use_form(entity.get_node("Forms/StillOne"))
	await _shot(entity, player, Vector3(8, 0.05, 18), Vector3(8, 0, 24), 0.0, "9_still")
	await _shot(entity, player, Vector3(23.5, 4.85, 9), Vector3(26.3, 4.8, 9), 0.0, "10_still_near")
	player.flashlight._set_on(false)
	lamp.repair()
	lamp.set_on(true)
	await _shot(entity, player, Vector3(8, 0.05, 19.5), Vector3(9.5, 0, 26), 0.0, "11_still_lamp")
	print("fps %d" % Performance.get_monitor(Performance.TIME_FPS))
	get_tree().quit()


func _shot(entity: Entity, player: PlayerController, from: Vector3, at: Vector3, aside: float, name: String) -> void:
	player.global_position = from
	player.velocity = Vector3.ZERO
	entity.global_position = entity._navigation.closest(at)
	entity._body.gather()
	entity._change_state(Entity.State.CHASE)
	entity._fear_left = 0.0
	for frame: int in 170:
		if frame < 100:
			# Wait in place while it takes shape.
			entity.global_position = entity._navigation.closest(at)
			entity._mover.stop()
			player.global_position = from
		_aim(player, entity.global_position + Vector3.UP * minf(entity.form.eye_height, 1.4))
		player.rotation.y += deg_to_rad(aside)
		await get_tree().process_frame
		if frame == 98 or frame == 150:
			await _save("%s_%d" % [name, frame])


func _aim(player: PlayerController, point: Vector3) -> void:
	var head: Node3D = player.get_node("Head")
	var gap: Vector3 = point - head.global_position
	player.rotation.y = atan2(-gap.x, -gap.z)
	head.rotation.x = atan2(gap.y, Vector2(gap.x, gap.z).length())


func _save(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		# Only tried out: there is no picture to save.
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, name])


## A chair and its copy: beside each other, turned, the hand, and the roaches.
func _copy_pictures(level: Node3D, entity: Entity, player: PlayerController) -> void:
	var chair: Node3D = (load("res://scenes/props/furniture/dining/dining_chair.tscn") as PackedScene).instantiate()
	chair.position = Vector3(8, 0, 20)
	level.add_child(chair)
	# Some light over the whole room, so both chairs show.
	var light := OmniLight3D.new()
	light.position = Vector3(8, 3.5, 22.5)
	light.omni_range = 14.0
	light.light_energy = 0.6
	level.add_child(light)
	var mimic: EntityMimic = entity._presence.mimic
	entity.copied_pieces = ["dining_chair"]
	entity.hand_chance = 1.0
	entity.roach_chance = 1.0
	entity.hand_hold_seconds = 2.0
	player.flashlight._set_on(true)
	player.global_position = Vector3(8, 0.05, 15.5)
	_aim(player, Vector3(8, 1.6, 10))
	entity.copy_furniture()
	for _i: int in 240:
		if mimic.copy != null:
			break
		await get_tree().process_frame
	if mimic.copy == null:
		print("no copy")
		return
	var place: Vector3 = mimic.copy.global_position
	var middle: Vector3 = place + Vector3.UP * 0.5
	# Straight on, with the original beside it.
	player.global_position = place + Vector3(0, 0.05, 3.2)
	for _i: int in 50:
		_aim(player, middle)
		await get_tree().process_frame
	await _save("20_beside")
	for _i: int in 50:
		_aim(player, middle)
		player.rotation.y += deg_to_rad(27.0)
		await get_tree().process_frame
	await _save("21_turned")
	for frame: int in 500:
		_aim(player, place + Vector3.UP * 0.3)
		await get_tree().process_frame
		if frame == 330:
			await _save("22_roaches_start")
	await _save("23_roaches")
	# Close: the hand comes.
	player.global_position = place + (player.global_position - place).normalized() * 1.1
	for _i: int in 60:
		_aim(player, place + Vector3(0, 0.0, 0.45))
		await get_tree().process_frame
	await _save("24_hand")


## The TV on in a dark room, then each image from one metre, early and late.
func _tv_pictures(level: Node3D, entity: Entity, player: PlayerController) -> void:
	var tv: Television = (load("res://scenes/props/furniture/living/tv_stand.tscn") as PackedScene).instantiate()
	tv.position = Vector3(9.5, 0, 22)
	level.add_child(tv)
	# Something in the room, for the image that looks into it.
	for piece: Array in [["living/floor_lamp", Vector3(11.5, 0, 26)], ["dining/dining_chair", Vector3(8, 0, 25.5)]]:
		var node: Node3D = (load("res://scenes/props/furniture/%s.tscn" % piece[0]) as PackedScene).instantiate()
		node.position = piece[1]
		level.add_child(node)
	entity.can_hunt = false
	entity.copies_furniture = false
	var haunt: EntityTv = entity._tv
	haunt.wait_left = 100000.0
	var middle: Vector3 = tv.position + Vector3(0, 1.1, 0)
	player.flashlight._set_on(false)
	player.global_position = tv.position + Vector3(1.2, 0.05, 4.5)
	haunt.chance = 0.0
	haunt._come_on(tv)
	for _i: int in 60:
		_aim(player, middle)
		await get_tree().process_frame
	await _save("30_tv_on")
	haunt.turn_off()
	entity.tv_image_seconds = 1.0
	var all: Array[TvImage] = haunt._images.duplicate()
	for image: TvImage in all:
		haunt._images = [image]
		player.global_position = tv.position + Vector3(0.1, 0.05, 1.0)
		player.velocity = Vector3.ZERO
		player.flashlight._set_on(image.name == &"Room")
		_aim(player, middle)
		haunt.chance = 1.0
		haunt._come_on(tv)
		for _i: int in 120:
			_aim(player, middle)
			await get_tree().process_frame
			if haunt.phase == EntityTv.Phase.IMAGE:
				break
		for frame: int in 50:
			_aim(player, middle)
			await get_tree().process_frame
			if frame == 5 or frame == 40:
				await _save("31_tv_%s_%d" % [image.name, frame])
		haunt.turn_off()
		entity._mind.sanity = 0.9
		for _i: int in 10:
			await get_tree().process_frame


## The figure in the dark as the player finds it, and one that stays in the light.
func _figure_pictures(entity: Entity, player: PlayerController, only: String = "") -> void:
	var figure: EntityFigure = entity._figure
	entity._presence._stay_left = 100000.0
	entity._presence._copy_left = 100000.0
	entity.figure_step_distance = 2.0
	entity.figure_lit_seconds = 100.0
	entity.figure_wait_seconds = 1000.0
	var shots: Array = [
		["hall", EntityFigure.Kind.HALL, Vector3(23.5, 4.85, 9)], ["hall_far", EntityFigure.Kind.HALL, Vector3(28.5, 0.05, 25)],
		["doorway", EntityFigure.Kind.DOORWAY, Vector3(23.5, 4.85, 9)], ["stairs", EntityFigure.Kind.STAIRS, Vector3(28.5, 0.05, 25)],
		["window", EntityFigure.Kind.WINDOW, Vector3(8, 0.05, 16)], ["window_up", EntityFigure.Kind.WINDOW, Vector3(8, 4.85, 22)],
	]
	for shot: Array in shots:
		if only != "" and shot[0] != only:
			continue
		figure.vanish()
		player.velocity = Vector3.ZERO
		player.global_position = shot[2]
		player.flashlight._set_on(false)
		for _try: int in 60:
			if figure.is_standing():
				break
			_aim(player, player.global_position + Vector3(0, 1.6, 0) + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 5.0)
			await get_tree().physics_frame
			figure._try_kind(shot[1], null)
			while figure._is_searching:
				await get_tree().physics_frame
		if not figure.is_standing():
			print("no place: ", shot[0])
			continue
		figure.will_stay = true
		var at: Vector3 = figure.global_position
		print("%s: figure %s, player %s, %.1f m" % [shot[0], at, player.global_position, at.distance_to(player.global_position)])
		for _i: int in 40:
			# A little to the side, so the aiming dot does not cover it.
			_aim(player, at + Vector3(0.0, 1.2, 0.0) + figure.global_basis.x * 0.9)
			await get_tree().process_frame
		await _save("f_%s_dark" % shot[0])
		if shot[0] != "window_up" and shot[0] != "stairs":
			player.flashlight._set_on(true)
			for _i: int in 25:
				_aim(player, at + Vector3(0.0, 1.2, 0.0) + figure.global_basis.x * 0.9)
				await get_tree().process_frame
			await _save("f_%s_lit" % shot[0])


## The kill in a dark room at three moments, with the flashlight on, in front of a wall,
## and with other brightness.
func _follow_pictures(level: Node3D, entity: Entity, player: PlayerController) -> void:
	var follower: EntityFollower = entity._follower
	var skin: ShaderMaterial = ((follower.get_node("Body/Face") as MeshInstance3D).mesh as QuadMesh).material
	var usual: Vector2 = Vector2(skin.get_shader_parameter("brightness"), follower._light_energy)
	entity.show_state = false
	entity.can_hunt = false
	entity._presence._stay_left = 100000.0
	entity._presence._copy_left = 100000.0
	# Name, times into it, flashlight, looking at, brightness of the face and the light.
	var shots: Array = [
		["dark", [0.05, 0.25, 0.5], false, Vector3(8, 1.6, 30), usual],
		["flashlight", [0.4], true, Vector3(8, 1.6, 30), usual],
		["dimmer", [0.4], false, Vector3(8, 1.6, 30), usual * 0.6],
		["brighter", [0.4], false, Vector3(8, 1.6, 30), usual * 1.7],
		["wall", [0.4], false, Vector3(0, 1.6, 16), usual],
	]
	for shot: Array in shots:
		entity._change_state(Entity.State.GONE)
		entity._state_time = -100000.0
		player.set_physics_process(true)
		player.velocity = Vector3.ZERO
		player.global_position = Vector3(8, 0.05, 16) if shot[0] != "wall" else Vector3(1.6, 0.05, 16)
		player.flashlight._set_on(shot[2])
		skin.set_shader_parameter("brightness", (shot[4] as Vector2).x)
		follower._light_energy = (shot[4] as Vector2).y
		if shot[0] == "wall":
			# Up against it.
			Input.action_press("move_forward")
		for _i: int in 60:
			_aim(player, shot[3])
			await get_tree().process_frame
		Input.action_release("move_forward")
		follower.phase = EntityFollower.Phase.FOLLOWING
		follower._must_kill = true
		follower._answer_turn()
		for time: float in shot[1]:
			while follower.is_striking() and entity.follow_strike_seconds - follower._strike_left < time:
				await get_tree().process_frame
			await _save("k_%s_%02d" % [shot[0], int(time * 100.0)])
		while follower.is_striking():
			await get_tree().process_frame
		print("%s: state %s" % [shot[0], Entity.State.keys()[entity.state]])
	skin.set_shader_parameter("brightness", usual.x)
	follower._light_energy = usual.y
	entity._change_state(Entity.State.GONE)
	entity._state_time = -100000.0
	await _figure_pictures(entity, player, "hall_far")
	await _figure_pictures(entity, player, "window")


## The TV on with nothing against it, then each image, the first time and three times
## more, from the same place.
func _tv_cost(level: Node3D, entity: Entity, player: PlayerController) -> void:
	var tv: Television = (load("res://scenes/props/furniture/living/tv_stand.tscn") as PackedScene).instantiate()
	tv.position = Vector3(9.5, 0.0, 22.0)
	level.add_child(tv)
	entity.show_state = false
	entity.can_hunt = false
	entity._presence._stay_left = 100000.0
	entity._presence._copy_left = 100000.0
	player.global_position = tv.position + Vector3(0, 0.05, 1.2)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var images: Array[TvImage] = entity._tv._images.duplicate()
	for image: TvImage in images:
		RenderingServer.viewport_set_measure_render_time(image.get_viewport_rid(), true)
	for _i: int in 120:
		_aim(player, tv.position + Vector3(0, 1.1, 0))
		await get_tree().process_frame
	for turn: int in 4:
		for image: TvImage in images:
			entity._tv.chance = 1.0
			entity._tv.wait_left = 100000.0
			entity.tv_scare_distance = 0.0
			entity._tv._images = [image]
			entity._tv._come_on(tv)
			for _i: int in 10:
				await get_tree().process_frame
			var plain: String = await _measure(30, null)
			tv.interact(player)
			while entity._tv.phase != EntityTv.Phase.IMAGE:
				await get_tree().process_frame
			var shown: String = await _measure(26, image)
			print("COST %s time %d | TV on: %s | image: %s" % [image.name, turn + 1, plain, shown])
			while entity._tv.phase != EntityTv.Phase.OFF:
				await get_tree().process_frame
	entity._tv._images = images


func _measure(frames: int, image: TvImage) -> String:
	var gaps: Array[float] = []
	var work: Array[float] = []
	var screen: RID = get_viewport().get_viewport_rid()
	var last: int = Time.get_ticks_usec()
	for _i: int in frames:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		gaps.append((now - last) / 1000.0)
		last = now
		var gpu: float = RenderingServer.viewport_get_measured_render_time_gpu(screen)
		if image != null:
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(image.get_viewport_rid())
		work.append(gpu)
	gaps.sort()
	work.sort()
	return "frame %.1f worst %.1f ms, gpu %.1f worst %.1f ms" % [gaps[frames / 2], gaps[-1], work[frames / 2], work[-1]]


func _house_pictures(level: Node3D, entity: Entity, player: PlayerController) -> void:
	entity.can_hunt = false
	entity.copies_furniture = false
	entity.uses_tv = false
	entity._presence.leave()
	entity._presence._stay_left = 100000.0
	entity.house_fridge_farthest = 80.0
	entity.house_lamps_dark_seconds = 6.0
	entity._mind.sanity = 0.4
	# The study door, seen from the great room with the flashlight on it.
	var study: Door
	var others: PackedStringArray = []
	for door: Door in entity._navigation.doors:
		if door.name == &"Door_Study_to_GreatRoom":
			study = door
		else:
			others.append(String(door.name))
	entity.house_leaves_alone = others
	player.global_position = Vector3(4.9, 0.05, 19.0)
	player.flashlight._set_on(true)
	entity.stir_house(&"DoorOpens")
	for frame: int in 300:
		_aim(player, study.global_position + Vector3(0.45, 1.2, 0.0))
		await get_tree().process_frame
		if frame == 20:
			await _save("40_door_shut")
	await _save("41_door_ajar")
	entity.house_leaves_alone = PackedStringArray()
	# The fridge that is placed in the kitchen, found open in the dark.
	player.flashlight._set_on(false)
	var fridges: Array[Node] = level.find_children("*", "Fridge", true, false)
	if fridges.is_empty():
		print("no fridge is placed")
	else:
		var fridge: Fridge = fridges[0] as Fridge
		entity.stir_house(&"Fridge")
		for _i: int in 200:
			await get_tree().process_frame
		print("fridge open: ", fridge.is_open)
		player.global_position = fridge.global_position + fridge.global_basis.z * 4.5 + fridge.global_basis.x * 1.5 + Vector3.UP * 0.05
		for _i: int in 40:
			_aim(player, fridge.global_position + Vector3.UP * 1.0)
			await get_tree().process_frame
		await _save("42_fridge_in_the_dark")
		fridge.close_door()
	# Lamps in the great room going out toward the player.
	var lamps: Array[LightFixture] = []
	for at: Vector3 in [Vector3(11.5, 0.8, 28), Vector3(9, 0.8, 24), Vector3(6.5, 0.8, 20)]:
		var lamp: LightFixture = (load("res://scenes/props/lights/table_lamp.tscn") as PackedScene).instantiate()
		lamp.position = at
		level.add_child(lamp)
		lamp.set_on(true)
		lamps.append(lamp)
	player.global_position = Vector3(13.5, 0.05, 31.5)
	entity._mind.sanity = 0.4
	entity.stir_house(&"Lamps")
	var out: Array[int] = [0]
	entity.house_lamp_went_out.connect(func(_lamp: LightFixture) -> void: out[0] += 1)
	var saved: int = -1
	for frame: int in 600:
		_aim(player, Vector3(8.5, 0.6, 23.0))
		await get_tree().process_frame
		if frame >= 20 and out[0] > saved and saved < 3:
			saved = out[0]
			await _save("43_lamps_%d_out" % out[0])
	var back: bool = lamps[0].is_lit() and lamps[1].is_lit() and lamps[2].is_lit()
	print("lamps back: ", back)
	await _save("44_lamps_back")


## Puts it at a cover, hidden or shown, without waiting for it to get there.
func _put_stalker(entity: Entity, cover: EntityStalker.Cover, shown: bool) -> void:
	var stalker: EntityStalker = entity._stalker
	var eye: Vector3 = entity._senses.player_eyes()
	stalker.vanish()
	stalker._cover = cover
	stalker._begin(cover.kind, stalker._peek_place(cover, eye) if shown else stalker._hide_place(cover, eye),
			stalker._peek_stance(cover) if shown else stalker._hide_stance(cover))
	stalker.phase = EntityStalker.Phase.SHOWING if shown else EntityStalker.Phase.HIDING
	stalker._show_left = 100000.0
	stalker._pause_left = 100000.0
	stalker.wait_left = 100000.0


## What watches outside: by a trunk, in the grass, at the corner of the barn, a decoy, and
## the end. Then how long the frames take with it out there and without.
func _outside_pictures(entity: Entity, player: PlayerController) -> void:
	var stalker: EntityStalker = entity._stalker
	entity.show_state = false
	(entity.get_node("Screen/State") as Label).visible = false
	entity.can_hunt = false
	entity.stalk_spot_seconds = 100000.0
	entity.stalk_give_up_seconds = 100000.0
	entity._presence._stay_left = 100000.0
	entity._presence._copy_left = 100000.0
	var screen: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(screen, true)
	# Name, where the player stands, the cover (a trunk near this point, a place in the
	# grass, or the corner of a building with its wall), and how far away it may be.
	var shots: Array = [
		["trees", Vector3(20, 0.05, -122), Vector3(22, 0, -150), EntityStalker.Kind.TREES],
		["trees_far", Vector3(20, 0.05, -105), Vector3(22, 0, -150), EntityStalker.Kind.TREES],
		["orchard", Vector3(-95, 0.05, 100), Vector3(-108, 0, 108), EntityStalker.Kind.TREES],
		["grass", Vector3(81, 0.05, 100), Vector3(93, -0.02, 101), EntityStalker.Kind.GRASS],
		["barn", Vector3(95, 0.05, -58), Vector3(106, 0, -45), EntityStalker.Kind.CORNER],
	]
	for shot: Array in shots:
		player.global_position = shot[1]
		player.velocity = Vector3.ZERO
		var cover: EntityStalker.Cover
		if shot[3] == EntityStalker.Kind.GRASS:
			cover = EntityStalker.Cover.new()
			cover.kind = EntityStalker.Kind.GRASS
			cover.at = shot[2]
		else:
			for other: EntityStalker.Cover in stalker._covers:
				if other.kind != shot[3] or (shot[3] == EntityStalker.Kind.CORNER and (other.is_round or other.wall != Vector3(0, 0, 1))):
					continue
				if cover == null or other.at.distance_to(shot[2]) < cover.at.distance_to(shot[2]):
					cover = other
		print("%s: cover at %s, %.0f m from the player" % [shot[0], cover.at, cover.at.distance_to(shot[1])])
		for light: bool in [false, true]:
			player.flashlight._set_on(light)
			for shown: bool in [false, true]:
				for frame: int in 50:
					_aim(player, cover.at + Vector3.UP * 1.3)
					if frame == 2:
						_put_stalker(entity, cover, shown)
					await get_tree().process_frame
				if shot[0] == "grass" and not shown:
					# Moving through it, low.
					stalker.phase = EntityStalker.Phase.MOVING
					stalker._goal = cover
					for _i: int in 20:
						await get_tree().process_frame
				await _save("o_%s_%s_%s" % [shot[0], "light" if light else "dark", "shown" if shown else "hidden"])
				print("%s %s %s: %s" % [shot[0], "light" if light else "dark", "shown" if shown else "hidden", stalker.describe()])
		if shot[0] == "trees":
			player.flashlight._set_on(false)
			print("with it out there: " + await _measure(120, null))
			stalker.vanish()
			print("without it: " + await _measure(120, null))
	# A decoy in the open.
	player.global_position = Vector3(-95, 0.05, 50)
	player.flashlight._set_on(false)
	stalker.vanish()
	for frame: int in 40:
		_aim(player, Vector3(-95, 1.3, 28))
		if frame == 2:
			stalker._begin(EntityStalker.Kind.DECOY, Vector3(-95, -0.02, 28), EntityStalker.HEIGHT)
			stalker.phase = EntityStalker.Phase.DECOY
		await get_tree().process_frame
	await _save("o_decoy_dark")
	player.flashlight._set_on(true)
	for frame: int in 30:
		await get_tree().process_frame
	await _save("o_decoy_light")
	player.flashlight._set_on(false)
	stalker.vanish()
	# Standing in the open, as it is caught in view on its way, and then the end.
	for frame: int in 40:
		_aim(player, Vector3(-95, 1.3, 38))
		if frame == 2:
			stalker._begin(EntityStalker.Kind.OPEN, Vector3(-95, -0.02, 38), EntityStalker.HEIGHT)
			stalker.phase = EntityStalker.Phase.HIDING
			stalker._pause_left = 100000.0
		await get_tree().process_frame
	await _save("o_open_12m")
	stalker.vanish()
	entity.strike_player()
	for time: float in [0.1, 0.4]:
		while entity._follower.is_striking() and entity.follow_strike_seconds - entity._follower._strike_left < time:
			await get_tree().process_frame
		await _save("o_kill_%02d" % int(time * 100.0))
	while entity._follower.is_striking():
		await get_tree().process_frame
	print("the end: state %s" % Entity.State.keys()[entity.state])


## The chase from the well: over the rim, and the view from inside as the door shuts.
func _well_pictures(level: Node3D, entity: Entity, player: PlayerController) -> void:
	var navigation: EntityNavigation = entity.get_node("Navigation")
	while not navigation.is_outdoors_ready:
		await get_tree().physics_frame
	var door: Door = level.find_child("Door_Outside_to_BackHall", true, false) as Door
	var well: Node3D = level.find_child("Well", true, false) as Node3D
	player.global_position = Vector3(21.6, 0.05, -16.2)
	player.flashlight._set_on(true)
	for _i: int in 30:
		_aim(player, well.global_position + Vector3.UP * 0.8)
		await get_tree().physics_frame
	entity.chase_from_well()
	var events: Array[String] = []
	entity.came_out_of_well.connect(func(_p: Vector3) -> void: events.append("out"))
	entity.well_chase_reached_door.connect(func(_d: Door) -> void: events.append("shutting"))
	entity.door_hit.connect(func(_d: Door) -> void: events.append("hit"))
	entity.caught.connect(func() -> void: events.append("caught"))
	for frame: int in 170:
		_aim(player, entity.global_position + Vector3.UP * 0.3)
		await get_tree().physics_frame
		if frame in [70, 105, 135]:
			await _save("w_well_%d" % frame)
		if events.has("out"):
			break
	await _save("w_out")
	# The run to the back door, in at a sprint, round, and the door shut.
	var approach: Vector3 = door.to_global(Vector3(door.width * 0.5, 0.0, -1.1))
	var within: Vector3 = door.to_global(Vector3(door.width * 0.5, 0.0, 1.7))
	var points: PackedVector3Array = navigation.path(navigation.closest(player.global_position), navigation.closest(approach))
	var next: int = 1
	var stage: int = 0
	var wait: float = 0.0
	var shots: int = 0
	var since: int = 0
	for frame: int in 1500:
		await get_tree().physics_frame
		var here: Vector3 = player.global_position
		match stage:
			0:
				var left: float = player.sprint_speed / 60.0
				while left > 0.0 and next < points.size():
					var to := Vector3(points[next].x, here.y, points[next].z)
					var gap: float = here.distance_to(to)
					if gap > left:
						here = here.move_toward(to, left)
						break
					here = to
					left -= gap
					next += 1
				_aim(player, Vector3(approach.x, 1.5, approach.z + 3.0))
				if frame == 60:
					# A look over the shoulder on the way.
					_aim(player, entity.global_position + Vector3.UP * 0.3)
					await _save("w_behind")
				if next >= points.size():
					stage = 1
					door.interact(player)
			1:
				if door.degrees_left() < 45.0:
					stage = 2
			2:
				here = here.move_toward(Vector3(within.x, here.y, within.z), player.sprint_speed / 60.0)
				if Vector2(here.x - within.x, here.z - within.z).length() < 0.05:
					stage = 3
					wait = 0.4
			3:
				wait -= 1.0 / 60.0
				_aim(player, door.to_global(Vector3(door.width * 0.5, 0.9, -2.0)))
				if wait <= 0.0:
					stage = 4
					await _save("w_turned")
					door.interact(player)
			4:
				_aim(player, door.to_global(Vector3(door.width * 0.5, 0.9, -2.0)))
				since += 1
				if since in [8, 18, 28] :
					await _save("w_shutting_%d" % since)
				if events.has("hit"):
					shots += 1
					if shots in [1, 4, 40]:
						await _save("w_hit_%d" % shots)
					if shots > 60:
						break
		player.global_position = here
		player.velocity = Vector3.ZERO
		if events.has("caught"):
			print("caught")
			break
	print("events %s" % [events])


## The Crawler's model on the hunting body: coming down the upstairs hall in the flashlight,
## staggered by shots, and from the side under a plain lamp.
func _crawler_pictures(level: Node3D, entity: Entity, player: PlayerController) -> void:
	entity.only_form = &"Crawler"
	entity.show_state = false
	var crawler: EntityCrawler = entity.get_node("Forms/Crawler")
	crawler.lunge_wait_shortest = 1000.0
	crawler.lunge_wait_longest = 1000.0
	crawler.light_drives_back = false
	crawler.light_slowdown = 1.0
	player.global_position = Vector3(23.5, 4.85, 9)
	player.flashlight._set_on(true)
	await _frames(60)
	await _put_crawler(entity, Vector3(32.0, 4.8, 9))
	var staggered: int = -1
	for frame: int in 400:
		player.flashlight.charge = 1.0
		_aim(player, entity.global_position + Vector3.UP * 0.4)
		await get_tree().physics_frame
		if frame == 30 or frame == 50:
			await _save("c_chase_%d" % frame)
		var gap: float = entity.global_position.distance_to(player.global_position)
		if staggered < 0 and gap < 3.4:
			entity.stagger(entity.global_position)
			staggered = frame
		if staggered >= 0 and (frame == staggered + 12 or frame == staggered + 60):
			await _save("c_staggered_%d" % (frame - staggered))
		if staggered >= 0 and frame > staggered + 70:
			break
	print("crawler: chase speed %.2f, staggered at frame %d, floor offset %.3f, body y %.3f" % [crawler.chase_speed, staggered, entity._senses.floor_offset(), entity._body.position.y])
	# From the side, under a lamp that goes along with it.
	player.flashlight._set_on(false)
	await _put_crawler(entity, Vector3(33.0, 4.8, 9))
	var lamp: OmniLight3D = OmniLight3D.new()
	level.add_child(lamp)
	lamp.omni_range = 5.0
	lamp.light_energy = 1.2
	var side: Camera3D = Camera3D.new()
	level.add_child(side)
	side.fov = 50.0
	side.make_current()
	for frame: int in 110:
		var middle: Vector3 = entity.global_position + Vector3.UP * 0.35
		lamp.global_position = middle + Vector3.UP * 1.3
		side.look_at_from_position(middle + Vector3(0.0, 0.3, 1.5), middle)
		await get_tree().physics_frame
		if frame in [40, 46, 52, 58]:
			await _save("c_side_%d" % frame)
		if entity.global_position.distance_to(player.global_position) < 3.0:
			break
	entity.fade_away()
	side.queue_free()
	lamp.queue_free()


## The dark smoke on each form: hunting in the flashlight, and from the side in a lit room. -- --smoke
func _smoke_pictures(level: Node3D, entity: Entity, player: PlayerController) -> void:
	entity.show_state = false
	entity._state_label.visible = false
	for form_name: String in ["Crawler", "TallOne", "StillOne"]:
		var form: EntityForm = entity.get_node("Forms/" + form_name)
		entity.only_form = StringName(form_name)
		for setting: String in ["lunge_wait_shortest", "lunge_wait_longest"]:
			if setting in form:
				form.set(setting, 1000.0)
		form.light_drives_back = false
		form.light_slowdown = 1.0
		var middle_height: float = minf(form.eye_height, 1.5) * 0.6
		player.global_position = Vector3(23.5, 4.85, 9)
		player.flashlight._set_on(true)
		await _frames(30)
		await _put_crawler(entity, Vector3(32.0, 4.8, 9), form)
		for frame: int in 150:
			player.flashlight.charge = 1.0
			# The Still One only moves unseen: looked away from at first, then caught in the beam.
			var aside: float = 2.5 if form_name == "StillOne" and frame < 60 else 0.0
			_aim(player, entity.global_position + Vector3.UP * middle_height)
			player.rotation.y += aside
			await get_tree().physics_frame
			if frame in [8, 40, 75, 100]:
				await _save("s_%s_beam_%d" % [form_name, frame])
			if entity.global_position.distance_to(player.global_position) < 2.6:
				await _save("s_%s_beam_near" % form_name)
				break
		print("smoke %s: shown %.2f, wisps %.2f, swirl %.2f by %.2f" % [form_name, entity._shadow.swirl.get_shown(), entity._shadow.wisps.get_amount(), entity._shadow.swirl.radius, entity._shadow.swirl.height])
		# From the side, under a lamp that goes along with it.
		player.flashlight._set_on(false)
		player.global_position = Vector3(23.5, 4.85, 9)
		await _put_crawler(entity, Vector3(33.0, 4.8, 9), form)
		var lamp: OmniLight3D = OmniLight3D.new()
		level.add_child(lamp)
		lamp.omni_range = 6.0
		lamp.light_energy = 1.2
		var side: Camera3D = Camera3D.new()
		level.add_child(side)
		side.fov = 75.0
		side.make_current()
		var tall: float = form.shadow_height
		var back: float = clampf(tall * 0.8, 1.6, 2.6)
		for frame: int in 100:
			# A little behind it, so the wisps it leaves are in the picture.
			var middle: Vector3 = entity.global_position + Vector3(0.7, tall * 0.5, 0.0)
			lamp.global_position = entity.global_position + Vector3(0.0, minf(tall + 0.6, 3.3), 0.8)
			side.look_at_from_position(middle + Vector3(0.0, 0.1, back), middle)
			await get_tree().physics_frame
			if frame in [8, 45, 70]:
				await _save("s_%s_side_%d" % [form_name, frame])
			if entity.global_position.distance_to(player.global_position) < 3.0:
				break
		entity.fade_away()
		await _frames(20)
		await _save("s_%s_side_fading" % form_name)
		side.queue_free()
		lamp.queue_free()
		await _frames(90)
	# What it costs: the same hunting body in view, held in place, with the smoke and without.
	player.global_position = Vector3(23.5, 4.85, 9)
	player.flashlight._set_on(true)
	await _put_crawler(entity, Vector3(27.5, 4.8, 9), entity.get_node("Forms/Crawler"))
	for with_smoke: bool in [true, false]:
		entity.uses_shadow = with_smoke
		var calls: float = 0.0
		var spent: float = 0.0
		var started: int = 0
		for frame: int in 240:
			entity.stagger()
			player.flashlight.charge = 1.0
			_aim(player, entity.global_position + Vector3.UP * 0.4)
			await get_tree().process_frame
			if frame == 120:
				started = Time.get_ticks_usec()
			if frame >= 120:
				calls = maxf(calls, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		spent = (Time.get_ticks_usec() - started) / 120000.0
		print("smoke cost, %s: %d draw calls, %.2f ms a frame" % ["with" if with_smoke else "without", int(calls), spent])


## The stand-off: the player in a lit lamp's light, it waiting in the dark beyond. -- --standoff
func _standoff_pictures(lamp: LightFixture, entity: Entity, player: PlayerController) -> void:
	entity.show_state = false
	entity._state_label.visible = false
	entity.only_form = &"Crawler"
	entity.lamp_pop_chance = 0.0
	lamp.set_on(true)
	var from: Vector3 = Vector3(8, 0.05, 21.5)
	player.global_position = from
	player.flashlight._set_on(false)
	await _frames(30)
	await _put_crawler(entity, Vector3(8, 0, 30.5), entity.get_node("Forms/Crawler"))
	entity._mind.sanity = 0.0
	var broke: Array[int] = [-1]
	entity.lamp_standoff_broke.connect(func(_l: LightFixture) -> void: broke[0] = 0)
	for frame: int in 60 * 16:
		player.global_position = from
		player.velocity = Vector3.ZERO
		_aim(player, entity.global_position + Vector3.UP * 0.5)
		if frame > 300 and frame < 420:
			# A look with the flashlight, to show where it waits.
			player.flashlight._set_on(true)
			player.flashlight.charge = 1.0
		elif player.flashlight.is_on:
			player.flashlight._set_on(false)
		await get_tree().physics_frame
		if frame in [120, 124, 128, 240, 380, 400, 600, 604, 608, 700, 704]:
			await _save("o_wait_%d" % frame)
		if broke[0] >= 0:
			broke[0] += 1
			if broke[0] in [2, 30, 60]:
				await _save("o_after_pop_%d" % broke[0])
			if broke[0] > 60:
				break
	print("standoff: waits %.1f m from the player, sanity %.2f, standing off %s" % [entity.distance_to_player(), entity.get_sanity(), entity.is_standing_off])
	entity.fade_away()


func _put_crawler(entity: Entity, at: Vector3, form: EntityForm = null) -> void:
	entity.fade_away()
	entity._mind.sanity = 1.0
	entity.state = Entity.State.GONE
	entity._state_time = -100000.0
	await _frames(20)
	entity._mover.stop()
	entity.global_position = entity._navigation.closest(at)
	entity.is_physical = true
	entity._fear_left = 0.0
	if form != null:
		entity._use_form(form)
	entity._body.gather()
	entity._mover.doors_moved_by_others()
	entity.form.begin(entity)
	entity._forget_shots()
	entity._start_chase()


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame


## It comes up the hatch's ladder and at the player in the attic: -- --attic
func _attic_pictures(level: Node3D, entity: Entity, player: PlayerController) -> void:
	var navigation: EntityNavigation = entity._navigation
	var hatch: AtticHatch = level.find_child("AtticHatch", true, false) as AtticHatch
	hatch.open()
	await _frames(int((hatch.swing_seconds + hatch.ladder_seconds) * 60.0) + 20)
	for _i: int in 3000:
		if navigation.is_attic_known:
			break
		OS.delay_msec(2)
		await get_tree().physics_frame
	print("attic: known %s, worked out in %.2f s after the house (%.2f s), the map took %.0f ms" % [navigation.is_attic_known, navigation.attic_bake_seconds, navigation.bake_seconds, navigation.attic_swap_msec])
	for form_name: String in ["Crawler", "TallOne"]:
		entity.only_form = StringName(form_name)
		var form: EntityForm = entity.get_node("Forms/" + form_name)
		form.light_drives_back = false
		form.light_slowdown = 1.0
		if form is EntityCrawler:
			(form as EntityCrawler).lunge_wait_shortest = 1000.0
			(form as EntityCrawler).lunge_wait_longest = 1000.0
		player.global_position = Vector3(47.0, 8.62, 12.6)
		player.velocity = Vector3.ZERO
		player.flashlight._set_on(true)
		entity.fade_away()
		entity._mind.sanity = 1.0
		entity.state = Entity.State.GONE
		entity._state_time = -100000.0
		await _frames(20)
		entity._use_form(form)
		entity._mover.stop()
		entity.global_position = navigation.closest(Vector3(46.0, 4.8, 11.9))
		entity.is_physical = true
		entity._fear_left = 0.0
		entity._body.gather()
		entity.form.begin(entity)
		entity._forget_shots()
		entity._start_chase()
		var taken: Dictionary = {}
		for frame: int in 60 * 30:
			player.flashlight.charge = 1.0
			var on_ladder: bool = navigation.hatch_at(entity.global_position) != null
			var target: Vector3 = entity.global_position + Vector3.UP * minf(entity.form.eye_height, 1.2)
			if not navigation.is_up(entity.global_position):
				target = hatch.global_position + Vector3(0.6, 0.2, 0.0)
			_aim(player, target)
			await get_tree().physics_frame
			var gap: float = entity.global_position.distance_to(player.global_position)
			var moment: String = ""
			if on_ladder and entity.global_position.y > 7.4:
				moment = "ladder"
			elif navigation.is_in_attic(entity.global_position) and gap < 4.5 and gap > 3.0:
				moment = "attic_far"
			elif navigation.is_in_attic(entity.global_position) and gap < 2.6:
				moment = "attic_near"
			if moment != "" and not taken.has(moment):
				taken[moment] = true
				await _save("a_%s_%s" % [form_name.to_lower(), moment])
			if entity.state == Entity.State.CAUGHT or taken.size() == 3:
				break
		print("attic: %s pictures %s, ends %s" % [form_name, taken.keys(), entity.global_position])
		entity.state = Entity.State.GONE


## It waits inside a wardrobe as the player opens it: -- --memory
func _memory_pictures(level: Node3D, entity: Entity, player: PlayerController) -> void:
	var wardrobe: Node3D = null
	for node: Node in level.find_children("*", "Node3D", true, false):
		if node.scene_file_path.ends_with("wardrobe.tscn"):
			wardrobe = node as Node3D
			break
	if wardrobe == null:
		wardrobe = (load("res://scenes/props/furniture/bedroom/wardrobe.tscn") as PackedScene).instantiate()
		wardrobe.name = "Wardrobe"
		wardrobe.position = Vector3(8, 0, 14)
		level.add_child(wardrobe)
	print("memory: the wardrobe is %s at %s" % [level.get_path_to(wardrobe), wardrobe.global_position])
	var events: Array[String] = []
	entity.waited_inside.connect(func(_place: Node3D) -> void: events.append("inside"))
	entity.hiding_door_slammed.connect(func(_place: Node3D) -> void: events.append("slam"))
	entity._mind.sanity = 1.0
	entity.hiding_wait_show_seconds = 0.6
	player.global_position = wardrobe.to_global(Vector3(0.0, 0.05, 2.0))
	player.velocity = Vector3.ZERO
	player.flashlight._set_on(true)
	entity.remember_hiding_place(wardrobe, 3)
	await _frames(70)
	var armed: bool = entity.wait_inside(wardrobe)
	for door_name: String in ["DoorLeft", "DoorRight"]:
		(wardrobe.get_node(door_name) as Door).interact(player)
	var shown: int = -1
	var slammed: int = -1
	for frame: int in 240:
		_aim(player, wardrobe.to_global(Vector3(0.0, 1.5, 0.0)))
		player.flashlight.charge = 1.0
		await get_tree().physics_frame
		if shown < 0 and events.has("inside"):
			shown = frame
		if slammed < 0 and events.has("slam"):
			slammed = frame
		if shown >= 0 and frame == shown + 14:
			await _save("m_inside_14")
		if shown >= 0 and frame == shown + 32:
			await _save("m_inside_32")
		if slammed >= 0 and frame == slammed + 5:
			await _save("m_slam_5")
		if slammed >= 0 and frame == slammed + 40:
			await _save("m_shut")
			break
	print("memory: waited %s, shown at frame %d, slammed at %d, sanity %.2f, state %s" % [armed, shown, slammed, entity.get_sanity(), entity.state])
	for door_name: String in ["DoorLeft", "DoorRight"]:
		(wardrobe.get_node(door_name) as Door).interact(player)
	for frame: int in 100:
		_aim(player, wardrobe.to_global(Vector3(0.0, 1.4, 0.0)))
		await get_tree().physics_frame
	await _save("m_empty_scratched")
	print("memory: opened again %s, scratch marks %s" % [events, wardrobe.get_node_or_null("EntityScratches") != null])
