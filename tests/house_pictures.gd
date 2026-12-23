extends Node
## Saves pictures of the outside of the house in the real level, under a plain lamp: the back wall with its beds and ivy,
## the back door, the front walk and door, and the mudroom walk.
## the roof from the ground, and the dining room.
## Run with a window: godot --max-fps 60 --path . res://tests/house_pictures.tscn -- --out=<folder> [--only=roof,back]   (or dining, shelves, room, cabinets) [--scene=res://...] [--siding=r,g,b]
## It always stops by itself after 90 seconds, so a fault never leaves it drawing.

var _out: String = "user://"
var _only: String = ""
var _scene: String = "res://scenes/main.tscn"
## Another colour for the siding, over the one it has (each part 1 leaves it as it is).
var _siding: String = ""


func _ready() -> void:
	get_tree().create_timer(90.0).timeout.connect(get_tree().quit.bind(1))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
		if argument.begins_with("--only="):
			_only = argument.trim_prefix("--only=")
		if argument.begins_with("--scene="):
			_scene = argument.trim_prefix("--scene=")
		if argument.begins_with("--siding="):
			_siding = argument.trim_prefix("--siding=")
	_run.call_deferred()


func _run() -> void:
	var level: Node3D = (load(_scene) as PackedScene).instantiate()
	var entity: Entity = level.get_node_or_null("Entity") as Entity
	if entity != null:
		entity.can_hunt = false
		entity.can_haunt = false
		entity.show_state = false
	# A key pressed by the person at the PC must not pause it.
	level.get_node("PauseMenu").free()
	get_tree().current_scene = null
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	if _siding != "":
		var walls: MeshInstance3D = level.find_child("HouseSiding", true, false) as MeshInstance3D
		var parts: PackedFloat64Array = _siding.split_floats(",")
		var paint: StandardMaterial3D = walls.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
		paint.albedo_color = Color(parts[0], parts[1], parts[2])
		walls.material_override = paint
	await _frames(120)
	var player: PlayerController = level.get_node("Player")
	player.flashlight.black_out(60.0)
	var lamp: OmniLight3D = OmniLight3D.new()
	level.add_child(lamp)
	lamp.omni_range = 22.0
	lamp.light_energy = 2.2
	var view: Camera3D = Camera3D.new()
	level.add_child(view)
	view.fov = 60.0
	view.make_current()
	# Pictures with no lamp are lit by this one, held where the player holds the flashlight.
	var torch: SpotLight3D = SpotLight3D.new()
	view.add_child(torch)
	torch.position = Vector3(0.2, -0.25, 0.0)
	torch.spot_range = 25.0
	torch.spot_angle = 24.0
	torch.light_energy = 5.0
	torch.shadow_enabled = true
	# The level comes up out of black over a few seconds: pictures taken before that are black.
	await _frames(300)
	# name, where the camera stands, what it looks at, where the lamp hangs (left out: the flashlight)
	var shots: Array = [
		["house_game_back_corner", Vector3(-7.5, 1.65, -8.5), Vector3(2.0, 3.2, 0.5), Vector3(-3.0, 4.0, -6.0)],
		["house_game_back_door", Vector3(24.5, 1.65, -8.0), Vector3(20.3, 1.6, -0.5), Vector3(22.0, 3.5, -6.0)],
		["house_game_window", Vector3(26.0, 1.65, -3.2), Vector3(27.8, 2.1, 0.0), Vector3(26.5, 2.5, -3.0)],
		["house_game_front_walk", Vector3(31.6, 1.65, 50.0), Vector3(30.6, 1.2, 40.0), Vector3(31.0, 4.0, 46.0)],
		["house_game_front_door", Vector3(27.5, 1.65, 37.6), Vector3(31.2, 2.0, 32.2), Vector3(29.5, 2.8, 36.5)],
		["house_game_mudroom_walk", Vector3(72.5, 1.65, 30.0), Vector3(64.5, 1.2, 27.4), Vector3(69.5, 4.0, 29.0)],
		["house_game_roof_back_corner", Vector3(-9.0, 1.65, -11.0), Vector3(3.0, 9.0, 2.0), Vector3(-4.0, 8.0, -6.0)],
		["house_game_roof_front", Vector3(22.0, 1.65, 54.0), Vector3(28.0, 10.0, 32.0), Vector3(27.0, 11.0, 44.0)],
		["house_game_roof_chimney", Vector3(4.0, 1.65, 46.0), Vector3(11.4, 13.0, 30.9), Vector3(9.0, 13.0, 38.0)],
		["house_game_roof_porch", Vector3(-16.0, 1.65, 50.0), Vector3(0.0, 3.6, 36.0), Vector3(-10.0, 6.5, 43.0)],
		["house_game_roof_porch_eave", Vector3(-10.5, 1.65, 44.0), Vector3(-6.5, 3.9, 39.0), Vector3(-9.5, 3.0, 42.0)],
		["house_game_dining_room", Vector3(35.0, 1.65, 8.4), Vector3(30.2, 0.7, 5.0), Vector3(32.0, 2.9, 7.4)],
		["house_game_dining_chair", Vector3(33.0, 1.55, 8.5), Vector3(32.1, 0.7, 6.9), Vector3(33.4, 2.4, 8.4)],
		["house_game_shelves_pantry", Vector3(49.0, 1.65, 12.9), Vector3(49.0, 1.0, 17.2), Vector3(49.0, 2.8, 13.6)],
		["house_game_shelves_pantry_left", Vector3(50.4, 1.65, 14.0), Vector3(45.7, 0.95, 14.8), Vector3(49.0, 2.8, 14.4)],
		["house_game_shelves_cellar", Vector3(17.6, -1.05, 11.2), Vector3(16.6, -1.7, 7.6), Vector3(17.0, -0.5, 10.6)],
		["house_game_room_wake", Vector3(13.4, 6.45, 4.4), Vector3(17.2, 5.5, 2.0), Vector3(14.4, 7.6, 3.6)],
		["house_game_bedroom_from_door", Vector3(16.9, 6.45, 9.2), Vector3(11.0, 6.0, 1.0), Vector3(12.8, 7.6, 5.8)],
		["house_game_bedroom_to_door", Vector3(11.2, 6.45, 1.4), Vector3(16.6, 6.1, 9.0), Vector3(12.8, 7.6, 5.8)],
		["house_game_bedroom_window", Vector3(12.2, 6.45, 4.6), Vector3(13.9, 6.4, 0.0), Vector3(12.4, 7.6, 4.4)],
		["house_game_bedroom_closet", Vector3(12.0, 6.45, 7.4), Vector3(8.9, 5.9, 3.7), Vector3(11.4, 7.6, 6.4)],
		["house_game_bedroom_torch_door", Vector3(13.4, 6.0, 3.4), Vector3(17.5, 6.0, 8.4)],
		["house_game_bedroom_torch_corner", Vector3(14.2, 6.45, 6.0), Vector3(8.2, 5.6, 9.6)],
		["house_game_room_left_hall", Vector3(12.6, 6.45, 13.6), Vector3(9.6, 6.1, 10.3), Vector3(11.0, 7.6, 12.6)],
		["house_game_room_study", Vector3(5.6, 1.65, 6.2), Vector3(10.0, 1.2, 3.2), Vector3(6.8, 3.2, 4.4)],
		["house_game_room_great", Vector3(12.6, 1.65, 15.6), Vector3(9.4, 1.2, 12.0), Vector3(11.4, 3.2, 14.6)],
		["house_game_room_sideboard", Vector3(28.6, 1.65, 2.9), Vector3(31.0, 1.0, 0.2), Vector3(29.6, 3.0, 2.8)],
		["house_game_room_cellar_shelf", Vector3(22.6, -1.05, 28.6), Vector3(20.8, -1.7, 31.9), Vector3(21.6, -0.5, 29.4)],
		["house_game_cabinets_kitchen", Vector3(53.0, 1.65, 9.6), Vector3(56.4, 1.2, 5.2), Vector3(54.0, 3.2, 8.0)],
		["house_game_cabinets_island", Vector3(48.6, 1.65, 9.8), Vector3(51.0, 0.8, 6.6), Vector3(49.8, 3.2, 9.4)],
		["house_game_cabinets_china", Vector3(26.4, 1.65, 3.6), Vector3(24.7, 1.3, 0.3), Vector3(25.8, 3.0, 2.8)],
		["house_game_cabinets_study", Vector3(3.4, 1.65, 3.6), Vector3(1.2, 1.0, 0.8), Vector3(3.0, 3.0, 2.8)],
		["house_game_cabinets_linen", Vector3(41.2, 6.45, 3.4), Vector3(42.0, 6.0, 0.3), Vector3(41.4, 7.6, 2.6)],
		["house_game_cabinets_vanity", Vector3(10.6, 6.45, 28.6), Vector3(8.8, 6.0, 31.8), Vector3(9.8, 7.6, 29.4)],
		["house_game_cabinets_bath", Vector3(14.9, 1.65, 2.6), Vector3(14.6, 1.1, 0.3), Vector3(15.0, 3.0, 2.0)],
		["house_game_cabinets_fan", Vector3(10.4, 6.45, 23.4), Vector3(8.78, 7.7, 25.6), Vector3(10.0, 6.6, 23.8)]]
	for shot: Array in shots:
		if _only != "" and not Array(_only.split(",")).any(func(part: String) -> bool: return (shot[0] as String).contains(part)):
			continue
		lamp.visible = shot.size() > 3
		torch.visible = not lamp.visible
		if lamp.visible:
			lamp.global_position = shot[3] as Vector3
		view.look_at_from_position(shot[1] as Vector3, shot[2] as Vector3)
		# The rain follows the player, so they stand where the picture is taken.
		player.global_position = (shot[1] as Vector3) + Vector3(0.0, -1.0, 0.0)
		await _frames(30)
		await _save(shot[0] as String)
	print("fps %d" % Performance.get_monitor(Performance.TIME_FPS))
	print("draws %d" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	print("triangles %d" % Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(file + ".png"))
	print("saved ", file)
