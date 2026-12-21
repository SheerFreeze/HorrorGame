extends Node
## Saves pictures of the entity in the real level, seen by the player's own camera.
## Run with a window: godot --max-fps 60 --path . res://tests/entity_pictures.tscn -- --out=<folder>
## With --copy after it, only the copy of a piece of furniture.
## With --tv instead, only the TV and every image on it.
## It always stops by itself after 55 seconds, so a fault never leaves it drawing.

var _out: String = "user://"
var _only_copy: bool = false
var _only_tv: bool = false


func _ready() -> void:
	get_tree().create_timer(55.0).timeout.connect(get_tree().quit.bind(1))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
		_only_copy = _only_copy or argument == "--copy"
		_only_tv = _only_tv or argument == "--tv"
	_run.call_deferred()


func _run() -> void:
	var level: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var entity: Entity = level.get_node("Entity")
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
	if _only_copy or _only_tv:
		if _only_copy:
			await _copy_pictures(level, entity, player)
		else:
			await _tv_pictures(level, entity, player)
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
