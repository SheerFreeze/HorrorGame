extends Node
## Tries the entity in the real level without anyone playing.
## Run: godot --headless --fixed-fps 60 --path . res://tests/entity_check.tscn
## That runs every part in one go; do it before handing over any change to the entity.
## (--fixed-fps lets it run faster than real time.)
## Furniture placed in the main scene only counts in the part called placed.

var _level: Node3D
var _entity: Entity
var _player: PlayerController
var _lamp: LightFixture
var _log: Array[String] = []
var _failed: int = 0
## Everything placed in the main scene.
var _rooms: Node3D
var _own_pieces: Array[Node3D] = []
## The level the checks run in. Another one: -- --scene=res://scenes/other.tscn
var _scene: String = "res://scenes/main.tscn"
var _copy: String = ""


func _ready() -> void:
	_run.call_deferred()


## The story (`Route`) locks doors, holds the player and keeps the entity away until its
## moment, so the checks run in a copy of the level without it. The copy is a file, because
## the level is started again from its file after a death.
func _without_story(path: String) -> String:
	var level: Node = (load(path) as PackedScene).instantiate()
	var route: Node = level.get_node_or_null("Route")
	if route == null:
		level.free()
		return path
	level.remove_child(route)
	route.free()
	var packed: PackedScene = PackedScene.new()
	packed.pack(level)
	level.free()
	_copy = "user://entity_check_level_%d.tscn" % OS.get_process_id()
	if ResourceSaver.save(packed, _copy) != OK:
		push_error("could not save the level without the story")
		return path
	return _copy


func _exit_tree() -> void:
	if _copy != "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_copy))


## True when the screen has gone black for a death: the entity's own black, or the
## player's death scene (`Player/Death`) when the level has one.
func _is_black(entity: Entity) -> bool:
	if (entity.get_node("Screen/Black") as ColorRect).color.a == 1.0:
		return true
	var scene: Node = get_tree().current_scene
	var black: CanvasItem = scene.get_node_or_null("Player/Death/Screen/Black") as CanvasItem if scene != null else null
	return black != null and black.is_visible_in_tree()


func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--scene="):
			_scene = argument.trim_prefix("--scene=")
	_scene = _without_story(_scene)
	_level = (load(_scene) as PackedScene).instantiate()
	# The well stands where these checks were written for, behind the house, wherever it is
	# in the game: -- --real-well leaves it, to try the run as it is.
	var well_node: Node3D = _level.find_child("Well", true, false) as Node3D
	if well_node != null and not OS.get_cmdline_user_args().has("--real-well"):
		well_node.position = WELL_PLACE
	# The one in the main scene, or a new one if it has been taken out.
	_entity = _level.get_node_or_null("Entity")
	if _entity == null:
		_entity = (load("res://scenes/enemies/entity.tscn") as PackedScene).instantiate()
		_entity.name = "Entity"
		_level.add_child(_entity)
	_entity.restart_when_caught = false
	_entity.first_form_seconds = 100000.0
	# They have parts of their own, and would get in the way of the others.
	_entity.uses_figure = false
	_entity.uses_follower = false
	_entity.uses_house = false
	_entity.uses_stalker = false
	_entity.uses_false_catch = false
	# The checks of lamps are written for a lamp that only holds it; the stand-off has its own part.
	_entity.uses_lamp_standoff = false
	# A bulb that bursts by itself would spoil any of them; it has its own part.
	_entity.uses_bulb_bursts = false
	_entity.uses_lights_out = false
	# A room that changes moves what the others stand on, and the slow one stops everything.
	_entity.uses_changed_rooms = false
	_entity.uses_slow_one = false
	# The Crawler stays on the floor but in its own part.
	(_entity.get_node("Forms/Crawler") as EntityCrawler).climbs_ceiling = false
	_entity.uses_flashlight_lies = false
	# The checks below are written for the Crawler unless they say otherwise.
	_entity.only_form = &"Crawler"
	# The checks have to come out the same whatever is placed in the main scene, so that
	# stands aside until _check_placed_furniture(). A bed and a nightstand of their own.
	_rooms = _level.get_node("Rooms")
	_level.remove_child(_rooms)
	for piece: Array in [["bed_double", Vector3(13.907, 4.8, 1.744)], ["nightstand", Vector3(15.506, 4.8, 0.513)]]:
		var node: Node3D = (load("res://scenes/props/furniture/bedroom/%s.tscn" % piece[0]) as PackedScene).instantiate()
		node.position = piece[1]
		_level.add_child(node)
		_own_pieces.append(node)
	# A wardrobe against the back wall of the great room, doors toward the room.
	var wardrobe: Node3D = (load("res://scenes/props/furniture/bedroom/wardrobe.tscn") as PackedScene).instantiate()
	wardrobe.name = "Wardrobe"
	wardrobe.position = Vector3(8, 0, 14)
	_level.add_child(wardrobe)
	_own_pieces.append(wardrobe)
	_lamp = (load("res://scenes/props/lights/table_lamp.tscn") as PackedScene).instantiate()
	_lamp.name = "TestLamp"
	_lamp.position = Vector3(8, 0.8, 24)
	_level.add_child(_lamp)
	# Stays when the level is started again.
	get_tree().current_scene = null
	get_tree().root.add_child(_level)
	get_tree().current_scene = _level
	_player = _level.get_node("Player")
	for name: String in ["took_form", "noticed", "chasing", "lost", "faded", "caught", "driven_back"]:
		_entity.connect(name, func() -> void: _log.append(name))
	_entity.door_reached.connect(func(_d: Door) -> void: _log.append("door_reached"))
	_entity.door_scratched.connect(func(_d: Door) -> void: _log.append("scratch"))
	_entity.about_to_lunge.connect(func() -> void: _log.append("about_to_lunge"))
	_entity.lunged.connect(func() -> void: _log.append("lunged"))
	_entity.changed_form.connect(func(from: StringName, to: StringName) -> void: _log.append("changed %s %s" % [from, to]))
	_entity.bent_down.connect(func() -> void: _log.append("bent_down"))
	_entity.stood_up.connect(func() -> void: _log.append("stood_up"))
	_entity.creaked.connect(func(_p: Vector3) -> void: _log.append("creaked"))
	_entity.shuffled.connect(func(_p: Vector3) -> void: _log.append("shuffled"))
	_entity.jumped.connect(func(_p: Vector3, _l: bool) -> void: _log.append("jumped"))
	_entity.held_by_lamp.connect(func(_l: LightFixture) -> void: _log.append("held_by_lamp"))
	_entity.lamp_blown.connect(func(_l: LightFixture) -> void: _log.append("lamp_blown"))
	_entity.door_opened.connect(func(_d: Door) -> void: _log.append("door_opened"))
	_entity.lamp_standoff_began.connect(func(_l: LightFixture) -> void: _log.append("standoff_began"))
	_entity.lamp_standoff_broke.connect(func(_l: LightFixture) -> void: _log.append("standoff_broke"))
	_entity.backed_away.connect(func(_p: Vector3) -> void: _log.append("backed_away"))
	var began: int = Time.get_ticks_msec()
	await _entity.get_node("Navigation").ready_to_walk
	print("walkable area ready after %d ms" % (Time.get_ticks_msec() - began))
	await _frames(5)
	# Parts can run on their own, side by side: -- --part=hunt, form, tall, still, change, hide, haunt, tv, off, figure, follow, house, outside, placed, copy, shot, well, false, attic, standoff, memory, bulbs, rooms, slow, ceiling or lies.
	var part: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			part = argument.trim_prefix("--part=")
	if part in ["", "hunt"]:
		_check_routes()
		await _check_forming()
		await _check_door_and_catch()
		await _check_childs_closet()
		await _check_stairs()
		await _check_light()
	if part in ["", "form"]:
		await _check_lunges()
		await _check_picking_a_form()
		await _check_shadow()
	if part in ["", "tall"]:
		_entity._use_form(_entity.get_node("Forms/TallOne"))
		await _check_tall_hunt()
		await _check_tall_beds()
		await _check_tall_search()
		await _check_tall_body()
		_entity.fade_away()
		_entity._use_form(_entity.get_node("Forms/Crawler"))
	if part in ["", "still"]:
		_entity.only_form = &"StillOne"
		_entity._use_form(_entity.get_node("Forms/StillOne"))
		await _check_still_watching()
		await _check_still_blink()
		await _check_still_hunt()
		_entity.fade_away()
		_entity.only_form = &"Crawler"
		_entity._use_form(_entity.get_node("Forms/Crawler"))
	if part in ["", "change"]:
		await _check_changing_form()
	if part in ["", "hide"]:
		await _check_hiding()
		await _check_wardrobe()
		await _check_noise()
	if part in ["", "haunt"]:
		await _check_lamps()
		await _check_presence()
		await _check_sanity_and_light()
		await _check_other_lights()
		await _check_television()
		await _check_one_body()
		await _check_light_floors()
	if part in ["", "tv"]:
		await _check_tv()
	if part in ["", "off"]:
		await _check_not_haunting()
	if part in ["", "figure"]:
		await _check_figure()
	if part in ["", "follow"]:
		await _check_follower()
	if part in ["", "house"]:
		await _check_house()
	if part in ["", "outside"]:
		await _check_outside()
	# Also: -- --part=shot, what bullets do to it.
	if part in ["", "shot"]:
		await _check_shot()
	# Also: -- --part=ceiling, the Crawler up there.
	if part in ["", "ceiling"]:
		await _check_ceiling()
	# Also: -- --part=well, the chase from the well to the house.
	if part in ["", "well"]:
		await _check_well()
	# Also: -- --part=false, the catch that is not a death.
	if part in ["", "false"]:
		await _check_false_catch()
	# Also: -- --part=attic, hunts up the hatch's ladder and in the attic.
	if part in ["", "attic"]:
		await _check_attic()
	# Also: -- --part=standoff, waiting in the dark at a lamp the player stands at.
	if part in ["", "standoff"]:
		await _check_standoff()
	# Also: -- --part=memory, the hiding places it remembers.
	if part in ["", "memory"]:
		await _check_memory()
	# Also: -- --part=bulbs, the bulbs that burst by themselves and the new ones fitted.
	if part in ["", "bulbs"]:
		await _check_bulbs()
	if part in ["", "lights"]:
		await _check_lights_out()
	if part in ["", "placed"]:
		await _check_placed_furniture()
	if part in ["", "copy"]:
		await _check_copy()
	# Last: the copy part ends by taking the entity out, and this starts the level again.
	if part in ["", "haunt"]:
		await _check_starting_over()
	if part in ["", "follow"]:
		await _check_dying_by_follower()
	if part in ["", "outside"]:
		await _check_dying_outside()
	if part in ["", "false"]:
		await _check_false_catch_with_death()
	if part in ["", "memory"]:
		await _check_memory_after_death()
	if part in ["", "bulbs"]:
		await _check_bulbs_after_death()
	if part in ["", "haunt"]:
		await _check_eyes_in_placed_house()
	# Also: -- --part=rooms, the rooms that change while nobody looks.
	if part in ["", "rooms"]:
		await _check_rooms()
	# Also: -- --part=slow, the slow one that comes into a changed room.
	if part in ["", "slow"]:
		await _check_slow()
	# Also: -- --part=lies, what the flashlight shows that is not there.
	if part in ["", "lies"]:
		await _check_lies()
	_rooms.free()
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(_failed)


func _say(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame


## Waits until a signal shows up in the log. Returns the seconds it took, or -1.
func _wait_for(what: String, seconds: float) -> float:
	var ticks: int = 0
	while ticks < seconds * 60.0:
		if _log.has(what):
			return ticks / 60.0
		await get_tree().physics_frame
		ticks += 1
	return -1.0


func _place(player_at: Vector3, entity_at: Vector3, state: Entity.State) -> void:
	_close_doors()
	for action: String in ["crawl", "crouch", "sprint", "move_forward"]:
		Input.action_release(action)
	_player.flashlight._set_on(false)
	_player.flashlight.charge = 1.0
	_player.velocity = Vector3.ZERO
	_player.global_position = player_at
	_entity.fade_away()
	_entity._mind.sanity = 1.0
	_entity.state = Entity.State.GONE
	_entity._state_time = -100000.0
	await _frames(20)
	_entity._mover.stop()
	_entity.global_position = _entity._navigation.closest(entity_at)
	_entity.is_physical = true
	_entity._fear_left = 0.0
	_entity._awareness = 0.0
	_entity._body.gather()
	_entity._mover.doors_moved_by_others()
	# As when it takes form: nothing is left from the hunt before.
	_entity.form.begin(_entity)
	_log.clear()
	if state == Entity.State.CHASE:
		_entity._start_chase()
	else:
		_entity._change_state(state)
		if state == Entity.State.GONE:
			_entity._state_time = -100000.0


func _close_doors() -> void:
	for door: Door in _entity._navigation.doors:
		door.is_open = false
		door._target_angle = 0.0
		door._angle = 0.0


func _look_at(point: Vector3) -> void:
	var gap: Vector3 = point - _player.get_node("Head").global_position
	_player.rotation.y = atan2(-gap.x, -gap.z)
	_player.get_node("Head").rotation.x = atan2(gap.y, Vector2(gap.x, gap.z).length())


func _check_routes() -> void:
	var from := Vector3(28.5, 0.0, 22.0)
	var rooms: Dictionary[String, Vector3] = {
		"study": Vector3(5.1, 0, 6), "great room": Vector3(8, 0, 20), "back hall": Vector3(19.7, 0, 5.8),
		"dining room": Vector3(30, 0, 5), "kitchen": Vector3(47, 0, 9), "pantry": Vector3(48.5, 0, 14),
		"laundry": Vector3(51, 0, 20), "mudroom": Vector3(51, 0, 28), "back porch side": Vector3(60, 0, 27),
		"cellar": Vector3(28, -2.7, 24), "storage": Vector3(6, -2.7, 5), "mechanical room": Vector3(47, -2.7, 4),
		"bedroom 2": Vector3(12.4, 4.8, 6), "child's room": Vector3(4, 4.8, 7), "bedroom 1": Vector3(8, 4.8, 22),
		"bedroom 3": Vector3(48, 4.8, 5), "bedroom 4": Vector3(50, 4.8, 24), "hall bath": Vector3(20.5, 4.8, 3),
		"child's closet": Vector3(5.8, 4.8, 1.8), "your closet": Vector3(8.8, 4.8, 1.8),
	}
	for room: String in rooms:
		var goal: Vector3 = _entity._navigation.closest(rooms[room])
		var points: PackedVector3Array = _entity._navigation.path(from, goal)
		var ends: float = INF if points.is_empty() else points[points.size() - 1].distance_to(goal)
		_say(goal.distance_to(rooms[room]) < 1.0 and ends < 0.6, "can walk from the entrance hall to the %s (%.0f m, misses by %.2f)" % [room, EntityNavigation.path_length(points), ends])


func _check_forming() -> void:
	_player.global_position = Vector3(28.5, 0.05, 25)
	_entity._state_time = 0.0
	await _frames(30)
	_say(_entity.state == Entity.State.GONE, "has no body while the player is sane")
	_entity.can_hunt = false
	_entity.lose_sanity(1.0)
	await _frames(60 * 5)
	_say(_entity.state == Entity.State.GONE, "never hunts while can_hunt is off, even with no sanity left")
	_entity.take_form()
	await _frames(60)
	_say(_entity.is_physical, "take_form() still works then")
	_entity.can_hunt = false
	_say(not _entity.is_physical, "turning can_hunt off ends a hunt")
	_entity._mind.sanity = 0.0
	_entity._state_time = 0.0
	_log.clear()
	_entity.can_hunt = true
	var took: float = await _wait_for("took_form", 5.0)
	_say(took >= 0.0, "takes form by itself (%.1f s)" % took)
	if took >= 0.0:
		_say(not _entity._senses.player_could_see(_entity.global_position), "forms out of sight, %.1f m away" % _entity._senses.distance_to_player())


func _check_door_and_catch() -> void:
	await _place(Vector3(12.4, 4.85, 6.5), Vector3(24, 4.8, 9), Entity.State.CHASE)
	var reached: float = await _wait_for("door_reached", 10.0)
	var opened: float = await _wait_for("door_opened", 10.0)
	_say(reached >= 0.0 and opened >= 1.9 and opened < 2.2 and _log.count("scratch") >= 3, "a closed bedroom door holds it (reached after %.1f s, held %.1f s, %d scratches)" % [reached, opened, _log.count("scratch")])
	var caught: float = await _wait_for("caught", 15.0)
	_say(caught >= 0.0, "comes in and catches the player %.1f s later" % caught)


## No form has to stop at the closet the player crawls into from their own.
func _check_childs_closet() -> void:
	for form_name: String in ["Crawler", "TallOne", "StillOne"]:
		_become(form_name)
		await _place(Vector3(5.8, 4.85, 1.2), Vector3(3.6, 4.8, 9.0), Entity.State.CHASE)
		# Away from the door, or the Still One stands still.
		_look_at(Vector3(5.8, 5.5, 0.0))
		var caught: float = await _wait_for("caught", 25.0)
		_say(caught >= 0.0, "%s: comes into the child's closet and catches the player (%.1f s)" % [form_name, caught])
	_become("Crawler")


func _check_stairs() -> void:
	await _place(Vector3(23.4, 4.85, 8), Vector3(29, 0, 28), Entity.State.CHASE)
	var highest_gap: float = 0.0
	var ticks: int = 0
	while ticks < 1800 and not _log.has("caught"):
		await get_tree().physics_frame
		ticks += 1
		var query := PhysicsRayQueryParameters3D.create(_entity.global_position + Vector3.UP * 0.6, _entity.global_position + Vector3.DOWN, 1)
		var hit: Dictionary = _entity.get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			highest_gap = maxf(highest_gap, absf((hit["position"] as Vector3).y - _entity._body.global_position.y))
	_say(_log.has("caught"), "climbs the entry stairs and catches the player (%.1f s, feet at most %.2f m off the floor)" % [ticks / 60.0, highest_gap])
	await _place(Vector3(28, -2.65, 24), Vector3(40, 0, 20), Entity.State.CHASE)
	_say(await _wait_for("caught", 40.0) >= 0.0, "goes down the cellar stairs and catches the player")


func _check_light() -> void:
	await _place(Vector3(8, 0.05, 20), Vector3(8, 0, 28), Entity.State.CHASE)
	_player.flashlight._set_on(true)
	var nearest: float = INF
	for _i: int in 60 * 12:
		_look_at(_entity.global_position + Vector3.UP * 0.8)
		await get_tree().physics_frame
		nearest = minf(nearest, _entity._senses.distance_to_player())
	_say(not _log.has("caught") and _log.has("driven_back"), "a flashlight kept on it holds it off for 12 s (nearest %.1f m, charge left %.2f)" % [nearest, _player.flashlight.charge])
	var back: float = 0.0
	_look_at(Vector3(8, 1, 10))
	_log.clear()
	back = await _wait_for("caught", 25.0)
	_say(back >= 0.0, "with the light aimed the wrong way it comes round and catches the player (%.1f s)" % back)
	await _place(Vector3(8, 0.05, 20), Vector3(8, 0, 28), Entity.State.CHASE)
	_player.flashlight._set_on(true)
	_player.flashlight.charge = 0.05
	for _i: int in 60 * 10:
		_look_at(_entity.global_position + Vector3.UP * 0.8)
		await get_tree().physics_frame
	_say(_log.has("caught"), "a dying flashlight does not stop it")


func _check_hiding() -> void:
	# Under the first bed (at 13.9, 1.74 in bedroom 2), and it never saw the player go in.
	await _place(Vector3(12.4, 4.85, 6.5), Vector3(20, 4.8, 9), Entity.State.GONE)
	await _crawl_under_bed()
	_say(_entity._senses.is_under_furniture(), "the player fits under the bed")
	_entity._last_seen = _entity._navigation.closest(Vector3(12.4, 4.8, 6.5))
	_entity._was_chasing = true
	_entity._change_state(Entity.State.INVESTIGATE)
	var gone: float = await _wait_for("lost", 60.0)
	_say(gone >= 0.0 and not _log.has("caught"), "searches the room, does not find a player hidden under the bed, gives up (%.1f s) %s" % [gone, _log])
	# This time it watches the player crawl in.
	await _place(Vector3(12.4, 4.85, 6.5), Vector3(11.5, 4.8, 5.5), Entity.State.GONE)
	await _crawl_under_bed()
	_entity._start_chase()
	_say(await _wait_for("caught", 10.0) >= 0.0, "when it saw the player go under the bed, it takes them")
	Input.action_release("crawl")


## Lies down first, then goes under: a standing player does not fit.
func _crawl_under_bed() -> void:
	Input.action_press("crawl")
	await _frames(60)
	_player.global_position = Vector3(13.9, 4.85, 1.9)
	await _frames(30)


func _check_noise() -> void:
	await _place(Vector3(20, 0.05, 28), Vector3(36, 0, 6), Entity.State.WANDER)
	_entity._mover.stop()
	_entity.hear(Vector3(47, 0, 9), 15.0)
	_say(_log.has("noticed") and _entity.state == Entity.State.INVESTIGATE, "goes to look at a sound")
	var ticks: int = 0
	while ticks < 1200 and _entity.state == Entity.State.INVESTIGATE:
		await get_tree().physics_frame
		ticks += 1
	_say(_entity.global_position.distance_to(Vector3(47, 0, 9)) < 1.5, "reaches the place the sound came from")
	await _place(Vector3(20, 0.05, 28), Vector3(47, 0, 9), Entity.State.WANDER)
	_entity.hear(Vector3(8, 4.8, 22), 15.0)
	_say(not _log.has("noticed"), "does not hear the same sound on another floor far away")


func _check_wardrobe() -> void:
	var inside := Vector3(8, 0.08, 14)
	await _place(inside, Vector3(20, 0, 26), Entity.State.GONE)
	await _frames(30)
	_check_wardrobe_gaps()
	_entity._last_seen = _entity._navigation.closest(Vector3(8, 0, 18))
	_entity._was_chasing = true
	_entity._change_state(Entity.State.INVESTIGATE)
	var gone: float = await _wait_for("lost", 60.0)
	_say(gone >= 0.0 and not _log.has("caught"), "does not find a player shut in the wardrobe (%.1f s) %s" % [gone, _log])
	await _place(inside, Vector3(8, 0, 19), Entity.State.GONE)
	await _frames(30)
	_entity._start_chase()
	_say(await _wait_for("caught", 10.0) >= 0.0, "when it saw the player get into the wardrobe, it takes them")


## From every place in front of the shut wardrobe, and from both sides.
func _check_wardrobe_gaps() -> void:
	var back: Vector3 = _entity.global_position
	var seen: PackedVector3Array = []
	var tried: int = 0
	for x: int in range(-60, 61):
		for z: int in range(0, 9):
			var spot := Vector3(_player.global_position.x + x * 0.04, 0.0, _player.global_position.z + 1.1 + z * 0.5)
			_entity.global_position = spot
			_entity.look_at(Vector3(_player.global_position.x, 0.0, _player.global_position.z))
			tried += 1
			if _entity._senses.sees_player(14.0, 150.0, 2.0):
				seen.append(spot - _player.global_position)
	_entity.global_position = back
	_say(seen.is_empty(), "cannot see into the shut wardrobe (from %d of %d places) %s" % [seen.size(), tried, seen.slice(0, 6)])


func _check_starting_over() -> void:
	# The level is started again from its scene file, so give it one with the entity in it.
	get_tree().change_scene_to_file(_scene)
	await _frames(10)
	var entity: Entity = get_tree().current_scene.get_node("Entity")
	await entity.get_node("Navigation").ready_to_walk
	await _frames(2)
	entity._catch()
	await get_tree().create_timer(3.5).timeout
	await _frames(30)
	var again: Entity = get_tree().current_scene.get_node_or_null("Entity") if get_tree().current_scene != null else null
	if again != null and not again._navigation.is_ready:
		await again._navigation.ready_to_walk
		await _frames(2)
	_say(again != null and not is_instance_valid(entity) and again._player != null and again.state == Entity.State.GONE, "being caught starts the level again and the new entity works")


func _check_lamps() -> void:
	# It walks past while unaware: the lamp goes out and comes back. The player is upstairs.
	_lamp.set_on(true)
	await _place(Vector3(12.4, 4.85, 6.5), Vector3(8, 0, 26.5), Entity.State.WANDER)
	_entity._mover.go_to(_entity._navigation.closest(Vector3(8, 0, 28)))
	await _frames(20)
	_say(_lamp.is_out, "a lamp goes out while it is close by")
	_entity.global_position = _entity._navigation.closest(Vector3(20, 0, 28))
	_entity._mover.stop()
	await _frames(20)
	var is_left_off: bool = not _lamp.is_out and not _lamp.is_lit()
	_lamp.interact(_player)
	_say(is_left_off and _lamp.is_lit(), "the lamp stays off when it has left, until the player switches it on")
	# The player stands by the lit lamp and it comes for them.
	_lamp.repair()
	await _place(Vector3(8, 0.05, 21.5), Vector3(8, 0, 30.5), Entity.State.CHASE)
	_entity.lamp_pop_chance = 0.0
	var held: float = await _wait_for("held_by_lamp", 10.0)
	var edge: float = _entity._lamps._distance(_lamp)
	var blown: float = await _wait_for("lamp_blown", 10.0)
	_say(held >= 0.0 and blown > 3.8 and blown < 4.3, "a lit lamp stops it %.1f m away for %.1f s, then the bulb blows" % [edge, blown])
	_say(_lamp.is_broken and not _log.has("caught"), "the player is safe until then")
	_say(await _wait_for("caught", 10.0) >= 0.0, "then it comes on and catches the player")
	# A bulb keeps its wear from hunt to hunt; a new one starts fresh.
	_lamp.repair()
	await _place(Vector3(8, 0.05, 21.5), Vector3(8, 0, 30.5), Entity.State.CHASE)
	await _wait_for("held_by_lamp", 10.0)
	await _frames(120)
	await _place(Vector3(8, 0.05, 21.5), Vector3(8, 0, 30.5), Entity.State.CHASE)
	await _wait_for("held_by_lamp", 10.0)
	blown = await _wait_for("lamp_blown", 10.0)
	_lamp.repair()
	await _place(Vector3(8, 0.05, 21.5), Vector3(8, 0, 30.5), Entity.State.CHASE)
	await _wait_for("held_by_lamp", 10.0)
	var fresh: float = await _wait_for("lamp_blown", 10.0)
	_say(blown > 1.7 and blown < 2.3 and fresh > 3.8 and fresh < 4.3, "a worn bulb blows sooner (%.1f s), a new one holds as long as ever (%.1f s)" % [blown, fresh])
	# A lamp that is off, or that is already blown, does nothing.
	_lamp.repair()
	_lamp.set_on(false)
	await _place(Vector3(8, 0.05, 21.5), Vector3(8, 0, 30.5), Entity.State.CHASE)
	_say(await _wait_for("caught", 10.0) >= 0.0 and not _log.has("held_by_lamp"), "a lamp that is off does not stop it")
	_lamp.set_on(true)
	await _place(Vector3(12.4, 4.85, 6.5), Vector3(8, 0, 26.5), Entity.State.WANDER)
	await _frames(10)
	_entity.fade_away()
	await _frames(5)
	is_left_off = not _lamp.is_out and not _lamp.is_lit()
	_lamp.interact(_player)
	_say(is_left_off and _lamp.is_lit(), "lamps stay off when it fades, until the player switches them on")
	_entity.lamp_pop_chance = 0.3


## The flashlight only stops the dark taking sanity; a lit house light gives it back.
func _check_sanity_and_light() -> void:
	var uses: Array[bool] = [_entity.uses_figure, _entity.uses_follower, _entity.uses_house, _entity.uses_stalker]
	_entity.uses_figure = false
	_entity.uses_follower = false
	_entity.uses_house = false
	_entity.uses_stalker = false
	_lamp.repair()
	_lamp.set_on(false)
	await _place(Vector3(8, 0.05, 20.5), Vector3(30, 4.8, 9), Entity.State.GONE)
	_entity.is_physical = false
	_entity._body.come_apart()
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0
	_entity._tv.wait_left = 100000.0
	_look_at(_player.global_position + Vector3(0, 1.6, -5))
	var changes: Array[float] = []
	# Flashlight only for a minute, dark for 20 s, the lamp for 20 s, the lamp and the
	# flashlight together for 20 s.
	for step: int in 4:
		_entity._mind.sanity = 0.5
		_lamp.set_on(step >= 2)
		_player.flashlight._set_on(step == 0 or step == 3)
		var seconds: int = 60 if step == 0 else 20
		for _i: int in seconds * 60:
			_player.flashlight.charge = 1.0
			_entity._presence._stay_left = 100000.0
			await get_tree().physics_frame
		changes.append(_entity.get_sanity() - 0.5)
	_player.flashlight._set_on(false)
	_say(is_zero_approx(changes[0]), "sanity: a minute with only the flashlight changes nothing (%.4f)" % changes[0])
	_say(absf(changes[1] + 20.0 * _entity.sanity_lost_in_dark) < 0.002, "sanity: the dark takes %.1f%% in 20 s" % (-changes[1] * 100.0))
	_say(absf(changes[2] - 20.0 * _entity.sanity_regained_in_light) < 0.002 and absf(changes[3] - changes[2]) < 0.0005,
			"sanity: a lit lamp gives %.1f%% back in 20 s, the same with the flashlight on too (%.1f%%)" % [changes[2] * 100.0, changes[3] * 100.0])
	# Out of the lamp's reach it is the dark again, lit or not.
	_entity._mind.sanity = 0.5
	_player.global_position = Vector3(11, 0.05, _lamp.global_position.z - _lamp.reach - 1.5)
	await _frames(300)
	var far: float = _entity.get_sanity() - 0.5
	_player.global_position = Vector3(8, 0.05, 20.5)
	# Looking at the entity in that lamp costs as ever, lamp or no lamp.
	_entity._mind.sanity = 0.5
	_entity._presence.hide_in(_lamp)
	_look_at(_lamp.light.global_position)
	await _frames(180)
	var looking: float = _entity.get_sanity() - 0.5
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0
	_say(far < -0.01 and looking < -0.05, "sanity: beyond the lamp's reach the dark takes it again (%.1f%% in 5 s); looking at it in the lit lamp still costs (%.1f%% in 3 s)" % [-far * 100.0, -looking * 100.0])
	_lamp.repair()
	_entity.uses_figure = uses[0]
	_entity.uses_follower = uses[1]
	_entity.uses_house = uses[2]
	_entity.uses_stalker = uses[3]
	_entity._mind.sanity = 1.0


func _check_presence() -> void:
	# It hides in the lamp and the player looks straight at it.
	_lamp.repair()
	_lamp.set_on(true)
	await _place(Vector3(8, 0.05, 20.5), Vector3(8, 0, 30.5), Entity.State.GONE)
	# It may have gone into the lamp by itself in the meantime: out first, so this is the lamp's own pace.
	_entity._presence.leave()
	var steady: Vector2 = _lamp.flicker_step
	_entity._presence.hide_in(_lamp)
	_look_at(_lamp.light.global_position)
	await _frames(60)
	var early: float = _lamp.flicker_step.x
	await _frames(60 * 6)
	var late: float = _lamp.flicker_step.x
	_say(late < early * 0.5, "the lamp it hides in flickers faster the longer it is looked at (%.2f s, then %.2f s between changes)" % [early, late])
	_say(_entity.get_sanity() < 0.8, "looking costs sanity (%.2f left)" % _entity.get_sanity())
	var blown: float = await _wait_for("lamp_blown", 6.0)
	_say(blown >= 0.0 and _lamp.is_broken, "looked at for too long, the bulb blows for good")
	_lamp.interact(_player)
	_say(not _lamp.is_lit() and _lamp.flicker_step == steady, "the lamp cannot be used after that")
	# Not looking keeps the bulb whole, and switching the lamp off drives it out.
	_lamp.repair()
	_lamp.set_on(true)
	# Out of the lamp's reach, that is: in it, it counts as looking.
	_player.global_position = Vector3(8, 0.05, _lamp.global_position.z - _lamp.reach - 1.0)
	_entity._presence.hide_in(_lamp)
	_look_at(_player.global_position + Vector3(0, 1.6, -5))
	await _frames(60 * 12)
	_say(_lamp.is_lit() and _entity._presence.place == EntityPresence.Place.LAMP and absf(_entity._presence.looked - 12.0 * 9.0 / 30.0) < 0.2, "nobody looks and nobody stands in its light: after 12 s the bulb still holds, but the time goes on")
	await _check_lamp_nearness()
	await _check_red_lamp()
	_lamp.repair()
	_lamp.set_on(true)
	_player.global_position = Vector3(8, 0.05, _lamp.global_position.z - _lamp.reach - 1.0)
	_entity._presence.hide_in(_lamp)
	await _frames(2)
	_lamp.interact(_player)
	await _frames(2)
	_say(_entity._presence.place == EntityPresence.Place.NOWHERE, "switching the lamp off drives it out")
	# Eyes in the dark.
	await _check_eyes()
	_player.global_position = Vector3(8, 0.05, _lamp.global_position.z - _lamp.reach - 1.0)
	# By itself it keeps moving from place to place.
	_lamp.set_on(true)
	_log.clear()
	await _frames(60 * 90)
	_say(_log.count("jumped") >= 2, "jumps from place to place by itself (%d times in 90 s)" % _log.count("jumped"))


## Every other kind of house light does the same as the table lamp.
func _check_other_lights() -> void:
	_lamp.set_on(false)
	var spots: Dictionary[String, Vector3] = {
		"res://scenes/props/furniture/living/floor_lamp.tscn": Vector3(8, 0.05, 24),
		"res://scenes/props/lights/ceiling_fan.tscn": Vector3(8, 4.5, 24),
		"res://scenes/props/lights/hanging_bulb.tscn": Vector3(8, 3.0, 24),
		"res://scenes/props/lights/ceiling_light.tscn": Vector3(8, 4.5, 24),
	}
	for path: String in spots:
		var kind: String = path.get_file().get_basename()
		var light: LightFixture = (load(path) as PackedScene).instantiate()
		light.position = spots[path]
		_level.add_child(light)
		light.set_on(true)
		await _place(Vector3(12.4, 4.85, 6.5), Vector3(8, 0, 26.0), Entity.State.WANDER)
		await _frames(10)
		_say(light.is_out, kind + ": goes out while it is close by")
		_entity.fade_away()
		_say(not light.is_out and not light.is_lit(), kind + ": stays off when it is gone, and works again")
		light.set_on(true)
		await _place(Vector3(8, 0.05, 20.5), Vector3(8, 0, 30.5), Entity.State.GONE)
		_say(_entity._presence.hide_in(light), kind + ": it can hide in it")
		for _i: int in 60 * 12:
			if light.is_broken:
				break
			_look_at(light.light.global_position)
			await get_tree().physics_frame
		_say(light.is_broken, kind + ": blows when looked at for too long")
		light.repair()
		await _place(Vector3(8, 0.05, 21.5), Vector3(8, 0, 30.5), Entity.State.CHASE)
		_entity.lamp_pop_chance = 0.0
		var held: float = await _wait_for("held_by_lamp", 10.0)
		var blown: float = await _wait_for("lamp_blown", 10.0)
		_say(held >= 0.0 and blown > 3.8 and blown < 4.3 and not _log.has("caught"), kind + ": stops the hunt until it blows (%.1f s)" % blown)
		_entity.lamp_pop_chance = 0.3
		_entity.fade_away()
		light.queue_free()
		await _frames(3)


## The TV is no lamp: it does not stop the entity, blow, or hide it.
func _check_television() -> void:
	var tv: LightFixture = (load("res://scenes/props/furniture/living/tv_stand.tscn") as PackedScene).instantiate()
	tv.position = Vector3(9.5, 0.05, 24)
	_level.add_child(tv)
	tv.set_on(true)
	await _place(Vector3(8, 0.05, 21.5), Vector3(8, 0, 30.5), Entity.State.CHASE)
	_say(not tv in _entity._presence._lamps_near_player(), "it does not pick the TV to hide in")
	_entity.lamp_pop_chance = 1.0
	var caught: float = await _wait_for("caught", 10.0)
	_say(caught >= 0.0 and not _log.has("held_by_lamp") and not tv.is_broken, "the TV does not stop a hunt or blow")
	_entity.lamp_pop_chance = 0.3
	tv.queue_free()
	await _frames(3)


## Along the floor, how fast it went over these steps.
func _measure_speed(steps: int) -> float:
	var length: float = 0.0
	for _i: int in steps:
		var before: Vector3 = _entity.global_position
		await get_tree().physics_frame
		length += before.distance_to(_entity.global_position)
	return length * 60.0 / steps


func _check_lunges() -> void:
	# The player stands far off down the great room; the crawler is put back whenever it gets near.
	var player_at := Vector3(8, 0.05, 15.5)
	var start := Vector3(8, 0, 28.0)
	await _place(player_at, start, Entity.State.CHASE)
	var crawler: EntityCrawler = _entity.form as EntityCrawler
	var waits: Array[float] = []
	var warnings: Array[float] = []
	var rushes: Array[float] = []
	var chase: Array[float] = []
	var fast: Array[float] = []
	var frozen: float = 0.0
	var phase: EntityCrawler.Lunge = crawler.lunge
	var phase_time: float = 0.0
	var travelled: float = 0.0
	for _i: int in 60 * 60:
		var before: Vector3 = _entity.global_position
		await get_tree().physics_frame
		var step: float = before.distance_to(_entity.global_position) * 60.0
		travelled += step / 60.0
		if crawler.lunge != phase:
			[waits, warnings, rushes][phase].append(phase_time)
			phase = crawler.lunge
			phase_time = 0.0
		phase_time += 1.0 / 60.0
		if phase == EntityCrawler.Lunge.WARNING and phase_time > 0.05:
			frozen = maxf(frozen, step)
		elif phase == EntityCrawler.Lunge.RUSH and phase_time > 0.05:
			fast.append(step)
		elif phase == EntityCrawler.Lunge.NONE and phase_time > 0.05:
			chase.append(step)
		if _entity._senses.distance_to_player() < 4.0:
			_entity.global_position = _entity._navigation.closest(start)
			_entity._mover.stop()
	_say(waits.size() >= 9 and waits.min() > 2.9 and waits.max() < 5.1, "lunges every 3 to 5 s (%.1f to %.1f s, %d times in a minute)" % [waits.min(), waits.max(), rushes.size()])
	_say(absf(warnings.min() - 0.4) < 0.05 and absf(warnings.max() - 0.4) < 0.05 and frozen < 0.01, "freezes for %.2f s before each lunge" % warnings.max())
	_say(absf(rushes.min() - 0.8) < 0.05 and absf(rushes.max() - 0.8) < 0.05, "rushes for %.2f s" % rushes.max())
	chase.sort()
	fast.sort()
	_say(absf(chase[chase.size() / 2] - 3.0) < 0.05 and absf(fast[fast.size() / 2] - 4.2) < 0.05, "chases at %.2f m/s and rushes at %.2f m/s" % [chase[chase.size() / 2], fast[fast.size() / 2]])
	_say(travelled / 60.0 < 3.0, "a sprinting player outruns it: it averages %.2f m/s against 3.2" % (travelled / 60.0))
	# Light in the middle of a rush. The player already looks its way with the light off.
	crawler.lunge_wait_shortest = 1.0
	crawler.lunge_wait_longest = 1.0
	crawler.begin(_entity)
	await _place(player_at, start, Entity.State.CHASE)
	for _i: int in 60 * 8:
		_look_at(_entity.global_position + Vector3.UP * 0.8)
		if _log.has("lunged"):
			break
		await get_tree().physics_frame
	await _frames(10)
	_say(crawler.lunge == EntityCrawler.Lunge.RUSH, "lunges again in a new chase")
	_player.global_position = _entity.global_position + Vector3(0, 0.05, -8)
	_look_at(_entity.global_position + Vector3.UP * 0.8)
	_player.flashlight._set_on(true)
	await _frames(3)
	_say(_entity.is_lit and crawler.lunge == EntityCrawler.Lunge.NONE, "light on it breaks off the lunge")
	_log.clear()
	for _i: int in 60 * 8:
		_look_at(_entity.global_position + Vector3.UP * 0.8)
		await get_tree().physics_frame
	_say(not _log.has("lunged") and not _log.has("caught"), "does not lunge while the light is kept on it for 8 s")
	# At a closed door it works itself up again instead of lunging through it.
	crawler.lunge_wait_shortest = 0.1
	crawler.lunge_wait_longest = 0.1
	await _place(Vector3(12.4, 4.85, 6.5), Vector3(24, 4.8, 9), Entity.State.CHASE)
	await _wait_for("door_reached", 10.0)
	_log.clear()
	await _wait_for("door_opened", 5.0)
	_say(not _log.has("about_to_lunge") and not _log.has("lunged"), "does not lunge at a closed door")
	# A lamp holds it: no lunge either.
	_lamp.repair()
	_lamp.set_on(true)
	await _place(Vector3(8, 0.05, 21.5), Vector3(8, 0, 30.5), Entity.State.CHASE)
	_entity.lamp_pop_chance = 0.0
	await _wait_for("held_by_lamp", 10.0)
	_log.clear()
	await _frames(3)
	var speed: float = await _measure_speed(150)
	_say(speed < 0.01 and not _log.has("lunged"), "a lamp that holds it stops the lunges too")
	_entity.lamp_pop_chance = 0.3
	_lamp.set_on(false)
	crawler.lunge_wait_shortest = 3.0
	crawler.lunge_wait_longest = 5.0


func _check_picking_a_form() -> void:
	# A second form, only for this check.
	_entity.only_form = &""
	var tall: EntityForm = _entity.get_node("Forms/TallOne")
	tall.enabled = false
	_entity.get_node("Forms/StillOne").enabled = false
	var other := EntityForm.new()
	other.name = "Other"
	other.body = _entity._body
	_entity.get_node("Forms").add_child(other)
	var picked: Dictionary[StringName, int] = {&"Crawler": 0, &"Other": 0}
	for _i: int in 200:
		picked[_entity._pick_form().name] += 1
	_say(picked[&"Crawler"] > 60 and picked[&"Other"] > 60, "picks between its forms (%d and %d of 200)" % [picked[&"Crawler"], picked[&"Other"]])
	other.enabled = false
	picked[&"Other"] = 0
	for _i: int in 50:
		picked[_entity._pick_form().name] += 1
	_say(picked[&"Other"] == 0, "never picks a form that is off")
	await _place(Vector3(28.5, 0.05, 25), Vector3(8, 0, 20), Entity.State.GONE)
	_entity.is_physical = false
	_entity.take_form(&"Other")
	_say(await _wait_for("took_form", 5.0) >= 0.0 and _entity.form == other, "takes a form on demand, by name")
	_entity.fade_away()
	_entity.only_form = &"Crawler"
	_entity.take_form_now = true
	_log.clear()
	_say(await _wait_for("took_form", 5.0) >= 0.0 and _entity.form.name == &"Crawler", "Only Form and Take Form Now work")
	_entity.fade_away()
	tall.enabled = true
	_entity.get_node("Forms/StillOne").enabled = true
	other.queue_free()
	await _frames(2)


## The dark smoke round its hunting body: there with the body, sized for the form, gone with it.
func _check_shadow() -> void:
	var shadow: EntityShadow = _entity._shadow
	var faults: Array[String] = []
	for form_name: String in ["Crawler", "TallOne", "StillOne"]:
		var form: EntityForm = _entity.get_node("Forms/" + form_name)
		_become(form_name)
		_entity.only_form = StringName(form_name)
		await _place(Vector3(12.4, 4.85, 6.5), Vector3(8, 0, 30.5), Entity.State.WANDER)
		_entity._mover.go_to(_entity._navigation.closest(Vector3(8, 0, 18)))
		await _frames(150)
		var tall: float = form.shadow_height if not form.body is EntityTallBody else minf(form.shadow_height, (form.body as EntityTallBody).height_now())
		if not (shadow.is_there() and shadow.swirl.is_gathered() and shadow.swirl.get_shown() == 1.0 and shadow.swirl.get_node("Smoke").visible):
			faults.append("%s: no smoke round it (%.2f)" % [form_name, shadow.swirl.get_shown()])
		if not (shadow.swirl.radius == form.shadow_radius and absf(shadow.swirl.height - tall) < 0.06 and shadow.wisps.width == form.wisps_width and shadow.wisps.full_speed == form.chase_speed):
			faults.append("%s: the smoke is not its size (%.2f wide, %.2f high)" % [form_name, shadow.swirl.radius, shadow.swirl.height])
		if not (shadow.wisps.is_trailing() and shadow.wisps.get_amount() > 0.2):
			faults.append("%s: no wisps behind it as it walks (%.2f)" % [form_name, shadow.wisps.get_amount()])
		if absf(shadow.global_position.y - form.body.global_position.y) > 0.01 or shadow.global_position.distance_to(_entity.global_position) > 0.5:
			faults.append("%s: the smoke is not at its feet" % form_name)
		# Staggered it stays where it is.
		_entity.stagger()
		await _frames(60)
		if not _entity.is_staggered() or shadow.wisps.get_amount() > 0.01:
			faults.append("%s: wisps while it stands still (%.2f)" % [form_name, shadow.wisps.get_amount()])
		_entity.fade_away()
		await _frames(int(form.body.change_seconds * 60.0) + 10)
		if shadow.is_there() or shadow.swirl.get_shown() > 0.0 or shadow.swirl.get_node("Smoke").visible or shadow.wisps.is_trailing():
			faults.append("%s: smoke left when it is gone (%.2f)" % [form_name, shadow.swirl.get_shown()])
	_say(faults.is_empty(), "smoke: each form has dark smoke round it and wisps behind it while it walks, its own size, at its feet, and none once it is gone %s" % [faults])
	# Switched off: for one form, and for all of it.
	_become("Crawler")
	_entity.only_form = &"Crawler"
	var crawler: EntityForm = _entity.get_node("Forms/Crawler")
	crawler.shadow = false
	await _place(Vector3(12.4, 4.85, 6.5), Vector3(8, 0, 30.5), Entity.State.WANDER)
	await _frames(100)
	var none_for_form: bool = not shadow.is_there() and shadow.swirl.get_shown() == 0.0 and not shadow.wisps.is_trailing()
	crawler.shadow = true
	crawler.shadow_wisps = false
	await _frames(100)
	var swirl_only: bool = shadow.is_there() and shadow.swirl.get_shown() == 1.0 and not shadow.wisps.is_trailing()
	crawler.shadow_wisps = true
	_entity.uses_shadow = false
	await _frames(100)
	_say(none_for_form and swirl_only and not shadow.is_there() and shadow.swirl.get_shown() == 0.0,
			"smoke: off for a form, wisps off for a form, and Uses Shadow off for all of it (%s, %s, %.2f)" % [none_for_form, swirl_only, shadow.swirl.get_shown()])
	_entity.uses_shadow = true
	_entity.fade_away()
	await _frames(5)


## Only the lights on the floor it is on count, whatever height they hang at.
func _check_light_floors() -> void:
	await _place(Vector3(8, 0.05, 20.5), Vector3(8, 0, 26.0), Entity.State.GONE)
	var senses: EntitySenses = _entity._senses
	var hall := Vector3(12.4, 0.0, 6.5)
	_say(senses.is_on_floor_with(hall + Vector3.UP * 4.28, 0.0), "a ceiling light downstairs counts downstairs")
	_say(not senses.is_on_floor_with(hall + Vector3.UP * 4.28, 4.8), "a ceiling light downstairs does not count upstairs")
	_say(senses.is_on_floor_with(hall + Vector3.UP * 8.2, 4.8), "a ceiling light upstairs counts upstairs")
	_say(not senses.is_on_floor_with(hall + Vector3.UP * 5.4, 0.0), "a lamp upstairs does not count downstairs")
	var cellar: float = _entity._navigation.closest(Vector3(8, -3.0, 20)).y
	_say(not senses.is_on_floor_with(Vector3(8, 0.6, 24), cellar), "a lamp on the ground floor does not count in the cellar (floor at %.1f)" % cellar)
	_say(senses.is_on_floor_with(Vector3(8, -0.8, 20), cellar), "a hanging bulb in the cellar counts in the cellar")


func _check_tall_hunt() -> void:
	await _place(Vector3(8, 0.05, 15.5), Vector3(8, 0, 28.0), Entity.State.CHASE)
	var fastest: float = 0.0
	var travelled: float = 0.0
	for _i: int in 60 * 6:
		var before: Vector3 = _entity.global_position
		await get_tree().physics_frame
		travelled += before.distance_to(_entity.global_position)
		fastest = maxf(fastest, before.distance_to(_entity.global_position) * 60.0)
	_say(absf(travelled / 6.0 - 1.5) < 0.03 and fastest < 1.52, "tall: walks at %.2f m/s and never faster than %.2f" % [travelled / 6.0, fastest])
	_say(absi(_log.count("creaked") - 9) <= 1, "tall: a creak for every step (%d in 6 s)" % _log.count("creaked"))
	var caught: float = await _wait_for("caught", 10.0)
	var gap: float = _entity._senses.distance_to_player()
	_say(caught >= 0.0 and gap > 1.6 and gap < 1.85, "tall: reaches the player from %.2f m" % gap)
	# The flashlight slows it down, but it keeps coming.
	await _place(Vector3(8, 0.05, 16), Vector3(8, 0, 26.0), Entity.State.CHASE)
	_player.flashlight._set_on(true)
	for _i: int in 20:
		_look_at(_entity.global_position + Vector3.UP * 1.5)
		await get_tree().physics_frame
	travelled = 0.0
	for _i: int in 60 * 6:
		_look_at(_entity.global_position + Vector3.UP * 1.5)
		var before: Vector3 = _entity.global_position
		await get_tree().physics_frame
		travelled += before.distance_to(_entity.global_position)
	_say(absf(travelled / 6.0 - 0.75) < 0.05 and not _log.has("driven_back"), "tall: %.2f m/s in the light, and never driven back" % (travelled / 6.0))
	for _i: int in 60 * 12:
		_look_at(_entity.global_position + Vector3.UP * 1.5)
		await get_tree().physics_frame
	_say(_log.has("caught"), "tall: catches a player who only holds the light on it")
	await _place(Vector3(12.4, 4.85, 6.5), Vector3(24, 4.8, 9), Entity.State.CHASE)
	var reached: float = await _wait_for("door_reached", 15.0)
	var opened: float = await _wait_for("door_opened", 5.0)
	_say(reached >= 0.0 and opened > 0.9 and opened < 1.1, "tall: a closed door holds it %.1f s" % opened)
	_say(await _wait_for("caught", 15.0) >= 0.0, "tall: comes in and catches the player")
	# A lamp still holds it for a moment, like every form.
	_lamp.repair()
	_lamp.set_on(true)
	await _place(Vector3(8, 0.05, 19.5), Vector3(8, 0, 30.5), Entity.State.CHASE)
	_entity.lamp_pop_chance = 0.0
	var held: float = await _wait_for("held_by_lamp", 10.0)
	var blown: float = await _wait_for("lamp_blown", 10.0)
	_say(held >= 0.0 and blown > 3.8 and blown < 4.3 and not _log.has("caught"), "tall: a lit lamp stops it until it blows (%.1f s)" % blown)
	_entity.lamp_pop_chance = 0.3
	_lamp.set_on(false)


## The player is under the bed in bedroom 2 and it comes to search beside it.
func _search_by_bed() -> void:
	await _place(Vector3(12.4, 4.85, 6.5), Vector3(20, 4.8, 9), Entity.State.GONE)
	await _crawl_under_bed()
	_entity.global_position = _entity._navigation.closest(Vector3(11.0, 4.8, 6.5))
	_log.clear()
	_entity._last_seen = _entity._navigation.closest(Vector3(12.2, 4.8, 2.6))
	_entity._was_chasing = true
	_entity._change_state(Entity.State.INVESTIGATE)


func _wait_until_near(metres: float) -> bool:
	for _i: int in 60 * 15:
		if _entity._senses.distance_to_player() < metres:
			return true
		await get_tree().physics_frame
	return false


## Shifts a little under the bed.
func _shift() -> void:
	Input.action_press("move_forward")
	await _frames(15)
	Input.action_release("move_forward")


func _check_tall_beds() -> void:
	await _search_by_bed()
	_say(_entity._senses.is_under_furniture(), "tall: the player is under the bed")
	var near: bool = await _wait_until_near(2.5)
	var nearest: float = INF
	for _i: int in 60 * 55:
		nearest = minf(nearest, _entity._senses.distance_to_player())
		if _log.has("lost"):
			break
		await get_tree().physics_frame
	_say(near and _log.has("lost") and not _log.has("bent_down") and not _log.has("caught"), "tall: walks past a still player under the bed without bending down (nearest %.1f m)" % nearest)
	# Moves once, then lies still.
	await _search_by_bed()
	await _wait_until_near(2.7)
	await _shift()
	_say(_log.has("bent_down"), "tall: bends down when the player moves close by")
	var rose: float = await _wait_for("stood_up", 8.0)
	await _frames(60 * 4)
	_say(rose > 4.0 and rose < 5.0 and not _log.has("caught") and not _log.has("chasing"), "tall: looks at a still player for %.1f s and goes on" % rose)
	# Moves again while it looks.
	await _search_by_bed()
	await _wait_until_near(2.7)
	await _shift()
	await _frames(100)
	var alive: bool = not _log.has("caught")
	await _shift()
	_say(alive and await _wait_for("caught", 5.0) >= 0.0, "tall: finds a player who moves again while it looks")
	# The flashlight on, lying still.
	await _search_by_bed()
	_player.flashlight._set_on(true)
	var took: float = await _wait_for("caught", 20.0)
	_say(took >= 0.0 and _log.find("bent_down") >= 0 and _log.find("bent_down") < _log.find("caught"), "tall: bends down and finds a player with the flashlight on")
	# Switched off before it is down there.
	await _search_by_bed()
	await _wait_until_near(2.7)
	_player.flashlight._set_on(true)
	await _wait_for("bent_down", 5.0)
	await _frames(20)
	_player.flashlight._set_on(false)
	_say(await _wait_for("stood_up", 8.0) >= 0.0 and not _log.has("caught"), "tall: does not find a player who switches it off in time")
	# Moving while it is far away.
	await _search_by_bed()
	_entity.global_position = _entity._navigation.closest(Vector3(11.0, 4.8, 8.5))
	_entity._mover.stop()
	var far: float = _entity._senses.distance_to_player()
	await _shift()
	_say(far > 4.0 and not _log.has("bent_down"), "tall: does not look when the player moves %.1f m away" % far)
	# A sound from under the bed.
	await _search_by_bed()
	await _wait_until_near(2.7)
	_entity.hear(_player.global_position, 10.0)
	await _frames(5)
	_say(_log.has("bent_down") and not _log.has("chasing"), "tall: a sound from under the bed makes it look, not chase")
	# It watched the player go under.
	await _place(Vector3(12.4, 4.85, 6.5), Vector3(11.5, 4.8, 5.5), Entity.State.GONE)
	await _crawl_under_bed()
	_entity._start_chase()
	_say(await _wait_for("caught", 10.0) >= 0.0 and not _log.has("bent_down"), "tall: takes a player it saw go under the bed")
	Input.action_release("crawl")
	await _frames(5)


func _check_tall_search() -> void:
	var inside := Vector3(8, 0.08, 14)
	await _place(inside, Vector3(20, 0, 26), Entity.State.GONE)
	await _frames(30)
	_check_wardrobe_gaps()
	var from: Vector3 = _entity._navigation.closest(Vector3(8, 0, 18))
	_entity._last_seen = from
	_entity._was_chasing = true
	_entity._change_state(Entity.State.INVESTIGATE)
	var farthest: float = 0.0
	var searching: float = 0.0
	for _i: int in 60 * 80:
		await get_tree().physics_frame
		if _entity.state == Entity.State.SEARCH:
			searching += 1.0 / 60.0
			farthest = maxf(farthest, _entity.global_position.distance_to(from))
		if _log.has("lost") or _log.has("caught"):
			break
	_say(_log.has("lost") and not _log.has("caught"), "tall: does not find a player shut in the wardrobe")
	_say(absf(searching - 40.0) < 0.5 and farthest > 9.0, "tall: searches for %.0f s and goes on to other rooms (%.0f m away)" % [searching, farthest])
	await _place(inside, Vector3(8, 0, 19), Entity.State.GONE)
	await _frames(30)
	_entity._start_chase()
	_say(await _wait_for("caught", 10.0) >= 0.0, "tall: takes a player it saw get into the wardrobe")


## Walks through doors, over the stairs and into the cellar, and measures how far its
## hips, shoulders and head go into a ceiling or lintel.
func _check_tall_body() -> void:
	var walks: Array[PackedVector3Array] = [
		[Vector3(29, 0, 28), Vector3(12.4, 4.8, 6)], [Vector3(40, 0, 20), Vector3(28, -2.7, 24)], [Vector3(20, 0, 26), Vector3(30, 0, 5)]]
	var tall: EntityTallBody = _entity._body as EntityTallBody
	for walk: PackedVector3Array in walks:
		await _place(Vector3(60, 0.05, 27), walk[0], Entity.State.GONE)
		_entity._last_seen = _entity._navigation.closest(walk[1])
		_entity._change_state(Entity.State.INVESTIGATE)
		var deepest: float = -INF
		var inside: int = 0
		var steps: int = 0
		var lowest: float = INF
		var highest: float = 0.0
		var worst: Vector3 = Vector3.ZERO
		for _i: int in 60 * 70:
			await get_tree().physics_frame
			if _entity.state != Entity.State.INVESTIGATE:
				break
			steps += 1
			lowest = minf(lowest, tall._height)
			highest = maxf(highest, tall._height)
			var points: PackedVector3Array = tall.key_points()
			var step_in: float = -INF
			for i: int in 3:
				var ceiling: float = _entity._senses.ceiling_at(Vector3(points[i].x, _entity.global_position.y, points[i].z))
				if ceiling < INF:
					var over: float = points[i].y + (0.17 if i == 2 else 0.08) - ceiling
					step_in = maxf(step_in, over)
					if over > deepest:
						deepest = over
						worst = points[i]
			if step_in > 0.05:
				inside += 1
		var arrived: float = _entity.global_position.distance_to(_entity._navigation.closest(walk[1]))
		_say(arrived < 1.0 and deepest < 0.3 and inside < steps * 0.05, "tall: walks to %s without going far into a ceiling (at most %.2f m at %s, %d of %d steps; %.1f to %.1f m tall)" % [walk[1], deepest, worst, inside, steps, lowest, highest])


## Keeps the player looking at it (or away from it) for some seconds. Returns how far it moved.
func _watch(seconds: float, toward: bool = true) -> float:
	var travelled: float = 0.0
	for _i: int in roundi(seconds * 60.0):
		var chest: Vector3 = _entity.global_position + Vector3.UP * 1.2
		_look_at(chest if toward else _player.get_node("Head").global_position * 2.0 - chest)
		var before: Vector3 = _entity.global_position
		await get_tree().physics_frame
		travelled += before.distance_to(_entity.global_position)
	return travelled


func _mesh_places() -> Array[Transform3D]:
	var places: Array[Transform3D] = []
	for mesh: Node in _entity._body.find_children("*", "MeshInstance3D"):
		places.append((mesh as MeshInstance3D).global_transform)
	return places


func _check_still_watching() -> void:
	var still: EntityStillOne = _entity.form as EntityStillOne
	var still_body: EntityStillBody = still.body as EntityStillBody
	await _place(Vector3(8, 0.05, 15.5), Vector3(8, 0, 28.0), Entity.State.CHASE)
	_player.flashlight._set_on(true)
	await _watch(0.7)
	_entity._mind.sanity = 1.0
	_player.flashlight.charge = 1.0
	var pose: int = still_body.pose
	var places: Array[Transform3D] = _mesh_places()
	var moved: float = await _watch(5.0)
	_say(moved == 0.0 and places == _mesh_places(), "still: does not move at all while it is seen (%.3f m in 5 s)" % moved)
	_say(absf(1.0 - _entity.get_sanity() - 0.1) < 0.005, "still: watching costs %.1f%% sanity a second" % ((1.0 - _entity.get_sanity()) * 20.0))
	_say(absf(1.0 - _player.flashlight.charge - 5.0 / (_player.flashlight.battery_minutes * 60.0)) < 0.001, "still: no extra battery used")
	# Looking away, and back.
	await _watch(0.5, false)
	moved = await _watch(1.0, false)
	_say(absf(moved - 3.0) < 0.1, "still: comes at %.2f m/s when the player looks away" % moved)
	await _watch(0.3)
	_say(still_body.pose != pose and is_zero_approx(await _watch(0.5)), "still: frozen in another pose when seen again")
	var head: Node3D = still_body.get_node("Torso/Head")
	_say((-head.global_basis.z).angle_to(_senses_eyes() - head.global_position) < 0.1, "still: its face is turned to the player")
	# In the dark, looked at.
	await _place(Vector3(8, 0.05, 15.5), Vector3(8, 0, 28.0), Entity.State.CHASE)
	await _watch(0.5)
	moved = await _watch(1.0)
	_say(absf(moved - 3.0) < 0.1, "still: moves in the dark even if the player looks its way (%.2f m/s)" % moved)
	# Behind a wall, with the light toward it.
	await _place(Vector3(12.4, 4.85, 6.5), Vector3(20, 4.8, 9.0), Entity.State.CHASE)
	_player.flashlight._set_on(true)
	moved = await _watch(1.0)
	_say(moved > 1.5, "still: a wall in between is not seeing it (%.1f m)" % moved)
	# It may stand right in front of the player while it is seen.
	await _place(Vector3(8, 0.05, 20.0), Vector3(8, 0, 21.2), Entity.State.GONE)
	_player.flashlight._set_on(true)
	await _watch(0.2)
	_entity.global_position = _player.global_position + Vector3(0, 0, 0.8)
	_entity._start_chase()
	still.watched = 0.0
	await _watch(5.0)
	_say(not _log.has("caught"), "still: does not catch the player while it is seen, %.1f m away" % _entity._senses.distance_to_player())
	_player.flashlight._set_on(false)
	_say(await _wait_for("caught", 2.0) >= 0.0, "still: catches them when the light goes off")


func _senses_eyes() -> Vector3:
	return _entity._senses.player_eyes()


## Watches it until the light cuts out. Returns how far it came in the dark, or -1.
func _wait_for_blink(still: EntityStillOne) -> float:
	for _i: int in 60 * 12:
		await _watch(1.0 / 60.0)
		if still._dark_left > 0.0:
			var before: float = _entity._senses.distance_to_player()
			while still._dark_left > 0.0:
				await _watch(1.0 / 60.0)
			await _watch(0.1)
			return before - _entity._senses.distance_to_player()
	return -1.0


func _check_still_blink() -> void:
	var still: EntityStillOne = _entity.form as EntityStillOne
	var light: Flashlight = _player.flashlight
	var beam: SpotLight3D = light.get_node("Beam")
	await _place(Vector3(8, 0.05, 15.5), Vector3(8, 0, 26.0), Entity.State.CHASE)
	light._set_on(true)
	await _watch(0.3)
	still.watched = 0.0
	var bright: float = beam.light_energy
	var dark: Array[float] = []
	var note: Callable = func() -> void: dark.append(beam.light_energy)
	get_tree().physics_frame.connect(note)
	var ticks: int = Engine.get_physics_frames()
	var closer: float = await _wait_for_blink(still)
	var took: float = (Engine.get_physics_frames() - ticks) / 60.0
	get_tree().physics_frame.disconnect(note)
	_say(absf(took - 8.6) < 0.15 and absf(closer - 1.5) < 0.12, "still: after 8 s of watching the light cuts out and it comes %.2f m closer (%.1f s in all)" % [closer, took])
	_say(absi(dark.count(0.0) - 30) <= 2, "still: the beam is dark for %.2f s" % (dark.count(0.0) / 60.0))
	await _watch(0.1)
	_say(light.is_on and is_equal_approx(beam.light_energy, bright), "still: the flashlight comes back as it was")
	_say(still.watched < 1.0 and await _watch(2.0) == 0.0, "still: then it is frozen again and the count starts over")
	# Switched off during the blink.
	still.watched = 7.9
	while still._dark_left <= 0.0:
		await _watch(1.0 / 60.0)
	light._set_on(false)
	await _frames(60)
	_say(not light.is_on and not beam.visible, "still: a light switched off meanwhile stays off")
	# So close that it could grab them in the blink.
	await _place(Vector3(8, 0.05, 20.0), Vector3(8, 0, 22.0), Entity.State.CHASE)
	light._set_on(true)
	await _watch(0.3)
	still.watched = 7.9
	closer = await _wait_for_blink(still)
	await _watch(1.0)
	_say(closer > 0.2 and _entity._senses.distance_to_player() > 1.1 and not _log.has("caught"), "still: never catches in the blink itself (stops %.2f m away)" % _entity._senses.distance_to_player())
	# Seen by the light of a lamp.
	light._set_on(false)
	_lamp.repair()
	_lamp.set_on(true)
	var hold: float = _entity.lamp_hold_seconds
	_entity.lamp_hold_seconds = 0.0
	_entity.lamp_pop_chance = 0.0
	await _place(Vector3(8, 0.05, 19.0), Vector3(8, 0, 28.6), Entity.State.CHASE)
	await _watch(0.1)
	still.watched = 7.5
	_say(await _watch(0.3) < 0.01 and still.is_watched, "still: lamplight on it freezes it too")
	var went_out: bool = false
	for _i: int in 40:
		await _watch(1.0 / 60.0)
		went_out = went_out or _lamp.is_out
	await _watch(0.5)
	_say(went_out and _lamp.is_lit(), "still: the lamp goes dark for the blink and comes back")
	_entity.lamp_hold_seconds = hold
	# The rule for every form: a lamp holds it a moment, then blows.
	_lamp.repair()
	await _place(Vector3(8, 0.05, 19.0), Vector3(8, 0, 30.5), Entity.State.CHASE)
	await _watch(0.1, false)
	var blown: float = await _wait_for("lamp_blown", 10.0)
	_say(blown >= 0.0 and _log.has("held_by_lamp") and not _log.has("caught"), "still: a lamp holds it until it blows")
	_say(await _wait_for("caught", 10.0) >= 0.0, "still: then it catches a player who does not look")
	_entity.lamp_pop_chance = 0.3
	_lamp.repair()
	_lamp.set_on(false)


func _check_still_hunt() -> void:
	# A closed door: longer than the others, and it says nothing about it.
	await _place(Vector3(12.4, 4.85, 6.5), Vector3(24, 4.8, 9), Entity.State.CHASE)
	var held: float = 0.0
	for _i: int in 60 * 15:
		if _entity.door_in_the_way() != null:
			held += 1.0 / 60.0
		if _log.has("caught"):
			break
		await get_tree().physics_frame
	_say(held > 3.9 and held < 4.2, "still: a closed door holds it %.1f s" % held)
	_say(_log.has("caught") and not (_log.has("door_reached") or _log.has("door_opened") or _log.has("scratch")), "still: comes in without a sound of its own and catches the player")
	# Hidden in the wardrobe.
	await _place(Vector3(8, 0.08, 14), Vector3(20, 0, 26), Entity.State.GONE)
	await _frames(30)
	_check_wardrobe_gaps()
	_entity._last_seen = _entity._navigation.closest(Vector3(8, 0, 18))
	_entity._was_chasing = true
	_entity._change_state(Entity.State.INVESTIGATE)
	var gone: float = await _wait_for("lost", 60.0)
	_say(gone > 24.0 and gone < 36.0 and not _log.has("caught"), "still: searches 25 s and gives up on a player in the wardrobe (%.1f s)" % gone)


func _become(form_name: String) -> void:
	_entity.form.stop(_entity)
	_entity.form.body.come_apart()
	_entity._use_form(_entity.get_node("Forms/" + form_name))
	_entity._body.gather()


func _check_changing_form() -> void:
	_entity.only_form = &""
	_entity.change_shortest = 2.0
	_entity.change_longest = 4.0
	# Never in a chase, however long: it is put back whenever it gets near.
	await _place(Vector3(8, 0.05, 15.5), Vector3(8, 0, 28.0), Entity.State.CHASE)
	_become("TallOne")
	for _i: int in 60 * 20:
		await get_tree().physics_frame
		if _entity._senses.distance_to_player() < 4.0:
			_entity.global_position = _entity._navigation.closest(Vector3(8, 0, 28.0))
			_entity._mover.stop()
	_say(_entity.state == Entity.State.CHASE and not _has_changed(), "change: never in a chase (20 s)")
	# Searching where the player could see it by turning round.
	await _place(Vector3(8, 0.05, 17), Vector3(8, 0, 24.0), Entity.State.GONE)
	_become("Crawler")
	_entity._change_state(Entity.State.SEARCH)
	for _i: int in 60 * 6:
		_entity.global_position = _entity._navigation.closest(Vector3(8, 0, 24.0))
		_entity._mover.stop()
		_entity._awareness = 0.0
		_entity._state_time = 1.0
		await get_tree().physics_frame
	_say(_entity.state == Entity.State.SEARCH and not _has_changed(), "change: not where the player could see it")
	# Out of sight, with the player hidden in the wardrobe: it changes, and they stay hidden.
	# Looked at right when it changes: a frame later it has walked on, or the hunt is over.
	var rights: Array[bool] = []
	var look: Callable = func(old: StringName, _new: StringName) -> void:
		var old_body: EntityBody = (_entity.get_node("Forms/" + old) as EntityForm).body
		rights.append(_entity._is_out_of_sight() and _entity.is_physical and old_body._wanted_solid == 0.0 and _entity._body._wanted_solid == 1.0)
	_entity.changed_form.connect(look)
	for from: String in ["Crawler", "TallOne", "StillOne"]:
		await _place(Vector3(8, 0.08, 14), Vector3(30, 0, 5), Entity.State.GONE)
		await _frames(30)
		_become(from)
		_entity._last_seen = _entity._navigation.closest(Vector3(9, 0, 18))
		_entity._was_chasing = true
		_entity._change_state(Entity.State.SEARCH)
		rights.clear()
		for _i: int in 60 * 70:
			await get_tree().physics_frame
			if _log.has("lost") or _log.has("caught"):
				break
		_say(not rights.is_empty() and not rights.has(false), "change: from %s, out of view %s" % [from, _log.filter(func(entry: String) -> bool: return entry.begins_with("changed"))])
		_say(_log.has("lost") and not _log.has("caught") and not _log.has("chasing"), "change: the player in the wardrobe stays hidden and the hunt ends")
	_entity.changed_form.disconnect(look)
	# Lying still under a bed.
	await _place(Vector3(12.4, 4.85, 6.5), Vector3(20, 4.8, 9), Entity.State.GONE)
	await _crawl_under_bed()
	_entity.global_position = _entity._navigation.closest(Vector3(23, 4.8, 9))
	_become("Crawler")
	_entity._last_seen = _entity.global_position
	_entity._was_chasing = true
	_log.clear()
	_entity._change_state(Entity.State.SEARCH)
	await _wait_for("lost", 60.0)
	_say(_has_changed() and _log.has("lost") and not _log.has("caught"), "change: a player lying still under the bed stays hidden")
	Input.action_release("crawl")
	# Switched off, or one form forced.
	for forced: bool in [false, true]:
		_entity.changes_form = forced
		_entity.only_form = &"Crawler" if forced else &""
		await _place(Vector3(8, 0.08, 14), Vector3(30, 0, 5), Entity.State.GONE)
		_become("Crawler")
		_entity._last_seen = _entity.global_position
		_entity._change_state(Entity.State.SEARCH)
		await _frames(60 * 8)
		_say(not _has_changed(), "change: never with " + ("Only Form set" if forced else "Changes Form off"))
	_entity.changes_form = true
	_entity.only_form = &"Crawler"
	_entity.change_shortest = 6.0
	_entity.change_longest = 14.0
	_entity.fade_away()
	_become("Crawler")


func _has_changed() -> bool:
	return _log.any(func(entry: String) -> bool: return entry.begins_with("changed"))


## Whatever form it takes, only that body shows.
func _check_one_body() -> void:
	for form_name: StringName in [&"Crawler", &"TallOne", &"StillOne", &"Crawler"]:
		_entity._use_form(_entity.get_node("Forms/" + form_name) as EntityForm)
		_entity._body.gather()
		await get_tree().create_timer(1.5).timeout
		var shown: PackedStringArray = []
		for child: Node in _entity.find_children("*", "EntityBody", true, false):
			if (child as Node3D).is_visible_in_tree():
				shown.append(child.name)
		_say(shown.size() == 1 and shown[0] == _entity._body.name, "%s: only its own body shows %s" % [form_name, shown])
	_entity.fade_away()


var _copy_faults: Array[String] = []


## The copy of a piece of furniture: where it turns up, turning, the hand and the roaches.
func _check_copy() -> void:
	var mimic: EntityMimic = _entity._presence.mimic
	for piece: Array in [["dining/dining_chair", Vector3(8, 0, 20)], ["living/floor_lamp", Vector3(11, 0, 23)], ["utility/coat_rack", Vector3(5, 0, 26)]]:
		var node: Node3D = (load("res://scenes/props/furniture/%s.tscn" % piece[0]) as PackedScene).instantiate()
		node.position = piece[1]
		_level.add_child(node)
	_watch_copies()
	for name: String in ["hand_grabbed", "hand_let_go"]:
		_entity.connect(name, func() -> void: _log.append(name))
	for name: String in ["copy_turned", "hand_reached", "roaches_started"]:
		_entity.connect(name, func(_p: Vector3) -> void: _log.append(name))
	await _check_copy_places(mimic)
	await _check_copy_behind_sofa(mimic)
	await _check_copy_timing(mimic)
	await _check_copy_turning(mimic)
	await _check_copy_hand(mimic)
	await _check_copy_roaches(mimic)
	await _check_copy_and_hunt(mimic)
	_say(_copy_faults.is_empty(), "furniture: never seen coming or going %s" % [_copy_faults])
	await _check_copy_never_stuck(mimic)


func _copy_came_or_went(place: Vector3, what: String) -> void:
	_log.append("copy_" + what)
	# When it goes, the copy is still there until the end of the frame.
	for node: Node in _entity._presence.mimic.get_children():
		if not node.scene_file_path.contains("/furniture/"):
			continue
		var shown: Dictionary = _part_on_screen(node as Node3D, [], SEEN_PIXELS)
		if not shown.is_empty():
			var camera: Camera3D = get_viewport().get_camera_3d()
			_copy_faults.append("%s %s in view at %s, turned %.2f degrees (seen from %s, looking %s): the point %s of %s, %.1f m away, in a strip %.2f pixels wide, physics frame %d" % [
					node.scene_file_path.get_file().get_basename(), what, place, (node as Node3D).global_rotation_degrees.y, camera.global_position, -camera.global_basis.z,
					shown["local"], shown["mesh"], shown["metres"], shown["pixels"], Engine.get_physics_frames()])


## A strip of something narrower than this many pixels of a screen 1080 high is not
## seen: a line a millimetre wide through the crack round a shut door 14 m away is a
## fifteenth of a pixel. The entity itself looks for strips half this wide.
const SEEN_PIXELS: float = 1.0


func _is_any_part_on_screen(piece: Node3D, see_through: Array[RID] = []) -> bool:
	return not _part_on_screen(piece, see_through).is_empty()


## Looks at every face of every part of it, a point each 5 cm: is one on the player's
## screen with nothing in the way? Slower and stricter than what the entity itself does.
## With `least_pixels`, only in a strip at least that wide. Returns which point, or nothing.
func _part_on_screen(piece: Node3D, see_through: Array[RID] = [], least_pixels: float = 0.0) -> Dictionary:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var query := PhysicsRayQueryParameters3D.new()
	query.from = camera.global_position
	query.collision_mask = 1
	var skipped: Array[RID] = [_player.get_rid()]
	skipped.append_array(see_through)
	if piece is CollisionObject3D:
		skipped.append((piece as CollisionObject3D).get_rid())
	for node: Node in piece.find_children("*", "CollisionObject3D", true, false):
		skipped.append((node as CollisionObject3D).get_rid())
	query.exclude = skipped
	var space: PhysicsDirectSpaceState3D = _level.get_world_3d().direct_space_state
	for node: Node in piece.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		var box: AABB = mesh.get_aabb()
		var steps := Vector3i((box.size / 0.05).ceil()).clamp(Vector3i.ONE, Vector3i.ONE * 40)
		for x: int in steps.x + 1:
			for y: int in steps.y + 1:
				for z: int in steps.z + 1:
					if x % steps.x > 0 and y % steps.y > 0 and z % steps.z > 0:
						continue
					var local: Vector3 = box.position + box.size * Vector3(x, y, z) / Vector3(steps)
					var point: Vector3 = mesh.global_transform * local
					if not camera.is_position_in_frustum(point):
						continue
					query.to = point
					if not space.intersect_ray(query).is_empty():
						continue
					var pixels: float = _strip_pixels(camera, point, space, query) if least_pixels > 0.0 else 0.0
					if pixels >= least_pixels:
						return {"mesh": mesh.name, "local": local, "point": point, "pixels": pixels, "metres": camera.global_position.distance_to(point)}
	return {}


## How wide, in pixels of a screen 1080 high, is the gap this point is seen through?
## Measured across and up and down from it; the narrower of the two.
func _strip_pixels(camera: Camera3D, point: Vector3, space: PhysicsDirectSpaceState3D, query: PhysicsRayQueryParameters3D) -> float:
	var pixel: float = camera.global_position.distance_to(point) * 2.0 * tan(deg_to_rad(camera.fov * 0.5)) / 1080.0
	var narrowest: float = INF
	for way: Vector3 in [camera.global_basis.x, camera.global_basis.y]:
		var width: float = 0.0
		for side: float in [-1.0, 1.0]:
			for step: int in range(1, 17):
				query.to = point + way * (side * pixel * step / 8.0)
				if not space.intersect_ray(query).is_empty():
					break
				width += 1.0 / 8.0
		narrowest = minf(narrowest, width)
	return narrowest


## Does in one go what it does bit by bit in the game.
func _appear(mimic: EntityMimic) -> bool:
	for _i: int in 40:
		if mimic.appear():
			return true
	return false


func _watch_copies() -> void:
	if not _entity.copy_appeared.is_connected(_copy_came_or_went):
		_entity.copy_appeared.connect(_copy_came_or_went.bind("appeared"))
		_entity.copy_gone.connect(_copy_came_or_went.bind("went"))


## Copies come and go while the player looks round at random from these places. Returns
## how many came.
func _count_copies(mimic: EntityMimic, spots: PackedVector3Array, tries: int) -> int:
	var count: int = 0
	for spot: Vector3 in spots:
		await _begin_copy(spot, spot + Vector3(0, 1.6, -4))
		for _i: int in tries:
			_player.rotation.y = randf() * TAU
			_player.get_node("Head").rotation.x = randf_range(-0.5, 0.1)
			await _frames(1)
			if not _appear(mimic):
				continue
			count += 1
			var place: Vector3 = mimic.copy.global_position
			mimic.let_be()
			for _j: int in 60:
				if mimic.copy == null:
					break
				_player.rotation.y += randf_range(-0.6, 0.6)
				await get_tree().physics_frame
			if mimic.copy != null:
				_look_at(_senses_eyes() * 2.0 - place)
				await _frames(5)
	return count


## Half hidden behind other furniture, no bit of a copy may show when it comes or goes.
func _check_copy_behind_sofa(mimic: EntityMimic) -> void:
	var pieces: Array[Node3D] = []
	for piece: Array in [["sofa", Vector3(8.17, 0, 21.6), -90.0], ["coffee_table", Vector3(6.18, 0, 21.68), -90.0],
			["side_table", Vector3(7.97, 0, 19.0), 0.0], ["side_table", Vector3(7.97, 0, 23.33), 0.0], ["armchair", Vector3(6.51, 0, 17.04), -45.0]]:
		var node: Node3D = (load("res://scenes/props/furniture/living/%s.tscn" % piece[0]) as PackedScene).instantiate()
		node.position = piece[1]
		node.rotation_degrees.y = piece[2]
		_level.add_child(node)
		pieces.append(node)
	var before: PackedStringArray = _entity.copied_pieces
	var faults: int = _copy_faults.size()
	_entity.copied_pieces = ["side_table"]
	var count: int = await _count_copies(mimic, [Vector3(5.2, 0.05, 25), Vector3(10.5, 0.05, 21.6), Vector3(8, 0.05, 26), Vector3(6, 0.05, 15.3), Vector3(3.5, 0.05, 19)], 30)
	faults = _copy_faults.size() - faults
	_say(count >= 60 and faults == 0, "furniture: %d copies between sofa and tables, part of one seen coming or going %d times" % [count, faults])
	_entity.copied_pieces = before
	for node: Node3D in pieces:
		node.queue_free()
	await _frames(3)


# With everything that is placed in the main scene.

func _check_placed_furniture() -> void:
	await _put_rooms(true)
	_entity.can_hunt = false
	# It gets to the player, and takes them, in every room that has furniture.
	var rooms: int = 0
	var missed: PackedStringArray = []
	for room: Node in _rooms.get_children():
		var piece: Node3D = null
		for node: Node in room.get_children():
			if node.scene_file_path.contains("/furniture/"):
				piece = node as Node3D
		if piece == null:
			continue
		rooms += 1
		# As near to it as one can walk: the top of a bed looks walkable too.
		var points: PackedVector3Array = _entity._navigation.path(Vector3(28.5, 0.0, 22.0), piece.global_position)
		# The last point of the way there that is on the floor: the top of a bed, a wardrobe
		# or a floor lamp can look walkable too, and nobody stands up there.
		var last: int = points.size() - 1
		while last > 0 and absf(points[last].y - piece.global_position.y) > 0.6:
			last -= 1
		var goal: Vector3 = Vector3.INF if points.is_empty() else points[last]
		# Not inside the piece itself either: a player put into a floor lamp is pushed up
		# onto it. Beside it, on the side the way there comes from.
		var flat: Vector3 = (goal - piece.global_position) * Vector3(1, 0, 1)
		if not points.is_empty() and flat.length() < 0.8:
			var back: Vector3 = (points[maxi(last - 1, 0)] - piece.global_position) * Vector3(1, 0, 1)
			if back.length() < 0.1:
				back = Vector3.BACK
			goal = _entity._navigation.closest(Vector3(piece.global_position.x, goal.y, piece.global_position.z) + back.normalized() * 0.9)
		if goal.distance_to(piece.global_position) > 2.5:
			missed.append(String(room.name))
			continue
		await _place(goal + Vector3.UP * 0.05, points[maxi(last - 3, 0)], Entity.State.CHASE)
		if await _wait_for("caught", 40.0) < 0.0:
			missed.append("%s (%s, it %s, player %s, %.1f m apart, %s)" % [room.name, Entity.State.keys()[_entity.state], _entity.global_position, _player.global_position, _entity.global_position.distance_to(_player.global_position), _log.slice(maxi(_log.size() - 6, 0))])
	_say(rooms > 0 and missed.is_empty(), "placed furniture: reaches and takes the player in all %d rooms that have some %s" % [rooms, missed])
	# Copies of what stands there, wherever it stands.
	_watch_copies()
	var mimic: EntityMimic = _entity._presence.mimic
	var spots: PackedVector3Array = []
	for node: Node in _rooms.find_children("*", "Node3D", true, false):
		if node.scene_file_path != "" and _entity.copied_pieces.has(node.scene_file_path.get_file().get_basename()):
			for _i: int in 200:
				var spot: Vector3 = _entity._navigation.closest((node as Node3D).global_position + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)))
				if spot.distance_to((node as Node3D).global_position) > 2.5 and _entity._senses.is_open_between(spot, (node as Node3D).global_position):
					spots.append(spot + Vector3.UP * 0.05)
					break
	var faults: int = _copy_faults.size()
	var count: int = await _count_copies(mimic, spots, 20)
	faults = _copy_faults.size() - faults
	_say(faults == 0 and (count > 0 or spots.is_empty()), "placed furniture: %d copies near %d pieces, part of one seen coming or going %d times" % [count, spots.size(), faults])
	_entity._presence.leave()
	# The figure never stands inside any of it.
	_watch_figure()
	faults = _figure_faults.size()
	var figures: Dictionary = await _count_figures(_entity._figure, 4)
	var bad: PackedStringArray = figures["bad"]
	figures.erase("bad")
	_say(bad.is_empty() and _figure_faults.size() == faults and figures["hall"] + figures["doorway"] + figures["window"] > 0, "placed furniture: the figure stands free of it %s %s" % [figures, bad.slice(0, 5)])
	_entity._figure.vanish()
	await _check_follower_round_furniture()
	await _check_house_placed()
	_entity.can_hunt = true
	await _put_rooms(false)


const FIGURE_KINDS: PackedStringArray = ["hall", "doorway", "stairs", "window"]
## Where the player stands to look for figures: halls, rooms, both floors and the cellar.
const FIGURE_SPOTS: Array[Vector3] = [
	Vector3(23.5, 4.85, 9), Vector3(28.5, 0.05, 25), Vector3(8, 0.05, 16), Vector3(12.4, 4.85, 6.5),
	Vector3(47, 0.05, 9), Vector3(8, 4.85, 22), Vector3(28, -2.65, 24), Vector3(19.7, 0.05, 5.8),
]

var _figure_faults: Array[String] = []
var _figure_why: StringName = &""
var _panes: Array[RID] = []


## The figure: where it stands, that it never shows coming or going, and what it does.
func _check_figure() -> void:
	var figure: EntityFigure = _entity._figure
	_watch_figure()
	_entity.can_hunt = false
	_entity.copies_furniture = false
	_entity.uses_tv = false
	_lamp.set_on(false)
	await _check_figure_places(figure)
	await _check_figure_timing(figure)
	await _check_figure_light(figure)
	await _check_figure_staying(figure)
	await _check_figure_closer(figure)
	await _check_figure_stepping(figure)
	await _check_figure_windows(figure)
	await _check_figure_and_hunt(figure)
	_check_figure_chance(figure)
	_say(_figure_faults.is_empty(), "figure: never seen coming, moving or leaving %s" % [_figure_faults.slice(0, 5)])
	figure.vanish()
	_entity.uses_figure = false
	_entity.can_hunt = true
	_entity.copies_furniture = true
	_entity.uses_tv = true


func _watch_figure() -> void:
	if not _panes.is_empty():
		return
	for node: Node in _level.find_children("*", "StaticBody3D", true, false):
		if node.has_node("Glass"):
			_panes.append((node as StaticBody3D).get_rid())
	_entity.figure_appeared.connect(func(place: Vector3) -> void:
		_log.append("figure_appeared")
		_check_figure_unseen("coming", place))
	_entity.figure_seen.connect(func(_p: Vector3) -> void: _log.append("figure_seen"))
	_entity.figure_stayed.connect(func(_p: Vector3) -> void: _log.append("figure_stayed"))
	_entity.figure_moved_closer.connect(func(place: Vector3) -> void:
		_log.append("figure_closer")
		_check_figure_unseen("moving", place))
	_entity.figure_gone.connect(func(place: Vector3, why: StringName) -> void:
		_log.append("figure_gone")
		_figure_why = why
		if why == &"Unseen":
			_check_figure_unseen("leaving", place))


func _check_figure_unseen(what: String, place: Vector3) -> void:
	if _is_any_part_on_screen(_entity._figure, _panes):
		_figure_faults.append("%s %s at %s, player at %s" % [FIGURE_KINDS[_entity._figure.kind], what, place, _player.global_position])


## The player somewhere, no figure, and nothing else of the entity about.
func _begin_figure(at: Vector3, look: Vector3) -> void:
	var figure: EntityFigure = _entity._figure
	figure.vanish()
	await _place(at, Vector3(30, 4.8, 9), Entity.State.GONE)
	_entity.is_physical = false
	_entity._body.come_apart()
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0
	figure.wait_left = 100000.0
	_look_at(look)
	await _frames(20)
	_figure_why = &""
	_log.clear()


## Has it stand at a place of this kind. The player looks round until it does.
func _get_figure(kind: EntityFigure.Kind, tries: int = 12) -> bool:
	var figure: EntityFigure = _entity._figure
	_entity.uses_figure = false
	for _i: int in tries:
		_look_at(_senses_eyes() + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 5.0)
		await get_tree().physics_frame
		figure._is_following = false
		figure._try_kind(kind, null)
		while figure._is_searching:
			await get_tree().physics_frame
		if figure.is_standing():
			return true
	return false


## Something solid where it stands, or no floor right under it.
func _figure_stands_badly(figure: EntityFigure) -> String:
	var place: Vector3 = figure.global_position
	var shape := CylinderShape3D.new()
	shape.radius = 0.25
	shape.height = 1.9
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = place + Vector3.UP * 1.1
	query.collision_mask = 1
	var hits: Array[Dictionary] = _level.get_world_3d().direct_space_state.intersect_shape(query, 1)
	if not hits.is_empty():
		return "inside " + String(_level.get_path_to(hits[0]["collider"] as Node))
	var ray := PhysicsRayQueryParameters3D.create(place + Vector3.UP * 0.1, place + Vector3.DOWN * 0.1, 1)
	return "in the air" if _level.get_world_3d().direct_space_state.intersect_ray(ray).is_empty() else ""


func _count_figures(figure: EntityFigure, rounds: int) -> Dictionary:
	var result: Dictionary = {"bad": PackedStringArray()}
	for kind: String in FIGURE_KINDS:
		result[kind] = 0
	for spot: Vector3 in FIGURE_SPOTS:
		var at: Vector3 = _entity._navigation.closest(spot) + Vector3.UP * 0.05
		await _begin_figure(at, at + Vector3(0, 1.6, -5))
		for i: int in FIGURE_KINDS.size() * rounds:
			var kind: EntityFigure.Kind = (i % FIGURE_KINDS.size()) as EntityFigure.Kind
			if not await _get_figure(kind, 3):
				continue
			result[FIGURE_KINDS[kind]] += 1
			var distance: float = figure.global_position.distance_to(_player.global_position)
			var fault: String = _figure_stands_badly(figure)
			if distance < _entity.figure_nearest - 0.1 or distance > _entity.figure_farthest + 0.1:
				fault += " %.1f m away" % distance
			if fault != "":
				result["bad"].append("%s at %s: %s" % [FIGURE_KINDS[kind], figure.global_position, fault])
			figure.vanish()
	return result


func _check_figure_places(figure: EntityFigure) -> void:
	_say(figure.find_children("*", "CollisionObject3D", true, false).is_empty(), "figure: cannot be touched")
	var result: Dictionary = await _count_figures(figure, 3)
	var bad: PackedStringArray = result["bad"]
	result.erase("bad")
	var all_kinds: bool = true
	for kind: String in FIGURE_KINDS:
		all_kinds = all_kinds and result[kind] > 0
	_say(all_kinds and bad.is_empty(), "figure: stands on the floor, free, 8 to 20 m away %s %s" % [result, bad.slice(0, 5)])


func _check_figure_timing(figure: EntityFigure) -> void:
	await _begin_figure(FIGURE_SPOTS[0], FIGURE_SPOTS[0] + Vector3(0, 1.6, -5))
	_entity.uses_figure = true
	_entity._mind.sanity = 0.75
	figure.wait_left = 0.0
	await _frames(180)
	_say(not figure.is_standing(), "figure: none while the player's mind is steady")
	_entity._mind.sanity = 0.69
	var came: float = await _wait_for("figure_appeared", 20.0)
	_say(came >= 0.0 and figure.wait_left > 240.0 - 1.0 and figure.wait_left <= 480.0, "figure: comes below 70%% sanity (%.1f s), the next in %.0f s" % [came, figure.wait_left])
	# Nobody looks: it leaves by itself.
	_look_at(_senses_eyes() * 2.0 - figure.global_position)
	var left: float = await _wait_for("figure_gone", 25.0)
	_say(absf(left - _entity.figure_wait_seconds) < 1.0 and _figure_why == &"Unseen", "figure: leaves after %.1f s without being looked at" % left)
	# Not while another trick is on.
	await _begin_figure(FIGURE_SPOTS[0], FIGURE_SPOTS[0] + Vector3(0, 1.6, -5))
	_entity.uses_figure = true
	_entity._mind.sanity = 0.6
	_entity._presence.place = EntityPresence.Place.FURNITURE
	_entity._presence.mimic.is_active = true
	figure.wait_left = 0.0
	await _frames(180)
	_say(not figure.is_standing(), "figure: waits while a copy of furniture is about")
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0
	# The Testing tick, with a steady mind.
	await _begin_figure(FIGURE_SPOTS[0], FIGURE_SPOTS[0] + Vector3(0, 1.6, -5))
	_entity.staying_figure_now = true
	_say(await _wait_for("figure_appeared", 20.0) >= 0.0 and figure.will_stay, "figure: on demand, and that one stays")
	_entity.can_haunt = false
	_say(not figure.is_standing() and not figure.visible, "figure: gone at once with can_haunt off")
	_entity.figure_now = true
	await _frames(120)
	_say(not figure.is_standing() and not figure._must_appear, "figure: the Testing tick does nothing then")
	_entity.can_haunt = true
	_say(figure.wait_left >= 30.0, "figure: waits again when it is back on (%.0f s)" % figure.wait_left)


## Stands down the upper hall, not decided to stay.
func _get_hall_figure(figure: EntityFigure) -> bool:
	for kind: EntityFigure.Kind in [EntityFigure.Kind.HALL, EntityFigure.Kind.DOORWAY]:
		await _begin_figure(FIGURE_SPOTS[0], FIGURE_SPOTS[0] + Vector3(0, 1.6, -5))
		if await _get_figure(kind, 40):
			figure.will_stay = false
			_log.clear()
			_look_at(_senses_eyes() * 2.0 - figure.global_position - Vector3.UP * 1.4)
			await _frames(2)
			_log.clear()
			return true
	_say(false, "figure: no place for the next check")
	return false


func _middle_of(figure: EntityFigure) -> Vector3:
	return figure.global_position + Vector3.UP * 1.4


func _check_figure_light(figure: EntityFigure) -> void:
	if not await _get_hall_figure(figure):
		return
	var swirl: ShadowSwirl = figure.get_node("Swirl") as ShadowSwirl
	var with_smoke: bool = swirl.is_gathered() and swirl.get_shown() == 1.0
	var before: float = _entity.get_sanity()
	_look_at(_middle_of(figure))
	await _frames(3)
	var first: float = before - _entity.get_sanity()
	_say(_log.has("figure_seen") and absf(first - _entity.sanity_lost_by_figure) < 0.01, "figure: seeing it costs %.1f%%" % (first * 100.0))
	before = _entity.get_sanity()
	await _frames(120)
	var cost: float = (before - _entity.get_sanity()) / 2.0
	_say(absf(cost - _entity.sanity_lost_looking) < 0.005 and figure.is_standing() and _log.count("figure_seen") == 1, "figure: then %.3f a second, and it only stands there" % cost)
	# The beam sweeps over it.
	_look_at(_senses_eyes() + (_middle_of(figure) - _senses_eyes()).rotated(Vector3.UP, 0.6))
	await _frames(30)
	_player.flashlight._set_on(true)
	await _frames(10)
	var waits: bool = figure.phase == EntityFigure.Phase.STANDING
	_look_at(_middle_of(figure))
	var ticks: int = 0
	var softly: bool = false
	while figure.visible and ticks < 120:
		await get_tree().physics_frame
		softly = softly or (figure._solid > 0.2 and figure._solid < 0.8)
		ticks += 1
	_say(waits and softly and ticks < 30 and _figure_why == &"Light" and not _player.flashlight.is_blacked_out(), "figure: the beam makes it go in %.2f s, softly" % (ticks / 60.0))
	await _frames(5)
	_say(with_smoke and not swirl.is_gathered() and swirl.get_shown() == 0.0, "figure: dark smoke stands round it, and goes with it (%s, %.2f)" % [with_smoke, swirl.get_shown()])


func _check_figure_staying(figure: EntityFigure) -> void:
	if not await _get_hall_figure(figure):
		return
	figure.will_stay = true
	_look_at(_middle_of(figure))
	_player.flashlight._set_on(true)
	var began: float = await _wait_for("figure_stayed", 1.0)
	var stood: float = await _wait_for("figure_gone", 3.0)
	var dark: bool = _player.flashlight.is_blacked_out() and _player.flashlight.is_on
	var hidden: bool = not figure.visible
	var ticks: int = 0
	while _player.flashlight.is_blacked_out() and ticks < 300:
		await get_tree().process_frame
		ticks += 1
	_say(began >= 0.0 and absf(stood - 1.0) < 0.1 and _figure_why == &"Stayed", "figure: one that stays is in the light for %.2f s" % stood)
	_say(dark and hidden and absf(ticks / 60.0 - _entity.figure_black_seconds) < 0.1 and not figure.visible and _player.flashlight.is_on, "figure: the flashlight fails for %.2f s, and then nobody is there" % (ticks / 60.0))


func _check_figure_closer(figure: EntityFigure) -> void:
	# Not every place has room in front of it: some tries.
	for _i: int in 8:
		if not await _get_hall_figure(figure):
			return
		var place: Vector3 = figure.global_position
		var before: float = _entity._senses.player_floor().distance_to(place)
		_look_at(_middle_of(figure))
		await _frames(20)
		var still: bool = figure.global_position == place
		_look_at(_senses_eyes() * 2.0 - _middle_of(figure))
		await _frames(60)
		if not _log.has("figure_closer"):
			continue
		var nearer: float = before - _player.global_position.distance_to(figure.global_position)
		_look_at(_middle_of(figure))
		await _frames(20)
		_look_at(_senses_eyes() * 2.0 - _middle_of(figure))
		await _frames(90)
		_say(still and nearer > 0.6 and nearer < _entity.figure_closer_metres + 0.1 and _log.count("figure_closer") == 1 and _figure_stands_badly(figure) == "", "figure: %.1f m closer after looking away, only once" % nearer)
		return
	_say(false, "figure: never came closer")


func _check_figure_stepping(figure: EntityFigure) -> void:
	var out_of_sight: int = 0
	for i: int in 4:
		if not await _get_hall_figure(figure):
			return
		_look_at(_middle_of(figure))
		await _frames(10)
		var toward: Vector3 = _player.global_position - figure.global_position
		toward.y = 0.0
		var at: Vector3 = figure.global_position
		var far: bool = figure.phase == EntityFigure.Phase.STANDING
		_player.global_position = at + toward.normalized() * 5.8 + Vector3.UP * 0.05
		var ticks: int = 0
		while figure.visible and ticks < 240:
			_look_at(at + Vector3.UP * 1.4)
			await get_tree().physics_frame
			ticks += 1
		if far and not figure.visible and _figure_why == &"SteppedAside":
			out_of_sight += 1
		# Round the corner is nothing.
		_player.global_position = at + Vector3.UP * 0.05
		await _frames(20)
		if figure.visible or figure.is_standing():
			out_of_sight -= 1
	_say(out_of_sight == 4, "figure: steps out of sight when the player comes near, and is not there any more (%d of 4)" % out_of_sight)


func _check_figure_windows(figure: EntityFigure) -> void:
	_entity.figure_next_window_chance = 1.0
	var followed: int = 0
	var tried: int = 0
	for spot: Vector3 in [FIGURE_SPOTS[2], FIGURE_SPOTS[5], FIGURE_SPOTS[4]]:
		await _begin_figure(spot, spot + Vector3(0, 1.6, -5))
		if not await _get_figure(EntityFigure.Kind.WINDOW, 40):
			continue
		figure.will_stay = false
		var first: Node3D = figure.window
		_look_at(_middle_of(figure))
		await _frames(10)
		_player.flashlight._set_on(true)
		await _wait_for("figure_gone", 2.0)
		_player.flashlight._set_on(false)
		tried += 1
		_log.clear()
		_entity.uses_figure = true
		_entity._mind.sanity = 0.5
		for i: int in 80:
			# On to the next room now and then.
			if i % 10 == 9:
				_player.global_position = [FIGURE_SPOTS[1], FIGURE_SPOTS[2], FIGURE_SPOTS[4], FIGURE_SPOTS[5]].pick_random()
			_look_at(_senses_eyes() + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 5.0)
			if await _wait_for("figure_appeared", 0.5) >= 0.0:
				break
		if not (figure.is_standing() and figure.kind == EntityFigure.Kind.WINDOW and figure.window != first):
			print("      no figure at another window: %s, kind %d, window %s, first %s, wait %.1f, follow %.1f, player %s, log %s" % [figure.describe(), figure.kind, figure.window, first, figure.wait_left, figure._follow_left, _player.global_position, _log])
		if figure.is_standing() and figure.kind == EntityFigure.Kind.WINDOW and figure.window != first:
			followed += 1
			figure.was_seen = true
			figure._vanish(&"Light")
			_log.clear()
			await _frames(180)
			if figure.is_standing():
				followed -= 1
	_say(tried > 0 and followed == tried, "figure: may stand outside another window next, and then no more (%d of %d)" % [followed, tried])
	_entity.figure_next_window_chance = 0.5


func _check_figure_and_hunt(figure: EntityFigure) -> void:
	if not await _get_hall_figure(figure):
		return
	_entity.can_hunt = true
	_entity._state_time = 0.0
	_entity._mind.sanity = 0.0
	var took: float = await _wait_for("took_form", 20.0)
	var why: StringName = _figure_why
	await _frames(20)
	var gone: bool = not figure.visible and not figure.is_standing()
	_log.clear()
	_entity.uses_figure = true
	figure.wait_left = 0.0
	_entity._mind.sanity = 0.5
	_entity.show_figure()
	await _frames(120)
	_say(took >= 0.0 and gone and why == &"Hunt" and not _log.has("figure_appeared"), "figure: goes when a hunt starts, and none comes during it")
	_entity.fade_away()
	_entity.can_hunt = false
	_entity.uses_figure = false


func _check_figure_chance(figure: EntityFigure) -> void:
	figure.vanish()
	var staying: int = 0
	_entity.set_block_signals(true)
	for _i: int in 8000:
		figure._put(Vector3(23.5, 4.8, 9))
		staying += int(figure.will_stay)
	_entity.set_block_signals(false)
	figure.vanish()
	_say(staying > 850 and staying < 1150, "figure: 1 in %.1f stays in the light (%d of 8000)" % [8000.0 / maxi(staying, 1), staying])


## Round the great room, clear of what the checks put there.
const FOLLOW_ROUND: PackedVector3Array = [Vector3(3, 0, 17), Vector3(13, 0, 17), Vector3(13, 0, 30), Vector3(3, 0, 30)]

var _route: PackedVector3Array = []
var _route_next: int = 0
## Every place the player's feet were, and what is wrong with the steps behind them.
var _feet: PackedVector3Array = []
var _steps: PackedVector3Array = []
var _step_loud: Array[float] = []
var _follow_faults: Array[String] = []
var _own_step_at: int = 0
var _delays: Array[int] = []


## The steps behind the player: when they come, where they are, and what turning round does.
func _check_follower() -> void:
	var follower: EntityFollower = _entity._follower
	_watch_follower()
	_entity.can_hunt = false
	_entity.copies_furniture = false
	_entity.uses_tv = false
	_lamp.set_on(false)
	await _check_follow_timing(follower)
	await _check_follow_steps(follower)
	await _check_follow_stopping(follower)
	await _check_follow_quiet(follower)
	await _check_follow_stairs(follower)
	await _check_follow_not_turning(follower)
	await _check_follow_turning(follower)
	await _check_follow_death(follower)
	await _check_follow_and_others(follower)
	_check_follow_chance(follower)
	_say(_follow_faults.is_empty(), "follower: every step is on the way the player walked, none through a wall %s" % [_follow_faults.slice(0, 5)])
	follower.vanish()
	_release_keys()
	_entity.uses_follower = false
	_entity.can_hunt = true
	_entity.copies_furniture = true
	_entity.uses_tv = true


func _watch_follower() -> void:
	if _entity.follower_gone.is_connected(_on_follower_gone):
		return
	_entity.follower_gone.connect(_on_follower_gone)
	_entity.follower_stepped.connect(_on_follower_step)
	_entity.follower_creaked.connect(func(_p: Vector3) -> void: _log.append("follower_creaked"))
	_entity.follower_struck.connect(func(_p: Vector3) -> void: _log.append("follower_struck"))
	_player.get_node("Footsteps").connect("stepped", func(_p: Vector3, _g: PlayerController.Gait, _db: float) -> void:
		_log.append("own_step")
		_own_step_at = Engine.get_physics_frames())


func _on_follower_gone(_place: Vector3) -> void:
	_log.append("follower_gone")


func _on_follower_step(place: Vector3, loudness: float, surface: FootstepSurface) -> void:
	_log.append("follower_step")
	_delays.append(Engine.get_physics_frames() - _own_step_at)
	var nearest: float = INF
	for feet: Vector3 in _feet:
		nearest = minf(nearest, feet.distance_to(place))
	if nearest > 0.15:
		_follow_faults.append("%.2f m off the way at %s" % [nearest, place])
	if surface == null or loudness <= 0.0 or loudness > 1.0:
		_follow_faults.append("loudness %.2f, surface %s" % [loudness, surface])
	if not _steps.is_empty() and _steps[-1].distance_to(place) < 2.0 \
			and not _entity._senses.first_hit(_steps[-1] + Vector3.UP * 1.0, place + Vector3.UP * 1.0, []).is_empty() \
			and not _entity._senses.first_hit(_steps[-1] + Vector3.UP * 0.4, place + Vector3.UP * 0.4, []).is_empty() \
			and _entity._navigation.path(_steps[-1], place).size() < 3:
		_follow_faults.append("something solid between %s and %s" % [_steps[-1], place])
	_steps.append(place)
	_step_loud.append(loudness)


func _release_keys() -> void:
	for action: String in ["crawl", "crouch", "sprint", "move_forward", "move_back"]:
		Input.action_release(action)


## One frame of walking along the route, turning like a person does.
func _walk_on() -> void:
	var goal: Vector3 = _route[_route_next]
	var gap: Vector3 = goal - _player.global_position
	gap.y = 0.0
	if gap.length() < 0.4:
		_route_next = (_route_next + 1) % _route.size()
	else:
		var wanted: float = atan2(-gap.x, -gap.z)
		_player.rotation.y += clampf(angle_difference(_player.rotation.y, wanted), -0.07, 0.07)
	Input.action_press("move_forward")
	await get_tree().physics_frame
	_feet.append(_player.global_position)


func _walk(seconds: float) -> void:
	for _i: int in int(seconds * 60.0):
		await _walk_on()


func _walk_until(what: String, seconds: float) -> bool:
	for _i: int in int(seconds * 60.0):
		if _log.has(what):
			return true
		await _walk_on()
	return _log.has(what)


func _stand(seconds: float) -> void:
	_release_keys()
	for _i: int in int(seconds * 60.0):
		await get_tree().physics_frame
		_feet.append(_player.global_position)


## The player walks a route, with nobody behind them.
func _begin_walk(route: PackedVector3Array, metres: float) -> void:
	_entity._follower.vanish()
	await _place(route[0] + Vector3.UP * 0.05, Vector3(30, 4.8, 9), Entity.State.GONE)
	_entity.is_physical = false
	_entity._body.come_apart()
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0
	_entity._follower.wait_left = 100000.0
	_route = route
	_route_next = 1
	_look_at(route[1] + Vector3.UP * 1.6)
	_feet.clear()
	_steps.clear()
	_delays.clear()
	_step_loud.clear()
	_player.velocity = Vector3.ZERO
	# Put nearby is no new start for it, but here nothing from before may count.
	_entity._follower._last_feet = Vector3.INF
	await _stand(0.2)
	_feet.clear()
	await _walk(metres / _player.walk_speed)


## Somebody behind the player, for as long as it takes.
func _get_follower(kills: bool = true, visits: int = 0, route: PackedVector3Array = FOLLOW_ROUND) -> bool:
	await _begin_walk(route, 7.0)
	_entity._follower.visits = visits
	_log.clear()
	_entity.follow_player(kills)
	if not await _walk_until("follower_step", 12.0):
		_say(false, "follower: nobody came for the next check")
		return false
	_entity._follower._stay_left = 100000.0
	await _walk(1.0)
	return true


## Turns by this many degrees on the spot or while walking, so many each frame.
func _turn_by(degrees: float, each_frame: float) -> void:
	var left: float = absf(degrees)
	while left > 0.0:
		var now: float = minf(each_frame, left)
		_player.rotation.y += deg_to_rad(now) * signf(degrees)
		left -= now
		await get_tree().physics_frame
		_feet.append(_player.global_position)


func _check_follow_timing(follower: EntityFollower) -> void:
	_entity.uses_follower = true
	await _begin_walk(FOLLOW_ROUND, 7.0)
	_log.clear()
	_entity._mind.sanity = 0.8
	follower.wait_left = 0.0
	await _walk(5.0)
	_say(not follower.is_following(), "follower: nobody while the player's mind is steady")
	_entity._mind.sanity = 0.08
	await _walk(3.0)
	_say(not follower.is_following(), "follower: nobody when a hunt is near")
	await _stand(0.5)
	_entity._mind.sanity = 0.7
	await _stand(3.0)
	_say(not follower.is_following(), "follower: nobody while the player stands")
	_entity._mind.sanity = 0.7
	var came: bool = await _walk_until("follower_step", 8.0)
	var wait: float = follower.wait_left
	var stay: float = follower._stay_left
	_say(came and wait > _entity.follow_shortest - 2.0 and wait <= _entity.follow_longest and stay > 18.0 and stay <= 40.0, "follower: comes below 75%% sanity, for %.0f s, the next in %.0f s" % [stay, wait])
	_say(_entity._presence.place == EntityPresence.Place.NOWHERE and _entity.is_other_trick_on(), "follower: nothing else while it is there")
	came = await _walk_until("follower_gone", stay + 1.0)
	_log.clear()
	await _walk(3.0)
	_say(came and not _log.has("follower_step"), "follower: then the steps stop while the player walks on")
	# Out in the open.
	await _begin_walk([Vector3(28, 0, 60), Vector3(40, 0, 60)], 6.0)
	_entity.follow_player()
	await _walk(2.0)
	_say(not follower.is_following(), "follower: only indoors")
	follower.vanish()
	# With the figure about.
	await _begin_walk(FOLLOW_ROUND, 7.0)
	_entity._figure._put(Vector3(3, 0, 30))
	_entity._mind.sanity = 0.7
	follower.wait_left = 0.0
	for _i: int in 60:
		await _walk_on()
	_say(not follower.is_following(), "follower: waits while the figure is about")
	_entity._figure.vanish()


func _check_follow_steps(follower: EntityFollower) -> void:
	var gaps: Array[float] = []
	var delays: Array[int] = []
	for visit: int in 3:
		if not await _get_follower(true, visit * 2):
			return
		_delays.clear()
		_log.clear()
		await _walk(6.0)
		gaps.append(follower._walked - follower._at)
		delays.append_array(_delays)
		if visit == 0:
			_say(absi(_log.count("own_step") - _log.count("follower_step")) <= 1 and _log.count("own_step") > 8, "follower: a step for each of the player's (%d and %d)" % [_log.count("follower_step"), _log.count("own_step")])
	_say(gaps[0] > gaps[1] and gaps[1] > gaps[2] and gaps[2] > 2.0 and gaps[0] < 6.0, "follower: closer each time %s" % [gaps])
	delays.sort()
	_say(delays[0] >= 6 and delays[-1] <= 9, "follower: %.2f to %.2f s after the player's step" % [delays[0] / 60.0, delays[-1] / 60.0])
	var walking: float = _step_loud[-1]
	Input.action_press("sprint")
	await _walk(1.5)
	_delays.clear()
	await _walk(4.0)
	Input.action_release("sprint")
	_delays.sort()
	_say(_delays.size() > 8 and _delays[-1] - _delays[0] >= 3 and _step_loud[-1] > walking, "follower: runs too, a little out of time (%.2f to %.2f s after), and louder %s" % [_delays[0] / 60.0, _delays[-1] / 60.0, [_delays.size(), walking, _step_loud[-1]]])


## With the kill certain: whoever only stops is always safe.
func _check_follow_stopping(follower: EntityFollower) -> void:
	for visits: int in [0, 4]:
		if not await _get_follower(true, visits):
			return
		await _walk_until("own_step", 2.0)
		_player.flashlight._set_on(true)
		_log.clear()
		_release_keys()
		var before: float = _entity.get_sanity()
		await _stand(3.0)
		var wanted: int = 1 if visits == 0 else 2
		var own: int = _log.count("own_step")
		# A step of the player's own as they come to a stop has its answer too.
		var extra: int = _log.count("follower_step") - own
		# The flashlight is on: it gives nothing back, so all of this is the follower's.
		var lost: float = before - _entity.get_sanity()
		_say(extra >= wanted and extra <= wanted + 1 and follower.is_following() and absf(lost - wanted * 0.02) < 0.004, "follower: %d more after the player stops, %.1f%% sanity" % [extra, lost * 100.0])
		_log.clear()
		await _stand(1.6)
		_say(_log == ["follower_gone"] and not follower.is_following(), "follower: gone after 4 s, with nothing else to notice %s" % [_log])
	var safe: int = 0
	for _i: int in 30:
		if not await _get_follower(true, randi_range(0, 6)):
			return
		_log.clear()
		await _stand(4.6)
		# Once it is gone, turning round is nothing.
		await _turn_by(180.0, 12.0)
		await _stand(1.0)
		safe += int(_log.has("follower_gone") and not _log.has("follower_struck") and not _log.has("caught"))
	_say(safe == 30, "follower: stopping without turning is safe, %d of 30 with the kill certain" % safe)
	# Stops and goes, again and again.
	if not await _get_follower(true):
		return
	_log.clear()
	for _i: int in 6:
		await _stand(1.5)
		await _walk(2.5)
	_say(follower.is_following() and not _log.has("follower_struck") and not _log.has("follower_gone"), "follower: stopping for a moment does not shake it off")


func _check_follow_quiet(follower: EntityFollower) -> void:
	for action: String in ["crouch", "crawl"]:
		if not await _get_follower():
			return
		Input.action_press(action)
		await _walk(0.4)
		_log.clear()
		var place: Vector3 = _steps[-1]
		await _walk(6.0)
		_say(not _log.has("follower_step") and _log.count("follower_creaked") == 1 and follower._place_at(follower._at).distance_to(place) < 0.1 and follower.is_following(), "follower: %s: silence, and one creak where it stood" % action)
		Input.action_release(action)
		await _walk(3.0)
		_say(_log.has("follower_step"), "follower: walks again with the player")


func _check_follow_stairs(follower: EntityFollower) -> void:
	# From the entrance hall up to the landing.
	if not await _get_follower(true, 0, [Vector3(28, 0, 30), Vector3(22.8, 0, 24), Vector3(22.8, 2, 17), Vector3(22.8, 4.8, 9), Vector3(35, 4.8, 9)]):
		return
	var below: int = 0
	var all: int = 0
	for _i: int in 60 * 6:
		var count: int = _steps.size()
		await _walk_on()
		if _steps.size() > count and _player.global_position.y > 1.5 and _player.global_position.y < 4.5:
			all += 1
			below += int(_steps[-1].y < _player.global_position.y - 0.6)
	_say(all > 3 and below == all, "follower: on the stairs it is on the steps below (%d of %d)" % [below, all])
	_say(follower.is_following() and not _log.has("follower_struck"), "follower: climbing is no turning round")


func _check_follow_not_turning(follower: EntityFollower) -> void:
	# Two times round the room: four bends each.
	if not await _get_follower():
		return
	await _walk(46.0)
	_say(follower.is_following() and not _log.has("follower_struck"), "follower: bends are walking, not turning round")
	# Looks about by less than 120 degrees, walking and standing.
	for side: float in [-1.0, 1.0]:
		await _walk(5.0)
		await _walk_out_of_bend(follower)
		Input.action_release("move_forward")
		await _turn_by(105.0 * side, 6.0)
		await _stand(0.5)
		await _turn_by(-105.0 * side, 6.0)
		await _stand(0.3)
	_say(follower.is_following() and not _log.has("follower_struck"), "follower: looking about by 105 degrees is nothing")
	# Backwards, still looking ahead.
	await _walk(3.0)
	await _walk_out_of_bend(follower)
	_release_keys()
	Input.action_press("move_back")
	for _i: int in 90:
		await get_tree().physics_frame
		_feet.append(_player.global_position)
	Input.action_release("move_back")
	_say(not _log.has("follower_struck"), "follower: walking backwards is no turning round")
	# Through the house, round corners and through doors.
	for goals: Array in [[Vector3(28.5, 0, 28), Vector3(47, 0, 9)], [Vector3(24, 4.8, 9), Vector3(50, 4.8, 24)]]:
		_entity._navigation.closest(goals[0])
		var way: PackedVector3Array = _entity._navigation.path(goals[0], goals[1])
		_open_doors_on(way)
		if not await _get_follower_there(way):
			continue
		for _i: int in 60 * 30:
			if _player.global_position.distance_to(way[-1]) < 1.0 or not follower.is_following():
				break
			await _walk_on()
		_say(not _log.has("follower_struck"), "follower: no turning round on the way through the house (%d bends, %d steps behind)" % [way.size() - 2, _steps.size()])
	_close_doors()


## Until the player goes straight on again, with some way left.
func _walk_out_of_bend(follower: EntityFollower) -> void:
	for _i: int in 600:
		var left: Vector3 = _route[_route_next] - _player.global_position
		if left.length() > 2.0 and rad_to_deg(_player.global_basis.z.angle_to(-follower._heading)) < 2.0:
			return
		await _walk_on()


func _open_doors_on(way: PackedVector3Array) -> void:
	for door: Door in _entity._navigation.doors:
		var middle: Vector3 = door.to_global(Vector3(door.width * 0.5, 0.0, 0.0))
		for i: int in range(1, way.size()):
			if Geometry3D.get_closest_point_to_segment(middle, way[i - 1], way[i]).distance_to(middle) < 1.5:
				door.is_open = true
				door._target_angle = door.open_angle
				door._angle = door.open_angle
				(door.get_node("Hinge") as Node3D).rotation_degrees.y = door.open_angle


## Along a way that is walked only once: closing the doors again would be in the way.
func _get_follower_there(way: PackedVector3Array) -> bool:
	var angles: Dictionary[Door, bool] = {}
	for door: Door in _entity._navigation.doors:
		angles[door] = door.is_open
	await _begin_walk(way, 0.0)
	for door: Door in angles:
		if angles[door]:
			door.is_open = true
			door._target_angle = door.open_angle
			door._angle = door.open_angle
			(door.get_node("Hinge") as Node3D).rotation_degrees.y = door.open_angle
	_log.clear()
	_entity._follower.visits = 0
	_entity.follow_player(true)
	if not await _walk_until("follower_step", 14.0):
		_say(false, "follower: nobody came on the way through the house")
		return false
	_entity._follower._stay_left = 100000.0
	return true


func _check_follow_turning(follower: EntityFollower) -> void:
	# On the spot: at once, in small steps, and while walking on.
	for speed: float in [15.0, 0.8]:
		if not await _get_follower():
			return
		await _stand(0.5)
		_log.clear()
		var turned: float = 0.0
		while turned < 180.0 and not _log.has("follower_struck"):
			# Rests now and then, never long enough for it to be gone.
			await _turn_by(speed, speed)
			turned += speed
		_say(_log.has("follower_struck") and turned >= 104.0 and turned <= 150.0, "follower: turning round on the spot counts, %.1f degrees a frame (at %.0f)" % [speed, turned])
		_entity.can_haunt = false
		_entity.can_haunt = true
	for each_frame: float in [6.0, 2.0, 1.2]:
		if not await _get_follower():
			return
		_log.clear()
		Input.action_press("move_forward")
		await _turn_by(200.0, each_frame)
		await _walk_straight(1.0)
		_say(_log.has("follower_struck"), "follower: turning back while walking counts, %.0f degrees a second" % (each_frame * 60.0))
		_entity.can_haunt = false
		_entity.can_haunt = true
	# Walking on while looking back over the shoulder.
	if not await _get_follower():
		return
	_release_keys()
	Input.action_press("move_back")
	_log.clear()
	await _turn_by(150.0, 15.0)
	await _stand(0.1)
	_say(_log.has("follower_struck"), "follower: looking back over the shoulder counts")
	_entity.can_haunt = false
	_entity.can_haunt = true
	# Nobody there, as nearly always.
	_entity.follow_kill_chance = 0.0
	if not await _get_follower(false):
		return
	await _stand(0.9)
	_log.clear()
	var before: float = _entity.get_sanity()
	await _turn_by(160.0, 10.0)
	var lost: float = before - _entity.get_sanity()
	await _walk_straight(1.5)
	_say(absf(lost - 0.05) < 0.005 and _log.count("follower_gone") == 1 and not _log.has("follower_step") and not _log.has("follower_struck") and not (follower.get_node("Body") as Node3D).visible, "follower: mostly nobody is there, and it costs %.1f%%" % (lost * 100.0))
	_entity.follow_kill_chance = 0.125


func _walk_straight(seconds: float) -> void:
	Input.action_press("move_forward")
	for _i: int in int(seconds * 60.0):
		await get_tree().physics_frame
		_feet.append(_player.global_position)
	Input.action_release("move_forward")


func _check_follow_death(follower: EntityFollower) -> void:
	var body: Node3D = follower.get_node("Body")
	if not await _get_follower():
		return
	_player.flashlight._set_on(false)
	_log.clear()
	await _turn_by(180.0, 15.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var camera: Camera3D = get_viewport().get_camera_3d()
	var seen: bool = body.is_visible_in_tree() and camera.is_position_in_frustum(body.global_position) and follower._entity._senses.is_clear_to_eyes(body.global_position)
	var struck: bool = _log.has("follower_struck") and not _log.has("caught") and _player.is_held()
	var ticks: int = 0
	while not _log.has("caught") and ticks < 120:
		await get_tree().physics_frame
		ticks += 1
	_say(struck and seen and ticks > 20 and ticks < 40, "follower: in the player's face, and %.2f s later they are dead" % (ticks / 60.0))
	await get_tree().process_frame
	_say(not body.visible and not follower.is_following() and _entity.state == Entity.State.CAUGHT and _log.count("caught") == 1, "follower: dead the same way as in a hunt, once, and nothing is left standing there")
	_entity._change_state(Entity.State.GONE)
	_entity._state_time = -100000.0
	# With the face to a wall, there is less room.
	if not await _get_follower():
		return
	await _stand(0.3)
	_player.global_position = _player.global_position
	follower._must_kill = true
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(3, 3, 0.1)
	wall.add_child(shape)
	_level.add_child(wall)
	wall.global_position = _player.global_position + _player.global_basis.z * 0.45 + Vector3.UP * 1.5
	wall.rotation.y = _player.rotation.y
	await _turn_by(180.0, 20.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var distance: float = camera.global_position.distance_to(body.global_position)
	_say(_log.has("follower_struck") and distance < 0.4 and distance > 0.1, "follower: in front of a wall it is as near as it fits (%.2f m)" % distance)
	wall.queue_free()
	# Switched off in the middle of it.
	_log.clear()
	_entity.can_haunt = false
	var gone: bool = not body.visible and not _player.is_held() and not follower.is_following()
	await _frames(90)
	_say(gone and not _log.has("caught") and _entity.state == Entity.State.GONE, "follower: can_haunt off in the middle of it: no death")
	_entity.follow_now = true
	_entity.follow_and_kill_now = true
	await _walk(3.0)
	_say(not follower.is_following() and not follower.is_wanted(), "follower: with can_haunt off the Testing ticks do nothing")
	_entity.can_haunt = true


func _check_follow_and_others(follower: EntityFollower) -> void:
	# A hunt starts while it follows: it is gone, and turning round does nothing.
	if not await _get_follower():
		return
	_log.clear()
	_entity.can_hunt = true
	_entity._state_time = 0.0
	_entity._mind.sanity = 0.0
	var took: bool = await _walk_until("took_form", 20.0)
	var gone: bool = not follower.is_following() and _log.has("follower_gone")
	_log.clear()
	_entity.follow_player(true)
	_release_keys()
	await _turn_by(180.0, 15.0)
	await _frames(30)
	_say(took and gone and not _log.has("follower_struck") and not _log.has("follower_step") and not follower.is_wanted(), "follower: gone when a hunt starts, and never in one")
	_entity.fade_away()
	_entity.can_hunt = false
	# The last of the sanity goes while it is in the player's face: one death, no hunt.
	if not await _get_follower():
		return
	_entity.can_hunt = true
	_entity._state_time = 0.0
	_log.clear()
	_release_keys()
	await _turn_by(180.0, 15.0)
	_entity._mind.sanity = 0.0
	await _frames(90)
	_say(_log.count("caught") == 1 and not _log.has("took_form") and not _entity.is_physical, "follower: no hunt while it strikes, or after")
	_entity.can_hunt = false
	_entity._change_state(Entity.State.GONE)
	_entity._state_time = -100000.0
	# A door shut behind the player holds it: here a wall that comes down.
	if not await _get_follower():
		return
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(3, 3, 0.1)
	wall.add_child(shape)
	_level.add_child(wall)
	wall.global_position = _player.global_position + _player.global_basis.z * 1.5 + Vector3.UP * 1.5
	wall.rotation.y = _player.rotation.y
	var side: Vector3 = _player.global_basis.z
	var at: Vector3 = wall.global_position
	_steps.clear()
	_log.clear()
	var ended: bool = await _walk_until("follower_gone", 6.0)
	var through: int = 0
	for place: Vector3 in _steps:
		through += int((place - at).dot(side) < 0.0)
	_say(ended and through == 0, "follower: a door shut behind the player ends it, it walks through nothing")
	wall.queue_free()


func _check_follow_chance(follower: EntityFollower) -> void:
	var killed: int = 0
	_entity.set_block_signals(true)
	follower.set_block_signals(true)
	for _i: int in 8000:
		follower.phase = EntityFollower.Phase.FOLLOWING
		follower._must_kill = false
		follower._answer_turn()
		killed += int(follower.is_striking())
		follower.vanish()
	follower.set_block_signals(false)
	_entity.set_block_signals(false)
	_entity._mind.sanity = 1.0
	_say(killed > 850 and killed < 1150, "follower: turning round kills 1 time in %.1f (%d of 8000)" % [8000.0 / maxi(killed, 1), killed])


## Past the furniture that is placed in the main scene.
func _check_follower_round_furniture() -> void:
	_watch_follower()
	_follow_faults.clear()
	var steps: int = 0
	var struck: int = 0
	for goals: Array in [[Vector3(28.5, 0, 28), Vector3(8, 0, 16)], [Vector3(8, 0, 16), Vector3(47, 0, 9)], [Vector3(24, 4.8, 9), Vector3(8, 4.8, 22)]]:
		var way: PackedVector3Array = _entity._navigation.path(_entity._navigation.closest(goals[0]), _entity._navigation.closest(goals[1]))
		_open_doors_on(way)
		if not await _get_follower_there(way):
			continue
		for _i: int in 60 * 30:
			if _player.global_position.distance_to(way[-1]) < 1.0 or not _entity._follower.is_following():
				break
			await _walk_on()
		steps += _steps.size()
		struck += _log.count("follower_struck")
	_say(steps > 20 and struck == 0 and _follow_faults.is_empty(), "placed furniture: %d steps behind the player, all on their way %s" % [steps, _follow_faults.slice(0, 5)])
	_entity._follower.vanish()
	_release_keys()
	_close_doors()


## Killed by it, with the level starting again as it does in the game.
func _check_dying_by_follower() -> void:
	get_tree().change_scene_to_file(_scene)
	await _frames(10)
	var entity: Entity = get_tree().current_scene.get_node("Entity")
	await entity.get_node("Navigation").ready_to_walk
	await _frames(2)
	var died: Array[bool] = [false]
	entity.caught.connect(func() -> void: died[0] = true)
	entity._follower._strike_left = 0.3
	entity._follower._must_kill = true
	entity._follower.phase = EntityFollower.Phase.FOLLOWING
	entity._follower._answer_turn()
	await _frames(45)
	var black: bool = _is_black(entity)
	await get_tree().create_timer(3.0).timeout
	await _frames(30)
	var again: Entity = get_tree().current_scene.get_node_or_null("Entity") if get_tree().current_scene != null else null
	if again != null and not again._navigation.is_ready:
		await again._navigation.ready_to_walk
		await _frames(2)
	var player: PlayerController = again._player if again != null else null
	_say(died[0] and black and player != null and not is_instance_valid(entity) and again.state == Entity.State.GONE and not again._follower.is_following() \
			and again._follower.visits == 0 and not player.is_held() and player.is_physics_processing(), "follower: its kill starts the level again, clean")


## What is placed in the main scene goes into the level, or out of it again.
func _put_rooms(inside: bool) -> void:
	if inside:
		_level.add_child(_rooms)
	else:
		_level.remove_child(_rooms)
	for piece: Node3D in _own_pieces:
		piece.position.y += -100.0 if inside else 100.0
	await _frames(3)
	_entity._navigation.rebuild()
	while _entity._navigation._baking:
		await get_tree().physics_frame
	await _frames(3)


## A player standing somewhere, the entity without a body, and no copy.
func _begin_copy(at: Vector3, look: Vector3) -> void:
	var mimic: EntityMimic = _entity._presence.mimic
	await _place(at, Vector3(30, 4.8, 9), Entity.State.GONE)
	_entity.is_physical = false
	_entity._body.come_apart()
	_entity._presence.leave()
	_entity._presence._must_copy = false
	_entity._presence._copy_left = 100000.0
	for _i: int in 120:
		if mimic.copy == null and not mimic.hand.is_out():
			break
		_look_at(at + (at - (mimic.spot())) + Vector3.UP * 1.6)
		await get_tree().physics_frame
	_look_at(look)
	await _frames(3)
	_log.clear()


## Turns up as a copy of the chair, with only what the check needs.
func _get_copy(player_at: Vector3, with_hand: bool, with_roaches: bool) -> bool:
	_entity.copied_pieces = ["dining_chair"]
	await _begin_copy(player_at, player_at + Vector3(0, 1.6, -5))
	_entity.hand_chance = 1.0 if with_hand else 0.0
	_entity.roach_chance = 1.0 if with_roaches else 0.0
	_entity.copy_furniture()
	return await _wait_for("copy_appeared", 5.0) >= 0.0


func _check_copy_places(mimic: EntityMimic) -> void:
	var kinds: Dictionary[String, int] = {}
	var hands: int = 0
	var roaches: int = 0
	var count: int = 0
	var bad: Array[String] = []
	var lamps: int = get_tree().get_nodes_in_group("light_fixtures").size()
	# In the great room, then in the bedroom by the nightstand.
	for spot: Array in [[Vector3(8, 0.05, 17), 45], [Vector3(12, 4.85, 6), 15]]:
		await _begin_copy(spot[0], (spot[0] as Vector3) + Vector3(0, 1.6, -4))
		for i: int in spot[1]:
			_player.rotation.y = TAU * i / 7.0
			await _frames(1)
			if not _appear(mimic):
				continue
			await _frames(1)
			count += 1
			var file: String = mimic.original.scene_file_path.get_file().get_basename()
			kinds[file] = kinds.get(file, 0) + 1
			hands += int(mimic.has_hand)
			roaches += int(mimic.has_roaches)
			var at: Vector3 = mimic.copy.global_position
			if at.distance_to(mimic.original.global_position) > 3.6:
				bad.append("far from the original")
			if absf(at.y - (spot[0] as Vector3).y) > 0.1:
				bad.append("not on the floor")
			for door: Door in _entity._navigation.doors:
				if door.to_global(Vector3(door.width * 0.5, 0, 0)).distance_to(at) < 1.6:
					bad.append("at a door")
			for shape: Node in mimic.copy.find_children("*", "CollisionShape3D", true, false):
				var query := PhysicsShapeQueryParameters3D.new()
				query.shape = (shape as CollisionShape3D).shape
				query.transform = (shape as CollisionShape3D).global_transform.translated(Vector3.UP * 0.02)
				query.exclude = [(mimic.copy as CollisionObject3D).get_rid()]
				for hit: Dictionary in _level.get_world_3d().direct_space_state.intersect_shape(query):
					bad.append("in " + String((hit["collider"] as Node).name))
			if get_tree().get_nodes_in_group("light_fixtures").size() != lamps \
					or not mimic.copy.find_children("*", "Light3D", true, false).is_empty():
				bad.append("counts as a lamp")
			if mimic.appear():
				bad.append("two at once")
			var place: Vector3 = mimic.copy.global_position
			mimic.let_be()
			for _j: int in 30:
				if mimic.copy == null:
					break
				_look_at(_senses_eyes() * 2.0 - place)
				await get_tree().physics_frame
			if mimic.copy != null:
				bad.append("did not go")
				break
	_say(count >= 30 and bad.is_empty(), "furniture: %d copies on free floor by the original, not at doors %s %s" % [count, kinds, bad])
	_say(kinds.get("nightstand", 0) > 0 and kinds.get("floor_lamp", 0) > 0, "furniture: copies the nightstand in the bedroom, and a floor lamp that is no lamp")
	_say(hands > 0 and hands < count and roaches > 0 and roaches < count, "furniture: a random mix, %d hands and %d roaches in %d" % [hands, roaches, count])


func _check_copy_timing(mimic: EntityMimic) -> void:
	await _begin_copy(Vector3(8, 0.05, 17), Vector3(8, 1.6, 12))
	_entity._presence._copy_left = 0.0
	await _frames(150)
	_say(mimic.copy == null, "furniture: none while the player's mind is steady")
	_entity._mind.sanity = 0.7
	var took: float = await _wait_for("copy_appeared", 20.0)
	var wait: float = _entity._presence._copy_left
	_say(took >= 0.0 and wait > _entity.copy_shortest - 1.0 and wait <= _entity.copy_longest, "furniture: comes below 80%% sanity (%.1f s), the next in %.0f s" % [took, wait])
	# Walks off without ever seeing it: it stays. Sees it and leaves: it goes.
	await _frames(240)
	_say(mimic.copy != null, "furniture: waits for the player to find it")
	if mimic.copy == null:
		return
	_look_at(mimic.copy.global_position + Vector3.UP * 0.5)
	await _frames(20)
	_player.global_position = Vector3(23.5, 4.85, 9)
	_say(await _wait_for("copy_went", 6.0) >= 0.0, "furniture: goes when the player has left")


func _check_copy_turning(mimic: EntityMimic) -> void:
	if not await _get_copy(Vector3(8, 0.05, 16), false, false):
		_say(false, "furniture: no copy to turn")
		return
	var at: Vector3 = mimic.copy.global_position
	var normal: float = mimic._normal_yaw
	var ways: Array[float] = []
	var faults: int = 0
	for round_: int in 3:
		for aside: float in [36.0, 0.0]:
			for frame: int in 40:
				_look_at(at + Vector3.UP * 0.6)
				_player.rotation.y += deg_to_rad(aside)
				await get_tree().physics_frame
				if frame < 3:
					continue
				var toward: Vector3 = _player.global_position - at
				var wanted: float = atan2(toward.x, toward.z) if aside > 0.0 else normal
				if absf(angle_difference(mimic.copy.global_rotation.y, wanted)) > deg_to_rad(13.0):
					faults += 1
				var yaw: float = snappedf(mimic.copy.global_rotation.y, 0.01)
				if not ways.has(yaw):
					ways.append(yaw)
	_say(faults == 0 and ways.size() == 2 and _log.has("copy_turned"), "furniture: faces the player off to the side, normal when looked at, never in between (%d wrong, %d ways)" % [faults, ways.size()])
	_say(mimic.copy.global_position == at, "furniture: stays in its place")


## Walks at the copy until the hand has hold, from another side if something is in the way.
## Returns false if it never does.
func _walk_into_hand(mimic: EntityMimic) -> bool:
	# First from the side away from the original, which would be in the way.
	var away: Vector3 = (mimic.copy.global_position - mimic.original.global_position).normalized() * 2.2
	for side: float in [0.0, 50.0, -50.0]:
		if mimic.copy == null:
			break
		_player.global_position = mimic.copy.global_position + away.rotated(Vector3.UP, deg_to_rad(side)) + Vector3.UP * 0.05
		_player.velocity = Vector3.ZERO
		Input.action_press("move_forward")
		for _i: int in 200:
			if _log.has("hand_grabbed"):
				return true
			if mimic.copy != null:
				_look_at(mimic.copy.global_position + Vector3.UP * 0.4)
			await get_tree().physics_frame
		var against: Array[String] = []
		for index: int in _player.get_slide_collision_count():
			against.append(String((_player.get_slide_collision(index).get_collider() as Node).get_path()))
		print("      no hand from %d degrees: player %s, copy %s, original %s, against %s, %s" % [side, _player.global_position,
				mimic.spot(), mimic.original.global_position if mimic.original != null else Vector3.INF, against, mimic.describe()])
	return false


func _check_copy_hand(mimic: EntityMimic) -> void:
	if not await _get_copy(Vector3(8, 0.05, 16), true, false):
		_say(false, "furniture: no copy to grab from")
		return
	_look_at(mimic.copy.global_position + Vector3.UP * 0.4)
	await _frames(60)
	_say(not _log.has("hand_reached"), "hand: stays in while the player keeps away")
	var ok: bool = await _walk_into_hand(mimic)
	var sanity: float = _entity.get_sanity()
	var at: Vector3 = _player.global_position
	var gap: Vector3 = mimic.copy.global_position - at
	_say(ok and Vector2(gap.x, gap.z).length() < _entity.hand_distance + 0.05, "hand: grabs at %.2f m" % Vector2(gap.x, gap.z).length())
	_say(absf(sanity - 0.85) < 0.03, "hand: costs 15%% sanity (%.2f left)" % sanity)
	# The player keeps pulling, away from it.
	_look_at(at * 2.0 - mimic.copy.global_position + Vector3.UP * 1.6)
	var ticks: int = 0
	var moved: float = 0.0
	while not _log.has("hand_let_go") and ticks < 300:
		moved = maxf(moved, _player.global_position.distance_to(at))
		await get_tree().physics_frame
		ticks += 1
	_say(moved < 0.05 and absf(ticks / 60.0 - _entity.hand_hold_seconds) < 0.1, "hand: holds the player still for %.2f s (moved %.2f m)" % [ticks / 60.0, moved])
	await _frames(45)
	_say(_player.global_position.distance_to(at) > 0.5 and not _player.is_held(), "hand: lets go, the player walks off")
	await _frames(20)
	_say(not mimic.hand.is_out() and not mimic.hand.visible, "hand: slides back under")
	_log.clear()
	var again: bool = mimic.copy != null and await _walk_near(mimic, 90)
	_say(not again, "hand: only once for each copy")
	Input.action_release("move_forward")


func _walk_near(mimic: EntityMimic, frames: int) -> bool:
	_player.global_position = mimic.copy.global_position + (_player.global_position - mimic.copy.global_position).limit_length(1.0)
	_look_at(mimic.copy.global_position + Vector3.UP * 0.4)
	await _frames(frames)
	return _log.has("hand_reached")


func _check_copy_roaches(mimic: EntityMimic) -> void:
	if not await _get_copy(Vector3(8, 0.05, 16), false, true):
		_say(false, "furniture: no copy with roaches")
		return
	_player.flashlight._set_on(true)
	var place: Vector3 = mimic.copy.global_position
	var ticks: int = 0
	var most: int = 0
	var before: float = _entity.get_sanity()
	while not _log.has("roaches_started") and ticks < 900:
		_player.flashlight.charge = 1.0
		_look_at(place + Vector3.UP * 0.4)
		await get_tree().physics_frame
		ticks += 1
	_say(absf(ticks / 60.0 - _entity.roach_look_seconds) < 0.4, "roaches: come after %.1f s on screen" % (ticks / 60.0))
	_say(before - _entity.get_sanity() < 0.03, "roaches: looking costs nothing until then")
	before = _entity.get_sanity()
	var spread: float = 0.0
	var lost: int = 0
	for i: int in 480:
		_player.flashlight.charge = 1.0
		_look_at(place + Vector3.UP * 0.4)
		await get_tree().physics_frame
		most = maxi(most, mimic.roaches.count())
		if i % 60 == 0:
			for at: Vector3 in mimic.roaches._at:
				spread = maxf(spread, at.distance_to(place))
				if at.y < place.y - 0.05:
					lost += 1
					var which: int = mimic.roaches._at.find(at)
					if lost <= 4:
						print("      roach through the floor at %s (copy at %s), normal %s, heading %s, under it %s" % [at, place, mimic.roaches._normal[which], mimic.roaches._heading[which],
								_entity._senses.first_hit(at + Vector3.UP * 0.5, at + Vector3.DOWN * 3.0, [])])
	var cost: float = (before - _entity.get_sanity()) / 8.0
	_say(most > 30 and most <= _entity.roach_most and spread > 1.0 and spread < mimic.roaches.farthest + 0.6 and lost == 0, "roaches: %d at most, up to %.1f m away, %d through the floor" % [most, spread, lost])
	_say(absf(cost - _entity.sanity_lost_looking) < 0.01, "roaches: looking costs %.3f a second" % cost)
	_look_at(_senses_eyes() * 2.0 - place)
	await _frames(60)
	_entity._presence.leave()
	await _frames(720)
	_say(mimic.copy == null and mimic.roaches.count() == 0, "roaches: all gone in the end")


## Out of sanity by the hand: the hunt waits until it has let go. No copies in a hunt.
func _check_copy_and_hunt(mimic: EntityMimic) -> void:
	var ok: bool = false
	# The copy stands anywhere round the chair, and the way to it is not always free.
	for turn: int in 3:
		if not await _get_copy(Vector3(8, 0.05, 16), true, false):
			_say(false, "furniture: no copy before the hunt")
			return
		_entity._mind.sanity = 0.12
		_entity.can_hunt = true
		# With the flashlight on, which stops the dark taking more: that must not call the hunt off.
		_player.flashlight._set_on(true)
		_entity._state_time = 0.0
		ok = await _walk_into_hand(mimic)
		Input.action_release("move_forward")
		if ok:
			break
		print("no hand: turn %d, player %s, copy %s, original %s" % [turn, _player.global_position,
				mimic.copy.global_position if mimic.copy != null else Vector3.INF, mimic.original.global_position if mimic.original != null else Vector3.INF])
		_entity.can_hunt = false
	_say(ok and _entity.get_sanity() <= 0.0, "hand: can take the last of the sanity")
	var early: bool = false
	if not ok:
		return
	while not _log.has("hand_let_go"):
		early = early or _entity.is_physical
		await get_tree().physics_frame
	var took: float = await _wait_for("took_form", 20.0)
	_say(not early and took >= 0.0 and not _log.has("caught"), "hand: does not kill, the hunt starts %.1f s after it lets go" % took)
	_look_at(_senses_eyes() * 2.0 - mimic.spot())
	await _frames(40)
	_say(mimic.copy == null and _entity._presence.place == EntityPresence.Place.NOWHERE, "furniture: gone once the hunt is on and nobody looks")
	_log.clear()
	_entity.copy_furniture()
	_entity._presence._copy_left = 0.0
	_entity._mind.sanity = 0.5
	await _frames(60)
	_say(not _log.has("copy_appeared"), "furniture: never during a hunt")
	_entity.fade_away()


func _check_copy_never_stuck(mimic: EntityMimic) -> void:
	if not await _get_copy(Vector3(8, 0.05, 16), true, false):
		_say(false, "furniture: no copy to pause")
		return
	await _walk_into_hand(mimic)
	Input.action_release("move_forward")
	await _frames(20)
	get_tree().paused = true
	for _i: int in 90:
		await get_tree().process_frame
	var held: bool = _player.is_held()
	get_tree().paused = false
	_say(held and await _wait_for("hand_let_go", 1.0) >= 0.0 and not _player.is_held(), "hand: a pause in the middle only waits, then it lets go")
	if not await _get_copy(Vector3(8, 0.05, 16), true, false):
		_say(false, "furniture: no copy for the last check")
		return
	await _walk_into_hand(mimic)
	Input.action_release("move_forward")
	held = _player.is_held()
	_entity.queue_free()
	await _frames(75)
	_say(held and not _player.is_held(), "hand: the player comes free even if the entity is taken away (held before: %s)" % held)


const TV_AT := Vector3(9.5, 0.0, 22.0)
## In front of the TV, with the back to it.
const TV_ROOM := Vector3(9.5, 0.05, 26.0)
const TV_AWAY := Vector3(9.5, 1.6, 40.0)

var _tv_images: Array[StringName] = []


## The TV that comes on by itself, and the scare on its screen.
func _check_tv() -> void:
	var tv: Television = (load("res://scenes/props/furniture/living/tv_stand.tscn") as PackedScene).instantiate()
	tv.position = TV_AT
	_level.add_child(tv)
	_lamp.set_on(false)
	_entity.can_hunt = false
	_entity.copies_furniture = false
	_entity.tv_came_on.connect(func(_t: Television) -> void: _log.append("tv_on"))
	_entity.tv_calming.connect(func(_t: Television) -> void: _log.append("tv_calming"))
	_entity.tv_died.connect(func(_t: Television) -> void: _log.append("tv_died"))
	_entity.tv_scared.connect(func(_t: Television, image: StringName) -> void:
		_log.append("tv_scared")
		_tv_images.append(image))
	await _check_tv_coming_on(tv)
	await _check_tv_cost(tv)
	await _check_tv_quiet(tv)
	await _check_tv_scare(tv)
	await _check_tv_images(tv)
	await _check_tv_and_hunt(tv)
	await _check_tv_taken_away(tv)
	_entity.can_hunt = true


## The player somewhere, the entity without a body and quiet, and the TV off.
func _begin_tv(tv: Television, at: Vector3, look: Vector3, sanity: float) -> void:
	_entity._tv.turn_off()
	_entity._tv._must_scare = false
	tv.set_on(false)
	await _place(at, Vector3(30, 4.8, 9), Entity.State.GONE)
	_entity.is_physical = false
	_entity._body.come_apart()
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0
	_entity._tv.wait_left = 100000.0
	_entity._tv._look_left = 0.0
	_look_at(look)
	await _frames(3)
	_entity._mind.sanity = sanity
	_entity._tv.wait_left = 0.0
	_log.clear()


## Has it come on after two seconds?
func _tv_comes(tv: Television) -> bool:
	return await _wait_for("tv_on", 2.0) >= 0.0 and tv.is_lit()


## Comes on behind the player's back, with or without a scare.
func _get_tv(tv: Television, scare: bool) -> void:
	_entity._tv.chance = 1.0 if scare else 0.0
	await _begin_tv(tv, TV_ROOM, TV_AWAY, 0.5)
	if not await _tv_comes(tv):
		_say(false, "TV: did not come on for the next check")


var _haunts: Array[String] = []


## With can_haunt off there is nothing of it without a body, whatever was going on.
func _check_not_haunting() -> void:
	var mimic: EntityMimic = _entity._presence.mimic
	var tv: Television = (load("res://scenes/props/furniture/living/tv_stand.tscn") as PackedScene).instantiate()
	tv.position = TV_AT
	_level.add_child(tv)
	var chair: Node3D = (load("res://scenes/props/furniture/dining/dining_chair.tscn") as PackedScene).instantiate()
	chair.position = Vector3(8, 0, 20)
	_level.add_child(chair)
	_entity.can_hunt = false
	for name: String in ["copy_appeared", "roaches_started"]:
		_entity.connect(name, func(_p: Vector3) -> void: _log.append(name))
	for name: String in ["hand_grabbed", "hand_let_go"]:
		_entity.connect(name, func() -> void: _log.append(name))
	_entity.tv_came_on.connect(func(_t: Television) -> void: _log.append("tv_on"))
	_entity.tv_calming.connect(func(_t: Television) -> void: _log.append("tv_calming"))
	_entity.tv_scared.connect(func(_t: Television, _i: StringName) -> void: _log.append("tv_scared"))
	_entity.tv_died.connect(func(_t: Television) -> void: _log.append("tv_died"))
	_watch_haunting(_entity)
	var pieces: PackedStringArray = _entity.copied_pieces
	var usual: Array = [_entity.jump_shortest, _entity.jump_longest, _entity.copy_shortest, _entity.copy_longest, _entity.tv_shortest, _entity.tv_longest]
	await _check_off_with_lamp_and_eyes()
	await _check_off_with_copy(mimic)
	await _check_off_with_tv(tv)
	await _check_off_stays_quiet(tv, mimic)
	await _check_off_and_hunt()
	await _check_off_and_on(tv, usual)
	await _check_off_from_the_start()
	_lamp.set_on(false)
	_entity.copied_pieces = pieces
	_entity.hand_chance = 0.75
	_entity.roach_chance = 0.75
	_entity.can_haunt = true
	_entity.can_hunt = true
	tv.queue_free()
	chair.queue_free()
	await _frames(3)


func _watch_haunting(entity: Entity) -> void:
	for name: String in ["seen", "shuffled", "copy_appeared", "copy_turned", "hand_reached", "roaches_started"]:
		entity.connect(name, func(_p: Vector3) -> void: _haunts.append(name))
	entity.jumped.connect(func(_p: Vector3, _l: bool) -> void: _haunts.append("jumped"))
	entity.tv_came_on.connect(func(_t: Television) -> void: _haunts.append("tv_came_on"))
	entity.lamp_blown.connect(func(_l: LightFixture) -> void: _haunts.append("lamp_blown"))


## Everything about to happen all the time, for an entity that has to keep quiet.
func _make_eager(entity: Entity) -> void:
	entity.jump_shortest = 0.1
	entity.jump_longest = 0.2
	entity.copy_shortest = 0.1
	entity.copy_longest = 0.2
	entity.copy_sanity_below = 1.0
	entity.tv_shortest = 0.1
	entity.tv_longest = 0.2
	entity.tv_sanity_below = 1.0
	entity.tv_scare_chance = 1.0


func _check_off_with_lamp_and_eyes() -> void:
	_lamp.repair()
	_lamp.set_on(true)
	await _place(Vector3(8, 0.05, 20.5), Vector3(8, 0, 30.5), Entity.State.GONE)
	var steady: Vector2 = _lamp.flicker_step
	_entity._presence.hide_in(_lamp)
	_look_at(_lamp.light.global_position)
	await _frames(120)
	var hidden: bool = _entity._presence.place == EntityPresence.Place.LAMP and _lamp.flicker_step != steady
	var warm: Color = Color(1.0, 0.72, 0.42)
	var red: Color = _lamp.light.light_color
	_say(hidden and red.g < 0.25 and red.b < 0.2 and red.r > 0.9, "in a lamp its light turns red %s" % red)
	_entity.can_haunt = false
	var gone: bool = _entity._presence.place == EntityPresence.Place.NOWHERE and _lamp.flicker_step == steady
	await _frames(2)
	_say(_lamp.color.is_equal_approx(warm) and _lamp.light.light_color.is_equal_approx(warm), "and is its own colour again when it leaves %s" % _lamp.light.light_color)
	await _frames(20)
	var energy: float = _lamp.light.light_energy
	var steady_light: bool = true
	for _i: int in 60:
		await get_tree().physics_frame
		steady_light = steady_light and is_equal_approx(_lamp.light.light_energy, energy)
	_say(hidden and gone and steady_light and _lamp.is_lit() and is_equal_approx(energy, _lamp.brightness), "can_haunt off: it leaves the lamp, which shines as before")
	_entity.can_haunt = true
	_look_at(_player.global_position + Vector3(0, 1.6, -5))
	var found: bool = false
	for _i: int in 200:
		if _entity._presence._show_eyes():
			found = true
			break
		await get_tree().physics_frame
	_entity.can_haunt = false
	_say(found and not (_entity.get_node("Presence/Eyes") as Node3D).visible and _entity._presence.place == EntityPresence.Place.NOWHERE, "can_haunt off: the eyes are gone at once")
	_entity.can_haunt = true


func _check_off_with_copy(mimic: EntityMimic) -> void:
	if not await _get_copy(Vector3(8, 0.05, 16), true, true):
		_say(false, "can_haunt off: no copy to take away")
		return
	var ok: bool = await _walk_into_hand(mimic)
	Input.action_release("move_forward")
	mimic.roaches.start(mimic.copy.global_position, 0.3, [])
	await _frames(20)
	var before: bool = ok and _player.is_held() and mimic.roaches.count() > 0
	_entity.can_haunt = false
	var clean: bool = not _player.is_held() and not mimic.hand.is_out() and not mimic.hand.visible \
			and mimic.copy == null and mimic.roaches.count() == 0 and not mimic.roaches.is_going \
			and mimic.roaches.multimesh.visible_instance_count == 0
	await _frames(3)
	if not (before and clean and mimic.get_child_count() == 2 and _log.count("hand_let_go") == 1):
		print("      walked into it: %s, before: %s, clean: %s, children: %d, let go: %d, log: %s" % [ok, before, clean, mimic.get_child_count(), _log.count("hand_let_go"), _log])
	_say(before and clean and mimic.get_child_count() == 2 and _log.count("hand_let_go") == 1, "can_haunt off: the hand lets go, the copy and the roaches are gone at once")
	_entity.can_haunt = true
	# Left to go unseen, in plain view: that one goes too.
	if await _get_copy(Vector3(8, 0.05, 16), false, false):
		_look_at(mimic.copy.global_position + Vector3.UP * 0.4)
		await _frames(5)
		_entity._presence.leave()
		await _frames(10)
		var waits: bool = mimic.copy != null
		_entity.can_haunt = false
		_say(waits and mimic.copy == null, "can_haunt off: a copy that waits to go unseen goes at once")
		_entity.can_haunt = true
	else:
		_say(false, "can_haunt off: no second copy")


func _check_off_with_tv(tv: Television) -> void:
	for phase: String in ["tv_on", "tv_calming", "tv_scared"]:
		_entity.can_haunt = true
		await _get_tv(tv, true)
		if phase != "tv_on":
			tv.interact(_player)
		await _wait_for(phase, 2.0)
		await _frames(3)
		var before: bool = tv.is_lit() and _entity._tv.phase != EntityTv.Phase.OFF
		_entity.can_haunt = false
		_say(before and _is_tv_clean(tv) and _entity._tv.phase == EntityTv.Phase.OFF and _log.has("tv_died"), "can_haunt off: the TV goes dead and clean after %s" % phase)


## A long time in the dark with everything due, and the Testing ticks pressed.
func _check_off_stays_quiet(tv: Television, mimic: EntityMimic) -> void:
	_entity.can_haunt = true
	await _begin_copy(Vector3(8, 0.05, 16), Vector3(8, 1.6, 11))
	_entity.can_haunt = false
	_make_eager(_entity)
	_entity._presence._stay_left = 0.0
	_entity._presence._copy_left = 0.0
	_entity._tv.wait_left = 0.0
	_entity._mind.sanity = 0.4
	_lamp.set_on(false)
	_haunts.clear()
	_entity.copy_furniture_now = true
	_entity.tv_scare_now = true
	await _frames(60 * 20)
	var dark: float = _entity.get_sanity()
	_lamp.set_on(true)
	tv.set_on(true)
	_look_at(_lamp.light.global_position)
	await _frames(60 * 20)
	_say(_haunts.is_empty() and mimic.copy == null and not _entity._presence._must_copy and not _entity._tv._must_scare, "can_haunt off: 40 s with everything due and nothing comes %s" % [_haunts])
	_say(is_equal_approx(dark, 0.4) and _entity.get_sanity() >= dark, "can_haunt off: neither the dark nor looking costs sanity (%.3f, then %.3f in light)" % [dark, _entity.get_sanity()])
	_say(tv.is_lit() and _lamp.is_lit() and not _lamp.is_broken, "can_haunt off: a TV and a lamp the player switched on stay on")
	_entity.show_state = true
	await get_tree().process_frame
	await get_tree().process_frame
	_say((_entity.get_node("Screen/State") as Label).text.contains("Can Haunt is off"), "can_haunt off: Show State says so")
	_entity.show_state = false
	tv.set_on(false)


func _check_off_and_hunt() -> void:
	_entity.can_haunt = true
	_entity.can_hunt = true
	await _place(Vector3(12.4, 4.85, 6.5), Vector3(24, 4.8, 9), Entity.State.CHASE)
	await _frames(10)
	_entity.can_haunt = false
	var same: bool = _entity.is_physical and _entity.state == Entity.State.CHASE and _entity.can_hunt
	_say(same and await _wait_for("caught", 30.0) >= 0.0, "can_haunt off: a running hunt goes on and catches")
	await _place(Vector3(28.5, 0.05, 25), Vector3(8, 0, 30.5), Entity.State.GONE)
	_entity.is_physical = false
	_entity._body.come_apart()
	_entity.take_form()
	_say(await _wait_for("took_form", 20.0) >= 0.0, "can_haunt off: it can still hunt")
	_entity.fade_away()
	_entity.can_hunt = false


## On again: the usual waits, from the beginning.
func _check_off_and_on(tv: Television, usual: Array) -> void:
	await _begin_copy(Vector3(8, 0.05, 16), Vector3(8, 1.6, 11))
	_entity.jump_shortest = usual[0]
	_entity.jump_longest = usual[1]
	_entity.copy_shortest = usual[2]
	_entity.copy_longest = usual[3]
	_entity._presence._stay_left = 0.0
	_entity._presence._copy_left = 0.0
	_entity._tv.wait_left = 0.0
	_entity._mind.sanity = 0.4
	tv.set_on(false)
	_haunts.clear()
	_entity.can_haunt = true
	var copy_wait: float = _entity._presence._copy_left
	var tv_wait: float = _entity._tv.wait_left
	await _frames(int(_entity.jump_shortest * 60.0) - 5)
	var early: int = _haunts.size()
	_log.clear()
	var came: float = await _wait_for("jumped", 30.0)
	_say(early == 0 and copy_wait >= _entity.copy_shortest and tv_wait >= 10.0 and came >= 0.0, "can_haunt on again: nothing at once (copy in %.0f s, TV in %.0f s), then it haunts again" % [copy_wait, tv_wait])
	_entity.tv_shortest = usual[4]
	_entity.tv_longest = usual[5]
	_entity.tv_scare_chance = 0.1
	_entity.copy_sanity_below = 0.8
	_entity.tv_sanity_below = 0.6
	_entity.can_haunt = false


## Off before the entity starts: set in a scene, as in the Inspector, and set from code.
func _check_off_from_the_start() -> void:
	var path: String = "user://entity_check_off_%d.tscn" % OS.get_process_id()
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string('[gd_scene format=3]\n[ext_resource type="PackedScene" path="res://scenes/enemies/entity.tscn" id="1"]\n[node name="Level" type="Node3D"]\n[node name="Entity" parent="." instance=ExtResource("1")]\ncan_haunt = false\n')
	file.close()
	_player.flashlight._set_on(false)
	_lamp.set_on(true)
	for from_code: bool in [false, true]:
		var parent: Node3D
		if from_code:
			parent = Node3D.new()
			parent.add_child((load("res://scenes/enemies/entity.tscn") as PackedScene).instantiate())
			(parent.get_child(0) as Entity).can_haunt = false
		else:
			parent = (load(path) as PackedScene).instantiate()
		var other: Entity = parent.get_child(0) as Entity
		other.can_hunt = false
		_make_eager(other)
		_haunts.clear()
		_watch_haunting(other)
		_level.add_child(parent)
		if not other._navigation.is_ready:
			await other._navigation.ready_to_walk
		other._mind.sanity = 0.4
		await _frames(60 * 15)
		_say(other._player != null and not other.can_haunt and _haunts.is_empty() and other.get_sanity() >= 0.4 - 0.0001, "can_haunt off before the start, %s: nothing comes %s" % ["from code" if from_code else "in the scene", _haunts])
		other.can_haunt = true
		await _frames(60 * 3)
		_say(not _haunts.is_empty(), "then on: it starts to haunt")
		parent.queue_free()
		await _frames(3)
	DirAccess.remove_absolute(path)


func _is_tv_clean(tv: Television) -> bool:
	var material: ShaderMaterial = tv.screen.get_surface_override_material(0) as ShaderMaterial
	var clean: bool = not tv.is_lit() and not tv.holds_switch and tv.calm == 0.0 and not tv.is_broken and not tv.is_out \
			and float(material.get_shader_parameter("picture_amount")) == 0.0 \
			and material.get_shader_parameter("picture") == null
	if is_instance_valid(_entity):
		for image: Node in _entity._tv.get_children():
			clean = clean and (image as SubViewport).render_target_update_mode == SubViewport.UPDATE_DISABLED
		clean = clean and not (_entity._tv.get_node("Room/Figures") as Node3D).visible
	return clean and _player.get_node("Head/Camera").cull_mask == 0xFFFFF


func _check_tv_coming_on(tv: Television) -> void:
	await _begin_tv(tv, TV_ROOM, TV_AWAY, 0.62)
	_say(not await _tv_comes(tv), "TV: stays off above 60% sanity")
	await _begin_tv(tv, TV_ROOM, TV_AT + Vector3.UP, 0.5)
	_say(not await _tv_comes(tv), "TV: stays off while the player looks at it")
	await _begin_tv(tv, Vector3(28.5, 4.85, 9), Vector3(40, 6.4, 9), 0.5)
	_say(not await _tv_comes(tv), "TV: stays off on another floor, far away")
	await _begin_tv(tv, Vector3(8, 4.85, 22), Vector3(8, 6.4, 30), 0.5)
	_say(await _tv_comes(tv), "TV: comes on when it is close enough to hear from upstairs")
	await _begin_tv(tv, TV_ROOM, TV_AWAY, 0.5)
	_say(await _tv_comes(tv), "TV: comes on behind the player's back")
	var wait: float = _entity._tv.wait_left
	_entity._tv.turn_off()
	_log.clear()
	_say(wait > _entity.tv_shortest - 3.0 and wait <= _entity.tv_longest and not await _tv_comes(tv), "TV: the next one not before %.0f s" % wait)
	_say(_is_tv_clean(tv), "TV: goes off when told to")


func _check_tv_cost(tv: Television) -> void:
	await _get_tv(tv, false)
	var before: float = _entity.get_sanity()
	await _frames(600)
	var lost: float = before - _entity.get_sanity()
	_say(absf(lost - 0.05) < 0.002, "TV: its light costs %.2f%% sanity a second" % (lost * 10.0))
	# One the player switched on: costs nothing, scares nobody, stays on.
	_entity._tv.chance = 1.0
	await _begin_tv(tv, TV_AT + Vector3(0, 0.05, 1.0), TV_AT + Vector3.UP, 0.5)
	tv.interact(_player)
	before = _entity.get_sanity()
	await _frames(300)
	_look_at(TV_AWAY)
	await _frames(60 * 6)
	_say(tv.is_lit() and _entity.get_sanity() >= before and _log.is_empty(), "TV: one the player switched on is left alone")
	tv.interact(_player)
	_say(not tv.is_lit(), "TV: and they can switch it off")
	# Two of them: it may take the other one, but keeps off the player's.
	var other: Television = (load("res://scenes/props/furniture/living/tv_stand.tscn") as PackedScene).instantiate()
	other.position = TV_AT + Vector3(-4.0, 0.0, 6.0)
	_level.add_child(other)
	await _begin_tv(tv, TV_AT + Vector3(0, 0.05, 1.0), TV_AT + Vector3.UP, 0.5)
	tv.interact(_player)
	before = _entity.get_sanity()
	var ok: bool = await _wait_for("tv_on", 2.0) >= 0.0
	await _frames(300)
	ok = ok and _entity._tv.tv == other and other.is_lit() and tv.is_lit() and not tv.holds_switch and tv.calm == 0.0
	_say(ok and _entity.get_sanity() >= before, "TV: with two, it uses the other one, and the player's costs nothing")
	_entity._tv.turn_off()
	_say(tv.is_lit() and not other.is_lit(), "TV: and only its own goes off again")
	other.free()
	# Its own, switched off and on again by the player, is theirs from then on.
	await _get_tv(tv, false)
	_entity._tv.wait_left = 100000.0
	tv.interact(_player)
	await _frames(2)
	tv.interact(_player)
	await _frames(2)
	_say(tv.is_lit() and _entity._tv.phase == EntityTv.Phase.OFF and not _entity._tv.shines_on_player(), "TV: switched off and on by the player, it is theirs")


func _check_tv_quiet(tv: Television) -> void:
	# Nobody answers: it goes off by itself, but not in front of the player.
	await _get_tv(tv, false)
	_entity._tv.chance = 0.1
	_entity.tv_stay_seconds = 5.0
	_look_at(TV_AT + Vector3.UP)
	await _frames(60 * 7)
	var stayed: bool = tv.is_lit()
	_look_at(TV_AWAY)
	_say(stayed and await _wait_for("tv_died", 1.0) >= 0.0 and _is_tv_clean(tv), "TV: goes off by itself once nobody sees it")
	_say(is_equal_approx(_entity._tv.chance, 0.1), "TV: the chance only rises when somebody came")
	_entity.tv_stay_seconds = 90.0
	# Walking up to it again and again changes nothing.
	await _get_tv(tv, false)
	_entity._tv.chance = 0.1
	var changed: bool = false
	for _i: int in 6:
		_player.global_position = TV_AT + Vector3(0, 0.05, 1.0)
		_look_at(TV_AT + Vector3.UP)
		await _frames(20)
		_player.global_position = TV_ROOM
		await _frames(20)
		changed = changed or _entity._tv.will_scare
	_say(not changed and not _log.has("tv_calming") and tv.is_lit(), "TV: walking back and forth does not draw again")
	tv.interact(_player)
	await _frames(2)
	_say(is_equal_approx(_entity._tv.chance, 0.2) and _is_tv_clean(tv), "TV: switched off with no scare, the next chance is %d%%" % roundi(_entity._tv.chance * 100.0))
	_entity.tv_chance_step = 0.0
	await _get_tv(tv, false)
	_entity._tv.chance = 0.1
	tv.interact(_player)
	await _frames(2)
	_say(is_equal_approx(_entity._tv.chance, 0.1), "TV: with a step of 0 the chance stays 10%")
	_entity.tv_chance_step = 0.1
	# How often it is a scare, over many times.
	var scares: int = 0
	for _i: int in 2000:
		_entity._tv.chance = 0.1
		_entity._tv._come_on(tv)
		scares += int(_entity._tv.will_scare)
		_entity._tv.turn_off()
	_say(scares > 140 and scares < 260, "TV: about 1 in 10 is a scare (%d of 2000)" % scares)


func _check_tv_scare(tv: Television) -> void:
	await _get_tv(tv, true)
	_player.global_position = TV_AT + Vector3(0, 0.05, 1.7)
	_look_at(TV_AT + Vector3.UP)
	await _frames(60)
	_player.global_position = TV_AT + Vector3(0, 0.05, 0.9)
	_look_at(TV_AWAY)
	await _frames(60)
	_say(not _log.has("tv_calming") and _entity._tv.will_scare, "TV: no scare from afar, or with the back to it")
	# Walks up to it the way a player does.
	_player.global_position = TV_AT + Vector3(0, 0.05, 2.0)
	_look_at(TV_AT + Vector3(0, 1.1, 0))
	Input.action_press("move_forward")
	var came: float = await _wait_for("tv_calming", 4.0)
	Input.action_release("move_forward")
	var gap: float = _player.global_position.z - tv.screen.global_position.z
	var before: float = _entity.get_sanity()
	var calm: float = await _wait_for("tv_scared", 2.0)
	var lost: float = before - _entity.get_sanity()
	var shown: float = await _wait_for("tv_died", 2.0)
	_say(came >= 0.0 and absf(calm - 0.33) < 0.06, "TV: %.2f m from the screen the static calms for %.2f s" % [gap, calm])
	_say(absf(shown - 0.5) < 0.06 and _is_tv_clean(tv), "TV: the image stays %.2f s, then the TV is dead" % shown)
	_say(absf(lost - 0.15) < 0.01, "TV: the scare costs %.1f%% sanity" % (lost * 100.0))
	_say(is_equal_approx(_entity._tv.chance, 0.1), "TV: after a scare the chance is 10% again")
	_say(_log.count("tv_scared") == 1 and not _log.has("caught"), "TV: one image, and it does not kill")
	# With the switch, from where the player can reach it.
	await _get_tv(tv, true)
	tv.interact(_player)
	var held: bool = tv.is_lit() and _log.has("tv_calming")
	tv.interact(_player)
	_say(held and tv.is_lit() and await _wait_for("tv_died", 2.0) >= 0.0 and _log.count("tv_scared") == 1 and _is_tv_clean(tv), "TV: pressing the switch sets it off too")
	# On demand, with a steady mind.
	await _begin_tv(tv, TV_ROOM, TV_AT + Vector3.UP, 1.0)
	_entity._tv.wait_left = 500.0
	_entity._tv.chance = 0.0
	_entity.tv_scare_now = true
	var early: bool = await _tv_comes(tv)
	_look_at(TV_AWAY)
	_say(not early and await _tv_comes(tv) and _entity._tv.will_scare, "TV: on demand it comes on as soon as nobody looks, with a scare")


func _check_tv_images(tv: Television) -> void:
	await _begin_tv(tv, TV_AT + Vector3(0, 0.05, 1.0), TV_AT + Vector3.UP, 0.5)
	_entity.tv_calm_seconds = 0.03
	_entity.tv_image_seconds = 0.05
	_tv_images.clear()
	var repeats: int = 0
	var wrong: int = 0
	var camera: Camera3D = _player.get_node("Head/Camera")
	for _i: int in 40:
		_log.clear()
		_entity._mind.sanity = 0.5
		_entity._tv.chance = 1.0
		_entity._tv._come_on(tv)
		await _wait_for("tv_scared", 1.0)
		var image: TvImage = _entity._tv._image
		var figures: bool = (_entity.get_node("Tv/Room/Figures") as Node3D).visible
		if image == null or image.render_target_update_mode != SubViewport.UPDATE_ALWAYS \
				or figures != (image.name == &"Room") or figures == camera.get_cull_mask_value(20):
			wrong += 1
		await _wait_for("tv_died", 1.0)
		if not _is_tv_clean(tv):
			wrong += 1
	var kinds: Dictionary[StringName, int] = {}
	for i: int in _tv_images.size():
		kinds[_tv_images[i]] = kinds.get(_tv_images[i], 0) + 1
		repeats += int(i > 0 and _tv_images[i] == _tv_images[i - 1])
	_say(_tv_images.size() == 40 and kinds.size() == 4 and repeats == 0, "TV: 4 images, never the same twice in a row %s" % kinds)
	_say(wrong == 0, "TV: only the image that shows is drawn, and nothing stays behind")
	_entity.tv_calm_seconds = 0.33
	_entity.tv_image_seconds = 0.5


func _check_tv_and_hunt(tv: Television) -> void:
	# The scare takes the last of the sanity: the hunt waits until the TV is dead.
	await _get_tv(tv, true)
	_entity._mind.sanity = 0.1
	_entity.can_hunt = true
	_entity._state_time = 0.0
	tv.interact(_player)
	var early: bool = false
	for _i: int in 120:
		if _log.has("tv_died"):
			break
		early = early or _entity.is_physical
		await get_tree().physics_frame
	var gone: bool = _entity.get_sanity() <= 0.0
	var took: float = await _wait_for("took_form", 20.0)
	_say(gone and not early and took >= 0.0 and _log.has("tv_scared") and not _log.has("caught"), "TV: a scare that takes the last sanity does not kill, the hunt starts %.1f s later" % took)
	_log.clear()
	_entity._tv.wait_left = 0.0
	_entity._mind.sanity = 0.5
	_entity.scare_with_tv()
	_look_at(TV_AWAY)
	await _frames(90)
	_say(not _log.has("tv_on") and not tv.is_lit(), "TV: never during a hunt")
	# On when a hunt starts: it goes off.
	await _get_tv(tv, true)
	_entity._mind.sanity = 0.0
	_entity._state_time = 0.0
	took = await _wait_for("took_form", 20.0)
	_say(took >= 0.0 and _log.has("tv_died") and not _log.has("tv_scared") and _is_tv_clean(tv), "TV: goes off when a hunt starts")
	_entity.fade_away()
	_entity.can_hunt = false


func _check_tv_taken_away(tv: Television) -> void:
	await _get_tv(tv, true)
	tv.interact(_player)
	await _wait_for("tv_scared", 2.0)
	tv.queue_free()
	await _frames(5)
	_say(_entity._tv.phase == EntityTv.Phase.OFF, "TV: nothing breaks when the TV is taken away in the middle")
	var other: Television = (load("res://scenes/props/furniture/living/tv_stand.tscn") as PackedScene).instantiate()
	other.position = TV_AT
	_level.add_child(other)
	await _frames(3)
	await _get_tv(other, true)
	_entity._tv.last_image = &"Face"
	other.interact(_player)
	await _wait_for("tv_scared", 2.0)
	# Only this part of it, because the entity cannot come back once it has left the level.
	_entity.remove_child(_entity._tv)
	_say(_is_tv_clean(other), "TV: the entity taken away in the middle leaves it off and clean")
	_entity.add_child(_entity._tv)
	other.queue_free()
	_entity.copies_furniture = true
	await _frames(3)


# The house joins in

const HOUSE_GREAT := Vector3(9.5, 0.05, 26.0)
const HOUSE_KITCHEN := Vector3(47.5, 0.05, 5.8)
const HOUSE_STORY_DOOR: String = "Door_CoatCloset_to_BackHall"

var _house_watched: bool = false
## The doors it moved, in order.
var _house_doors: Array[Door] = []
var _house_lamps: Array[LightFixture] = []
## The kinds that happened, in order.
var _house_kinds: PackedStringArray = []
var _door_sounds: int = 0


func _watch_house() -> void:
	if _house_watched:
		return
	_house_watched = true
	_entity.house_door_opened.connect(func(door: Door) -> void: _house_happened("DoorOpens", door))
	_entity.house_door_found_open.connect(func(door: Door) -> void: _house_happened("DoorFoundOpen", door))
	_entity.house_door_shut.connect(func(door: Door) -> void: _house_happened("DoorShuts", door))
	_entity.house_fan_stopped.connect(func(_f: CeilingFan) -> void: _house_happened("Fan", null))
	_entity.house_fan_turned_back.connect(func(_f: CeilingFan) -> void: _log.append("house FanBack"))
	_entity.house_bulb_swung.connect(func(_b: HangingBulb) -> void: _house_happened("Bulb", null))
	_entity.house_fridge_opened.connect(func(_f: Fridge) -> void: _house_happened("Fridge", null))
	_entity.house_clock_struck_thirteen.connect(func(_c: GrandfatherClock) -> void: _house_happened("Clock", null))
	_entity.house_lamp_went_out.connect(func(lamp: LightFixture) -> void:
		if _house_lamps.is_empty():
			_house_happened("Lamps", null)
		_house_lamps.append(lamp))
	_entity.house_lamps_came_back.connect(func() -> void:
		_house_lamps.clear()
		_log.append("house LampsBack"))
	_entity.house_seen.connect(func(kind: StringName, _p: Vector3) -> void: _log.append("house seen %s" % kind))


func _house_happened(kind: String, door: Door) -> void:
	_log.append("house " + kind)
	_house_kinds.append(kind)
	if door != null:
		_house_doors.append(door)


func _begin_house(at: Vector3, look: Vector3, sanity: float) -> void:
	var house: EntityHouse = _entity._house
	house.vanish()
	_entity._figure.vanish()
	_entity._follower.vanish()
	await _place(at, Vector3(30, 4.8, 9), Entity.State.GONE)
	_entity.is_physical = false
	_entity._body.come_apart()
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0
	house.wait_left = 100000.0
	house.last_kind = -1
	house.dry_time = 0.0
	house._last_thing = null
	house._shut_by_player.clear()
	_look_at(look)
	_entity._mind.sanity = sanity
	_house_lamps.clear()
	_log.clear()


func _set_door(door: Door, degrees: float) -> void:
	door.place(degrees, door.locked)
	(door.get_node("Hinge") as Node3D).rotation_degrees.y = degrees


func _house_door(door_name: String) -> Door:
	for door: Door in _entity._navigation.doors:
		if String(door.name) == door_name:
			return door
	return null


func _add_piece(path: String, at: Vector3) -> Node3D:
	var piece: Node3D = (load(path) as PackedScene).instantiate()
	piece.position = at
	_level.add_child(piece)
	return piece


func _check_house() -> void:
	var house: EntityHouse = _entity._house
	_watch_house()
	_entity.uses_house = true
	_entity.can_hunt = false
	_entity.copies_furniture = false
	_entity.uses_tv = false
	_lamp.set_on(false)
	var usual: Array = [_entity.house_shut_farthest, _entity.house_fridge_farthest, _entity.house_fan_back_seconds, _entity.house_lamp_seconds, _entity.house_lamps_dark_seconds, _entity.house_clock_distance]
	_entity.house_shut_farthest = 80.0
	_entity.house_fridge_farthest = 80.0
	_entity.house_clock_distance = 80.0
	# A lock of the story on one door, and another door simply locked.
	var lock := DoorLock.new()
	lock.door_name = HOUSE_STORY_DOOR
	lock.starts_locked = false
	_level.add_child(lock)
	house.find_story_doors()
	var locked_door: Door = _house_door("Door_PowderRoom_to_BackHall")
	locked_door.place(0.0, true)
	var locks: Dictionary[Door, bool] = {}
	for door: Door in _entity._navigation.doors:
		locks[door] = door.locked
		door.creaking.connect(func(_s: float) -> void: _door_sounds += 1)
		door.swing_started.connect(func(_s: bool) -> void: _door_sounds += 1)
	_house_doors.clear()
	await _check_house_timing(house)
	await _check_house_door_opening(house)
	await _check_house_door_found_open(house)
	await _check_house_door_shutting(house)
	await _check_house_fan(house)
	await _check_house_bulb(house)
	await _check_house_fridge(house)
	await _check_house_clock(house)
	await _check_house_lamps(house)
	await _check_house_mix(house)
	await _check_house_and_others(house)
	var bad: PackedStringArray = []
	for door: Door in _house_doors:
		if door.locked or String(door.name) == HOUSE_STORY_DOOR or door == locked_door:
			bad.append(String(door.name))
	var changed: int = 0
	for door: Door in locks:
		if door.locked != locks[door]:
			changed += 1
	_say(_house_doors.size() > 20 and bad.is_empty() and changed == 0, "house: of %d doors moved, none was locked or named by the story %s, and %d locks changed" % [_house_doors.size(), bad, changed])
	house.vanish()
	locked_door.place(0.0, false)
	lock.free()
	house.find_story_doors()
	_close_doors()
	_entity.house_shut_farthest = usual[0]
	_entity.house_fridge_farthest = usual[1]
	_entity.house_fan_back_seconds = usual[2]
	_entity.house_lamp_seconds = usual[3]
	_entity.house_lamps_dark_seconds = usual[4]
	_entity.house_clock_distance = usual[5]
	_entity.uses_house = false
	_entity.can_hunt = true
	_entity.copies_furniture = true
	_entity.uses_tv = true


func _house_why_not() -> String:
	var house: EntityHouse = _entity._house
	var study: Door = _house_door("Door_Study_to_GreatRoom")
	return str([house.describe(), house.phase, house.last_kind, house.dry_time, _entity.is_other_trick_on(), _entity._presence.place, _entity._presence.mimic.copy, _entity._presence.gaze,
			_entity._tv.phase, _entity._figure.is_standing(), _entity._follower.is_following(), _entity.is_player_grabbed(), _entity.state, _entity.get_sanity(), house._free_doors().size(),
			study.is_open, study.locked, study.degrees_left(), house._middle(study).distance_to(_entity.player_eyes()), _player.global_position, _entity.uses_house, _entity.can_haunt])


func _check_house_timing(house: EntityHouse) -> void:
	# Steady enough: nothing, however long it has been.
	await _begin_house(HOUSE_GREAT, HOUSE_GREAT + Vector3.FORWARD, 0.9)
	house.wait_left = 0.0
	await _frames(240)
	var quiet: bool = _house_kinds.is_empty()
	# Below 85% the wait runs, and faster the less there is left.
	_entity._mind.sanity = 0.84
	house.wait_left = 1000.0
	await _frames(60)
	var slow: float = 1000.0 - house.wait_left
	_entity._mind.sanity = 0.0
	house.wait_left = 1000.0
	await _frames(60)
	var fast: float = 1000.0 - house.wait_left
	_say(quiet and absf(slow - 1.0) < 0.1 and absf(fast - 1.0 / _entity.house_fastest) < 0.15, "house: nothing at 90%% sanity; a second of waiting takes %.2f s off at 84%% and %.2f s at none" % [slow, fast])
	# When the wait is over something happens, and the next wait is 2 to 5 minutes.
	_entity._mind.sanity = 0.8
	house.wait_left = 0.5
	var took: float = await _wait_for("house DoorOpens", 6.0)
	_say(took > 0.4 and house.wait_left >= _entity.house_shortest - 1.0 and house.wait_left <= _entity.house_longest, "house: it comes when the wait is over (%.1f s), and the next is %d s away %s" % [took, roundi(house.wait_left), "" if took > 0.0 else _house_why_not()])
	# Nothing but doors here: no second door right after, but one after a long quiet time, and another door.
	await _begin_house(Vector3(42.4, 0.05, 21.9), Vector3(42.4, 0.05, 30.0), 0.8)
	house.wait_left = 0.0
	await _wait_for("house DoorOpens", 4.0)
	var first: Door = _house_doors[_house_doors.size() - 1]
	_log.clear()
	house.wait_left = 0.0
	await _frames(540)
	var not_twice: bool = not _log.has("house DoorOpens") and house.dry_time > 3.0
	house.dry_time = _entity.house_shortest
	var again: bool = await _wait_for("house DoorOpens", 4.0) >= 0.0
	_say(not_twice and again and _house_doors[_house_doors.size() - 1] != first and is_zero_approx(house.dry_time), "house: with nothing but doors, no second one in a row until it has been quiet for the shortest wait, and then another door %s" % [[not_twice, again]])
	# Switched off: nothing, but asking for one still works.
	await _begin_house(HOUSE_GREAT, HOUSE_GREAT + Vector3.FORWARD, 0.3)
	_house_kinds.clear()
	_entity.uses_house = false
	house.wait_left = 0.0
	await _frames(180)
	var off: bool = _house_kinds.is_empty()
	_entity.stir_house(&"DoorOpens")
	var asked: bool = await _wait_for("house DoorOpens", 3.0) >= 0.0
	_entity.uses_house = true
	_say(off and asked, "house: Uses House off means nothing by itself, and one asked for still comes")


func _check_house_door_opening(house: EntityHouse) -> void:
	# Many times over: always a closed door far enough off, on this floor.
	var faults: PackedStringArray = []
	var names: Dictionary[String, bool] = {}
	var seconds: float = 0.0
	for round: int in 12:
		var at: Vector3 = HOUSE_GREAT if round % 2 == 0 else Vector3(42.4, 0.05, 21.9)
		await _begin_house(at, at + Vector3.BACK, 0.7)
		_entity.stir_house(&"DoorOpens")
		if await _wait_for("house DoorOpens", 3.0) < 0.0:
			faults.append("none came")
			continue
		var door: Door = _house_doors[_house_doors.size() - 1]
		names[String(door.name)] = true
		var distance: float = house._middle(door).distance_to(_entity.player_eyes())
		if distance < _entity.house_door_nearest or distance > _entity.house_door_farthest or absf(door.global_position.y) > 1.0:
			faults.append("%s at %.1f m" % [door.name, distance])
		var ticks: int = 0
		while not is_zero_approx(door.degrees_left()) and ticks < 600:
			await get_tree().physics_frame
			ticks += 1
		seconds = ticks / 60.0
		if not door.is_ajar() or absf(absf(door.target_degrees()) - _entity.house_door_ajar_degrees) > 0.1 or house.is_busy():
			faults.append("%s ends at %.0f degrees" % [door.name, door.target_degrees()])
		# It is still a door: the player opens it the rest of the way.
		door.interact(_player)
		if door.is_ajar() or not door.is_open:
			faults.append("%s cannot be opened wide" % door.name)
	_say(faults.is_empty() and names.size() >= 2 and absf(seconds - _entity.house_door_ajar_degrees / _entity.house_door_slow_speed) < 0.3, "house: a closed door 6 to 22 m off opens to %d degrees in %.1f s; %d different doors %s" % [roundi(_entity.house_door_ajar_degrees), seconds, names.size(), faults.slice(0, 4)])
	# Only one door is left to it, and the player stands 2.5 m from it: nothing.
	var study: Door = _house_door("Door_Study_to_GreatRoom")
	var others: PackedStringArray = []
	for door: Door in _entity._navigation.doors:
		if door != study:
			others.append(String(door.name))
	_entity.house_leaves_alone = others
	await _begin_house(Vector3(4.9, 0.05, 14.2), HOUSE_GREAT, 0.7)
	_entity.stir_house(&"DoorOpens")
	await _frames(120)
	var near: bool = _house_kinds.is_empty() or not _log.has("house DoorOpens")
	# From 6.5 m with the flashlight on it: it opens, and seeing it costs 2%.
	await _begin_house(Vector3(4.9, 0.05, 18.2), Vector3(4.9, 1.3, 11.7), 0.7)
	_player.flashlight._set_on(true)
	await _frames(10)
	var before: float = _entity.get_sanity()
	_entity.stir_house(&"DoorOpens")
	await _wait_for("house seen DoorOpens", 5.0)
	var lost: float = before - _entity.get_sanity()
	await _frames(240)
	var once: bool = _log.count("house seen DoorOpens") == 1
	# The same in the dark: they only find it later, and that costs nothing.
	await _begin_house(Vector3(4.9, 0.05, 18.2), Vector3(4.9, 1.3, 11.7), 0.7)
	before = _entity.get_sanity()
	_entity.stir_house(&"DoorOpens")
	var came: bool = await _wait_for("house DoorOpens", 3.0) >= 0.0
	await _frames(240)
	var dark: float = before - _entity.get_sanity()
	_say(near and once and absf(lost - _entity.sanity_lost_by_house) < 0.005 and came and dark < 0.018 and not _log.has("house seen DoorOpens"), "house: never a door 2.5 m from the player; seeing one open costs %.1f%% once; in the dark it is not seen (%.1f%% is the dark itself)" % [lost * 100.0, dark * 100.0])
	_entity.house_leaves_alone = PackedStringArray()


func _check_house_door_found_open(house: EntityHouse) -> void:
	var study: Door = _house_door("Door_Study_to_GreatRoom")
	# A door nobody shut by hand is never found open.
	await _begin_house(HOUSE_KITCHEN, HOUSE_KITCHEN + Vector3.FORWARD, 0.7)
	_entity.stir_house(&"DoorFoundOpen")
	await _frames(90)
	var untouched: bool = not _log.has("house DoorFoundOpen")
	# The player opens and shuts the study door.
	await _begin_house(Vector3(4.9, 0.05, 14.2), Vector3(4.9, 1.3, 11.7), 0.7)
	study.interact(_player)
	await _frames(90)
	study.interact(_player)
	await _frames(90)
	var knows: bool = house._shut_by_player.has(study) and not study.is_open
	# Not while they stand there, and not while they could see it from across the room.
	_entity.stir_house(&"DoorFoundOpen")
	await _frames(90)
	var not_near: bool = not _log.has("house DoorFoundOpen")
	_player.global_position = Vector3(9.5, 0.05, 20.0)
	_look_at(HOUSE_GREAT)
	await _frames(90)
	var not_in_sight: bool = not _log.has("house DoorFoundOpen")
	# They go to the kitchen: now it stands open, and nothing was heard.
	_player.global_position = HOUSE_KITCHEN
	_door_sounds = 0
	var before: float = _entity.get_sanity()
	var came: bool = await _wait_for("house DoorFoundOpen", 3.0) >= 0.0
	await _frames(30)
	var lost: float = before - _entity.get_sanity()
	_say(untouched and knows and not_near and not_in_sight and came and study.is_open and absf(absf(study.target_degrees()) - _entity.house_found_open_degrees) < 0.1 \
			and is_zero_approx(study.degrees_left()) and _door_sounds == 0 and lost < 0.005 and not study.locked, \
			"house: a door the player shut stands open at %d degrees once they are away, never near or in sight, without a sound (%d) or a cost %s" % [roundi(absf(study.target_degrees())), _door_sounds, [untouched, knows, not_near, not_in_sight, came]])
	# And it is not done twice to the same shutting.
	_set_door(study, 0.0)
	_log.clear()
	_entity.stir_house(&"DoorFoundOpen")
	await _frames(90)
	_say(not _log.has("house DoorFoundOpen"), "house: a door it opened that way is not opened again until the player shuts it again")


func _check_house_door_shutting(house: EntityHouse) -> void:
	var study: Door = _house_door("Door_Study_to_GreatRoom")
	var story: Door = _house_door(HOUSE_STORY_DOOR)
	# The player left the study door open and is in the kitchen. The story's door is open too.
	await _begin_house(HOUSE_KITCHEN, HOUSE_KITCHEN + Vector3.FORWARD, 0.7)
	_set_door(study, study.open_angle)
	_set_door(story, story.open_angle)
	_entity.stir_house(&"DoorShuts")
	var came: bool = await _wait_for("house DoorShuts", 3.0) >= 0.0
	var heard: Array[bool] = [false]
	study.swing_ended.connect(func(is_shut: bool) -> void: heard[0] = is_shut, CONNECT_ONE_SHOT)
	await _frames(90)
	var shut: bool = came and _house_doors[_house_doors.size() - 1] == study and not study.is_open and heard[0] and not study.locked
	study.interact(_player)
	_say(shut and study.is_open and story.is_open, "house: a door left open shuts out of sight, is heard, is not locked and opens again; the story's door stays open")
	# Not one they can see.
	await _begin_house(Vector3(4.9, 0.05, 18.2), Vector3(4.9, 1.3, 11.7), 0.7)
	_set_door(study, study.open_angle)
	_entity.stir_house(&"DoorShuts")
	await _frames(120)
	var in_sight: bool = not _log.has("house DoorShuts") and study.is_open
	# Not while they hide.
	await _begin_house(HOUSE_KITCHEN, HOUSE_KITCHEN + Vector3.FORWARD, 0.7)
	_set_door(study, study.open_angle)
	await _crawl_under_bed()
	_entity.stir_house(&"DoorShuts")
	await _frames(120)
	var hidden: bool = _entity.is_player_hidden() and not _log.has("house DoorShuts") and study.is_open
	Input.action_release("crawl")
	house.vanish()
	# Never in a chase.
	await _place(HOUSE_KITCHEN, Vector3(40, 0, 22), Entity.State.CHASE)
	_set_door(study, study.open_angle)
	_entity.stir_house(&"DoorShuts")
	_entity.house_now = true
	await _frames(120)
	var chase: bool = not _log.has("house DoorShuts") and study.is_open and not house._must
	_entity.fade_away()
	_say(in_sight and hidden and chase, "house: no door shuts in the player's sight, while they hide, or in a chase %s" % [[in_sight, hidden, chase]])


func _check_house_fan(house: EntityHouse) -> void:
	var fan: CeilingFan = _add_piece("res://scenes/props/lights/ceiling_fan.tscn", Vector3(9.5, 4.5, 20.0)) as CeilingFan
	await _begin_house(HOUSE_GREAT, HOUSE_GREAT + Vector3.FORWARD, 0.7)
	fan.spin_up_time = 1.0
	_entity.house_fan_back_seconds = 3.0
	# A fan that is not turning is nothing to stop.
	_entity.stir_house(&"Fan")
	await _frames(60)
	var still: bool = house.phase == EntityHouse.Phase.IDLE
	fan.is_fan_on = true
	fan.set_on(true)
	await _frames(120)
	# It waits until the player walks under it.
	await _frames(60)
	var waits: bool = house.phase == EntityHouse.Phase.FAN_WAITS and not _log.has("house Fan") and not house.is_busy()
	_player.global_position = Vector3(9.5, 0.05, 20.6)
	var stopped: bool = await _wait_for("house Fan", 2.0) >= 0.0
	await _frames(75)
	var stands: bool = absf(fan._speed) < 1.0
	var back: float = await _wait_for("house FanBack", 3.0)
	await _frames(90)
	var backwards: bool = fan._speed < -fan.turns_per_minute * 0.5
	await _frames(240)
	_say(still and waits and stopped and stands and back >= 0.0 and backwards and not house.is_busy() and fan._speed > fan.turns_per_minute * 0.5 and fan.is_on, \
			"house: the fan stops when the player walks under it, turns back and is itself again after %d s %s" % [roundi(_entity.house_fan_back_seconds), [still, waits, stopped, stands, back, backwards]])
	fan.free()


func _check_house_bulb(_house: EntityHouse) -> void:
	var bulb: HangingBulb = _add_piece("res://scenes/props/lights/hanging_bulb.tscn", Vector3(27.0, -0.3, 16.1)) as HangingBulb
	var pushes: Array[float] = []
	bulb.pushed.connect(func(degrees: float) -> void: pushes.append(degrees))
	# From the floor above: nothing.
	await _begin_house(HOUSE_GREAT, HOUSE_GREAT + Vector3.FORWARD, 0.7)
	_entity.stir_house(&"Bulb")
	await _frames(90)
	var above: bool = pushes.is_empty()
	var cellar: Vector3 = _entity._navigation.closest(Vector3(28.5, -2.7, 16.1)) + Vector3.UP * 0.05
	await _begin_house(cellar, Vector3(27.0, -0.8, 16.1), 0.7)
	_entity.stir_house(&"Bulb")
	var came: bool = await _wait_for("house Bulb", 3.0) >= 0.0
	_say(above and came and pushes.size() == 1 and is_equal_approx(pushes[0], _entity.house_bulb_push) and cellar.y < -1.0, "house: the cellar bulb swings %s degrees while the player is down there, not from upstairs" % [pushes])
	bulb.free()


func _check_house_fridge(_house: EntityHouse) -> void:
	var fridge: Fridge = _add_piece("res://scenes/props/furniture/kitchen/fridge.tscn", Vector3(47.5, 0.0, 1.0)) as Fridge
	# Not while they are in the kitchen with it.
	await _begin_house(HOUSE_KITCHEN, Vector3(47.5, 1.0, 1.0), 0.7)
	_entity.stir_house(&"Fridge")
	await _frames(120)
	var in_sight: bool = not fridge.is_open
	await _begin_house(HOUSE_GREAT, HOUSE_GREAT + Vector3.FORWARD, 0.7)
	_entity.stir_house(&"Fridge")
	var came: bool = await _wait_for("house Fridge", 3.0) >= 0.0
	await _frames(120)
	var lit: bool = fridge.is_open and fridge.is_lit()
	# One that stands open already is left alone.
	_log.clear()
	_entity.stir_house(&"Fridge")
	await _frames(90)
	_say(in_sight and came and lit and not _log.has("house Fridge"), "house: the fridge opens while nobody is in the kitchen, and its light shines %s" % [[in_sight, came, lit]])
	fridge.free()


func _check_house_clock(_house: EntityHouse) -> void:
	var clock: GrandfatherClock = _add_piece("res://scenes/props/furniture/living/grandfather_clock.tscn", Vector3(2.5, 0.0, 20.0)) as GrandfatherClock
	clock.seconds_between_strokes = 0.5
	var strokes: Array[int] = [0]
	clock.struck.connect(func(_left: int) -> void: strokes[0] += 1)
	await _begin_house(HOUSE_GREAT, HOUSE_GREAT + Vector3.FORWARD, 0.4)
	_entity.stir_house(&"Clock")
	var came: bool = await _wait_for("house Clock", 3.0) >= 0.0
	await _frames(480)
	_say(came and strokes[0] == 13, "house: the clock strikes %d" % strokes[0])
	clock.free()


func _house_lamps_make() -> Array[LightFixture]:
	var lamps: Array[LightFixture] = []
	for at: Vector3 in [Vector3(12, 0.8, 29), Vector3(9, 0.8, 25), Vector3(6, 0.8, 21), Vector3(4, 0.8, 18)]:
		var lamp: LightFixture = _add_piece("res://scenes/props/lights/table_lamp.tscn", at) as LightFixture
		lamp.set_on(true)
		lamps.append(lamp)
	return lamps


func _check_house_lamps(house: EntityHouse) -> void:
	var lamps: Array[LightFixture] = _house_lamps_make()
	# The fourth is blown, and the test's own lamp is switched off.
	lamps[3].pop()
	_entity.house_lamp_seconds = 0.5
	_entity.house_lamps_dark_seconds = 3.0
	await _begin_house(Vector3(13, 0.05, 31), Vector3(6, 0.8, 21), 0.4)
	var before: float = _entity.get_sanity()
	_entity.stir_house(&"Lamps")
	await _wait_for("house Lamps", 3.0)
	var order: Array[LightFixture] = []
	var times: PackedFloat32Array = []
	var ticks: int = 0
	while ticks < 150:
		if _house_lamps.size() > order.size():
			order.append(_house_lamps[order.size()])
			times.append(ticks / 60.0)
		await get_tree().physics_frame
		ticks += 1
	var toward: bool = order == [lamps[2], lamps[1], lamps[0]]
	var paced: bool = times.size() == 3 and absf(times[1] - times[0] - 0.5) < 0.1 and absf(times[2] - times[1] - 0.5) < 0.1
	var dark: bool = lamps[0].is_out and lamps[1].is_out and lamps[2].is_out and not _lamp.is_out and house.is_busy()
	var lost: float = before - _entity.get_sanity()
	# The player switches the middle one off in the dark: it stays off afterwards.
	lamps[1].set_on(false)
	var back: bool = await _wait_for("house LampsBack", 5.0) >= 0.0
	await _frames(5)
	_say(toward and paced and dark and back and not lamps[0].is_lit() and not lamps[2].is_lit() and not lamps[0].is_out and not lamps[2].is_out and not lamps[1].is_on and not lamps[1].is_out \
			and lamps[3].is_broken and not lamps[3].is_out and not _lamp.is_on and not _lamp.is_out and not house.is_busy() and lost < 0.03, \
			"house: lamps go out toward the player %s apart, and all stay off when it is over; seen once (%.1f%%) %s" % [times, lost * 100.0, [toward, paced, dark, back]])
	for index: int in [0, 2]:
		lamps[index].interact(_player)
	_say(lamps[0].is_lit() and lamps[2].is_lit(), "house: and then the player can switch them on again")
	# Below 50% only, when nobody asks for it.
	lamps[1].set_on(true)
	for lamp: LightFixture in lamps:
		lamp.free()


## Many in a row, by themselves: never the same kind twice, and the big ones only below 50%.
func _check_house_mix(house: EntityHouse) -> void:
	var fridge: Fridge = _add_piece("res://scenes/props/furniture/kitchen/fridge.tscn", Vector3(47.5, 0.0, 1.0)) as Fridge
	var clock: GrandfatherClock = _add_piece("res://scenes/props/furniture/living/grandfather_clock.tscn", Vector3(2.5, 0.0, 20.0)) as GrandfatherClock
	var lamps: Array[LightFixture] = _house_lamps_make()
	var counts: Array[Dictionary] = []
	var twice: int = 0
	for sanity: float in [0.6, 0.3]:
		await _begin_house(HOUSE_GREAT, HOUSE_GREAT + Vector3.FORWARD, sanity)
		_house_kinds.clear()
		var open_door: Door = _house_door("Door_Kitchen_to_Pantry")
		for round: int in 40:
			_entity._mind.sanity = sanity
			_set_door(open_door, open_door.open_angle)
			house.wait_left = 0.0
			house._retry_left = 0.0
			await _frames(3)
			house.stop()
			fridge.close_door()
			if round % 8 == 7:
				_close_doors()
		var count: Dictionary = {}
		for i: int in _house_kinds.size():
			count[_house_kinds[i]] = (count.get(_house_kinds[i], 0) as int) + 1
			if i > 0 and _house_kinds[i] == _house_kinds[i - 1]:
				twice += 1
		counts.append(count)
	var big_above: int = (counts[0].get("Clock", 0) as int) + (counts[0].get("Lamps", 0) as int)
	var big_below: int = (counts[1].get("Clock", 0) as int) + (counts[1].get("Lamps", 0) as int)
	_say(twice == 0 and big_above == 0 and big_below > 0 and counts[0].size() >= 3, "house: by itself never the same twice in a row (%d); at 60%% %s, at 30%% %s" % [twice, counts[0], counts[1]])
	for lamp: LightFixture in lamps:
		lamp.free()
	fridge.free()
	clock.free()


func _check_house_and_others(house: EntityHouse) -> void:
	var lamps: Array[LightFixture] = _house_lamps_make()
	var clock: GrandfatherClock = _add_piece("res://scenes/props/furniture/living/grandfather_clock.tscn", Vector3(2.5, 0.0, 20.0)) as GrandfatherClock
	_entity.house_lamps_dark_seconds = 1000.0
	# While another scare of the entity shows, nothing; right after, it comes.
	await _begin_house(HOUSE_GREAT, HOUSE_GREAT + Vector3.FORWARD, 0.4)
	_entity.set_physics_process(false)
	_entity._tv.phase = EntityTv.Phase.STATIC
	house.stir(&"Clock")
	for _i: int in 120:
		house.update(1.0 / 60.0)
	var waited: bool = not _log.has("house Clock")
	_entity._tv.phase = EntityTv.Phase.OFF
	for _i: int in 30:
		house.update(1.0 / 60.0)
	_entity.set_physics_process(true)
	_say(waited and _log.has("house Clock"), "house: nothing while another scare shows, and it comes right after")
	# Can Haunt off: the lamps it put out work again at once, and nothing more comes.
	await _begin_house(Vector3(13, 0.05, 31), Vector3(13, 0.5, 40), 0.4)
	_entity.stir_house(&"Lamps")
	await _wait_for("house Lamps", 3.0)
	await _frames(100)
	var out: bool = lamps[0].is_out and lamps[2].is_out
	_entity.can_haunt = false
	var back: bool = not lamps[0].is_out and not lamps[1].is_out and not lamps[2].is_out and not lamps[0].is_lit() and not house.is_busy()
	for index: int in 3:
		lamps[index].set_on(true)
	_house_kinds.clear()
	_entity.stir_house(&"Clock")
	_entity.house_now = true
	house.wait_left = 0.0
	await _frames(180)
	var quiet: bool = _house_kinds.is_empty() and not house._must
	_entity.can_haunt = true
	_say(out and back and quiet and house.wait_left >= _entity.house_shortest - 1.0, "house: Can Haunt off frees the lamps at once, switched off, and keeps it quiet %s" % [[out, back, quiet]])
	# A hunt begins while the lamps are out: they are back before it has its body.
	await _begin_house(Vector3(13, 0.05, 31), Vector3(13, 0.5, 40), 0.4)
	_entity.stir_house(&"Lamps")
	await _wait_for("house Lamps", 3.0)
	await _frames(100)
	out = lamps[0].is_out and lamps[2].is_out
	_entity.can_hunt = true
	_entity.take_form()
	var took: bool = await _wait_for("took_form", 20.0) >= 0.0
	var order: bool = _log.has("house LampsBack") and _log.find("house LampsBack") < _log.find("took_form")
	_house_kinds.clear()
	_entity.stir_house(&"Clock")
	await _frames(90)
	_say(out and took and order and not house.is_busy() and _house_kinds.is_empty() and not house._must, "house: a hunt frees the lamps first, and nothing of the house happens in one %s" % [[out, took, order]])
	_entity.fade_away()
	_entity.can_hunt = false
	for lamp: LightFixture in lamps:
		lamp.free()
	clock.free()


## With everything that is placed in the level: nothing breaks, no lock or story door is
## touched, and every light is left as it was found.
func _check_house_placed() -> void:
	var house: EntityHouse = _entity._house
	_watch_house()
	house.find_story_doors()
	var lights: Dictionary[LightFixture, Array] = {}
	for node: Node in get_tree().get_nodes_in_group(LightFixture.GROUP):
		var lamp: LightFixture = node as LightFixture
		lights[lamp] = [lamp.is_on, lamp.is_out, lamp.is_broken]
	var locks: Dictionary[Door, bool] = {}
	for door: Door in _entity._navigation.doors:
		locks[door] = door.locked
	var uses: Array = [_entity.copies_furniture, _entity.uses_tv]
	_entity.uses_house = true
	_entity.copies_furniture = false
	_entity.uses_tv = false
	_house_doors.clear()
	_house_kinds.clear()
	var cellar: Vector3 = _entity._navigation.closest(Vector3(28.5, -2.7, 16.1)) + Vector3.UP * 0.05
	for at: Vector3 in [HOUSE_GREAT, Vector3(30.7, 0.05, 21.9), cellar, _entity._navigation.closest(Vector3(20, 4.8, 12)) + Vector3.UP * 0.05]:
		await _begin_house(at, at + Vector3.FORWARD, 0.3)
		for round: int in 30:
			_entity._mind.sanity = 0.3
			# As if it had been quiet for a long time: with little placed, the same kind may come again.
			house.dry_time = 1000.0
			house.wait_left = 0.0
			house._retry_left = 0.0
			await _frames(4)
			house.stop()
	house.vanish()
	await _frames(10)
	var count: Dictionary = {}
	for kind: String in _house_kinds:
		count[kind] = (count.get(kind, 0) as int) + 1
	var bad: PackedStringArray = []
	for door: Door in _house_doors:
		if door.locked or door.key_id != &"" or house._story_doors.has(String(door.name)):
			bad.append(String(door.name))
	for door: Door in locks:
		if door.locked != locks[door]:
			bad.append("lock of %s" % door.name)
	for lamp: LightFixture in lights:
		# A fridge it opened shows its light; that one is closed again here.
		if lamp is Fridge:
			(lamp as Fridge).close_door()
			continue
		if lights[lamp] != [lamp.is_on, lamp.is_out, lamp.is_broken]:
			bad.append("light %s" % lamp.name)
	_say(not _house_kinds.is_empty() and bad.is_empty(), "placed furniture: the house joins in with what is there %s, and leaves locks, story doors (%d) and lights alone %s" % [count, house._story_doors.size(), bad.slice(0, 5)])
	_close_doors()
	_entity.uses_house = false
	_entity.copies_furniture = uses[0]
	_entity.uses_tv = uses[1]

# Outside.

## Open ground west of the house: the orchard on one side, the garage on another.
const OUT_OPEN: Vector3 = Vector3(-95, 0.05, 50)
## Open ground with the woods to the north.
const OUT_WOODS: Vector3 = Vector3(20, 0.05, -112)
const OUT_GRASS: Vector3 = Vector3(150, 0.05, 100)
const OUT_BARN: Vector3 = Vector3(100, 0.05, -55)

var _stalk_last: Vector3 = Vector3.INF
var _stalk_seen_moving: int = 0
var _stalk_seen_arriving: int = 0
var _stalk_nearest: float = INF
var _stalk_was_out: bool = false
var _stalk_starts: PackedVector3Array = []
var _stalk_start_gaps: PackedFloat32Array = []
var _stalk_kinds: Dictionary[String, int] = {}


## The player stands outside, nothing is out there yet, and nothing comes by itself.
func _begin_outside(at: Vector3, look: Vector3) -> void:
	var stalker: EntityStalker = _entity._stalker
	stalker.vanish()
	# Not by itself while the player is put in place: one that came then would be out
	# already, never asked to come all the way, and stop at its usual distance.
	stalker.wait_left = 100000.0
	await _place(at, Vector3(30, 4.8, 9), Entity.State.GONE)
	stalker.vanish()
	_entity.is_physical = false
	_entity._body.come_apart()
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0
	stalker.wait_left = 100000.0
	stalker.unnoticed = 0
	stalker._last_side = Vector3.ZERO
	stalker._starts_far = false
	_look_at(look)
	await _frames(90)
	_stalk_last = Vector3.INF
	_stalk_seen_moving = 0
	_stalk_seen_arriving = 0
	_stalk_nearest = INF
	_stalk_was_out = false
	_stalk_starts.clear()
	_stalk_start_gaps.clear()
	_log.clear()


## Is any of it on the player's screen right now, near enough and with nothing in the way?
func _stalker_on_screen(stalker: EntityStalker) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	# Further off than it can be made out in the dark, measured to its middle.
	if camera.global_position.distance_to(stalker.place + Vector3.UP * stalker.stance * 0.5) > _entity.stalk_sight_distance:
		return false
	for up: float in [0.2, stalker.stance * 0.5, stalker.stance - 0.08]:
		var point: Vector3 = stalker.place + Vector3.UP * up
		if camera.is_position_in_frustum(point) \
				and _entity._senses.is_clear_to_eyes(point) and stalker._grass_between(camera.global_position, stalker.place + Vector3.UP * (stalker.stance - 0.08)) < 2.5:
			return true
	return false


## One frame of the game, and what the watcher did in it.
func _outside_frame() -> void:
	await get_tree().physics_frame
	var stalker: EntityStalker = _entity._stalker
	var is_out: bool = stalker.is_out() and stalker.phase != EntityStalker.Phase.DECOY and stalker.phase != EntityStalker.Phase.STRIKING
	if not is_out:
		_stalk_last = Vector3.INF
		_stalk_was_out = false
		return
	var on_screen: bool = _stalker_on_screen(stalker)
	if not _stalk_was_out:
		_stalk_was_out = true
		_stalk_starts.append(stalker.place)
		_stalk_start_gaps.append(stalker.place.distance_to(_player.global_position))
		if on_screen:
			_stalk_seen_arriving += 1
			print("      turned up in view: ", stalker.describe(), " at ", stalker.place, ", player at ", _player.global_position)
	var moved: bool = _stalk_last != Vector3.INF and stalker.place.distance_to(_stalk_last) > 0.001
	_stalk_last = stalker.place
	_stalk_nearest = minf(_stalk_nearest, stalker.place.distance_to(_player.global_position))
	_stalk_kinds[String(EntityStalker.KIND_NAMES[stalker.kind])] = 1
	if moved and on_screen and (stalker.phase == EntityStalker.Phase.HIDING or stalker.phase == EntityStalker.Phase.MOVING):
		_stalk_seen_moving += 1
		var camera: Camera3D = get_viewport().get_camera_3d()
		print("      seen moving: ", stalker.describe(), " at ", stalker.place, ", player at ", _player.global_position, ", %.1f degrees off the middle of the screen" % rad_to_deg((-camera.global_basis.z).angle_to(stalker.place + Vector3.UP - camera.global_position)))


func _outside_frames(count: int) -> void:
	for _i: int in count:
		await _outside_frame()


## Until a signal shows up in the log. Returns the seconds it took, or -1.
func _outside_until(what: String, seconds: float) -> float:
	for i: int in int(seconds * 60.0):
		if _log.has(what):
			return i / 60.0
		await _outside_frame()
	return -1.0


## Keeps asking it to come all the way, until `what` is in the log or it is within
## `metres` of the player. Returns the seconds the last time took, or -1.
func _outside_reach(what: String, metres: float, seconds: float) -> float:
	var stalker: EntityStalker = _entity._stalker
	var began: int = 0
	for i: int in int(seconds * 60.0):
		if what != "" and _log.has(what):
			return (i - began) / 60.0
		if metres > 0.0 and stalker.is_out() and stalker.place.distance_to(_player.global_position) < metres:
			return (i - began) / 60.0
		if not stalker.is_out() and not stalker.is_wanted() and _entity.state == Entity.State.GONE:
			_entity.stalk_and_reach_now = true
			began = i
		await _outside_frame()
	return -1.0


## The player keeps looking round, as someone on their guard would, and may walk.
func _look_round(seconds: float, walks: bool, until: String = "") -> void:
	var rate: float = 1.0
	var left: int = 0
	if walks:
		Input.action_press("move_forward")
	for _i: int in int(seconds * 60.0):
		if until != "" and _log.has(until):
			break
		if left <= 0:
			left = randi_range(40, 200)
			rate = randf_range(0.4, 1.5) * (1.0 if randf() < 0.5 else -1.0)
			if randf() < 0.15:
				rate *= 4.0
				left = randi_range(8, 20)
		left -= 1
		# Someone who sees a shape looks at it for a moment.
		var stalker: EntityStalker = _entity._stalker
		if stalker.is_out() and _stalker_on_screen(stalker) and stalker.phase != EntityStalker.Phase.DECOY:
			var camera: Camera3D = get_viewport().get_camera_3d()
			var gap: Vector3 = stalker.place - camera.global_position
			var wanted: float = atan2(-gap.x, -gap.z)
			_player.rotation.y += clampf(angle_difference(_player.rotation.y, wanted), -0.05, 0.05)
		else:
			_player.rotation.y += deg_to_rad(rate)
		await _outside_frame()
	Input.action_release("move_forward")


func _quick_stalker() -> void:
	_entity.stalk_shortest = 0.0
	_entity.stalk_longest = 0.0
	_entity.stalk_back_shortest = 0.5
	_entity.stalk_back_longest = 1.0
	_entity.stalk_pause_shortest = 0.2
	_entity.stalk_pause_longest = 0.6
	_entity.stalk_speed = 8.0
	_entity.stalk_show_seconds = 2.0
	_entity.stalk_decoy_chance = 0.0


func _check_outside() -> void:
	var stalker: EntityStalker = _entity._stalker
	var navigation: EntityNavigation = _entity._navigation
	var defaults: Dictionary[String, Variant] = {}
	for name: String in ["stalk_shortest", "stalk_longest", "stalk_back_shortest", "stalk_back_longest", "stalk_pause_shortest", "stalk_pause_longest",
			"stalk_speed", "stalk_show_seconds", "stalk_show_chance", "stalk_decoy_chance", "stalk_give_up_seconds", "stalk_first_reach"]:
		defaults[name] = _entity.get(name)
	# That takes its time on the clock, however fast the frames go here.
	var waited: int = Time.get_ticks_msec()
	while not navigation.is_outdoors_ready and Time.get_ticks_msec() - waited < 30000:
		await get_tree().physics_frame
	_say(navigation.is_outdoors_ready and navigation.bake_seconds < 3.0 and navigation.outdoor_bake_seconds < 6.0,
			"outside: the land round the house can be walked on %.2f s after the house (which took %.2f s)" % [navigation.outdoor_bake_seconds, navigation.bake_seconds])
	var ways: int = 0
	for spot: Vector3 in [OUT_OPEN, OUT_WOODS, OUT_GRASS, OUT_BARN, Vector3(-34, 0, 62), Vector3(34, 0, 72), Vector3(-110, 0, 130), Vector3(122, 0, -55)]:
		var goal: Vector3 = navigation.closest(Vector3(20, 0, 20))
		var points: PackedVector3Array = navigation.path(navigation.closest(spot), goal)
		if navigation.is_on_outdoor_map(spot) and points.size() > 1 and points[points.size() - 1].distance_to(goal) < 0.6:
			ways += 1
	_say(ways == 8 and not navigation.is_on_outdoor_map(Vector3(20, 0, 20)), "outside: it can walk from the orchard, the woods, the grass, the barn and the garage into the house (%d of 8)" % ways)
	var kinds: Dictionary[int, int] = {}
	var round_ones: int = 0
	for cover: EntityStalker.Cover in stalker._covers:
		kinds[cover.kind] = kinds.get(cover.kind, 0) + 1
		round_ones += int(cover.is_round and cover.kind == EntityStalker.Kind.CORNER)
	print("      cover: %d trunks, %d corners and %d round things, %d tiles of grass, %d buildings" % [kinds.get(EntityStalker.Kind.TREES, 0),
			kinds.get(EntityStalker.Kind.CORNER, 0) - round_ones, round_ones, stalker._grass.size(), stalker._buildings.size()])
	_say(kinds.get(EntityStalker.Kind.TREES, 0) > 1000 and stalker._grass.size() == 48 and stalker._buildings.size() >= 6 and round_ones >= 2
			and stalker._is_in_grass(OUT_GRASS) and not stalker._is_in_grass(OUT_OPEN) and stalker._is_close_country(OUT_BARN) and not stalker._is_close_country(OUT_OPEN),
			"outside: it finds its cover in the level by itself: trunks, grass, buildings")
	for name: String in ["stalker_spotted", "stalker_slipped_back", "stalker_grass_parted", "stalker_struck", "stalker_gone"]:
		_entity.connect(name, func(_p: Vector3) -> void: _log.append(name))
	_entity.stalker_appeared.connect(func(_p: Vector3, cover: StringName) -> void: _log.append("stalker_appeared"); _log.append("appeared " + cover))
	_entity.stalker_moved.connect(func(_p: Vector3, _c: StringName) -> void: _log.append("stalker_moved"))
	_entity.uses_stalker = true
	await _check_outside_where(stalker)
	await _check_outside_looking(stalker)
	await _check_outside_unnoticed(stalker)
	await _check_outside_saved(stalker)
	await _check_outside_decoy(stalker)
	await _check_outside_grass(stalker)
	await _check_outside_barn(stalker)
	await _check_outside_off(stalker)
	for name: String in defaults:
		_entity.set(name, defaults[name])
	await _check_outside_default(stalker)
	stalker.vanish()
	_entity.fade_away()
	_entity._change_state(Entity.State.GONE)
	_entity._state_time = -100000.0
	_entity.uses_stalker = false
	_release_keys()
	_player.let_go()
	await _frames(5)
	_say(not stalker.is_out() and not stalker.get_node("Shape").visible and not stalker.get_node("Decoy").visible and not stalker.get_node("Grass").visible
			and not _player.is_held(), "outside: nothing of it is left in the level")


## Only outside, and gone when the player goes in.
func _check_outside_where(stalker: EntityStalker) -> void:
	_quick_stalker()
	var where: Array[bool] = []
	for spot: Vector3 in [OUT_OPEN, OUT_GRASS, Vector3(20, 0.2, 20), Vector3(13.9, 5.0, 4.0), Vector3(20, 0.3, 36), Vector3(-34, 0.05, 52), Vector3(122, 0.05, -55)]:
		await _begin_outside(spot, spot + Vector3(0, 1.6, -5))
		where.append(stalker.is_player_outdoors)
	_say(where == [true, true, false, false, false, false, false], "outside: it knows the open from the house, the upper floor, the porch, the garage and the barn %s" % [where])
	# Indoors nothing comes, even when asked.
	await _begin_outside(Vector3(20, 0.2, 20), Vector3(20, 1.6, 10))
	_entity.stalk_now = true
	stalker.wait_left = 0.0
	await _outside_frames(240)
	_say(not stalker.is_out() and stalker.is_wanted(), "outside: nothing while the player is indoors, and it waits for them to come out")
	# Out there, then the player goes in.
	await _begin_outside(OUT_OPEN, OUT_OPEN + Vector3(0, 1.6, -5))
	_entity.stalk_now = true
	_entity.stalk_pause_shortest = 3.0
	_entity.stalk_pause_longest = 3.0
	await _outside_frames(120)
	var was_out: bool = stalker.is_out()
	var gap: float = stalker.place.distance_to(_player.global_position)
	var kind: String = String(EntityStalker.KIND_NAMES[stalker.kind])
	_say(was_out and (gap >= 39.0 and gap <= 61.0 or (gap > _entity.stalk_sight_distance and kind == "Open")) and _stalk_seen_arriving == 0 and _entity.is_other_trick_on(),
			"outside: it starts %.0f m away (%s), where the player does not see it" % [gap, kind.to_lower()])
	_player.global_position = Vector3(20, 0.2, 20)
	await _outside_frames(150)
	_say(was_out and not stalker.is_out() and _log.has("stalker_gone") and _stalk_seen_moving == 0, "outside: when the player goes in, it goes")


## Someone who keeps looking round: it is never seen moving, and it never gets them.
func _check_outside_looking(stalker: EntityStalker) -> void:
	_quick_stalker()
	# At its own pace: only the waits between two times are cut short.
	_entity.stalk_speed = 3.0
	_entity.stalk_pause_shortest = 2.0
	_entity.stalk_pause_longest = 6.0
	_entity.stalk_show_seconds = 6.0
	_entity.stalk_show_chance = 0.4
	var seen_moving: int = 0
	var most_unnoticed: int = 0
	var arriving: int = 0
	var times: int = 0
	var spotted: int = 0
	var slipped: int = 0
	var sides_ok: bool = true
	var nearest: float = INF
	_stalk_kinds.clear()
	for spot: Vector3 in [OUT_OPEN, OUT_WOODS, Vector3(60, 0.05, 80)]:
		await _begin_outside(spot, spot + Vector3(0, 1.6, -5))
		stalker.wait_left = 0.0
		var sanity: float = _entity.get_sanity()
		await _look_round(150.0, spot == OUT_OPEN, "stalker_struck")
		most_unnoticed = maxi(most_unnoticed, stalker.unnoticed)
		seen_moving += _stalk_seen_moving
		arriving += _stalk_seen_arriving
		times += _stalk_starts.size()
		spotted += _log.count("stalker_spotted")
		slipped += _log.count("stalker_slipped_back")
		nearest = minf(nearest, _stalk_nearest)
		if _log.has("stalker_spotted") and _entity.get_sanity() >= sanity:
			sides_ok = false
	print("      looking round for 450 s: %d times out, %d spotted, %d slipped back, nearest %.1f m, unnoticed at most %d times in a row, cover %s" % [times, spotted, slipped, nearest, most_unnoticed, _stalk_kinds.keys()])
	_say(times >= 6 and seen_moving == 0 and arriving == 0, "outside: over %d times it is never seen moving and never turns up in view (%d, %d)" % [times, seen_moving, arriving])
	_say(spotted >= 3 and slipped >= spotted - 3 and sides_ok, "outside: looked at, it is spotted (%d times), slips back (%d), and it costs sanity" % [spotted, slipped])
	_say(not _log.has("stalker_struck") and not _log.has("caught") and _entity.state == Entity.State.GONE, "outside: a player who keeps looking round is never reached")
	_say(_stalk_kinds.size() >= 2, "outside: it uses what is there: %s" % [_stalk_kinds.keys()])
	# Spotted: it stays a moment, slips back, and starts again further off on another side.
	await _begin_outside(OUT_OPEN, OUT_OPEN + Vector3(0, 1.6, -5))
	_entity.stalk_show_chance = 1.0
	_entity.stalk_show_seconds = 30.0
	_entity.stalk_back_shortest = 0.5
	_entity.stalk_now = true
	var shown: bool = await _outside_until("stalker_appeared", 40.0) >= 0.0
	await _outside_frames(90)
	var shape: Node3D = stalker.get_node("Shape")
	var from: Vector3 = stalker.place
	_look_at(stalker.place + Vector3.UP * 1.2)
	var took: float = await _outside_until("stalker_spotted", 3.0)
	var stayed: float = await _outside_until("stalker_slipped_back", 6.0)
	var first: Vector3 = (from - _player.global_position).normalized()
	_say(shown and shape != null and took >= 0.3 and took < 1.0 and stayed >= _entity.stalk_stay_seconds and stayed < _entity.stalk_stay_seconds + 2.5,
			"outside: looked at for %.2f s it is spotted, and %.2f s later it is out of sight again" % [took, stayed])
	_entity.stalk_show_chance = 0.0
	_stalk_starts.clear()
	_stalk_start_gaps.clear()
	_look_at(_player.global_position + first * 5.0 + Vector3.UP * 1.6)
	await _outside_frames(240)
	var again: bool = _stalk_starts.size() >= 1
	var other: float = first.dot((_stalk_starts[0] - _player.global_position).normalized()) if again else 1.0
	_say(again and other < 0.5 and _stalk_start_gaps[0] >= 51.0, "outside: then it starts again on another side (%.2f) and further off (%.0f m)" % [other, _stalk_start_gaps[0] if again else 0.0])


## Not looked at, it comes nearer each time, and in the end it kills.
func _check_outside_unnoticed(stalker: EntityStalker) -> void:
	_quick_stalker()
	_entity.stalk_show_chance = 0.0
	await _begin_outside(OUT_OPEN, OUT_OPEN + Vector3(0, 1.6, -5))
	stalker.wait_left = 0.0
	var reached: PackedFloat32Array = []
	for i: int in 10:
		# One that gives up, because the player looks where it wants to go, does not count.
		if reached.size() == 3:
			break
		_log.clear()
		_stalk_nearest = INF
		var before: int = stalker.unnoticed
		stalker.wait_left = 0.0
		await _outside_until("stalker_gone", 60.0)
		if stalker.unnoticed > before:
			reached.append(_stalk_nearest)
	reached.resize(3)
	_say( absf(reached[0] - 22.0) < 2.5 and absf(reached[1] - 15.0) < 2.5 and absf(reached[2] - 8.0) < 2.5 and stalker.unnoticed == 3 and not _log.has("stalker_struck"),
			"outside: not looked at, it comes to %.0f, %.0f and %.0f m and goes again" % [reached[0], reached[1], reached[2]])
	_log.clear()
	_stalk_nearest = INF
	var took: float = await _outside_until("stalker_struck", 120.0)
	var held: bool = _player.is_held()
	var body: Node3D = _entity._follower.get_node("Body")
	await get_tree().process_frame
	var in_face: bool = body.is_visible_in_tree() and get_viewport().get_camera_3d().is_position_in_frustum(body.global_position)
	var gap: float = _stalk_nearest
	var died: float = await _outside_until("caught", 3.0)
	_say(took >= 0.0 and held and in_face and gap < 2.6 and died > 0.3 and died < 0.8 and _log.count("caught") == 1 and not _entity.is_physical and _stalk_seen_moving == 0,
			"outside: the fourth time it reaches them from %.1f m unseen, is in their face, and %.2f s later they are dead" % [gap, died])
	await _outside_frames(30)
	_say(not body.visible and not stalker.is_out() and _entity.state == Entity.State.CAUGHT and not _log.has("follower_struck") and not _log.has("follower_gone"),
			"outside: dead the same way as in a hunt, and the follower says nothing")
	_entity._change_state(Entity.State.GONE)
	_entity._state_time = -100000.0


## Seeing it in time saves the player, however near it is.
func _check_outside_saved(stalker: EntityStalker) -> void:
	_quick_stalker()
	_entity.stalk_show_chance = 0.0
	_entity.stalk_speed = 4.0
	var saved: int = 0
	var nearest: float = INF
	for at: float in [10.0, 5.0, 2.6]:
		await _begin_outside(OUT_OPEN, OUT_OPEN + Vector3(0, 1.6, -5))
		var took: float = await _outside_reach("", at, 120.0)
		if took < 0.0:
			print("      no nearer than %.1f m in 120 s (wanted %.1f): %s, at %s, player %s, log %s" % [stalker.place.distance_to(_player.global_position), at, stalker.describe(), stalker.place, _player.global_position, _log.slice(maxi(_log.size() - 8, 0))])
		_log.clear()
		nearest = minf(nearest, stalker.place.distance_to(_player.global_position))
		_look_at(stalker.place + Vector3.UP * 1.2)
		var spotted: bool = await _outside_until("stalker_spotted", 2.0) >= 0.0
		var slipped: bool = await _outside_until("stalker_slipped_back", 5.0) >= 0.0
		await _outside_frames(60)
		if spotted and slipped and not _log.has("stalker_struck") and not _log.has("caught") and stalker.unnoticed == 0:
			saved += 1
		else:
			print("      not saved at %.1f: spotted %s slipped %s struck %s caught %s unnoticed %d" % [at, spotted, slipped, _log.has("stalker_struck"), _log.has("caught"), stalker.unnoticed])
	_say(saved == 3 and nearest < 3.2 and _stalk_seen_moving == 0, "outside: turning to look saves the player every time, even with it %.1f m behind them (%d of 3)" % [nearest, saved])
	# Standing right beside them it does nothing while they have it on the screen.
	await _begin_outside(OUT_OPEN, OUT_OPEN + Vector3(0, 1.6, -5))
	_entity.stalk_spot_seconds = 100000.0
	await _outside_reach("", 4.0, 120.0)
	_look_at(stalker.place + Vector3.UP * 1.2)
	_player.rotation.y += deg_to_rad(45.0)
	await _outside_frames(240)
	var waited: bool = stalker.is_out() and not _log.has("stalker_struck") and _stalk_seen_moving == 0
	_entity.stalk_spot_seconds = 0.4
	_say(waited, "outside: seen from the corner of the eye it stands still and does not strike")
	stalker.vanish()


func _check_outside_decoy(stalker: EntityStalker) -> void:
	_quick_stalker()
	_entity.stalk_decoy_chance = 1.0
	_entity.stalk_decoy_seconds = 100000.0
	await _begin_outside(OUT_OPEN, OUT_OPEN + Vector3(0, 1.6, -5))
	stalker.wait_left = 0.0
	await _outside_until("appeared Decoy", 10.0)
	var decoy: Node3D = stalker.get_node("Decoy")
	var camera: Camera3D = get_viewport().get_camera_3d()
	var gap: float = stalker.place.distance_to(_player.global_position)
	var unseen: bool = not camera.is_position_in_frustum(stalker.place + Vector3.UP) or not _entity._senses.is_clear_to_eyes(stalker.place + Vector3.UP)
	await _outside_frames(120)
	_say(stalker.phase == EntityStalker.Phase.DECOY and decoy.is_visible_in_tree() and not stalker.get_node("Shape").visible and gap >= 17.0 and gap <= 41.0 and unseen,
			"outside: a decoy stands %.0f m away, put there while the player did not look" % gap)
	var sanity: float = _entity.get_sanity()
	_entity.sanity_lost_in_dark = 0.0
	var at: Vector3 = stalker.place
	_look_at(at + Vector3.UP * 1.2)
	await _outside_frames(180)
	var stays: bool = stalker.phase == EntityStalker.Phase.DECOY and stalker.place == at and not _log.has("stalker_spotted") and is_equal_approx(_entity.get_sanity(), sanity)
	_look_at(_player.global_position * 2.0 - at + Vector3.UP * 1.6)
	await _outside_frames(30)
	_say(stays and not stalker.is_out() and not decoy.visible and not _log.has("stalker_struck"), "outside: looked at it does nothing and costs nothing; looked away from, it is gone")
	_entity.stalk_decoy_chance = 0.0
	_entity.stalk_show_chance = 0.0
	await _begin_outside(OUT_OPEN, OUT_OPEN + Vector3(0, 1.6, -5))
	_entity.stalk_now = true
	await _outside_frames(120)
	_say(stalker.is_out() and stalker.phase != EntityStalker.Phase.DECOY, "outside: asked for, it is never a decoy")
	stalker.vanish()


## In the tall grass it does not kill by reaching the player: it begins a hunt from close by.
func _check_outside_grass(stalker: EntityStalker) -> void:
	_quick_stalker()
	_entity.stalk_speed = 5.0
	_entity.stalk_show_chance = 0.0
	_entity.only_form = &"Crawler"
	await _begin_outside(OUT_GRASS, OUT_GRASS + Vector3(0, 1.6, -5))
	Input.action_press("move_forward")
	var took: float = await _outside_reach("took_form", 0.0, 120.0)
	Input.action_release("move_forward")
	var gap: float = _entity.global_position.distance_to(_player.global_position)
	var parted: int = _log.count("stalker_grass_parted")
	_say(took >= 0.0 and _entity.is_physical and gap <= _entity.stalk_hunt_distance + 3.0 and not stalker.is_out() and not _log.has("stalker_struck") and _stalk_seen_moving == 0,
			"outside: in the tall grass it takes form %.0f m from the player after %.0f s and hunts" % [gap, took])
	_say(parted >= 3 and _stalk_kinds.has("Grass"), "outside: the grass parts where it moves (%d times)" % parted)
	# The hunt gets to them through the grass.
	_entity._start_chase()
	var caught: float = await _wait_for("caught", 40.0)
	_say(caught >= 0.0, "outside: a hunt in the grass reaches the player (%.1f s)" % caught)
	_entity.fade_away()
	_entity._change_state(Entity.State.GONE)
	_entity._state_time = -100000.0
	# A hunt that begins by itself outside finds a place out there, and gets through the orchard.
	await _place(Vector3(-110, 0.05, 130), Vector3(30, 4.8, 9), Entity.State.GONE)
	_entity.is_physical = false
	_entity._body.come_apart()
	_log.clear()
	_entity.take_form()
	var formed: float = await _wait_for("took_form", 10.0)
	var from: float = _entity.global_position.distance_to(_player.global_position)
	_entity._start_chase()
	var got: float = await _wait_for("caught", 40.0)
	_say(formed >= 0.0 and from >= _entity.form_nearest - 0.5 and from <= _entity.form_farthest + 0.5 and got >= 0.0, "outside: a hunt among the apple trees starts %.0f m off and gets to the player in %.1f s" % [from, got])
	_entity.fade_away()
	_entity._change_state(Entity.State.GONE)
	_entity._state_time = -100000.0
	# Indoors it still takes form indoors.
	await _place(Vector3(20, 0.2, 20), Vector3(30, 4.8, 9), Entity.State.GONE)
	_entity.is_physical = false
	_entity._body.come_apart()
	_log.clear()
	_entity.take_form()
	await _wait_for("took_form", 10.0)
	_say(_entity.is_physical and _entity._navigation.walk_area.has_point(_entity.global_position), "outside: with the player indoors it still takes form in the house")
	_entity.fade_away()
	_entity._change_state(Entity.State.GONE)
	_entity._state_time = -100000.0
	# From outside the grass it is only seen when it comes to the edge.
	await _begin_outside(Vector3(81, 0.05, 100), Vector3(96, 1.3, 101))
	_entity.stalk_show_chance = 1.0
	_entity.stalk_show_seconds = 3.0
	_entity.stalk_spot_seconds = 100000.0
	var cover := EntityStalker.Cover.new()
	cover.kind = EntityStalker.Kind.GRASS
	cover.at = Vector3(96, -0.02, 101)
	stalker._cover = cover
	stalker._begin(EntityStalker.Kind.GRASS, cover.at, EntityStalker.LOW)
	stalker.reach = 0.0
	stalker.phase = EntityStalker.Phase.HIDING
	stalker._pause_left = 0.5
	await _outside_frames(20)
	var deep: bool = stalker._is_visible_now or _stalker_on_screen(stalker)
	_log.clear()
	var at_edge: bool = false
	var edge: Vector3 = Vector3.ZERO
	for _i: int in 600:
		await _outside_frame()
		if stalker.phase == EntityStalker.Phase.SHOWING and stalker._is_visible_now and stalker._show_left > 0.0:
			at_edge = true
			edge = stalker.place
		if at_edge and stalker.phase == EntityStalker.Phase.HIDING:
			break
	_say(not deep and at_edge and stalker._is_in_grass(edge) and not stalker._is_in_grass(edge + Vector3(-1.2, 0, 0)) and stalker.phase == EntityStalker.Phase.HIDING
			and not stalker._is_visible_now and not _stalker_on_screen(stalker) and _log.has("appeared Grass") and _log.count("stalker_grass_parted") >= 4,
			"outside: deep in the grass it is not seen; it comes to the edge %.1f m in, shows itself, and goes back in" % (edge.x - 88.0))
	_entity.stalk_spot_seconds = 0.4
	stalker.vanish()


func _check_outside_barn(stalker: EntityStalker) -> void:
	_quick_stalker()
	_entity.stalk_show_chance = 0.0
	await _begin_outside(OUT_BARN, OUT_BARN + Vector3(0, 1.6, 5))
	_stalk_kinds.clear()
	var took: float = await _outside_reach("took_form", 0.0, 120.0)
	var gap: float = _entity.global_position.distance_to(_player.global_position)
	_say(took >= 0.0 and _entity.is_physical and gap <= _entity.stalk_hunt_distance + 3.0 and not _log.has("stalker_struck") and _stalk_seen_moving == 0,
			"outside: by the barn it comes round the buildings and takes form %.0f m away after %.0f s (cover %s)" % [gap, took, _stalk_kinds.keys()])
	_entity.fade_away()
	_entity._change_state(Entity.State.GONE)
	_entity._state_time = -100000.0
	# With no hunting allowed it only watches there.
	_entity.can_hunt = false
	await _begin_outside(OUT_BARN, OUT_BARN + Vector3(0, 1.6, 5))
	_entity.stalk_and_reach_now = true
	await _outside_until("stalker_gone", 60.0)
	_say(not _log.has("took_form") and not _log.has("stalker_struck") and not _entity.is_physical, "outside: with Can Hunt off it only watches by the barn, and does not kill there")
	_entity.can_hunt = true
	# It leans out from a corner, and what it leans out from is really between them.
	await _begin_outside(OUT_BARN, OUT_BARN + Vector3(0, 1.6, 5))
	_entity.stalk_show_chance = 1.0
	_entity.stalk_show_seconds = 4.0
	_entity.stalk_hunts_from_cover = false
	var leaned: bool = false
	var hidden_before: bool = false
	for _i: int in 7200:
		await _outside_frame()
		if not stalker.is_out() and not stalker.is_wanted():
			_entity.stalk_and_reach_now = true
		if stalker.phase == EntityStalker.Phase.HIDING and stalker.kind == EntityStalker.Kind.CORNER and stalker._cover != null and not stalker._cover.is_round:
			hidden_before = not stalker._is_in_sight(stalker.place, stalker.stance, _entity._senses.player_eyes(), 0.11)
		if stalker.phase == EntityStalker.Phase.SHOWING and stalker.kind == EntityStalker.Kind.CORNER and not stalker._cover.is_round and stalker._show_left < 2.5:
			leaned = stalker._is_in_sight(stalker.place, stalker.stance, _entity._senses.player_eyes(), 0.11)
			break
	_say(hidden_before and leaned, "outside: at a corner it is out of sight, then leans out into sight")
	_entity.stalk_hunts_from_cover = true
	stalker.vanish()


func _check_outside_off(stalker: EntityStalker) -> void:
	_quick_stalker()
	_entity.stalk_show_chance = 0.0
	# By itself only with Uses Stalker.
	await _begin_outside(OUT_OPEN, OUT_OPEN + Vector3(0, 1.6, -5))
	_entity.uses_stalker = false
	stalker.wait_left = 0.0
	await _outside_frames(180)
	var none: bool = not stalker.is_out()
	_entity.stalk_now = true
	await _outside_frames(120)
	_say(none and stalker.is_out(), "outside: with Uses Stalker off nothing comes by itself, and Stalk Now still works")
	_entity.uses_stalker = true
	# Can Haunt off in the middle of it.
	_log.clear()
	var sanity: float = _entity.get_sanity()
	_entity.can_haunt = false
	var gone: bool = not stalker.is_out() and not stalker.get_node("Shape").visible and _log.has("stalker_gone")
	_entity.stalk_now = true
	_entity.stalk_and_reach_now = true
	stalker.wait_left = 0.0
	await _outside_frames(300)
	_say(gone and not stalker.is_out() and not stalker.is_wanted() and _entity.get_sanity() >= sanity and not _log.has("stalker_struck"),
			"outside: with Can Haunt off it is gone at once, and the Testing ticks do nothing")
	_entity.can_haunt = true
	# A hunt takes it away.
	await _begin_outside(OUT_OPEN, OUT_OPEN + Vector3(0, 1.6, -5))
	_entity.stalk_now = true
	await _outside_frames(120)
	var was_out: bool = stalker.is_out()
	_entity.take_form()
	await _wait_for("took_form", 10.0)
	await _frames(120)
	_say(was_out and _entity.is_physical and not stalker.is_out() and not stalker.get_node("Shape").visible, "outside: when a hunt begins it is not out there as well")
	_entity.fade_away()
	_entity._change_state(Entity.State.GONE)
	_entity._state_time = -100000.0
	# Sanity: none while it is hidden, a little where it could be seen, more looked at.
	await _begin_outside(OUT_OPEN, OUT_OPEN + Vector3(0, 1.6, -5))
	_entity.sanity_lost_in_dark = 0.0
	_entity.stalk_show_chance = 1.0
	_entity.stalk_show_seconds = 100000.0
	_entity.stalk_spot_seconds = 100000.0
	_entity.stalk_pause_shortest = 3.0
	_entity.stalk_pause_longest = 3.0
	_entity.stalk_now = true
	await _outside_frames(100)
	var hidden: float = _entity.get_sanity()
	await _outside_frames(60)
	hidden -= _entity.get_sanity()
	await _outside_until("stalker_appeared", 30.0)
	await _outside_frames(120)
	_look_at(stalker.place + Vector3.UP * 1.2)
	_player.rotation.y += deg_to_rad(50.0)
	await _outside_frames(5)
	var aside: float = _entity.get_sanity()
	await _outside_frames(60)
	aside -= _entity.get_sanity()
	_look_at(stalker.place + Vector3.UP * 1.2)
	await _outside_frames(5)
	var looked: float = _entity.get_sanity()
	await _outside_frames(60)
	looked -= _entity.get_sanity()
	_say(is_zero_approx(hidden) and absf(aside - _entity.sanity_lost_by_stalker) < 0.001 and absf(looked - _entity.sanity_lost_by_seeing_stalker) < 0.003,
			"outside: sanity lost in a second: %.3f hidden, %.3f where it could be seen, %.3f looked at" % [hidden, aside, looked])
	_say(_entity._presence.place == EntityPresence.Place.NOWHERE,
			"outside: while it watches from cover it is not also a pair of eyes in the dark or in a lamp")
	_entity.stalk_spot_seconds = 0.4
	stalker.vanish()


## With the numbers as they are in the Inspector: how long one time takes.
func _check_outside_default(stalker: EntityStalker) -> void:
	await _begin_outside(OUT_OPEN, OUT_OPEN + Vector3(0, 1.6, -5))
	var took: float = await _outside_reach("stalker_struck", 0.0, 400.0)
	print("      with the numbers as they are, coming all the way to a player who never looks round took %.0f s" % took)
	_say(took > 15.0 and _stalk_seen_moving == 0, "outside: at its own pace it takes %.0f s from 40 to 60 m off to the player's back" % took)
	await _outside_until("caught", 3.0)
	_entity._change_state(Entity.State.GONE)
	_entity._state_time = -100000.0


func _check_dying_outside() -> void:
	get_tree().change_scene_to_file(_scene)
	await _frames(10)
	var entity: Entity = get_tree().current_scene.get_node("Entity")
	await entity.get_node("Navigation").ready_to_walk
	await _frames(2)
	var died: Array[bool] = [false]
	entity.caught.connect(func() -> void: died[0] = true)
	var player: PlayerController = entity._player
	player.global_position = OUT_OPEN
	entity.stalk_speed = 8.0
	entity.stalk_pause_shortest = 0.2
	entity.stalk_pause_longest = 0.4
	entity.stalk_show_chance = 0.0
	entity.stalk_and_reach_now = true
	for _i: int in 3600:
		await get_tree().physics_frame
		if died[0]:
			break
	await _frames(10)
	var black: bool = _is_black(entity)
	await get_tree().create_timer(3.0).timeout
	await _frames(30)
	var again: Entity = get_tree().current_scene.get_node_or_null("Entity") if get_tree().current_scene != null else null
	if again != null and not again._navigation.is_ready:
		await again._navigation.ready_to_walk
		await _frames(2)
	player = again._player if again != null else null
	_say(died[0] and black and player != null and not is_instance_valid(entity) and again.state == Entity.State.GONE and not again._stalker.is_out()
			and again._stalker.visits == 0 and again._stalker.unnoticed == 0 and not player.is_held() and player.is_physics_processing(), "outside: its kill starts the level again, clean")


## Bullets: several hits in a short time buy a few seconds, and nothing more.
var _shots: Array[int] = []


func _shoot_at(point: Vector3) -> void:
	var camera: Camera3D = _player.get_node("Head/Camera")
	# The pistol's own bullet, without its spread.
	_player.pistol._send_bullet(camera.global_position, camera.global_position.direction_to(point))


## As _place(), and as when it takes form: no hits are left from the hunt before.
func _place_to_shoot(player_at: Vector3, entity_at: Vector3, state: Entity.State) -> void:
	await _place(player_at, entity_at, state)
	_entity._forget_shots()


func _shoot_body(times: int = 1) -> void:
	for _i: int in times:
		_shoot_at(_entity.global_position + Vector3.UP * minf(_entity.form.hit_height * 0.5, 0.8))


func _check_shot() -> void:
	var hit: EntityHit = _entity.get_node("Hit")
	_entity.entity_shot.connect(func(_p: Vector3, hits: int) -> void:
		_shots.append(hits)
		_log.append("entity_shot"))
	_entity.staggered.connect(func(_p: Vector3) -> void: _log.append("staggered"))
	_entity.recovered.connect(func() -> void: _log.append("recovered"))
	_say(_entity.shot_hits_needed == 3 and _entity.shot_window_seconds == 6.0 and _entity.shot_stagger_seconds == 5.0 and _entity.shot_immune_seconds == 8.0 and _entity.shot_flinch_seconds == 0.25,
			"shot: 3 hits within 6 s stagger it for 5 s, then 8 s in which hits do not count")
	var others: int = 0
	for body: Node in _entity.find_children("*", "CollisionObject3D", true, false):
		if body != hit and ((body as CollisionObject3D).collision_layer & 0b1000) != 0:
			others += 1
	_say(others == 0 and hit.collision_mask == 0 and (_player.collision_mask & 0b1000) == 0,
			"shot: only its hunting body can be hit (%d other parts), and the player walks through that part as before" % others)
	# Each form, by the pistol's own bullet from across the great room.
	var player_at := Vector3(8, 0.05, 20)
	var entity_at := Vector3(8, 0, 27)
	for form_name: String in ["Crawler", "TallOne", "StillOne"]:
		_become(form_name)
		await _place_to_shoot(player_at, entity_at, Entity.State.WANDER)
		_entity._mover.stop()
		_entity.shot_starts_chase = false
		await _frames(3)
		_shots.clear()
		# The Tall One is as tall as it stands just now, which may be folded.
		var height: float = ((hit.get_node("Shape") as CollisionShape3D).shape as CylinderShape3D).height
		# Its feet are on the floor, a little under the path it walks.
		var base: Vector3 = hit.global_position
		_shoot_at(base + Vector3.UP * (height - 0.1))
		_shoot_at(base + Vector3.UP * 0.15)
		var on: int = _shots.size()
		_shoot_at(base + Vector3.UP * (height + 0.45))
		_shoot_at(base + Vector3.RIGHT * (_entity.form.hit_radius + 0.4) + Vector3.UP * 0.5)
		_say(on == 2 and _shots.size() == 2 and hit.is_on(), "shot: the %s can be hit from head to foot (%.1f m high), and a bullet past it misses" % [form_name, height])
		_entity.shot_starts_chase = true
	_become("Crawler")
	# A hit on one that has not found the player brings it.
	await _place_to_shoot(player_at, entity_at, Entity.State.WANDER)
	await _frames(3)
	_shoot_body()
	_say(_entity.state == Entity.State.CHASE and _log.has("chasing"), "shot: a hit on one that is wandering makes it come")
	# Fewer hits than it takes do not stop it.
	await _place_to_shoot(player_at, entity_at, Entity.State.CHASE)
	await _frames(3)
	_shots.clear()
	var before: Vector3 = _entity.global_position
	_shoot_body(2)
	await _frames(12)
	var flinch: float = _entity.global_position.distance_to(before)
	await _frames(12)
	var after: float = _entity.global_position.distance_to(before) - flinch
	var caught: float = await _wait_for("caught", 10.0)
	_say(_shots == [1, 2] and not _log.has("staggered") and flinch < after * 0.6 and caught >= 0.0,
			"shot: two hits only slow it for a moment (%.2f m in 0.2 s, then %.2f m), and it catches the player %.1f s later" % [flinch, after, caught])
	# Three stagger it. The player then stands right against it.
	await _place_to_shoot(player_at, entity_at, Entity.State.CHASE)
	await _frames(3)
	_shots.clear()
	_shoot_body(3)
	var stopped: bool = _log.has("staggered") and _entity.is_staggered()
	before = _entity.global_position
	_player.global_position = before + Vector3(0, 0.05, -0.6)
	var ticks: int = 0
	var moved: float = 0.0
	while not _log.has("recovered") and ticks < 600:
		_look_at(_entity.global_position + Vector3.UP * 0.5)
		if ticks == 60:
			_shoot_body(3)
		await get_tree().physics_frame
		ticks += 1
		moved = maxf(moved, _entity.global_position.distance_to(before))
	var safe: bool = not _log.has("caught") and not _log.has("about_to_lunge") and not _log.has("lunged")
	_say(stopped and _shots == [1, 2, 3, 0, 0, 0] and absf(ticks / 60.0 - 5.0) < 0.1 and moved < 0.05 and safe,
			"shot: three hits stagger it for %.2f s: it stays where it is (%.2f m), more hits change nothing, and a player against it is not caught" % [ticks / 60.0, moved])
	caught = await _wait_for("caught", 4.0)
	_say(caught >= 0.0 and _entity.state == Entity.State.CAUGHT, "shot: then it comes on and catches them (%.1f s)" % caught)
	await _frames(3)
	_say(not hit.is_on(), "shot: it cannot be hit once it has caught the player")
	# Staggered behind the player's back, it still knows where they went.
	await _place_to_shoot(player_at, entity_at, Entity.State.CHASE)
	await _frames(3)
	_shoot_body(3)
	_player.global_position = Vector3(12, 0.05, 22)
	caught = await _wait_for("caught", 12.0)
	_say(_log.has("recovered") and caught > 5.0, "shot: after it, the hunt goes on to where the player went (caught after %.1f s)" % caught)
	# Just up again, hits do not count for a while.
	_entity.shot_stagger_seconds = 1.0
	_entity.shot_immune_seconds = 2.0
	# Further off: at 3 m/s it would have the player before the two seconds are over.
	await _place_to_shoot(player_at, entity_at + Vector3(0, 0, 2.5), Entity.State.CHASE)
	await _frames(3)
	_shots.clear()
	_entity.stagger()
	await _wait_for("recovered", 2.0)
	_log.erase("staggered")
	_shoot_body(3)
	var ignored: bool = _shots == [0, 0, 0] and not _log.has("staggered")
	await _frames(125)
	_shoot_body(3)
	_say(ignored and _log.has("staggered") and _shots == [0, 0, 0, 1, 2, 3], "shot: for a while after it gets up hits do not count, then they do again %s" % str(_shots))
	_entity.shot_stagger_seconds = 5.0
	_entity.shot_immune_seconds = 8.0
	# Old hits are forgotten.
	_entity.shot_window_seconds = 1.0
	await _place_to_shoot(player_at, entity_at, Entity.State.CHASE)
	await _frames(3)
	_shots.clear()
	_shoot_body(2)
	await _frames(70)
	_shoot_body(2)
	var forgot: bool = not _log.has("staggered")
	_shoot_body()
	_say(forgot and _log.has("staggered") and _shots == [1, 2, 1, 2, 3], "shot: hits older than the window are forgotten %s" % str(_shots))
	_entity.shot_window_seconds = 6.0
	# A form can take more.
	_entity.form.hits_needed_times = 2.0
	await _place_to_shoot(player_at, entity_at, Entity.State.CHASE)
	await _frames(3)
	_shoot_body(5)
	var not_yet: bool = not _log.has("staggered")
	_shoot_body()
	_say(not_yet and _log.has("staggered"), "shot: a form with Hits Needed Times 2 takes six")
	_entity.form.hits_needed_times = 1.0
	# Blows from a weapon in the hand count for what that weapon says.
	await _place_to_shoot(player_at, entity_at, Entity.State.CHASE)
	await _frames(3)
	_shots.clear()
	for _blow: int in 5:
		hit.take_blow(_entity.global_position + Vector3.UP, 0.5)
	var five: bool = not _log.has("staggered")
	hit.take_blow(_entity.global_position + Vector3.UP, 0.5)
	var six: bool = _log.has("staggered") and _shots == [1, 1, 1, 2, 2, 3]
	await _place_to_shoot(player_at, entity_at, Entity.State.CHASE)
	await _frames(3)
	_shoot_body(2)
	hit.take_blow(_entity.global_position + Vector3.UP, 0.5)
	var mixed: bool = not _log.has("staggered")
	hit.take_blow(_entity.global_position + Vector3.UP, 0.5)
	_say(five and six and mixed and _log.has("staggered"), "shot: blows of half a bullet's worth count as such: six stagger it, or two bullets and two blows")
	# A wall and a closed door stop the bullet first.
	await _place(Vector3(12.4, 4.85, 6.5), Vector3(24, 4.8, 9), Entity.State.WANDER)
	_entity._mover.stop()
	await _frames(3)
	_shots.clear()
	var camera: Camera3D = _player.get_node("Head/Camera")
	var aim: Vector3 = _entity.global_position + Vector3.UP * 0.5
	var only_it := PhysicsRayQueryParameters3D.create(camera.global_position, aim + camera.global_position.direction_to(aim), 0b1000)
	var on_line: bool = not _entity.get_world_3d().direct_space_state.intersect_ray(only_it).is_empty()
	_shoot_at(aim)
	_say(on_line and _shots.is_empty(), "shot: a bullet does not reach it through a wall")
	# Without a body there is nothing to hit.
	await _place_to_shoot(player_at, entity_at, Entity.State.CHASE)
	await _frames(3)
	_entity.fade_away()
	await _frames(3)
	_shots.clear()
	_shoot_at(entity_at + Vector3.UP * 0.5)
	var gone: bool = _shots.is_empty() and not hit.is_on()
	_lamp.repair()
	_lamp.set_on(true)
	_entity._presence.hide_in(_lamp)
	await _frames(3)
	_shoot_at(_lamp.light.global_position)
	_entity.take_shot(_lamp.light.global_position)
	_say(gone and _shots.is_empty() and not hit.is_on() and _entity._presence.place == EntityPresence.Place.LAMP, "shot: without a body nothing is hit, in a lamp either")
	_entity._presence.leave()
	_lamp.set_on(false)
	# Can Be Shot off, and Can Hunt off.
	await _place_to_shoot(player_at, entity_at, Entity.State.CHASE)
	_entity.can_be_shot = false
	await _frames(3)
	_shots.clear()
	_shoot_body(3)
	var through: bool = _shots.is_empty() and not hit.is_on() and not _entity.is_staggered()
	_entity.can_be_shot = true
	await _frames(3)
	_shoot_body()
	var again: bool = _shots == [1]
	_entity.can_hunt = false
	await _frames(3)
	_shoot_at(entity_at + Vector3.UP * 0.5)
	_say(through and again and _shots == [1] and not hit.is_on() and not _entity.is_physical, "shot: Can Be Shot off lets bullets through, and with Can Hunt off there is no body to hit")
	_entity.can_hunt = true
	# A stagger ends with the hunt.
	await _place_to_shoot(player_at, entity_at, Entity.State.CHASE)
	await _frames(3)
	_shoot_body(3)
	_entity.fade_away()
	await _frames(40)
	_say(not _entity.is_staggered() and _entity._body.rotation.is_zero_approx() and not _log.has("recovered"), "shot: a hunt that ends while it is staggered leaves nothing behind")
	await _place(player_at, entity_at, Entity.State.GONE)
	_entity.fade_away()


const WELL_PLACE := Vector3(22.0, 0.0, -20.0)
var WELL_START := Vector3(22.0, 0.05, -18.1)
var _well_seen: Array[bool] = []
var _well_strengths: Array[float] = []
var _well_doors: Array[Door] = []


## The chase from the well to the house.
func _check_well() -> void:
	var well: EntityWellChase = _entity._well
	var navigation: EntityNavigation = _entity._navigation
	var waited: int = Time.get_ticks_msec()
	while not navigation.is_outdoors_ready and Time.get_ticks_msec() - waited < 30000:
		await get_tree().physics_frame
	for name: String in ["well_chase_started", "came_out_of_well"]:
		_entity.connect(name, func(_p: Vector3) -> void: _log.append(name))
	_entity.well_chase_over.connect(func() -> void: _log.append("well_chase_over"))
	_entity.well_chase_reached_door.connect(func(door: Door) -> void:
		_log.append("well_chase_reached_door")
		_well_doors.append(door)
		# What the player has before them as the door begins to shut.
		_well_seen.append(_entity._senses.is_clear_to_eyes(_entity.global_position + Vector3.UP * 0.4)))
	_entity.door_hit.connect(func(door: Door) -> void:
		_log.append("door_hit")
		_well_doors.append(door))
	_entity.door_banged.connect(func(_d: Door, strength: float) -> void:
		_log.append("door_banged")
		_well_strengths.append(strength))
	_say(_entity.well_chase_form == &"Crawler" and _entity.well_chase_climb_seconds == 2.5 and _entity.well_chase_gap_at_start == 7.0 and _entity.well_chase_gap_at_door == 5.0
			and _entity.well_chase_slowest == 2.7 and _entity.well_chase_fastest == 4.6 and _entity.well_chase_door_seconds == 2.2 and _entity.well_chase_bang_seconds == 8.0,
			"well: the Crawler climbs out in 2.5 s, keeps 7 m behind closing to 5 m, never slower than 2.7 m/s, and bangs for 8 s")
	var back: Door = _level.find_child("Door_Outside_to_BackHall", true, false) as Door
	var side: Door = _level.find_child("Door_Mudroom_to_Outside", true, false) as Door
	var front: Door = _level.find_child("Door_EntranceHall_to_Outside", true, false) as Door
	if OS.get_cmdline_user_args().has("--real-well"):
		var real: Node3D = _level.find_child("Well", true, false) as Node3D
		var toward: Vector3 = ((front.global_position - real.global_position) * Vector3(1, 0, 1)).normalized()
		WELL_START = real.global_position + toward * 1.9 + Vector3.UP * 0.05
		print("      the well as it stands in the game, at %s" % real.global_position)
	# How far it is from the well to each door, for someone who starts at the rim.
	await _place(WELL_START, Vector3(20, 0, 20), Entity.State.GONE)
	well._find_doors()
	var ways: PackedStringArray = []
	for door: Door in [back, side, front]:
		var points: PackedVector3Array = navigation.path(navigation.closest(WELL_START), navigation.closest(well._stand_point(door, true)))
		var metres: float = EntityNavigation.path_length(points)
		ways.append("%s %.0f m, %.1f s at a sprint, %.1f s at a walk" % [String(door.name).trim_prefix("Door_"), metres, metres / _player.sprint_speed, metres / _player.walk_speed])
	print("      from the well: " + "; ".join(ways))
	_say(well._doors.size() == 3 and well._doors.has(back) and well._doors.has(side) and well._doors.has(front) and well._inside_sign[back] == 1.0,
			"well: it knows the three doors that lead outside, and which side is indoors")
	# Someone who runs for the back door, gets in and shuts it. Everything else of it is on.
	_entity.uses_figure = true
	_entity.uses_follower = true
	_entity.uses_house = true
	_entity.uses_stalker = true
	_entity.well_chase_quiet_seconds = 3.0
	var run: Dictionary = await _well_run(back, _player.sprint_speed, "shut", 0.3)
	_entity.uses_figure = false
	_entity.uses_follower = false
	_entity.uses_house = false
	_entity.uses_stalker = false
	_say(run["began"] and run["came_out"] > 2.4 and run["came_out"] < 2.7 and run["head_start"] > 6.0, "well: it is out of the well %.2f s after the call, the player %.1f m ahead by then" % [run["came_out"], run["head_start"]])
	_say(not run["caught"] and run["nearest"] > 2.5 and run["at_crossing"] > 3.0 and run["at_crossing"] < 7.0, "well: a player who sprints makes it: never nearer than %.1f m, %.1f m behind as they step in" % [run["nearest"], run["at_crossing"]])
	_say(run["when_shut"] >= 2.0 and run["when_shut"] <= 4.0 and _well_seen == [true], "well: as the door begins to shut it is %.1f m from it, in plain view %s" % [run["when_shut"], _well_seen])
	_say(run["hit_after"] >= 0.0 and run["hit_after"] < 0.5 and _well_doors == [back, back], "well: it hits that door %.2f s after it has shut" % run["hit_after"])
	var falling: bool = _well_strengths.size() > 1 and _well_strengths[0] > 0.9 and _well_strengths[-1] < 0.55
	_say(_well_strengths.size() >= 6 and _well_strengths.size() <= 12 and falling and run["banged_for"] > 7.8 and run["banged_for"] < 8.3,
			"well: then %d bangs in %.1f s, from %.2f down to %.2f" % [_well_strengths.size(), run["banged_for"], _well_strengths[0] if not _well_strengths.is_empty() else -1.0, _well_strengths[-1] if not _well_strengths.is_empty() else -1.0])
	_say(run["never_opened"] and not _log.has("door_opened") and run["shook"] > 2.0, "well: it never opens the door, which gives %.1f degrees under the blow" % run["shook"])
	_say(run["alone"] and run["tricks_off"], "well: nothing else of it shows from the call until it has gone")
	_say(_log.has("well_chase_over") and _log.has("faded") and not _entity.is_physical and _entity.state == Entity.State.GONE and well.phase == EntityWellChase.Phase.QUIET,
			"well: it goes from behind the shut door")
	await _frames(200)
	_say(not well.is_on() and not _entity.is_other_trick_on(), "well: after the quiet time the entity is as it was")
	# Someone who walks.
	_entity.well_chase_bang_seconds = 1.5
	_entity.well_chase_quiet_seconds = 0.0
	run = await _well_run(back, _player.walk_speed, "shut", 0.3)
	_say(run["caught"] and run["caught_at"] > 3.0 and _entity.state == Entity.State.CAUGHT and not _log.has("well_chase_over"), "well: a player who walks is caught %.0f m short of the door, the usual way" % run["caught_at"])
	# Someone who gets in and leaves the door open, and someone who stops in the doorway.
	run = await _well_run(back, _player.sprint_speed, "open", 0.3)
	_say(run["caught"] and run["inside"] and not _log.has("door_hit"), "well: a player who leaves the door open is caught inside, %.1f s after stepping in" % run["caught_after_in"])
	run = await _well_run(back, _player.sprint_speed, "doorway", 0.3)
	_say(run["caught"] and not _log.has("door_hit"), "well: a player who stops in the doorway is caught")
	# Someone who opens the door again while it bangs.
	_entity.well_chase_bang_seconds = 8.0
	run = await _well_run(back, _player.sprint_speed, "reopen", 0.3)
	_say(run["caught"] and _log.has("door_hit") and _log.has("door_banged"), "well: a player who opens the door again while it bangs is caught")
	# The other way round the house, with Can Hunt and Can Haunt off as the story has them.
	_entity.well_chase_bang_seconds = 1.5
	_entity.can_haunt = false
	_entity.can_hunt = false
	run = await _well_run(side, _player.sprint_speed, "shut", 0.3)
	_say(run["began"] and not run["caught"] and _well_doors == [side, side] and run["when_shut"] >= 1.5 and run["when_shut"] <= 4.0 and _log.has("well_chase_over"),
			"well: it works the same at the mudroom door, %.0f m on, and with Can Hunt and Can Haunt off (%.1f m off as that door shuts)" % [run["way"], run["when_shut"]])
	_entity.can_hunt = true
	_entity.can_haunt = true
	# A player who is slow to start still makes it; one who waits for it does not.
	run = await _well_run(back, _player.sprint_speed, "shut", 1.5)
	var late: bool = not run["caught"]
	var late_gap: float = run["nearest"]
	run = await _well_run(back, _player.sprint_speed, "shut", 3.2)
	_say(late and run["caught"], "well: a player who starts 1.5 s late still makes it (%.1f m at the nearest); one who waits until it is out does not" % late_gap)
	# Someone who runs off into the woods instead: it has its patience, and then it has them.
	_entity.well_chase_longest_seconds = 5.0
	_entity.well_chase_longest_times = 0.0
	run = await _well_run(back, _player.sprint_speed, "away", 0.3)
	_say(run["caught"] and run["caught_time"] > 8.0 and run["caught_time"] < 22.0, "well: a player who sprints away from the house is caught too, here %.0f s after a patience of 5 s" % run["caught_time"])
	_entity.well_chase_longest_seconds = 45.0
	# Called off by the story.
	await _place(WELL_START, Vector3(20, 0, 20), Entity.State.GONE)
	_entity.chase_from_well()
	await _wait_for("came_out_of_well", 5.0)
	var again: bool = not _entity.chase_from_well()
	_entity.fade_away()
	await _frames(5)
	_say(again and _log.has("well_chase_over") and not well.is_on() and not _entity.is_physical and _entity.state == Entity.State.GONE, "well: it cannot be asked for twice at once, and Fade Away calls it off")
	_entity.well_chase_bang_seconds = 8.0
	_entity.well_chase_quiet_seconds = 60.0
	await _place(Vector3(8, 0.05, 20), Vector3(20, 0, 20), Entity.State.GONE)


## The player runs from the well to a door at this pace, starting `late` seconds after the
## call. `how`: shut (in and shut it), open (in, door left open), doorway (stops in it) or
## reopen (shuts it, and opens it again at the first bang).
func _well_run(door: Door, pace: float, how: String, late: float) -> Dictionary:
	var well: EntityWellChase = _entity._well
	var navigation: EntityNavigation = _entity._navigation
	await _place(WELL_START, Vector3(20, 0, 20), Entity.State.GONE)
	_well_seen.clear()
	_well_strengths.clear()
	_well_doors.clear()
	var inside: float = well._inside_sign.get(door, 1.0)
	var approach: Vector3 = door.to_global(Vector3(door.width * 0.5, 0.0, -inside * 1.1))
	var within: Vector3 = door.to_global(Vector3(door.width * 0.5, 0.0, inside * (0.0 if how == "doorway" else 1.7)))
	var points: PackedVector3Array = navigation.path(navigation.closest(WELL_START), navigation.closest(Vector3(22, 0, -110) if how == "away" else approach))
	var result: Dictionary = {"began": _entity.chase_from_well(), "caught": false, "came_out": -1.0, "head_start": 0.0, "nearest": INF, "at_crossing": -1.0,
			"when_shut": -1.0, "hit_after": -1.0, "banged_for": -1.0, "never_opened": true, "shook": 0.0, "alone": true, "tricks_off": true, "inside": false,
			"caught_at": 0.0, "caught_time": -1.0, "caught_after_in": -1.0, "way": EntityNavigation.path_length(points)}
	var next: int = 1
	var stage: int = 0
	var wait: float = 0.0
	var time: float = 0.0
	var shut_at: float = -1.0
	var hit_at: float = -1.0
	var in_at: float = -1.0
	var step: float = 1.0 / 60.0
	while time < 90.0:
		await get_tree().physics_frame
		time += step
		var here: Vector3 = _player.global_position
		if time >= late:
			match stage:
				0:
					var left: float = pace * step
					while left > 0.0 and next < points.size():
						# Along the ground: the way itself runs a little above it.
						var to := Vector3(points[next].x, here.y, points[next].z)
						var gap: float = here.distance_to(to)
						if gap > left:
							here = here.move_toward(to, left)
							break
						here = to
						left -= gap
						next += 1
					if next >= points.size() and how != "away":
						stage = 1
						if not door.is_open:
							door.interact(_player)
				1:
					if door.degrees_left() < 45.0:
						stage = 2
				2:
					here = here.move_toward(Vector3(within.x, here.y, within.z), pace * step)
					if Vector2(here.x - within.x, here.z - within.z).length() < 0.05:
						stage = 3
						wait = 0.4
						in_at = time
						result["inside"] = how != "doorway"
				3:
					wait -= step
					if wait <= 0.0:
						stage = 4
						if how == "shut" or how == "reopen":
							_look_at(door.to_global(Vector3(door.width * 0.5, 1.2, 0.0)))
							door.interact(_player)
				4:
					if how == "reopen" and _log.has("door_banged") and not door.is_open:
						door.interact(_player)
			_player.global_position = Vector3(here.x, here.y, here.z)
			_player.velocity = Vector3.ZERO
		var apart: float = _entity.global_position.distance_to(_player.global_position)
		if OS.has_environment("WELL_DEBUG") and int(time * 60.0) % 15 == 0:
			print("        %.2f s stage %d apart %.1f gap %.1f way %.1f pspeed %.1f phase %d at_door %s it %s pl %s" % [time, stage, apart, well.gap, well._door_way, well._player_speed, well.phase, _entity._mover.is_at_door, _entity.global_position, _player.global_position])
		if _log.has("came_out_of_well") and result["came_out"] < 0.0:
			result["came_out"] = time
			result["head_start"] = apart
		if result["came_out"] >= 0.0 and stage <= 2:
			result["nearest"] = minf(result["nearest"], apart)
		if well._through != null and result["at_crossing"] < 0.0:
			result["at_crossing"] = apart
		if well.gap_when_shut >= 0.0 and result["when_shut"] < 0.0:
			result["when_shut"] = well.gap_when_shut
		if stage == 4 and how == "shut" and door.is_open:
			result["never_opened"] = false
		if stage == 4 and not door.is_open and door.degrees_left() == 0.0 and shut_at < 0.0:
			shut_at = time
		if _log.has("door_hit") and hit_at < 0.0:
			hit_at = time
			result["hit_after"] = time - shut_at
		if hit_at >= 0.0:
			result["shook"] = maxf(result["shook"], absf(rad_to_deg((door.get_node("Hinge") as Node3D).rotation.y)))
		if well.is_chasing():
			if _entity._presence.place != EntityPresence.Place.NOWHERE or _entity._figure.is_standing() or _entity._follower.is_following() \
					or _entity._house.is_busy() or _entity._stalker.is_out() or _entity._tv.phase != EntityTv.Phase.OFF:
				result["alone"] = false
			if not _entity.is_other_trick_on():
				result["tricks_off"] = false
		if _log.has("caught"):
			result["caught"] = true
			result["caught_time"] = time
			result["caught_at"] = Vector2(_player.global_position.x - approach.x, _player.global_position.z - approach.z).length()
			result["caught_after_in"] = time - in_at if in_at >= 0.0 else -1.0
			break
		if _log.has("well_chase_over"):
			result["banged_for"] = time - hit_at
			break
	return result


const FALSE_SPOT := Vector3(8, 0.05, 21.5)
const FALSE_ROOMS: Array[Vector3] = [Vector3(12.4, 4.85, 6.5), Vector3(28.5, 0.05, 22.0), Vector3(47.0, 0.05, 9.0), Vector3(24.0, 4.85, 9.0)]


## Stands the player somewhere long enough for it to count as a place they have been.
func _been_at(point: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = point
	await _frames(50)


func _forget_catches() -> void:
	for key: StringName in [EntityFalseCatch.CATCHES_KEY, EntityFalseCatch.LAST_KEY]:
		Progress.remember_value(key, null)


## The catch that is not a death: the rules, and the whole of it with the entity's own
## black (no death scene on the player).
func _check_false_catch() -> void:
	var fake: EntityFalseCatch = _entity._false
	var navigation: EntityNavigation = _entity._navigation
	_entity.uses_false_catch = true
	_lamp.set_on(false)
	_say(is_equal_approx(_entity.false_catch_chance, 1.0 / 6.0) and _entity.false_catch_least_seconds == 3600.0 and _entity.false_catch_extra_seconds == 2.0
			and is_equal_approx(_entity.false_catch_sanity, 0.4) and _entity.false_catch_least_metres == 12.0 and _entity.false_catch_door_distance == 6.0
			and _entity.false_catch_quiet_seconds == 45.0,
			"false catch: 1 catch in 6, an hour apart, 2 s more black, sanity 40%, 12 m off, doors within 6 m, quiet for 45 s")
	# Nowhere they have been: a real catch, even when asked for.
	await _place(FALSE_SPOT, Vector3(40, 0, 9), Entity.State.GONE)
	_forget_catches()
	fake.forget()
	_entity.false_catch_next = true
	var nowhere: bool = not fake.decide()
	await _been_at(FALSE_SPOT)
	var too_near: bool = not fake.decide() and fake._visited.size() == 1
	_say(nowhere and too_near, "false catch: with nowhere to wake that they have been, or only the place itself, the catch is real")
	for room: Vector3 in FALSE_ROOMS:
		await _been_at(room)
	await _been_at(FALSE_SPOT)
	var been: int = fake._visited.size()
	var kept: bool = (Progress.value_of(EntityFalseCatch.VISITED_KEY) as PackedVector3Array).size() == been
	# Outside does not count.
	_entity._stalker.is_player_outdoors = true
	await _been_at(Vector3(28.5, 0.05, 40.0))
	var outside: int = fake._visited.size()
	_entity._stalker.is_player_outdoors = false
	await _been_at(FALSE_SPOT)
	_say(been == FALSE_ROOMS.size() + 1 and kept and outside == been, "false catch: it keeps the %d places the player has stood in, for the whole game, and none outside" % been)
	# The rules, asked many times without a catch.
	_entity.false_catch_next = false
	_entity.false_catch_chance = 1.0
	var first: bool = not fake.decide()
	Progress.remember_value(EntityFalseCatch.CATCHES_KEY, 1)
	var second: bool = fake.decide()
	_entity.uses_false_catch = false
	var off: bool = not fake.decide()
	_entity.uses_false_catch = true
	var marker := Node.new()
	marker.add_to_group(EntityFalseCatch.NO_GROUP)
	_level.add_child(marker)
	var told_no: bool = not fake.decide()
	marker.free()
	Progress.remember_value(EntityFalseCatch.LAST_KEY, fake._now() - 3500.0)
	var too_soon: bool = not fake.decide()
	_entity.false_catch_next = true
	var asked: bool = fake.decide()
	Progress.remember_value(EntityFalseCatch.LAST_KEY, fake._now() - 3700.0)
	var late_enough: bool = fake.decide()
	_say(first and second and off and told_no and too_soon and asked and late_enough,
			"false catch: never the first catch, not within the hour, not with Uses False Catch off or a no_false_catch_here node; False Catch Next overrides the chance and the wait %s" % [[first, second, off, told_no, too_soon, asked, late_enough]])
	_entity.false_catch_chance = 1.0 / 6.0
	Progress.remember_value(EntityFalseCatch.LAST_KEY, null)
	var falses: int = 0
	for _i: int in 600:
		if fake.decide():
			falses += 1
	_say(falses > 65 and falses < 140, "false catch: %d of 600 catches at 1 in 6" % falses)
	# Where they wake: far enough, somewhere they have been, room around, never past a locked door.
	_entity.false_catch_chance = 1.0
	var faults: PackedStringArray = []
	var floors: int = 0
	for _i: int in 40:
		if not fake.decide():
			faults.append("no place")
			continue
		var way: PackedVector3Array = navigation.path(navigation.closest(FALSE_SPOT), fake.place)
		var known: bool = false
		for point: Vector3 in fake._visited.values():
			known = known or point.distance_to(fake.place) < 0.1
		if not known or EntityNavigation.path_length(way) < 12.0 or navigation.is_on_outdoor_map(fake.place):
			faults.append("%s" % fake.place)
		if absf(fake.place.y - FALSE_SPOT.y) > 2.0:
			floors += 1
	_say(faults.is_empty() and floors > 20, "false catch: 40 places to wake, all known, indoors and 12 m of walking off, %d on another floor %s" % [floors, faults.slice(0, 4)])
	# Only the bedroom upstairs is known, and its door is locked.
	fake.forget()
	await _been_at(FALSE_ROOMS[0])
	await _been_at(FALSE_SPOT)
	_close_doors()
	var to_room: PackedVector3Array = navigation.path(navigation.closest(FALSE_SPOT), navigation.closest(FALSE_ROOMS[0]))
	var room_door: Door = null
	for door: Door in navigation.doors:
		for i: int in to_room.size() - 1:
			if EntityMover._crosses(door, to_room[i], to_room[i + 1]):
				room_door = door
	var open_way: bool = fake.decide()
	if room_door != null:
		room_door.locked = true
	var locked_way: bool = not fake.decide()
	if room_door != null:
		room_door.locked = false
	_say(room_door != null and open_way and locked_way, "false catch: never past a locked door (%s)" % (room_door.name if room_door != null else &"no door"))
	# Not inside a wardrobe or against a wall.
	var inside: bool = is_nan(fake._room_at((_level.get_node("Wardrobe") as Node3D).global_position + Vector3(0, 0.05, 0.2)))
	var in_room: bool = not is_nan(fake._room_at(navigation.closest(FALSE_ROOMS[1])))
	_say(inside and in_room, "false catch: never inside a wardrobe, and with room around")
	# The whole of it, with the entity's own black: no death scene listens.
	for room: Vector3 in FALSE_ROOMS:
		await _been_at(room)
	var death: Node = _player.get_node_or_null("Death")
	for link: Dictionary in _entity.caught.get_connections():
		if death != null and (link["callable"] as Callable).get_object() == death:
			_entity.caught.disconnect(link["callable"])
	_entity.false_catch_began.connect(func(_p: Vector3) -> void: _log.append("false_catch_began"))
	_entity.woke_elsewhere.connect(func(_p: Vector3) -> void: _log.append("woke_elsewhere"))
	_forget_catches()
	Progress.remember_value(EntityFalseCatch.CATCHES_KEY, 1)
	_entity.false_catch_chance = 1.0 / 6.0
	await _place(FALSE_SPOT, Vector3(8, 0, 27.0), Entity.State.CHASE)
	_player.flashlight._set_on(true)
	_entity._mind.sanity = 0.9
	_entity.false_catch_next = true
	_entity.restart_when_caught = true
	var took: float = await _wait_for("caught", 12.0)
	var caught_at: Vector3 = _player.global_position
	var is_false: bool = _entity.is_catch_false() and _log.has("false_catch_began")
	var place: Vector3 = fake.place
	# A locked door near where they will wake, and the others shut.
	_close_doors()
	var locked_door: Door = null
	for door: Door in _entity._house._free_doors():
		var gap: Vector3 = door.global_position - place
		if absf(gap.y) < 2.0 and (gap * Vector3(1, 0, 1)).length() <= 6.0 and locked_door == null:
			locked_door = door
	if locked_door != null:
		locked_door.locked = true
	await _frames(60)
	var dark: bool = is_equal_approx(_entity._black.color.a, 1.0) and not _player.is_physics_processing() and _entity.state == Entity.State.CAUGHT and _entity.is_catch_false()
	var woke_after: float = 1.0 + await _wait_for("woke_elsewhere", 6.0)
	_say(took >= 0.0 and is_false and dark and absf(woke_after - 4.0) < 0.15, "false catch: caught as ever, black, and they wake %.2f s later: 2 s longer than the 2 s of a death" % woke_after)
	var way_back: PackedVector3Array = navigation.path(navigation.closest(caught_at), navigation.closest(_player.global_position))
	_say(get_tree().current_scene == _level and is_instance_valid(_entity) and _player.global_position.distance_to(place) < 0.3
			and EntityNavigation.path_length(way_back) >= 12.0, "false catch: the level is not started again, and the player stands %.0f m of walking from where they were caught" % EntityNavigation.path_length(way_back))
	_say(_entity.state == Entity.State.GONE and not _entity.is_physical and not _entity.is_catch_false() and fake.is_quiet() and not _player.flashlight.is_on
			and is_equal_approx(_entity.get_sanity(), 0.4) and not _player.is_held() and _player.is_physics_processing() and _player.is_processing_unhandled_input() and _entity.visible,
			"false catch: the hunt is over, the flashlight is off, sanity is %d%%, and the player can move" % roundi(_entity.get_sanity() * 100.0))
	var shut: PackedStringArray = []
	var opened: int = 0
	for door: Door in _entity._house._free_doors():
		var gap: Vector3 = door.global_position - place
		if absf(gap.y) < 2.0 and (gap * Vector3(1, 0, 1)).length() <= 6.0:
			opened += 1
			if not door.is_open:
				shut.append(String(door.name))
	_say(shut.is_empty() and (locked_door == null or (locked_door.locked and not locked_door.is_open)), "false catch: the %d doors within 6 m stand open, and the locked one (%s) is left %s" % [opened, locked_door.name if locked_door != null else &"none there", shut])
	if locked_door != null:
		locked_door.locked = false
	await _frames(70)
	_say(is_zero_approx(_entity._black.color.a), "false catch: the black has lifted a second later")
	# Nothing of it for the quiet time, though the mind is low enough for a hunt.
	_entity._state_time = 100000.0
	_entity.first_form_seconds = 0.0
	_log.clear()
	_entity.uses_house = true
	_entity.uses_figure = true
	await _frames(60 * 20)
	var quiet: bool = _entity.state == Entity.State.GONE and not _entity.is_physical and not _entity.is_other_trick_on() and _entity._presence.place == EntityPresence.Place.NOWHERE and not _log.has("took_form")
	fake._quiet_left = 0.0
	_entity._must_form = true
	var back: bool = await _wait_for("took_form", 20.0) >= 0.0
	_entity.uses_house = false
	_entity.uses_figure = false
	_entity.first_form_seconds = 100000.0
	_say(quiet and back, "false catch: nothing of the entity for the quiet time, then it is as it was")
	# Only a hunt's catch can be false: the others are real though one is asked for.
	var real: PackedStringArray = []
	_entity.restart_when_caught = false
	for how: String in ["kill_player", "well", "plain"]:
		await _place(FALSE_SPOT, Vector3(40, 0, 9), Entity.State.GONE)
		_entity.false_catch_next = true
		match how:
			"kill_player":
				_entity.kill_player()
			"well":
				_entity._catch()
			"plain":
				_entity._catch(true)
		if _entity.is_catch_false() or _log.has("false_catch_began") or not _log.has("caught"):
			real.append(how)
		await _entity.wake_elsewhere()
		if _entity.state != Entity.State.CAUGHT:
			real.append(how + " woke")
	_say(real.is_empty() and _entity.false_catch_next, "false catch: a kill by the follower or the watcher outside, and a catch at the end of the well chase, are always real %s" % real)
	_entity.false_catch_next = false
	_entity.uses_false_catch = false
	_entity.false_catch_chance = 1.0 / 6.0
	_forget_catches()
	await _place(FALSE_SPOT, Vector3(40, 0, 9), Entity.State.GONE)
	_lamp.set_on(true)


## The same with the death scene that is on the player in the game, in a level started
## the way the game starts it; then a real catch, which starts the level again.
func _check_false_catch_with_death() -> void:
	get_tree().change_scene_to_file(_scene)
	await _frames(10)
	var level: Node = get_tree().current_scene
	var entity: Entity = level.get_node("Entity")
	await entity.get_node("Navigation").ready_to_walk
	await _frames(5)
	var player: PlayerController = entity._player
	var death: Node = player.get_node_or_null("Death")
	if death == null:
		print("      false catch: no death scene on the player in this level, so that part is left out")
		return
	var marks: Dictionary[String, int] = {}
	var note: Callable = func(what: String) -> void: marks[what] = Engine.get_physics_frames()
	entity.caught.connect(note.bind("caught"))
	entity.false_catch_began.connect(func(_p: Vector3) -> void: note.call("false_catch_began"))
	entity.woke_elsewhere.connect(func(_p: Vector3) -> void: note.call("woke_elsewhere"))
	death.connect(&"started", note.bind("started"))
	death.connect(&"finished", note.bind("finished"))
	death.connect(&"woke", note.bind("woke"))
	# What it knows from before the level started again.
	var known: int = entity._false._visited.size()
	# In the hall: the great room is full of furniture in the game.
	player.global_position = FALSE_ROOMS[1]
	await _frames(40)
	Progress.remember_value(EntityFalseCatch.CATCHES_KEY, 1)
	Progress.remember_value(EntityFalseCatch.LAST_KEY, null)
	entity.uses_stalker = false
	entity.uses_house = false
	entity.uses_figure = false
	entity.uses_follower = false
	entity.only_form = &"Crawler"
	entity.false_catch_next = true
	player.flashlight._set_on(true)
	entity.take_form(&"Crawler")
	for _i: int in 900:
		if entity.is_physical:
			break
		await get_tree().physics_frame
	entity.global_position = entity._navigation.closest(FALSE_ROOMS[1] + Vector3(0, 0, 1.2))
	entity._start_chase()
	entity._catch(false, true)
	var place: Vector3 = entity._false.place
	await _frames(30)
	var as_death: bool = marks.has("caught") and marks.has("started") and marks.has("false_catch_began") and death.get(&"is_dying") == true \
			and not player.is_physics_processing() and not entity.restart_when_caught and entity.is_catch_false()
	for _i: int in 60 * 40:
		if marks.has("woke"):
			break
		await get_tree().physics_frame
	var black: CanvasItem = death.get_node("Screen/Black") as CanvasItem
	var extra: float = (marks.get("woke_elsewhere", 0) - marks.get("finished", 0)) / 60.0
	var kill: float = (marks.get("finished", 0) - marks.get("caught", 0)) / 60.0
	_say(as_death and marks.has("finished") and marks.has("woke") and absf(extra - 2.0) < 0.15 and kill > 1.3,
			"false catch with the death scene: the kill and the dark as for a death (%.1f s), then %.2f s more of black, then the player is given back" % [kill, extra])
	_say(get_tree().current_scene == level and is_instance_valid(entity) and player.global_position.distance_to(place) < 0.3 and not black.visible and death.get(&"is_dying") == false
			and player.is_physics_processing() and player.is_processing_unhandled_input() and entity.restart_when_caught and entity.visible
			and entity.state == Entity.State.GONE and not entity.is_physical and not player.flashlight.is_on and is_equal_approx(entity.get_sanity(), 0.4)
			and level.find_children("*", "DeathScene", true, false).is_empty(),
			"false catch with the death scene: same level, the player where they wake, nothing black, the entity gone, and a catch restarts again")
	_say(known >= FALSE_ROOMS.size() and entity._false.catches() == 2, "false catch: the %d places the player has been are still known after the level started again, and the catches are counted" % known)
	# And now a real one: the level starts again as ever.
	entity._false._quiet_left = 0.0
	entity.take_form(&"Crawler")
	for _i: int in 900:
		if entity.is_physical:
			break
		await get_tree().physics_frame
	entity._start_chase()
	entity._catch(false, true)
	var real: bool = not entity.is_catch_false()
	for _i: int in 60 * 40:
		if not is_instance_valid(level) or get_tree().current_scene != level:
			break
		await get_tree().physics_frame
	await _frames(30)
	var again: Entity = get_tree().current_scene.get_node_or_null("Entity") if get_tree().current_scene != null else null
	if again != null and not again._navigation.is_ready:
		await again._navigation.ready_to_walk
		await _frames(2)
	_say(real and again != null and again != entity and again.state == Entity.State.GONE and again._player.is_physics_processing() and not again.is_catch_false()
			and again._false._visited.size() >= known,
			"false catch: the next catch, a real one, starts the level again, clean, and the places are still known")
	_forget_catches()


const ATTIC_PLAYER := Vector3(48.0, 8.62, 16.0)
const ATTIC_HALL := Vector3(40.0, 4.8, 11.9)


## Waits for the map to take the attic in or out; that happens in the background, in real time.
func _wait_for_attic(known: bool) -> bool:
	var navigation: EntityNavigation = _entity._navigation
	for _i: int in 3000:
		if navigation.is_attic_known == known and navigation._mesh_with_attic != null:
			return true
		OS.delay_msec(2)
		await get_tree().physics_frame
	return false


func _set_hatch(hatch: AtticHatch, open: bool) -> void:
	if hatch.is_moving:
		await _frames(int((hatch.swing_seconds + hatch.ladder_seconds) * 60.0) + 20)
	if open:
		hatch.open()
	else:
		hatch.close()
	await _frames(int((hatch.swing_seconds + hatch.ladder_seconds) * 60.0) + 20)
	Progress._done.erase(hatch.open_id)


## A hunt from the hall to a player in the attic. Returns what happened, for the line.
func _hunt_into_attic(form_name: String, hatch: AtticHatch, shut: bool) -> Dictionary:
	_become(form_name)
	_entity.only_form = StringName(form_name)
	await _set_hatch(hatch, not shut)
	await _place(ATTIC_PLAYER, ATTIC_HALL, Entity.State.GONE)
	# Back to the hall, so the Still One is not looked at.
	_look_at(ATTIC_PLAYER + Vector3(-5, 1.6, 4))
	var known: bool = await _wait_for_attic(true)
	_entity._start_chase()
	var result: Dictionary = {"known": known, "held": 0.0, "air": 0, "highest": 0.0, "seconds": -1.0, "lowest_room": 99.0, "pulled": false}
	var events: Array[String] = []
	var note: Callable = func(_hatch: AtticHatch) -> void: events.append("reached")
	_entity.hatch_reached.connect(note)
	var navigation: EntityNavigation = _entity._navigation
	for i: int in 60 * 60:
		if _log.has("caught"):
			result["seconds"] = i / 60.0
			break
		if _entity._mover.hatch_ahead != null:
			result["held"] += 1.0 / 60.0
		if hatch.is_open and navigation.hatch_at(_entity.global_position) != null and not _entity._mover.is_at_door:
			# On the ladder there is always something under it.
			var under: Dictionary = _entity._senses.first_hit(_entity.global_position + Vector3.UP * 0.6, _entity.global_position + Vector3.DOWN * 1.2, [])
			if under.is_empty():
				result["air"] += 1
		result["highest"] = maxf(result["highest"], _entity.global_position.y)
		if _entity._body is EntityTallBody and navigation.is_up(_entity.global_position):
			result["lowest_room"] = minf(result["lowest_room"], (_entity._body as EntityTallBody).room_above)
		await get_tree().physics_frame
	result["pulled"] = events.has("reached") and hatch.is_open
	_entity.hatch_reached.disconnect(note)
	return result


func _check_attic() -> void:
	var navigation: EntityNavigation = _entity._navigation
	var hatch: AtticHatch = _level.find_child("AtticHatch", true, false) as AtticHatch
	if hatch == null or navigation.hatches.is_empty():
		_say(false, "attic: this level has a hatch for it")
		return
	for _i: int in 3000:
		if navigation._mesh_with_attic != null:
			break
		OS.delay_msec(2)
		await get_tree().physics_frame
	_say(navigation._has_attic and navigation.attic_bake_seconds < 4.0, "attic: worked out in the background %.2f s after the house (which took %.2f s)" % [navigation.attic_bake_seconds, navigation.bake_seconds])
	await _set_hatch(hatch, false)
	await _place(Vector3(20, 4.85, 11.9), Vector3(30, 4.8, 11.9), Entity.State.GONE)
	await _wait_for_attic(false)
	var up: Vector3 = Vector3(ATTIC_PLAYER.x, 8.6, ATTIC_PLAYER.z)
	var way: PackedVector3Array = navigation.path(navigation.closest(ATTIC_HALL), up)
	_say(not navigation.is_attic_known and navigation.closest(up).y < 6.0 and way[way.size() - 1].distance_to(up) > 1.0,
			"attic: with the hatch shut and nobody up there it knows neither ladder nor attic (%s)" % navigation.closest(up))
	var randoms_up: int = 0
	for _i: int in 300:
		if navigation.is_up(navigation.random_point()):
			randoms_up += 1
	_say(randoms_up == 0, "attic: and never picks a place up there to go to (%d of 300)" % randoms_up)
	# The hatch comes down: now it does.
	await _set_hatch(hatch, true)
	_say(await _wait_for_attic(true), "attic: the hatch is down and it knows the way up (the map took %.0f ms)" % navigation.attic_swap_msec)
	way = navigation.path(navigation.closest(Vector3(28.5, 0, 22)), navigation.closest(up))
	_say(way[way.size() - 1].distance_to(up) < 0.6, "attic: can walk from the entrance hall into the attic (%.0f m)" % EntityNavigation.path_length(way))
	var roof: Vector3 = navigation.closest(Vector3(30, 14.0, 4.0))
	var on_roof: int = 0
	randoms_up = 0
	for _i: int in 600:
		var spot: Vector3 = navigation.random_point()
		if navigation.is_up(spot):
			randoms_up += 1
			if _entity._senses.first_hit(spot + Vector3.UP * 0.3, spot + Vector3.UP * 40.0, []).is_empty():
				on_roof += 1
	_say(roof.y < 9.0 and on_roof == 0 and randoms_up > 0, "attic: the outside of the roof is no place to walk (%d of %d places up there are on it, nearest to the ridge %s)" % [on_roof, randoms_up, roof])
	for form_name: String in ["Crawler", "TallOne", "StillOne"]:
		var open: Dictionary = await _hunt_into_attic(form_name, hatch, false)
		_say(open["seconds"] >= 0.0 and open["highest"] > 8.4 and open["air"] <= 3 and open["held"] == 0.0,
				"attic: the %s follows the player up the ladder and catches them in the attic (%.1f s, %d steps with nothing under it)" % [form_name, open["seconds"], open["air"]])
		if form_name == "TallOne":
			_say(open["lowest_room"] < 3.3 and open["lowest_room"] > 0.9, "attic: the Tall One bends in the hole and under the roof (least room over it %.2f m)" % open["lowest_room"])
		var shut: Dictionary = await _hunt_into_attic(form_name, hatch, true)
		var holds: float = (_entity.get_node("Forms/" + form_name) as EntityForm).door_seconds
		_say(shut["known"] and shut["pulled"] and shut["seconds"] >= 0.0 and shut["held"] > holds + 1.5 and shut["held"] < holds + 2.6 and shut["air"] <= 3,
				"attic: a shut hatch holds the %s as long as a door (%.1f s with the ladder coming down), then it is up and catches them (%.1f s)" % [form_name, shut["held"], shut["seconds"]])
	_become("Crawler")
	_entity.only_form = &"Crawler"
	# Down again: it hears something in the hall below.
	await _set_hatch(hatch, true)
	await _wait_for_attic(true)
	await _place(Vector3(8, 0.05, 20), ATTIC_PLAYER, Entity.State.WANDER)
	_entity._mover.stop()
	var started_up: bool = navigation.is_in_attic(_entity.global_position)
	_entity._last_seen = navigation.closest(Vector3(30, 4.8, 11.9))
	_entity._change_state(Entity.State.INVESTIGATE)
	var ticks: int = 0
	while ticks < 60 * 40 and _entity.state == Entity.State.INVESTIGATE:
		await get_tree().physics_frame
		ticks += 1
	_say(started_up and _entity.global_position.distance_to(Vector3(30, 4.8, 11.9)) < 1.5, "attic: it comes down the ladder again to look at something below (%.1f s, began up there %s, ends at %s)" % [ticks / 60.0, started_up, _entity.global_position])
	# Losing the player up there ends the hunt like anywhere.
	await _place(Vector3(8, 0.05, 20), ATTIC_PLAYER + Vector3(-6, 0, 0), Entity.State.GONE)
	_entity._last_seen = navigation.closest(ATTIC_PLAYER)
	_entity._was_chasing = true
	_entity._change_state(Entity.State.INVESTIGATE)
	var gone: float = await _wait_for("lost", 60.0)
	_say(gone >= 0.0 and not _log.has("caught"), "attic: a player who gets away from the attic is searched for and lost (%.1f s) %s" % [gone, _log])
	# The rest of it.
	await _place(ATTIC_PLAYER, Vector3(8, 0, 20), Entity.State.GONE)
	await _frames(30)
	await _wait_for_attic(true)
	_say(not _entity._stalker._is_open_sky(_entity._senses.player_eyes()), "attic: under the roof counts as indoors")
	var noted: bool = false
	_entity._false._note()
	for place: Vector3 in _entity._false._visited.values():
		if navigation.is_in_attic(place):
			noted = true
	_say(noted, "attic: a player who has been up there may wake there after a false catch (on the floor %s, %s)" % [_player.is_on_floor(), _player.global_position])
	_entity._false._visited.clear()
	Progress.remember_value(EntityFalseCatch.VISITED_KEY, PackedVector3Array())
	await _check_locked_hatch(hatch)
	await _check_attic_shortcut(hatch)
	# A level without a hatch: nothing of this, and nothing wrong.
	await _set_hatch(hatch, false)
	await _place(Vector3(20, 4.85, 11.9), Vector3(30, 4.8, 11.9), Entity.State.GONE)
	await _wait_for_attic(false)
	var kept: Array[AtticHatch] = navigation.hatches.duplicate()
	navigation.hatches.clear()
	navigation.rebuild()
	for _i: int in 3000:
		if not navigation._baking:
			break
		OS.delay_msec(2)
		await get_tree().physics_frame
	for _i: int in 200:
		OS.delay_msec(2)
		await get_tree().physics_frame
	_say(not navigation._has_attic and not navigation.is_attic_known and navigation._mesh_with_attic == null and navigation.closest(up).y < 6.0,
			"attic: in a level without a hatch there is no attic for it")
	await _place(Vector3(20, 4.85, 11.9), Vector3(30, 4.8, 11.9), Entity.State.CHASE)
	_say(await _wait_for("caught", 20.0) >= 0.0, "attic: and it hunts as ever")
	navigation.hatches = kept
	navigation.rebuild()
	for _i: int in 3000:
		if not navigation._baking and navigation._mesh_with_attic != null:
			break
		OS.delay_msec(2)
		await get_tree().physics_frame
	await _place(Vector3(20, 0.05, 28), Vector3(36, 0, 6), Entity.State.GONE)


## The hatch as the story's gate: locked, it is only ever pulled down for a player who is
## already above it.
func _check_locked_hatch(hatch: AtticHatch) -> void:
	var navigation: EntityNavigation = _entity._navigation
	var key_before: StringName = hatch.key_id
	var under: Vector3 = Vector3(hatch.global_position.x, 4.85, hatch.global_position.z + 1.0)
	_become("Crawler")
	_entity.only_form = &"Crawler"
	# On its way up when the hatch is shut and locked in front of it, the player below.
	hatch.key_id = &""
	await _set_hatch(hatch, true)
	await _wait_for_attic(true)
	await _place(Vector3(8, 0.05, 20), ATTIC_HALL, Entity.State.WANDER)
	_entity._mover.stop()
	_entity._last_seen = navigation.closest(Vector3(ATTIC_PLAYER.x, 8.6, ATTIC_PLAYER.z))
	_entity._change_state(Entity.State.INVESTIGATE)
	await _frames(30)
	var had_way_up: bool = _entity._mover._path.size() > 1 and navigation.is_up(_entity._mover._path[_entity._mover._path.size() - 1])
	hatch.key_id = &"entity_check_no_such_key"
	hatch.close()
	var opened: bool = false
	var reached: Array[bool] = [false]
	var note: Callable = func(_hatch: AtticHatch) -> void: reached[0] = true
	_entity.hatch_reached.connect(note)
	for _i: int in 60 * 25:
		await get_tree().physics_frame
		if hatch.is_open and not hatch.is_moving:
			opened = true
	_entity.hatch_reached.disconnect(note)
	_say(had_way_up and hatch.is_locked() and not opened and not hatch.is_open and not navigation.is_up(_entity.global_position),
			"attic: a locked hatch shut in its way is never pulled down while the player is below (25 s, it came to the hatch %s, it is at %s)" % [reached[0], _entity.global_position])
	# The player right under it, even a little off the floor: the attic stays unknown, and a
	# hunt and its search never go up or open it.
	await _place(under, ATTIC_HALL, Entity.State.GONE)
	await _wait_for_attic(false)
	var known: bool = false
	for i: int in 60 * 3:
		_player.global_position = under + Vector3.UP * (0.6 if i % 40 < 20 else 0.0)
		_player.velocity = Vector3.ZERO
		await get_tree().physics_frame
		known = known or navigation.is_attic_known
	_player.global_position = Vector3(8, 0.05, 20)
	_entity.global_position = navigation.closest(under)
	_entity._last_seen = navigation.closest(under)
	_entity._was_chasing = true
	_entity._change_state(Entity.State.INVESTIGATE)
	opened = false
	var went_up: bool = false
	for _i: int in 60 * 30:
		await get_tree().physics_frame
		opened = opened or hatch.is_open or hatch.is_moving
		went_up = went_up or navigation.is_up(_entity.global_position)
		known = known or navigation.is_attic_known
	_say(not known and not opened and not went_up,
			"attic: under a shut, locked hatch the player does not make it know the attic, and a search there never opens it (known %s, opened %s, went up %s)" % [known, opened, went_up])
	# And asked outright: a way that leads up the ladder, the hatch shut and locked, nobody above.
	_entity._change_state(Entity.State.GONE)
	_entity._mover.stop()
	var mover: EntityMover = _entity._mover
	var on_ladder: Vector3 = Vector3.INF
	for step: int in 30:
		var probe: Vector3 = hatch.global_position + Vector3(0.0, -3.4 + step * 0.1, 0.0) + hatch.global_basis.z * (2.4 - step * 0.08)
		if navigation.hatch_at(probe) == hatch:
			on_ladder = probe
			break
	_entity.global_position = on_ladder + hatch.global_basis.z * 0.4 - Vector3.UP * 0.1
	var waited: bool = false
	opened = false
	for _i: int in 60 * 12:
		mover._path = PackedVector3Array([_entity.global_position, _entity.global_position.lerp(on_ladder, 0.5), on_ladder])
		mover._next = 1
		waited = mover._wait_at_hatch(1.0 / 60.0) or waited
		opened = opened or hatch.is_open or hatch.is_moving
	mover.stop()
	_say(on_ladder != Vector3.INF and waited and not opened,
			"attic: even with a way up the ladder in hand it stands at a locked hatch and never pulls it (found the ladder %s, stood there %s, opened %s)" % [on_ladder != Vector3.INF, waited, opened])
	# A player who is above it (the story let them up) is followed as before.
	var above: Dictionary = await _hunt_into_attic("Crawler", hatch, true)
	_say(above["pulled"] and above["seconds"] >= 0.0 and hatch.is_locked(),
			"attic: with the player above it, it pulls a locked hatch down and comes as before (%.1f s)" % above["seconds"])
	hatch.key_id = key_before
	await _set_hatch(hatch, true)
	await _wait_for_attic(true)


## Waits for the walkable area to be worked out again, attic and all. Returns the seconds
## it took and the longest frame in that time, in milliseconds.
func _wait_for_rebuild() -> Array[float]:
	var navigation: EntityNavigation = _entity._navigation
	var began: int = Time.get_ticks_usec()
	var worst: float = 0.0
	var done: Array[bool] = [false]
	var note: Callable = func() -> void: done[0] = true
	navigation.rebuilt.connect(note)
	for _i: int in 6000:
		var frame_began: int = Time.get_ticks_usec()
		await get_tree().physics_frame
		worst = maxf(worst, (Time.get_ticks_usec() - frame_began) / 1000.0)
		if done[0]:
			break
		OS.delay_msec(1)
	navigation.rebuilt.disconnect(note)
	return [(Time.get_ticks_usec() - began) / 1000000.0 if done[0] else -1.0, worst]


func _put_blocker_back(blocker: OneSideMovable, home: Vector3) -> void:
	blocker.is_moved = false
	blocker.position = home
	blocker.collision_layer = 3
	Progress._done.erase(blocker.id)


## The maze's shortcut: once the player has pulled its blocker aside, the entity's way goes
## through the gap, and a hunt that is on while that happens goes on.
func _check_attic_shortcut(hatch: AtticHatch) -> void:
	var blocker: OneSideMovable = _level.find_child("Blocker", true, false) as OneSideMovable
	var key: Node3D = _level.find_child("KeyPlace", true, false) as Node3D
	if blocker == null or key == null or not blocker.opens_a_way:
		print("ok    attic: no maze with a shortcut in this level, so nothing to try there")
		return
	var navigation: EntityNavigation = _entity._navigation
	var home: Vector3 = blocker.position
	var was_open: bool = blocker.is_moved
	_put_blocker_back(blocker, home)
	await _set_hatch(hatch, true)
	# Beside the key, on the blocker's front.
	var by_key: Vector3 = blocker.global_position + blocker.global_basis.z * 1.3
	by_key.y = ATTIC_PLAYER.y
	await _place(by_key, ATTIC_HALL, Entity.State.GONE)
	_look_at(by_key + Vector3(0, 1.6, 5))
	await _wait_for_attic(true)
	if was_open:
		navigation.rebuild()
		await _wait_for_rebuild()
	var target: Vector3 = navigation.closest(by_key)
	var long_way: PackedVector3Array = navigation.path(navigation.closest(ATTIC_HALL), target)
	var long: float = EntityNavigation.path_length(long_way)
	_say(target.distance_to(by_key) < 0.6 and long_way[long_way.size() - 1].distance_to(target) < 0.6 and long > 60.0,
			"attic: with the maze's blocker in place its way to the key is the long one (%.0f m)" % long)
	# A hunt is on when the player pulls it aside.
	_become("Crawler")
	_entity.only_form = &"Crawler"
	_entity._start_chase()
	await _frames(5 * 60)
	var before: Vector3 = _entity.global_position
	var left_before: float = EntityNavigation.path_length(navigation.path(before, target))
	blocker.interact(_player)
	_say(blocker.is_moved, "attic: the player pulls the blocker aside from the key's side")
	var jump: float = 0.0
	var still: float = 0.0
	var longest_still: float = 0.0
	var pathless: float = 0.0
	var longest_pathless: float = 0.0
	var off: float = 0.0
	var off_at: Vector3 = Vector3.ZERO
	var off_frames: int = 0
	var rebuilt: Array[bool] = [false]
	var note: Callable = func() -> void: rebuilt[0] = true
	navigation.rebuilt.connect(note)
	var began: int = Time.get_ticks_usec()
	var rebuild_seconds: float = -1.0
	var worst: float = 0.0
	var caught_after: float = -1.0
	var last: Vector3 = _entity.global_position
	for i: int in 60 * 60:
		var frame_began: int = Time.get_ticks_usec()
		await get_tree().physics_frame
		if not rebuilt[0]:
			worst = maxf(worst, (Time.get_ticks_usec() - frame_began) / 1000.0)
			OS.delay_msec(1)
		elif rebuild_seconds < 0.0:
			rebuild_seconds = (Time.get_ticks_usec() - began) / 1000000.0
		if _log.has("caught"):
			caught_after = i / 60.0
			break
		var step: float = _entity.global_position.distance_to(last)
		jump = maxf(jump, step)
		still = still + 1.0 / 60.0 if step < 0.001 and not _entity._mover.is_at_door else 0.0
		longest_still = maxf(longest_still, still)
		pathless = pathless + 1.0 / 60.0 if _entity._mover._path.size() < 2 else 0.0
		longest_pathless = maxf(longest_pathless, pathless)
		var gap: float = navigation.closest(_entity.global_position).distance_to(_entity.global_position)
		if gap > 0.6:
			off_frames += 1
		if gap > off:
			off = gap
			off_at = _entity.global_position
		last = _entity.global_position
	navigation.rebuilt.disconnect(note)
	_say(rebuild_seconds >= 0.0, "attic: %.1f s after the pull its map is worked out again, attic and all (longest frame meanwhile %.0f ms)" % [rebuild_seconds, worst])
	_say(caught_after >= 0.0 and jump < 0.3 and longest_still < 1.0 and longest_pathless < 0.5 and off < 0.6,
			"attic: the hunt that was on goes on through it: no jump (most %.2f m in a step), no stop (%.2f s), never without a way for long (%.2f s), never off its map (%.2f m at most, at %s, %d frames), and it catches them (%.1f s after the pull, with %.0f m left the long way)" % [jump, longest_still, longest_pathless, off, off_at, off_frames, caught_after, left_before])
	_say(caught_after >= 0.0 and caught_after < left_before / 3.0 - 3.0, "attic: and it came through the gap: sooner than the long way allows (%.1f s against %.1f s)" % [caught_after, left_before / 3.0])
	var short_way: PackedVector3Array = navigation.path(navigation.closest(ATTIC_HALL), target)
	var short: float = EntityNavigation.path_length(short_way)
	var through: bool = false
	for i: int in range(1, short_way.size()):
		var near: Vector3 = Geometry3D.get_closest_point_to_segment(blocker.global_position - blocker.moves_by, short_way[i - 1], short_way[i])
		if near.distance_to(blocker.global_position - blocker.moves_by) < 1.0:
			through = true
	_say(short < long * 0.5 and through, "attic: its way to the key now goes through the gap (%.0f m, was %.0f m)" % [short, long])
	# A hunt begun afterwards takes it too.
	await _place(by_key, ATTIC_HALL, Entity.State.GONE)
	_look_at(by_key + Vector3(0, 1.6, 5))
	await _wait_for_attic(true)
	_entity._start_chase()
	var seconds: float = await _wait_for("caught", 40.0)
	_say(seconds >= 0.0 and seconds < short / 3.0 + 6.0, "attic: a hunt begun after that reaches the player by the key through the gap (%.1f s for %.0f m)" % [seconds, short])
	if not was_open:
		_put_blocker_back(blocker, home)
		navigation.rebuild()
		await _wait_for_rebuild()


const STANDOFF_PLAYER := Vector3(8, 0.05, 21.5)
const STANDOFF_FROM := Vector3(8, 0, 31.5)
const STANDOFF_UPSTAIRS := Vector3(12.4, 4.85, 6.5)


## A hunt comes at a player who stands by the lit test lamp, their mind gone, their back
## to it unless `stares`. Returns what happened until the bulb went, it backed away or
## `seconds` were over.
func _standoff_run(form_name: String, sanity: float, seconds: float, stares: bool = false, placed: bool = true) -> Dictionary:
	if placed:
		_become(form_name)
		_entity.only_form = StringName(form_name)
		await _place(STANDOFF_PLAYER, STANDOFF_FROM, Entity.State.CHASE)
		_entity._mind.sanity = sanity
	var result: Dictionary = {"began": -1.0, "ended": -1.0, "how": "", "nearest": INF, "nearest_lamp": INF, "lit": 0, "waits_at": INF,
			"sees": 0, "frames": 0, "states": true, "caught": false, "moved_watched": 0.0, "from": _entity.get_sanity(), "to": 0.0}
	var light: Vector3 = _entity._standoff.lamp.light.global_position if _entity._standoff.lamp != null else _lamp.light.global_position
	var last: Vector3 = _entity.global_position
	for i: int in int(seconds * 60.0):
		if stares:
			_look_at(_entity.global_position + Vector3.UP * 0.8)
		elif i == 0:
			_look_at(_player.global_position + (_player.global_position - _entity.global_position) + Vector3.UP * 1.6)
		await get_tree().physics_frame
		if _entity._standoff.lamp != null:
			light = _entity._standoff.lamp.light.global_position
		if result["began"] < 0.0 and _log.has("standoff_began"):
			result["began"] = i / 60.0
			result["from"] = _entity.get_sanity()
		if _log.has("caught"):
			result["caught"] = true
			break
		if result["began"] >= 0.0:
			var since: float = i / 60.0 - float(result["began"])
			if _log.has("standoff_broke") or _log.has("backed_away") or not _entity.is_standing_off:
				result["ended"] = since
				result["how"] = "broke" if _log.has("standoff_broke") else ("backed away" if _log.has("backed_away") else "let go")
				break
			result["nearest"] = minf(result["nearest"], _entity.distance_to_player())
			if _entity.state != Entity.State.CHASE:
				result["states"] = false
			if stares and _entity.form is EntityStillOne and (_entity.form as EntityStillOne).is_frozen():
				result["moved_watched"] = maxf(result["moved_watched"], _entity.global_position.distance_to(last))
			if since > 3.0:
				var gap: Vector3 = _entity.global_position - light
				result["frames"] += 1
				result["nearest_lamp"] = minf(result["nearest_lamp"], Vector2(gap.x, gap.z).length())
				result["waits_at"] = Vector2(gap.x, gap.z).length()
				if _entity._standoff._is_in_light(_entity.global_position):
					result["lit"] += 1
				if _entity._senses.is_clear_to_eyes(_entity.global_position + Vector3.UP * _entity.form.eye_height):
					result["sees"] += 1
		last = _entity.global_position
	result["to"] = _entity.get_sanity()
	return result


func _check_standoff() -> void:
	_entity.uses_lamp_standoff = true
	_entity.lamp_pop_chance = 0.0
	var other: LightFixture = (load("res://scenes/props/lights/table_lamp.tscn") as PackedScene).instantiate()
	# What a lamp's flicker is when nothing has hold of it. Nothing hides in a lamp during this part.
	var flicker: Vector2 = other.flicker_step
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0
	var flicker_before: Vector2 = _lamp.flicker_step
	other.name = "TestLampUpstairs"
	other.position = STANDOFF_UPSTAIRS + Vector3(-1.2, 0.6, -1.2)
	_level.add_child(other)
	other.set_on(false)
	_lamp.repair()
	_lamp.set_on(true)
	await _frames(3)
	var lasts: float = _entity.standoff_lamp_seconds
	var gives: float = lasts * _entity.standoff_regain
	# One fresh lamp: it draws back and waits, the bulb goes, and that was not enough.
	var one: Dictionary = await _standoff_run("Crawler", 0.0, 30.0)
	_say(one["began"] >= 0.0 and one["how"] == "broke" and absf(one["ended"] - lasts) < 0.2 and _lamp.is_broken and not one["caught"],
			"standoff: the player stands in a lit lamp's light and it does not come in: %.1f s later the bulb goes (%s, set to %.0f s)" % [one["ended"], one["how"], lasts])
	_say(one["lit"] == 0 and one["nearest_lamp"] > _lamp.reach and one["frames"] > 300,
			"standoff: it waits in the dark %.1f m from the lamp, outside its reach of %.1f m (in a lamp's light %d of %d steps)" % [one["waits_at"], _lamp.reach, one["lit"], one["frames"]])
	_say(one["sees"] > one["frames"] * 0.9, "standoff: from where it can see the player (%d of %d steps)" % [one["sees"], one["frames"]])
	_say(one["states"], "standoff: all the while it is in the state CHASE, as in any hunt")
	_say(absf(one["to"] - gives) < 0.012 and one["to"] < _entity.standoff_threshold and not _log.has("backed_away"),
			"standoff: sanity came back from %d to %d%% meanwhile, short of the %d%% it takes: one fresh lamp is not enough" % [roundi(one["from"] * 100.0), roundi(one["to"] * 100.0), roundi(_entity.standoff_threshold * 100.0)])
	_say(_lamp.flicker_step == flicker_before, "standoff: the lamp's own flicker is as it was afterwards (%s, was %s)" % [_lamp.flicker_step, flicker_before])
	var kept: float = _entity.get_sanity()
	# In the dark with it: nothing comes back, nothing goes.
	_say(not _entity.is_standing_off and _entity.state == Entity.State.CHASE, "standoff: with the bulb gone it comes on at once")
	# The player gets to another lit lamp, upstairs. What came back is kept on the way.
	other.set_on(true)
	_player.global_position = STANDOFF_UPSTAIRS
	_player.velocity = Vector3.ZERO
	_look_at(STANDOFF_UPSTAIRS + Vector3(0, 1.6, -5))
	_log.clear()
	var on_the_way: float = kept
	var steady: bool = true
	var began: float = -1.0
	for i: int in 60 * 90:
		if i % 30 == 0 and _entity.state != Entity.State.CHASE:
			_entity.hear(_player.global_position, 100.0)
		await get_tree().physics_frame
		if _log.has("standoff_began") or _log.has("caught"):
			began = i / 60.0
			break
		if absf(_entity.get_sanity() - kept) > 0.0001:
			steady = false
		on_the_way = _entity.get_sanity()
	_say(began >= 0.0 and not _log.has("caught") and steady, "standoff: on the way to the next lamp (%.1f s in the dark) sanity neither comes back nor goes (%d%%)" % [began, roundi(on_the_way * 100.0)])
	var two: Dictionary = await _standoff_run("Crawler", 0.0, 30.0, false, false)
	var needs: float = (_entity.standoff_threshold - kept) / _entity.standoff_regain
	_say(two["how"] == "backed away" and absf(two["ended"] - needs) < 0.3 and not other.is_broken and not two["caught"],
			"standoff: at the second lamp sanity reaches %d%% after %.1f s and it backs away (%s; the bulb still had %.1f s)" % [roundi(two["to"] * 100.0), two["ended"], two["how"], (1.0 - _entity._lamps.wear_of(other)) * lasts])
	var at_start: float = _entity.distance_to_player()
	var nearest: float = at_start
	var gone: float = -1.0
	for i: int in 60 * 12:
		await get_tree().physics_frame
		nearest = minf(nearest, _entity.distance_to_player()) if _entity.is_physical else nearest
		if _log.has("faded"):
			gone = i / 60.0
			break
	_say(absf(gone - _entity.standoff_leave_seconds) < 0.2 and _log.has("lost") and not _log.has("caught") and nearest > at_start - 0.3 and _entity.state == Entity.State.GONE,
			"standoff: it backs away for %.1f s, never toward the player (nearest %.1f m, began %.1f m), and is gone" % [gone, nearest, at_start])
	_say(absf(_entity.get_sanity() - maxf(_entity.standoff_threshold, _entity.sanity_after_hunt)) < 0.02 and other.is_lit() and other.flicker_step == flicker,
			"standoff: then sanity is %d%%, as after any hunt the player got away from, and the lamp burns steady (lit %s, flicker %s)" % [roundi(_entity.get_sanity() * 100.0), other.is_lit(), other.flicker_step])
	other.set_on(false)
	# Looking at it while it waits takes sanity instead.
	_lamp.repair()
	var stared: Dictionary = await _standoff_run("Crawler", 0.3, 30.0, true)
	_say(stared["how"] == "broke" and stared["to"] < stared["from"] - 0.1 and not _log.has("backed_away"),
			"standoff: staring at it while it waits loses sanity instead (%d to %d%% in %.1f s)" % [roundi(stared["from"] * 100.0), roundi(stared["to"] * 100.0), stared["ended"]])
	# A hunt that began with the mind whole (a story moment) takes as much waiting.
	_lamp.repair()
	var whole: Dictionary = await _standoff_run("Crawler", 1.0, 30.0)
	_say(whole["how"] == "broke" and not _log.has("backed_away"), "standoff: a hunt begun with sanity whole is not sent off by one lamp either (%s after %.1f s)" % [whole["how"], whole["ended"]])
	# A worn bulb has less.
	_lamp.repair()
	await _standoff_run("Crawler", 0.0, 5.0)
	var worn_left: float = _entity._standoff.seconds_left()
	var worn: Dictionary = await _standoff_run("Crawler", 0.0, 30.0)
	_say(worn["how"] == "broke" and absf(worn["ended"] - worn_left) < 0.3 and worn_left < lasts - 2.0,
			"standoff: a bulb worn in an earlier hunt goes sooner (%.1f s; it had %.1f s left)" % [worn["ended"], worn_left])
	# Switched off while it waits: it comes at once, and the bulb is whole.
	_lamp.repair()
	await _standoff_run("Crawler", 0.0, 4.0)
	var was_on: bool = _entity.is_standing_off
	_lamp.set_on(false)
	await _frames(3)
	var let_go: bool = not _entity.is_standing_off
	var caught: float = await _wait_for("caught", 10.0)
	_say(was_on and let_go and caught >= 0.0 and not _lamp.is_broken and not _log.has("standoff_broke"),
			"standoff: the lamp is switched off while it waits, and it comes at once and catches them (%.1f s)" % caught)
	_lamp.set_on(true)
	# The player steps out of the light.
	_lamp.repair()
	await _standoff_run("Crawler", 0.0, 4.0)
	_player.global_position = _lamp.global_position + Vector3(-_lamp.reach - 2.0, 0.0, 0.0)
	_player.global_position.y = STANDOFF_PLAYER.y
	await _frames(3)
	_say(not _entity.is_standing_off and not _lamp.is_broken, "standoff: a player who steps out of the light is hunted on")
	# The other forms.
	for form_name: String in ["TallOne", "StillOne"]:
		_lamp.repair()
		var run: Dictionary = await _standoff_run(form_name, 0.0, 40.0)
		_say(run["how"] == "broke" and absf(run["ended"] - lasts) < 0.2 and not run["caught"] and run["lit"] == 0 and absf(run["to"] - gives) < 0.012,
				"standoff: the %s waits in the dark too, %.1f m from the lamp, until the bulb goes (%.1f s; in the light %d of %d steps; sanity %d%%)" % [form_name, run["waits_at"], run["ended"], run["lit"], run["frames"], roundi(run["to"] * 100.0)])
	_lamp.repair()
	var watched: Dictionary = await _standoff_run("StillOne", 0.5, 40.0, true)
	_say(watched["how"] == "broke" and not watched["caught"] and watched["moved_watched"] < 0.01 and watched["to"] < watched["from"],
			"standoff: the Still One keeps its own rule: watched it does not move, not even back into the dark (moved %.2f m), and watching it costs sanity (%d to %d%%)" % [watched["moved_watched"], roundi(watched["from"] * 100.0), roundi(watched["to"] * 100.0)])
	# Bullets while it waits.
	_lamp.repair()
	await _standoff_run("Crawler", 0.0, 4.0)
	_log.clear()
	var staggered: Array[bool] = [false]
	var note: Callable = func(_p: Vector3) -> void: staggered[0] = true
	_entity.staggered.connect(note)
	for _i: int in _entity._hits_needed():
		_entity.take_shot(_entity.global_position + Vector3.UP * 0.4)
		await _frames(6)
	var left: float = _entity._standoff.seconds_left()
	await _frames(60)
	_say(staggered[0] and _entity.is_staggered() and _entity.is_standing_off and _entity._standoff.seconds_left() < left - 0.9,
			"standoff: hits count while it waits; staggered it stays there and the bulb burns on")
	_entity.staggered.disconnect(note)
	# It does nothing without a hunt of its own: not in the chase from the well.
	_lamp.repair()
	await _place(STANDOFF_PLAYER, STANDOFF_FROM, Entity.State.GONE)
	_entity._mind.sanity = 0.0
	var well_began: bool = _entity.chase_from_well()
	# Put right beside the lamp, in its light and in the player's.
	await _frames(60 * 3)
	var at_well: float = _entity.get_sanity()
	_entity.global_position = _entity._navigation.closest(STANDOFF_PLAYER + Vector3(0, 0, 5))
	await _frames(40)
	_say(well_began and _entity._well.is_on() and not _log.has("standoff_began") and not _entity.is_standing_off and _entity.get_sanity() == at_well,
			"standoff: the chase from the well is not touched by it (began %s, on %s, %s)" % [well_began, _entity._well.is_on(), _log])
	_entity._well.cancel()
	_entity.fade_away()
	# Can Haunt off changes nothing: this is its hunting body.
	_lamp.repair()
	_entity.can_haunt = false
	var bodily: Dictionary = await _standoff_run("Crawler", 0.0, 30.0)
	_say(bodily["how"] == "broke" and absf(bodily["to"] - gives) < 0.012, "standoff: with Can Haunt off a hunt is held the same way (%.1f s, sanity %d%%)" % [bodily["ended"], roundi(bodily["to"] * 100.0)])
	_entity.can_haunt = true
	# Asked to back away by a story moment, with no lamp at all.
	_lamp.set_on(false)
	await _place(STANDOFF_PLAYER, STANDOFF_FROM, Entity.State.CHASE)
	await _frames(30)
	_entity.back_away()
	at_start = _entity.distance_to_player()
	nearest = at_start
	var farthest: float = at_start
	gone = -1.0
	for i: int in 60 * 12:
		await get_tree().physics_frame
		if _entity.is_physical:
			nearest = minf(nearest, _entity.distance_to_player())
			farthest = maxf(farthest, _entity.distance_to_player())
		if _log.has("faded"):
			gone = i / 60.0
			break
	_say(_log.has("backed_away") and absf(gone - _entity.standoff_leave_seconds) < 0.2 and not _log.has("caught") and nearest > at_start - 0.3 and farthest > at_start + 1.0,
			"standoff: back_away() sends a hunting body off the same way (%.1f s, from %.1f m to %.1f m off, never nearer than %.1f m)" % [gone, at_start, farthest, nearest])
	_entity.back_away()
	_say(_entity.state == Entity.State.GONE and not _entity.is_standing_off, "standoff: and does nothing when there is no body")
	# Off: a lamp only holds it for a moment, as before, and gives nothing back.
	_entity.uses_lamp_standoff = false
	_lamp.repair()
	_lamp.set_on(true)
	await _place(STANDOFF_PLAYER, Vector3(8, 0, 30.5), Entity.State.CHASE)
	_entity._mind.sanity = 0.0
	var held: float = await _wait_for("held_by_lamp", 10.0)
	var blown: float = await _wait_for("lamp_blown", 10.0)
	_say(held >= 0.0 and blown > 3.8 and blown < 4.3 and not _log.has("standoff_began") and _entity.get_sanity() == 0.0 and await _wait_for("caught", 10.0) >= 0.0,
			"standoff: with Uses Lamp Standoff off a lamp holds it %.1f s as before, gives nothing back, and it catches them" % blown)
	_lamp.repair()
	_lamp.set_on(false)
	_entity.lamp_pop_chance = 0.3
	_become("Crawler")
	_entity.only_form = &"Crawler"
	other.queue_free()
	await _place(Vector3(20, 0.05, 28), Vector3(36, 0, 6), Entity.State.GONE)


const MEMORY_INSIDE := Vector3(8, 0.08, 14)
const MEMORY_BED_ROOM := Vector3(12.4, 4.85, 6.5)

var _memory_events: Array[String] = []


## One hunt with the player hidden: in the wardrobe, or under the bed. It never saw them
## go there. `gives_away`: at this moment the player moves or switches the light on:
## "" never, "check" while it checks or stays, "open" as it opens.
## Returns what happened: caught, lost, the seconds it checked, how near it came.
func _memory_hunt(in_wardrobe: bool, times: int, gives_away: String = "", by_chase: bool = false) -> Dictionary:
	var hiding: EntityHiding = _entity._hiding
	var place: Node3D = _level.get_node("Wardrobe") if in_wardrobe else _own_pieces[0]
	if in_wardrobe:
		await _place(MEMORY_INSIDE, Vector3(20, 0, 26), Entity.State.GONE)
		await _frames(30)
	else:
		await _place(MEMORY_BED_ROOM, Vector3(20, 4.8, 9), Entity.State.GONE)
		await _crawl_under_bed()
	hiding.forget_all()
	hiding.remember(place, times)
	hiding.begin_hunt()
	_memory_events.clear()
	var near: Vector3 = Vector3(8, 0, 19) if in_wardrobe else MEMORY_BED_ROOM
	if by_chase:
		# It is after them, but has not seen them since they went in.
		_entity._start_chase()
		_entity._unseen_time = _entity.memory_seconds + 0.1
		_entity._last_seen = _entity._navigation.closest(Vector3(14, 0, 24) if in_wardrobe else Vector3(16, 4.8, 9))
		_entity._saw_player_hide = false
	else:
		_entity._last_seen = _entity._navigation.closest(near)
		_entity._was_chasing = true
		_entity._change_state(Entity.State.INVESTIGATE)
	var front: Vector3 = hiding._front_of(place)
	var result: Dictionary = {"checked": 0.0, "going": 0.0, "nearest": 99.0, "bow": 0.0, "opened": false, "caught": false, "lost": false, "seconds": 0.0, "place": place}
	for i: int in 60 * 80:
		if _log.has("caught") or _log.has("lost"):
			result["seconds"] = i / 60.0
			break
		if hiding.phase == EntityHiding.Phase.CHECKING or hiding.phase == EntityHiding.Phase.OPENING:
			result["checked"] += 1.0 / 60.0
			if gives_away == "check" and result["checked"] > 1.0:
				if in_wardrobe:
					_player.flashlight._set_on(true)
				else:
					Input.action_press("move_forward")
			if _entity._body is EntityTallBody:
				result["bow"] = maxf(result["bow"], (_entity._body as EntityTallBody).bow)
		elif hiding.phase == EntityHiding.Phase.GOING:
			result["going"] += 1.0 / 60.0
		result["nearest"] = minf(result["nearest"], _entity.global_position.distance_to(front))
		for door: Node in place.get_children():
			if door is Door and (door as Door).is_open:
				result["opened"] = true
		await get_tree().physics_frame
	result["caught"] = _log.has("caught")
	result["lost"] = _log.has("lost")
	Input.action_release("move_forward")
	Input.action_release("crawl")
	_player.flashlight._set_on(false)
	for door: Node in place.get_children():
		if door is Door:
			(door as Door).place(0.0, false)
	return result


func _check_memory() -> void:
	var hiding: EntityHiding = _entity._hiding
	var wardrobe: Node3D = _level.get_node("Wardrobe")
	var bed: Node3D = _own_pieces[0]
	_entity.hiding_place_searched.connect(func(place: Node3D, step: int) -> void: _memory_events.append("%s %d" % [place.name, step]))
	_entity.waited_inside.connect(func(_place_: Node3D) -> void: _memory_events.append("inside"))
	_entity.hiding_door_slammed.connect(func(_place_: Node3D) -> void: _memory_events.append("slam"))
	hiding.forget_all()
	# What counts as hiding there.
	await _place(MEMORY_INSIDE, Vector3(30, 0, 5), Entity.State.WANDER)
	hiding.begin_hunt()
	_entity._mover.stop()
	await _frames(20)
	var far_away: bool = hiding._used.is_empty()
	_entity._change_state(Entity.State.SEARCH)
	await _frames(5)
	_player.global_position = Vector3(8, 0.05, 20)
	await _frames(5)
	_player.global_position = MEMORY_INSIDE
	await _frames(5)
	_entity.fade_away()
	_say(far_away and hiding.times_used(wardrobe) == 1, "memory: standing in the wardrobe while it looks for the player counts once a hunt, and not while it wanders far off (%d)" % hiding.times_used(wardrobe))
	await _place(MEMORY_BED_ROOM, Vector3(20, 4.8, 9), Entity.State.GONE)
	await _crawl_under_bed()
	hiding.begin_hunt()
	_entity._change_state(Entity.State.SEARCH)
	await _frames(5)
	_say(hiding.player_place() == bed, "memory: lying under the bed is hiding there (%s)" % hiding.player_place())
	_entity.fade_away()
	Input.action_release("crawl")
	_say(hiding.times_used(bed) == 1 and hiding.times_used(wardrobe) == 0, "memory: a hunt in which the player hides somewhere else takes one time off the other place (bed %d, wardrobe %d)" % [hiding.times_used(bed), hiding.times_used(wardrobe)])
	hiding.remember(wardrobe, 3)
	await _place(Vector3(8, 0.05, 20), Vector3(30, 0, 5), Entity.State.WANDER)
	hiding.begin_hunt()
	await _frames(10)
	_entity.fade_away()
	_say(hiding.times_used(wardrobe) == 3 and hiding.times_used(bed) == 1, "memory: a hunt without hiding changes nothing")
	hiding.remember(wardrobe, 9)
	_say(hiding.times_used(wardrobe) == _entity.hiding_most_times, "memory: it never counts more than %d times" % _entity.hiding_most_times)
	# The steps, in each form.
	for form_name: String in ["Crawler", "TallOne", "StillOne"]:
		_become(form_name)
		_entity.only_form = StringName(form_name)
		var first: Dictionary = await _memory_hunt(true, 0)
		_say(first["lost"] and not first["caught"] and _memory_events.is_empty() and first["checked"] == 0.0, "memory, %s: the 1st time in the wardrobe it searches as ever and does not find them" % form_name)
		var second: Dictionary = await _memory_hunt(true, 1)
		_say(second["lost"] and not second["caught"] and _memory_events == ["Wardrobe 2"] and second["nearest"] < 1.0 and second["checked"] == 0.0 and not second["opened"],
				"memory, %s: the 2nd time it searches at the wardrobe first, and does not look inside (came within %.1f m) %s" % [form_name, second["nearest"], _memory_events])
		var third: Dictionary = await _memory_hunt(true, 2)
		_say(third["lost"] and not third["caught"] and _memory_events == ["Wardrobe 3"] and absf(third["checked"] - _entity.hiding_check_seconds) < 0.2 and not third["opened"],
				"memory, %s: the 3rd time it stops there and checks for %.1f s; a player who holds still is not found" % [form_name, third["checked"]])
		third = await _memory_hunt(true, 2, "check")
		_say(third["caught"] and not third["opened"], "memory, %s: a light switched on while it checks gives them away" % form_name)
		var fourth: Dictionary = await _memory_hunt(true, 3, "", true)
		_say(fourth["caught"] and fourth["opened"] and _memory_events == ["Wardrobe 4"] and fourth["seconds"] < 30.0,
				"memory, %s: from the 4th time it goes straight there, opens it and takes them, still or not (%.1f s) %s" % [form_name, fourth["seconds"], _memory_events])
		# Under the bed nothing opens: the user's rule stays.
		var bed_third: Dictionary = await _memory_hunt(false, 2)
		_say(bed_third["lost"] and not bed_third["caught"] and _memory_events == ["%s 3" % bed.name] and absf(bed_third["checked"] - _entity.hiding_check_seconds) < 0.2,
				"memory, %s: the 3rd time under the bed it stops there for %.1f s, and lying still saves them %s" % [form_name, bed_third["checked"], _memory_events])
		if form_name == "TallOne":
			_say(bed_third["bow"] > 0.9, "memory: the Tall One bends down at the bed while it checks (%.2f)" % bed_third["bow"])
		var bed_fourth: Dictionary = await _memory_hunt(false, 3, "", true)
		_say(bed_fourth["lost"] and not bed_fourth["caught"] and _memory_events == ["%s 4" % bed.name] and absf(bed_fourth["checked"] - _entity.hiding_bed_stay_seconds) < 0.3,
				"memory, %s: from the 4th time it goes straight to the bed and stays %.1f s; lying still without a light still saves them" % [form_name, bed_fourth["checked"]])
		bed_fourth = await _memory_hunt(false, 3, "check", true)
		_say(bed_fourth["caught"], "memory, %s: moving under the bed while it stays there gives them away" % form_name)
	_become("Crawler")
	_entity.only_form = &"Crawler"
	# One memory for all forms, and what a whole hunt leaves behind.
	var counted: Dictionary = await _memory_hunt(true, 1)
	_say(counted["lost"] and hiding.times_used(wardrobe) == 2, "memory: after that hunt the wardrobe counts one time more (%d)" % hiding.times_used(wardrobe))
	_become("TallOne")
	_say(hiding.times_used(wardrobe) == 2 and hiding.straight_spot() == Vector3.INF, "memory: another form remembers the same")
	_become("Crawler")
	# Scratch marks.
	hiding.remember(wardrobe, 2)
	await _place(Vector3(8, 0.05, 20), Vector3(30, 0, 5), Entity.State.GONE)
	await _frames(70)
	var none_yet: bool = wardrobe.get_node_or_null("EntityScratches") == null
	hiding.remember(wardrobe, 3)
	await _frames(5)
	var marks: Node3D = wardrobe.get_node_or_null("EntityScratches") as Node3D
	var inside_it: bool = true
	if marks != null:
		for mark: Node in marks.get_children():
			var at: Vector3 = wardrobe.to_local((mark as Node3D).global_position)
			if absf(at.x) > 0.8 or absf(at.z) > 0.39 or at.y < 0.1 or at.y > 2.5:
				inside_it = false
	_say(none_yet and marks != null and marks.get_child_count() > 5 and inside_it, "memory: a wardrobe used too often has scratch marks inside, and not before")
	await _check_waiting_inside(hiding, wardrobe)
	await _check_memory_off(hiding, wardrobe)
	hiding.forget_all()
	await _place(Vector3(20, 0.05, 28), Vector3(36, 0, 6), Entity.State.GONE)


## Walks the player up to the wardrobe from well away, and says whether it waits inside.
func _walk_up_to(hiding: EntityHiding, wardrobe: Node3D) -> bool:
	hiding.vanish()
	hiding._wait_again_left = 0.0
	_player.global_position = Vector3(8, 0.05, 26)
	await _frames(2)
	_player.global_position = Vector3(8, 0.05, 16.5)
	await _frames(2)
	return hiding.wait == EntityHiding.Wait.ARMED and hiding._wait_place == wardrobe


func _check_waiting_inside(hiding: EntityHiding, wardrobe: Node3D) -> void:
	await _place(Vector3(8, 0.05, 26), Vector3(30, 0, 5), Entity.State.GONE)
	_entity._mind.sanity = 1.0
	hiding.remember(wardrobe, 2)
	var early: int = 0
	for _i: int in 60:
		if await _walk_up_to(hiding, wardrobe):
			early += 1
	hiding.remember(wardrobe, 3)
	var waits: int = 0
	for _i: int in 500:
		if await _walk_up_to(hiding, wardrobe):
			waits += 1
	_say(early == 0 and waits > 65 and waits < 140, "memory: without a hunt it waits inside a wardrobe used too often 1 time in 5 of walking up to it (%d of 500), never one used less (%d of 60)" % [waits, early])
	# Never in a hunt.
	hiding.vanish()
	await _place(Vector3(8, 0.05, 26), Vector3(40, 0, 5), Entity.State.WANDER)
	_entity._mover.stop()
	var in_hunt: int = 0
	for _i: int in 80:
		if await _walk_up_to(hiding, wardrobe):
			in_hunt += 1
		_entity._state_time = 0.0
		_entity._awareness = 0.0
	_say(in_hunt == 0 and not _entity.wait_inside(wardrobe), "memory: never while a hunt is on (%d of 80)" % in_hunt)
	# The whole of it.
	await _place(Vector3(8, 0.05, 15.6), Vector3(30, 0, 5), Entity.State.GONE)
	_look_at(wardrobe.global_position + Vector3.UP * 1.5)
	_entity._mind.sanity = 1.0
	hiding._wait_again_left = 0.0
	_memory_events.clear()
	var armed: bool = _entity.wait_inside(wardrobe)
	await _frames(30)
	var unseen: bool = wardrobe.get_node_or_null("EntityWaiting") == null and _memory_events.is_empty()
	var door: Door = wardrobe.get_node("DoorLeft")
	door.interact(_player)
	var shown: float = -1.0
	var slammed: float = -1.0
	var thing_inside: bool = false
	for i: int in 240:
		if shown < 0.0 and _memory_events.has("inside"):
			shown = i / 60.0
			var thing: Node3D = null
			for child: Node in wardrobe.get_children():
				if child.scene_file_path.ends_with("entity_waiting.tscn"):
					thing = child as Node3D
			thing_inside = thing != null and thing.is_visible_in_tree() and hiding._is_inside(wardrobe, thing.global_position)
		if slammed < 0.0 and _memory_events.has("slam"):
			slammed = i / 60.0
		await get_tree().physics_frame
	var empty: bool = true
	for child: Node in wardrobe.get_children():
		if child.scene_file_path.ends_with("entity_waiting.tscn") and not child.is_queued_for_deletion():
			empty = false
	_say(armed and unseen and shown >= 0.0 and thing_inside, "memory: it waits unseen, and when the player opens the wardrobe it stands inside (%.2f s after the door began to move; %s %s %s)" % [shown, armed, unseen, thing_inside])
	_say(slammed > shown and absf(slammed - shown - _entity.hiding_wait_show_seconds) < 0.1 and not door.is_open and door.degrees_left() < 1.0 and empty,
			"memory: %.2f s later the doors slam, and it is gone" % (slammed - shown))
	_say(absf(_entity.get_sanity() - 0.79) < 0.015 and _entity.state == Entity.State.GONE and not _log.has("caught"), "memory: that costs 20%% sanity and does not kill (%.0f%% left)" % (_entity.get_sanity() * 100.0))
	_memory_events.clear()
	door.interact(_player)
	await _frames(120)
	empty = true
	for child: Node in wardrobe.get_children():
		if child.scene_file_path.ends_with("entity_waiting.tscn"):
			empty = false
	_say(empty and _memory_events.is_empty() and door.is_open and hiding.wait == EntityHiding.Wait.NONE, "memory: opened again, the wardrobe is empty")
	door.place(0.0, false)
	# With next to no sanity left it still does not kill: at most a hunt becomes due.
	await _place(Vector3(8, 0.05, 15.6), Vector3(30, 0, 5), Entity.State.GONE)
	_entity._mind.sanity = 0.1
	hiding._wait_again_left = 0.0
	_entity.wait_inside(wardrobe)
	door.interact(_player)
	await _frames(150)
	_say(_memory_events.has("slam") and not _log.has("caught") and _entity.state != Entity.State.CAUGHT, "memory: with almost no sanity left it still never kills")
	door.place(0.0, false)
	# The testing tick.
	await _place(Vector3(8, 0.05, 15.6), Vector3(30, 0, 5), Entity.State.GONE)
	_entity._mind.sanity = 1.0
	hiding.forget_all()
	_entity.remember_place_times = 4
	_entity.remember_place_now = true
	var ticked: bool = hiding.times_used(wardrobe) == 4
	hiding.forget_all()
	_memory_events.clear()
	_entity.wait_inside_next = true
	door.interact(_player)
	await _frames(150)
	_say(ticked and _memory_events == ["inside", "slam"], "memory: the testing ticks remember the nearest place and make it wait in the next wardrobe opened %s" % [_memory_events])
	door.place(0.0, false)
	hiding.vanish()


func _check_memory_off(hiding: EntityHiding, wardrobe: Node3D) -> void:
	# Can Haunt off: nothing without a body, so no waiting inside. Hunts still remember.
	await _place(Vector3(8, 0.05, 26), Vector3(30, 0, 5), Entity.State.GONE)
	hiding.remember(wardrobe, 3)
	hiding._wait_again_left = 0.0
	_entity.wait_inside(wardrobe)
	var was_armed: bool = hiding.wait == EntityHiding.Wait.ARMED
	_entity.can_haunt = false
	var gone: bool = hiding.wait == EntityHiding.Wait.NONE
	var waits: int = 0
	for _i: int in 80:
		if await _walk_up_to(hiding, wardrobe):
			waits += 1
	_entity.wait_inside_next = true
	_say(was_armed and gone and waits == 0 and not _entity.wait_inside(wardrobe) and not hiding.is_wait_forced, "memory: with Can Haunt off it never waits inside (%d of 80)" % waits)
	var hunted: Dictionary = await _memory_hunt(true, 3, "", true)
	_say(hunted["caught"] and hunted["opened"], "memory: but a hunt still goes by what it remembers")
	_entity.can_haunt = true
	# The switch.
	_entity.uses_hiding_memory = false
	var off: Dictionary = await _memory_hunt(true, 3, "", true)
	var no_marks: bool = wardrobe.get_node_or_null("EntityScratches") == null or wardrobe.get_node("EntityScratches").is_queued_for_deletion()
	var times_after: int = hiding.times_used(wardrobe)
	await _place(Vector3(8, 0.05, 26), Vector3(30, 0, 5), Entity.State.GONE)
	hiding._times[hiding._key(wardrobe)] = 3
	waits = 0
	for _i: int in 80:
		if await _walk_up_to(hiding, wardrobe):
			waits += 1
	_say(off["lost"] and not off["caught"] and not off["opened"] and _memory_events.is_empty() and times_after == 3 and waits == 0,
			"memory: with Uses Hiding Memory off it searches as if it remembered nothing, counts nothing and never waits inside (times %d, waits %d)" % [times_after, waits])
	_say(no_marks, "memory: and the scratch marks are gone")
	_entity.uses_hiding_memory = true


## Kept through a death, gone with a new game. Starts the level again, so it comes last.
func _check_memory_after_death() -> void:
	Progress.remember_value(EntityHiding.MEMORY_KEY, {"Wardrobe": 3, "Somewhere/Bed": 1})
	get_tree().change_scene_to_file(_scene)
	await _frames(10)
	var entity: Entity = get_tree().current_scene.get_node("Entity")
	await entity.get_node("Navigation").ready_to_walk
	await _frames(2)
	var before: Dictionary = entity._hiding._times.duplicate()
	entity._catch()
	await get_tree().create_timer(3.5).timeout
	await _frames(30)
	var again: Entity = get_tree().current_scene.get_node_or_null("Entity") if get_tree().current_scene != null else null
	if again != null and not again._navigation.is_ready:
		await again._navigation.ready_to_walk
		await _frames(2)
	_say(again != null and not is_instance_valid(entity) and before.get("Wardrobe", 0) == 3 and again._hiding._times.get("Wardrobe", 0) == 3 and again._hiding._times.get("Somewhere/Bed", 0) == 1,
			"memory: what it remembers is kept when the player dies and the level starts again")
	Progress.clear()
	get_tree().change_scene_to_file(_scene)
	await _frames(10)
	var fresh: Entity = get_tree().current_scene.get_node("Entity")
	await fresh.get_node("Navigation").ready_to_walk
	await _frames(2)
	_say(fresh._hiding._times.is_empty(), "memory: a new game forgets all of it")


## How long the lamp it hides in lasts, and what that costs, with the player standing so.
## Returns [seconds to the pop or -1, sanity lost before the pop, sanity lost in all].
func _lamp_run(at: Vector3, look: Vector3, other: LightFixture = null) -> Array[float]:
	_lamp.repair()
	_lamp.set_on(true)
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0
	_entity._mind.sanity = 1.0
	_look_at(look)
	await _frames(5)
	_entity._mind.sanity = 1.0
	_entity._presence.hide_in(_lamp)
	_log.clear()
	var before_pop: float = 0.0
	var seconds: float = -1.0
	for i: int in 60 * 22:
		if other != null:
			other.repair()
			other.set_on(true)
		if _log.has("lamp_blown"):
			seconds = i / 60.0
			break
		before_pop = 1.0 - _entity.get_sanity()
		await get_tree().physics_frame
	var result: Array[float] = [seconds, before_pop, 1.0 - _entity.get_sanity()]
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0
	return result


## Standing in the light of the lamp it hides in costs half of looking at it, and adds to it.
func _check_lamp_nearness() -> void:
	var uses: Array[bool] = [_entity.uses_figure, _entity.uses_follower, _entity.uses_house, _entity.uses_stalker]
	_entity.uses_figure = false
	_entity.uses_follower = false
	_entity.uses_house = false
	_entity.uses_stalker = false
	_entity._tv.wait_left = 100000.0
	var near := Vector3(8, 0.05, 20.5)
	var away: Vector3 = near + Vector3(0, 1.6, -5)
	var far := Vector3(8, 0.05, _lamp.global_position.z - _lamp.reach - 1.0)
	var lamp_at: Vector3 = _lamp.light.global_position
	var in_reach: bool = _entity._senses.player_is_in_reach_of(_lamp)
	_player.global_position = near
	await _frames(3)
	in_reach = _entity._senses.player_is_in_reach_of(_lamp)
	var looking: Array[float] = await _lamp_run(far, lamp_at)
	var standing: Array[float] = await _lamp_run(near, away)
	var both: Array[float] = await _lamp_run(near, lamp_at)
	var neither: Array[float] = await _lamp_run(far, far + Vector3(0, 1.6, -5))
	var cost: float = _entity.lamp_look_seconds * _entity.sanity_lost_looking
	_say(in_reach and looking[0] > 0.0 and absf(looking[0] - _entity.lamp_look_seconds) < 0.6 and absf(standing[0] - _entity.lamp_look_seconds * 2.0) < 0.3 and absf(standing[1] - cost) < 0.02,
			"lamp: standing in its light and looking away, the bulb blows after %.1f s (looked at from outside its light: %.1f s) and that takes %.1f%% sanity" % [standing[0], looking[0], standing[1] * 100.0])
	_say(absf(standing[2] - standing[1] - _entity.sanity_lost_when_lamp_blows) < 0.01, "lamp: the bulb blowing costs its %.0f%% on top, as when looked at (%.1f%% in all)" % [_entity.sanity_lost_when_lamp_blows * 100.0, standing[2] * 100.0])
	_say(absf(both[0] - _entity.lamp_look_seconds / 1.5) < 0.4 and absf(both[1] - cost) < 0.02, "lamp: standing in its light and looking at it add up: one and a half times as fast (%.1f s, %.1f%%)" % [both[0], both[1] * 100.0])
	_say(neither[0] < 0.0 and _lamp.is_lit() and neither[2] < 0.08, "lamp: out of its reach and not looking, nothing happens to the bulb (the dark took %.1f%% in 22 s)" % (neither[2] * 100.0))
	# A second lit lamp in reach does not save them.
	var second: LightFixture = (load("res://scenes/props/lights/table_lamp.tscn") as PackedScene).instantiate()
	second.position = near + Vector3(1.2, 0.8, 0.0)
	_level.add_child(second)
	second.set_on(true)
	await _frames(3)
	var steadied: bool = _entity._senses.player_is_in_reach_of(second)
	var with_second: Array[float] = await _lamp_run(near, away, second)
	_say(steadied and absf(with_second[0] - standing[0]) < 0.1 and absf(with_second[1] - standing[1]) < 0.01, "lamp: another lit lamp beside the player does not save them (%.1f s, %.1f%%)" % [with_second[0], with_second[1] * 100.0])
	# An ordinary lamp still gives sanity back.
	_lamp.repair()
	_lamp.set_on(true)
	_player.global_position = near
	_look_at(away)
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0
	_entity._mind.sanity = 0.5
	for _i: int in 600:
		_entity._presence._stay_left = 100000.0
		await get_tree().physics_frame
	var given: float = _entity.get_sanity() - 0.5
	_say(absf(given - 10.0 * _entity.sanity_regained_in_light) < 0.003, "lamp: a lit lamp it is not in still gives sanity back (%.1f%% in 10 s)" % (given * 100.0))
	second.queue_free()
	_entity._mind.sanity = 1.0
	_entity.uses_figure = uses[0]
	_entity.uses_follower = uses[1]
	_entity.uses_house = uses[2]
	_entity.uses_stalker = uses[3]



## How often a lamp turns red, what saves it, and what happens to it otherwise.
func _check_red_lamp() -> void:
	var uses: Array[bool] = [_entity.uses_figure, _entity.uses_follower, _entity.uses_house, _entity.uses_stalker]
	_entity.uses_figure = false
	_entity.uses_follower = false
	_entity.uses_house = false
	_entity.uses_stalker = false
	var presence: EntityPresence = _entity._presence
	var least: float = INF
	var most: float = 0.0
	for _roll: int in 300:
		presence._wait_for_lamp()
		least = minf(least, presence.lamp_wait_left)
		most = maxf(most, presence.lamp_wait_left)
	_say(least >= 120.0 and most <= 180.0 and most - least > 40.0, "red lamp: 2 to 3 minutes from one to the next (%.0f to %.0f s)" % [least, most])
	# Close by, in reach or not; not further off.
	var near := Vector3(8, 0.05, 20.5)
	_lamp.repair()
	_lamp.set_on(true)
	_player.global_position = near
	_look_at(near + Vector3(0, 1.6, -5))
	_entity._mind.sanity = 1.0
	presence.leave()
	presence._stay_left = 100000.0
	var quiet: bool = true
	presence.lamp_wait_left = 100.0
	for _i: int in 60 * 20:
		presence._stay_left = 100000.0
		await get_tree().physics_frame
		quiet = quiet and presence.place != EntityPresence.Place.LAMP
	_say(quiet, "red lamp: none turns red before its time")
	presence.lamp_wait_left = 0.2
	await _frames(30)
	_say(presence.hiding_lamp() == _lamp, "red lamp: when it is time, the lit lamp by the player turns red")
	# Off and on again saves it, and the next is minutes off.
	_lamp.interact(_player)
	await _frames(3)
	var driven_out: bool = presence.place == EntityPresence.Place.NOWHERE and not _lamp.is_lit()
	_lamp.interact(_player)
	await _frames(60)
	_say(driven_out and _lamp.is_lit() and _lamp.color.g > 0.4 and presence.hiding_lamp() == null and presence.lamp_wait_left > 110.0,
			"red lamp: switched off and on it is an ordinary lamp again, and the next is %.0f s off" % presence.lamp_wait_left)
	# Left alone, with the player away and looking elsewhere.
	_player.global_position = Vector3(8, 0.05, _lamp.global_position.z - _lamp.reach - 1.0)
	_look_at(_player.global_position + Vector3(0, 1.6, -5))
	_entity._mind.sanity = 1.0
	presence.hide_in(_lamp)
	var before: float = 0.0
	var ticks: int = 0
	while not _lamp.is_broken and ticks < 60 * 40:
		before = _entity.get_sanity()
		await get_tree().physics_frame
		ticks += 1
	_say(_lamp.is_broken and absf(ticks / 60.0 - _entity.red_lamp_seconds) < 0.5 and before - _entity.get_sanity() < 0.01,
			"red lamp: left alone its bulb blows after %.1f s, and unseen that costs no sanity by itself" % (ticks / 60.0))
	# None lit close by: it looks again later, and does not take one far off.
	_lamp.repair()
	_lamp.set_on(true)
	_player.global_position = Vector3(8, 0.05, _lamp.global_position.z - 13.0)
	presence.leave()
	presence._stay_left = 100000.0
	presence.lamp_wait_left = 0.1
	await _frames(20)
	_say(presence.hiding_lamp() == null and presence.lamp_wait_left > 15.0, "red lamp: a lamp 13 m off is not taken, and it looks again in 20 s")
	presence.leave()
	presence._stay_left = 100000.0
	_entity._mind.sanity = 1.0
	_entity.uses_figure = uses[0]
	_entity.uses_follower = uses[1]
	_entity.uses_house = uses[2]
	_entity.uses_stalker = uses[3]


## It puts lights out by itself, sooner the more reason it has.
func _check_lights_out() -> void:
	var out: EntityLightsOut = _entity._lights_out
	var at := Vector3(8, 0, 20)
	await _place(at, Vector3(20, 0, 20), Entity.State.GONE)
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0
	_entity._presence.lamp_wait_left = 100000.0
	_entity._tv.wait_left = 100000.0
	_entity.uses_house = true
	_entity._house.wait_left = 100000.0
	_entity._mind.sanity = 1.0
	_look_at(at + Vector3(0, 1.6, -5))
	_lamp.repair()
	_lamp.set_on(true)
	var rooms: Array[Node3D] = []
	var lamps: Array[LightFixture] = []
	for index: int in 3:
		var room := Node3D.new()
		room.name = "LightsRoom%d" % index
		_level.add_child(room)
		var lamp: LightFixture = (load("res://scenes/props/lights/table_lamp.tscn") as PackedScene).instantiate()
		room.add_child(lamp)
		lamp.global_position = [Vector3(40, 0.8, 8), Vector3(52, 0.8, 22), Vector3(14, 5.6, 2)][index]
		lamp.set_on(false)
		rooms.append(room)
		lamps.append(lamp)
	out.pressure = 0.0
	out.stayed = 0.0
	_entity.uses_lights_out = true
	_entity.lights_out_burst_chance = 0.0
	await _frames(40)
	out.stayed = 0.0
	var one: float = out.seconds_between()
	for lamp: LightFixture in lamps:
		lamp.set_on(true)
	await _frames(40)
	out.stayed = 0.0
	var four: float = out.seconds_between()
	out.stayed = 120.0
	var stayed: float = out.seconds_between()
	_entity._mind.sanity = 0.2
	var low: float = out.seconds_between()
	_entity._mind.sanity = 1.0
	_say(absf(one - 180.0) < 1.0 and four < one * 0.6 and stayed < four * 0.8 and low < stayed * 0.7 and low >= 30.0 and out.lit_rooms == 4,
			"lights out: every %.0f s with one room lit, %.0f s with four, %.0f s after staying 2 minutes in one, %.0f s at 20%% sanity too" % [one, four, stayed, low])
	out.stayed = 0.0
	await _frames(120)
	_say(out.stayed > 1.5 and out.stayed < 2.6, "lights out: the time spent in the light of one room counts (%.1f s after 2 s)" % out.stayed)
	# Which one: elsewhere at first, theirs more often once they have stayed.
	var near: Array[int] = [0, 0]
	for round: int in 2:
		out.stayed = 120.0 * round
		for _roll: int in 400:
			if out.pick() == _lamp:
				near[round] += 1
	_say(near[0] == 0 and near[1] > 190 and near[1] < 290, "lights out: at first always another room's, after staying 2 minutes the player's own light in %d of 400" % near[1])
	# It does it by itself, and the light can be switched on again.
	var gone: Array = []
	var note: Callable = func(lamp: LightFixture, is_near: bool) -> void: gone.append([lamp, is_near])
	_entity.light_switched_off.connect(note)
	out.stayed = 0.0
	out.pressure = 0.999
	await _frames(60)
	var works: bool = false
	if gone.size() == 1:
		var lamp: LightFixture = gone[0][0]
		works = not lamp.is_lit() and not lamp.is_broken and not lamp.is_out
		lamp.interact(_player)
		works = works and lamp.is_lit()
	_say(gone.size() == 1 and works and gone[0][1] == false and out.pressure < 0.1, "lights out: it switches one off, it starts from nothing again, and the player can switch that light on")
	# With bursting always chosen, the last bulb of a floor is switched off instead.
	_entity.lights_out_burst_chance = 1.0
	for lamp: LightFixture in [_lamp, lamps[0], lamps[1]]:
		lamp.set_on(false)
	gone.clear()
	_entity.put_light_out()
	await _frames(20)
	_say(gone.size() == 1 and gone[0][0] == lamps[2] and not lamps[2].is_broken, "lights out: the last working bulb on a floor is switched off, never burst")
	lamps[0].set_on(true)
	gone.clear()
	_entity.put_light_out()
	await _frames(20)
	_say(gone.is_empty() and lamps[0].is_broken, "lights out: another one may burst")
	# A ceiling light goes by its wall switch, and not while it counts for a safe that is shut.
	lamps[0].set_on(false)
	var ceiling: LightFixture = (load("res://scenes/props/lights/ceiling_light.tscn") as PackedScene).instantiate()
	var wall: WallSwitch = (load("res://scenes/props/lights/wall_switch.tscn") as PackedScene).instantiate()
	rooms[1].add_child(ceiling)
	rooms[1].add_child(wall)
	ceiling.global_position = Vector3(50, 4.5, 20)
	wall.global_position = Vector3(48, 1.2, 20)
	ceiling.set_on(true)
	var safe: SwitchSafe = (load("res://scenes/progression/switch_safe.tscn") as PackedScene).instantiate()
	safe.room_names = [&"LightsRoom1"]
	safe.pattern_id = &"entity_check_pattern"
	safe.open_id = &"entity_check_safe_open"
	safe.looks_every = 100000.0
	safe._look_left = 100000.0
	_level.add_child(safe)
	_entity.lights_out_burst_chance = 0.0
	await _frames(3)
	var spared: bool = EntityLamps.counts_for_safe(ceiling) and out.pick() == null
	safe.is_open = true
	var clicks: Array[int] = [0]
	wall.flipped.connect(func(_on: bool) -> void: clicks[0] += 1)
	gone.clear()
	_entity.put_light_out()
	await _frames(20)
	var by_wall: bool = clicks[0] == 1 and gone.size() == 1 and not ceiling.is_on and not wall.is_room_on()
	wall.interact(_player)
	_say(spared, "lights out: a room that counts for a safe that is still shut is left alone")
	_say(by_wall and ceiling.is_lit(), "lights out: a ceiling light goes out by its wall switch, which clicks once and works again")
	ceiling.set_on(false)
	safe.queue_free()
	# Not in a hunt, and nothing with none lit.
	_entity.lights_out_burst_chance = 0.2
	lamps[1].set_on(true)
	out.pressure = 1.0
	_entity.state = Entity.State.SEARCH
	gone.clear()
	await _frames(60)
	var in_hunt: bool = gone.is_empty() and lamps[1].is_lit()
	_entity.fade_away()
	lamps[1].set_on(false)
	_lamp.set_on(false)
	out.pressure = 0.5
	await _frames(120)
	_say(in_hunt and is_equal_approx(out.pressure, 0.5), "lights out: nothing in a hunt, and no time goes by while the house is dark")
	_entity.light_switched_off.disconnect(note)
	_entity.uses_lights_out = false
	_entity.uses_house = false
	out.pressure = 0.0
	for room: Node3D in rooms:
		room.queue_free()
	_lamp.repair()
	await _frames(3)


func _bulb_lamp(lamp_name: String, at: Vector3, path: String = "res://scenes/props/lights/table_lamp.tscn") -> LightFixture:
	var lamp: LightFixture = (load(path) as PackedScene).instantiate()
	lamp.name = lamp_name
	lamp.position = at
	_level.add_child(lamp)
	return lamp


## Counts what pick() takes in so many tries: {lamp: times}, and "near" for the ones the player stands in the light of.
func _bulb_picks(tries: int) -> Dictionary:
	var counts: Dictionary = {"near": 0, "none": 0}
	for _try: int in tries:
		var lamp: LightFixture = _entity._bulbs.pick()
		if lamp == null:
			counts["none"] += 1
			continue
		counts[lamp] = counts.get(lamp, 0) + 1
		if _entity._bulbs.is_near(lamp):
			counts["near"] += 1
	return counts


## Lets the time to the next bulb run out and says which one burst, or null.
func _bulb_bursts_within(seconds: float) -> LightFixture:
	var burst: Array[LightFixture] = []
	var note: Callable = func(lamp: LightFixture, _seen: bool) -> void: burst.append(lamp)
	_entity.bulb_burst.connect(note)
	for _frame: int in roundi(seconds * 60.0):
		await get_tree().physics_frame
		if not burst.is_empty():
			break
	_entity.bulb_burst.disconnect(note)
	return null if burst.is_empty() else burst[0]


func _check_bulbs() -> void:
	var bulbs: EntityBulbs = _entity._bulbs
	var at := Vector3(8, 0, 20)
	await _place(at, Vector3(20, 0, 20), Entity.State.GONE)
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0
	_lamp.repair()
	_lamp.set_on(true)
	# Two near the player on the ground floor, two elsewhere on it, two upstairs, one in the cellar.
	var near_two: LightFixture = _bulb_lamp("BulbNear", Vector3(10, 0.8, 22))
	var far_one: LightFixture = _bulb_lamp("BulbFarOne", Vector3(40, 0.8, 8))
	var far_two: LightFixture = _bulb_lamp("BulbFarTwo", Vector3(52, 0.8, 22))
	var up_one: LightFixture = _bulb_lamp("BulbUpOne", Vector3(14, 5.6, 2))
	var up_two: LightFixture = _bulb_lamp("BulbUpTwo", Vector3(40, 5.6, 8))
	var cellar: LightFixture = _bulb_lamp("BulbCellar", Vector3(8, -2.0, 20))
	var tv: LightFixture = _bulb_lamp("BulbTv", Vector3(30, 0, 30), "res://scenes/props/furniture/living/tv_stand.tscn")
	var fridge: LightFixture = _bulb_lamp("BulbFridge", Vector3(34, 0, 30), "res://scenes/props/furniture/kitchen/fridge.tscn")
	near_two.set_on(true)
	_look_at(_lamp.global_position)
	await _frames(5)
	var ours: Array[LightFixture] = [_lamp, near_two, far_one, far_two, up_one, up_two, cellar]
	var others: int = 0
	for node: Node in get_tree().get_nodes_in_group(LightFixture.GROUP):
		if not ours.has(node as LightFixture) and node != tv and node != fridge:
			others += 1
	_say(others == 0, "bulbs: the only lights in this level are the ones of this check (%d others)" % others)
	_say(bulbs.is_near(_lamp) and bulbs.is_near(near_two) and not bulbs.is_near(far_one) and not bulbs.is_near(far_two) and not bulbs.is_near(up_one) and not bulbs.is_near(cellar),
			"bulbs: the player stands in the light of two lamps and of no other")
	_say(bulbs.floor_of(cellar) == 0 and bulbs.floor_of(_lamp) == 1 and bulbs.floor_of(far_one) == 1 and bulbs.floor_of(up_one) == 2,
			"bulbs: the floors are told apart by height: cellar, ground floor, upstairs")
	# The time from one to the next.
	var least: float = INF
	var most: float = 0.0
	for _roll: int in 400:
		var wait: float = bulbs.next_wait()
		least = minf(least, wait)
		most = maxf(most, wait)
	_say(least >= 360.0 and most <= 600.0 and most - least > 200.0, "bulbs: 6 to 10 minutes from one to the next (%.0f to %.0f s in 400 rolls)" % [least, most])
	_say(bulbs.wait_left >= 0.0 and bulbs.wait_left <= 600.0, "bulbs: the first one is that far off too (%.0f s)" % bulbs.wait_left)
	# Off for all the other parts: nothing counts, nothing bursts.
	bulbs.wait_left = 0.5
	var none: LightFixture = await _bulb_bursts_within(2.0)
	_say(none == null and is_equal_approx(bulbs.wait_left, 0.5), "bulbs: with Uses Bulb Bursts off the time stands still and nothing bursts")
	_entity.uses_bulb_bursts = true
	_entity.uses_house = true
	_entity.house_sanity_below = 0.0
	# Which ones may burst.
	var free: Array[LightFixture] = bulbs.free_bulbs()
	_say(free.size() == 6 and not free.has(cellar) and not free.has(tv) and not free.has(fridge),
			"bulbs: six of them may burst: not the only bulb in the cellar, not the TV, not the fridge (%d)" % free.size())
	var counts: Dictionary = _bulb_picks(400)
	_say(counts["near"] > 65 and counts["near"] < 135 and counts["none"] == 0,
			"bulbs: about 1 time in 4 it is one whose light the player stands in (%d of 400)" % counts["near"])
	_say(counts.get(cellar, 0) == 0 and counts.get(tv, 0) == 0 and counts.get(fridge, 0) == 0, "bulbs: never the last bulb in the cellar, the TV or the fridge in 400 picks")
	_say(counts.get(far_one, 0) > 30 and counts.get(far_two, 0) > 30 and counts.get(up_one, 0) > 30 and counts.get(up_two, 0) > 30,
			"bulbs: the others are spread over the rest of the house, upstairs too (%d, %d, %d, %d)" % [counts.get(far_one, 0), counts.get(far_two, 0), counts.get(up_one, 0), counts.get(up_two, 0)])
	# Lit or not makes no difference.
	_say(not far_one.is_lit() and counts.get(far_one, 0) > 0, "bulbs: a lamp that is switched off can burst as well")
	# The lamp it hides in.
	_entity._presence.hide_in(_lamp)
	counts = _bulb_picks(400)
	_say(_entity._presence.hiding_lamp() == _lamp and counts.get(_lamp, 0) == 0 and counts["near"] > 65, "bulbs: never the lamp it hides in (%d near ones, all the other lamp)" % counts["near"])
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0
	# What the house leaves alone.
	far_one.add_to_group(EntityHouse.LEFT_ALONE_GROUP)
	_entity.house_leaves_alone = ["BulbUpOne"]
	counts = _bulb_picks(400)
	_say(counts.get(far_one, 0) == 0 and counts.get(up_one, 0) == 0 and counts.get(far_two, 0) > 0,
			"bulbs: never one in the group house_leaves_alone or named in House Leaves Alone")
	far_one.remove_from_group(EntityHouse.LEFT_ALONE_GROUP)
	_entity.house_leaves_alone = []
	# The time runs out.
	bulbs.wait_left = 1.0
	_entity._mind.sanity = 1.0
	none = await _bulb_bursts_within(0.8)
	_say(none == null, "bulbs: none before its time")
	var seen_flags: Array[bool] = []
	var note: Callable = func(_l: LightFixture, seen: bool) -> void: seen_flags.append(seen)
	_entity.bulb_burst.connect(note)
	var first: LightFixture = await _bulb_bursts_within(1.0)
	_say(first != null and first.is_broken and ours.has(first) and first != cellar, "bulbs: then one bursts by itself, with the player's sanity at 100%%: %s" % (String(first.name) if first != null else "none"))
	_say(bulbs.wait_left >= 360.0 and bulbs.wait_left <= 600.0, "bulbs: and the next is 6 to 10 minutes off again (%.0f s)" % bulbs.wait_left)
	_say(seen_flags.size() == 1 and first != null and seen_flags[0] == (first == _lamp or first == near_two), "bulbs: the signal says whether the player stood in its light")
	var fitting: BulbKeeper = get_tree().get_first_node_in_group(BulbKeeper.GROUP) as BulbKeeper
	_say(fitting != null and first != null and fitting.blown().has(String(_level.get_path_to(first))), "bulbs: which bulb is blown is kept for when the level starts again")
	# Asked for by name.
	if first == up_two:
		up_two.repair()
	seen_flags.clear()
	bulbs.wait_left = 400.0
	_say(_entity.burst_bulb(up_two), "bulbs: burst_bulb(lamp) asks for one")
	var asked: LightFixture = await _bulb_bursts_within(1.0)
	_say(asked == up_two and up_two.is_broken and seen_flags == [false], "bulbs: the lamp asked for bursts at once, unseen upstairs")
	near_two.repair()
	near_two.set_on(true)
	seen_flags.clear()
	_entity.burst_bulb(near_two)
	await _bulb_bursts_within(1.0)
	_say(near_two.is_broken and seen_flags == [true], "bulbs: one beside the player bursts seen")
	_entity.bulb_burst.disconnect(note)
	for lamp: LightFixture in ours:
		lamp.repair()
	await _frames(2)
	var still_kept: int = 0
	for lamp: LightFixture in ours:
		if fitting != null and fitting.blown().has(String(_level.get_path_to(lamp))):
			still_kept += 1
	_say(fitting != null and still_kept == 0, "bulbs: with every bulb put right none of them is kept as blown")
	# Never in a hunt: the time waits.
	near_two.set_on(false)
	_lamp.set_on(false)
	await _place(at, Vector3(30, 0, 20), Entity.State.WANDER)
	bulbs.wait_left = 0.5
	none = await _bulb_bursts_within(3.0)
	_say(none == null and is_equal_approx(bulbs.wait_left, 0.5) and _entity.is_physical, "bulbs: while it has a body nothing bursts and the time waits")
	_say(_entity.burst_bulb(far_one), "bulbs: one can be asked for in a hunt")
	none = await _bulb_bursts_within(1.0)
	_say(none == null and not far_one.is_broken, "bulbs: it does not burst while the hunt is on")
	_entity.fade_away()
	_entity._state_time = -100000.0
	var after: LightFixture = await _bulb_bursts_within(2.0)
	_say(after == far_one, "bulbs: when the hunt is over it does")
	far_one.repair()
	# A story moment that turned the house off.
	_entity.uses_house = false
	bulbs.wait_left = 0.5
	none = await _bulb_bursts_within(2.0)
	_say(none == null and bulbs.wait_left == 0.0, "bulbs: with Uses House off (a story moment) the time goes by but the bulb waits")
	_entity.can_haunt = false
	_say(not _entity.burst_bulb(far_two), "bulbs: with Can Haunt off none can be asked for")
	bulbs.wait_left = 0.5
	none = await _bulb_bursts_within(2.0)
	_say(none == null and is_equal_approx(bulbs.wait_left, 0.5), "bulbs: with Can Haunt off the time stands still and nothing bursts")
	_entity.can_haunt = true
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0
	_entity.uses_house = true
	bulbs.wait_left = 0.0
	after = await _bulb_bursts_within(2.0)
	_say(after != null, "bulbs: back on, the one that was due bursts")
	for lamp: LightFixture in ours:
		lamp.repair()
	# Down to the last bulb on every floor.
	up_one.pop()
	far_one.pop()
	far_two.pop()
	near_two.pop()
	counts = _bulb_picks(100)
	_say(counts["none"] == 100, "bulbs: with one working bulb left on each floor none bursts (%d of 100 picks gave none)" % counts["none"])
	bulbs.wait_left = 0.2
	none = await _bulb_bursts_within(1.5)
	_say(none == null and not _lamp.is_broken and not up_two.is_broken and not cellar.is_broken and bulbs.wait_left > 0.0, "bulbs: and it is tried again a little later")
	# A new bulb.
	_entity._lamps.add_wear(near_two, 0.6)
	near_two.repair()
	near_two.set_on(true)
	await _frames(10)
	_say(not near_two.is_broken and near_two.is_lit() and not fitting.blown().has(String(_level.get_path_to(near_two))), "bulbs: a mended light works again and is no longer kept as blown")
	_say(_entity._lamps.wear_of(near_two) == 0.0, "bulbs: the new bulb is fresh: nothing of the old one's wear from holding it is left")
	_say(bulbs.free_bulbs().has(near_two) and bulbs.free_bulbs().has(_lamp), "bulbs: with two working on that floor again, either may burst")
	_say(_entity._presence.hide_in(near_two), "bulbs: it can hide in a lamp with a new bulb")
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0
	Inventory.clear()
	_entity.uses_bulb_bursts = false
	_entity.uses_house = false
	_entity.house_sanity_below = 0.85
	for lamp: LightFixture in [near_two, far_one, far_two, up_one, up_two, cellar, tv, fridge]:
		lamp.queue_free()
	_lamp.repair()
	_lamp.set_on(false)
	await _frames(3)


func _check_bulbs_after_death() -> void:
	Progress.clear()
	get_tree().change_scene_to_file(_scene)
	await _frames(10)
	var entity: Entity = get_tree().current_scene.get_node("Entity")
	await entity.get_node("Navigation").ready_to_walk
	await _frames(5)
	var per_floor: Dictionary[int, int] = {}
	var all: Array[LightFixture] = []
	for node: Node in get_tree().get_nodes_in_group(LightFixture.GROUP):
		var lamp: LightFixture = node as LightFixture
		if lamp != null and BulbKeeper.takes_bulb(lamp) and not lamp.is_broken:
			per_floor[entity._bulbs.floor_of(lamp)] = per_floor.get(entity._bulbs.floor_of(lamp), 0) + 1
			all.append(lamp)
	print("bulbs: lights that take a bulb in the level: cellar %d, ground floor %d, upstairs %d" % [per_floor.get(0, 0), per_floor.get(1, 0), per_floor.get(2, 0)])
	_say(all.size() >= 4, "bulbs: the level as placed has lights that can burst (%d)" % all.size())
	if all.size() < 4:
		return
	# Three burst by themselves, and the player fits a new bulb in one of them.
	var burst: Array[LightFixture] = []
	entity.bulb_burst.connect(func(lamp: LightFixture, _seen: bool) -> void: burst.append(lamp))
	for round_number: int in 3:
		entity._bulbs.wait_left = 0.0
		if round_number == 2:
			# The last one is a lamp the player can reach to put a new bulb in.
			entity._bulbs.wait_left = 1000.0
			for lamp: LightFixture in all:
				if lamp.scene_file_path.contains("table_lamp") or lamp.scene_file_path.contains("floor_lamp"):
					if not lamp.is_broken:
						entity.burst_bulb(lamp)
						break
		for _frame: int in 120:
			await get_tree().physics_frame
			if burst.size() > round_number:
				break
	_say(burst.size() == 3 and burst[0] != burst[1] and burst[1] != burst[2] and burst[0] != burst[2], "bulbs: three bulbs burst by themselves in the placed level (%d)" % burst.size())
	if burst.size() < 3:
		return
	var level: Node = get_tree().current_scene
	var paths: Array[NodePath] = []
	for lamp: LightFixture in burst:
		paths.append(level.get_path_to(lamp))
	var fitting: BulbKeeper = get_tree().get_first_node_in_group(BulbKeeper.GROUP) as BulbKeeper
	# With the use key, as the player does it.
	Inventory.bag.add(load("res://resources/items/light_bulb.tres") as Item)
	var user: PlayerController = level.get_node("Player")
	burst[2].interact(user)
	await _frames(10)
	_say(not burst[2].is_broken and not fitting.blown().has(String(paths[2])), "bulbs: a spare bulb put in with the use key: the light is no longer kept as blown")
	_say(not burst[2].is_broken and fitting.blown().size() == 2, "bulbs: one of them gets a new bulb, two stay blown")
	entity._catch()
	await get_tree().create_timer(3.5).timeout
	await _frames(30)
	var again: Entity = get_tree().current_scene.get_node_or_null("Entity") if get_tree().current_scene != null else null
	if again != null and not again._navigation.is_ready:
		await again._navigation.ready_to_walk
	await _frames(5)
	level = get_tree().current_scene
	var kept: bool = again != null and not is_instance_valid(entity)
	var states: Array[bool] = []
	if kept:
		for path: NodePath in paths:
			var lamp: LightFixture = level.get_node_or_null(path) as LightFixture
			states.append(lamp != null and lamp.is_broken)
	_say(kept and states == [true, true, false], "bulbs: after dying the two are still blown and the fitted one still works (%s)" % str(states))
	var broken: int = 0
	for node: Node in get_tree().get_nodes_in_group(LightFixture.GROUP):
		if (node as LightFixture).is_broken:
			broken += 1
	_say(broken == 2, "bulbs: and no other bulb is blown (%d blown)" % broken)
	Progress.clear()
	Inventory.clear()
	get_tree().change_scene_to_file(_scene)
	await _frames(10)
	var fresh: Entity = get_tree().current_scene.get_node("Entity")
	await fresh.get_node("Navigation").ready_to_walk
	await _frames(5)
	broken = 0
	for node: Node in get_tree().get_nodes_in_group(LightFixture.GROUP):
		if (node as LightFixture).is_broken:
			broken += 1
	_say(broken == 0, "bulbs: a new game has every bulb working again (%d blown)" % broken)

## Shows the eyes somewhere, trying up to so many times. False when no place was found.
func _eyes_shown(calls: int = 400) -> bool:
	for _call: int in calls:
		if _entity._presence._show_eyes():
			return true
	return false


func _eyes_away() -> void:
	_entity._presence.leave()
	_entity._presence._stay_left = 100000.0


## The eyes in the dark: far off, only in real dark, gone the instant light falls on them.
func _check_eyes() -> void:
	var presence: EntityPresence = _entity._presence
	var eyes: Node3D = _entity.get_node("Presence/Eyes")
	var lit_at: Array[Vector3] = []
	var note: Callable = func(at: Vector3) -> void: lit_at.append(at)
	_entity.eyes_lit.connect(note)
	_entity._presence.lamp_wait_left = 100000.0
	_lamp.set_on(false)
	_player.flashlight._set_on(false)
	_eyes_away()
	# Three lit lamps about the ground floor, and the eyes asked for from six places.
	var lamps: Array[LightFixture] = []
	for at: Vector3 in [Vector3(8, 0.8, 20), Vector3(30, 0.8, 5), Vector3(47, 0.8, 9)]:
		var lamp: LightFixture = _bulb_lamp("EyesLamp%d" % lamps.size(), at)
		lamp.set_on(true)
		lamps.append(lamp)
	await _frames(3)
	var shown: int = 0
	var asked: int = 0
	var nearest: float = INF
	var furthest: float = 0.0
	var in_lamp_light: int = 0
	var in_beam: int = 0
	var in_view: int = 0
	var behind_wall: int = 0
	var with_beam: int = 0
	for stand: Vector3 in [Vector3(28.5, 0.0, 22.0), Vector3(8, 0, 14), Vector3(19.7, 0, 5.8), Vector3(30, 0, 9), Vector3(44, 0, 9), Vector3(14, 4.85, 6.5)]:
		_player.global_position = stand
		_player.velocity = Vector3.ZERO
		_look_at(stand + Vector3(0, 1.6, -5))
		for round_number: int in 2:
			# The second time round the flashlight is on: it only matters where its beam falls.
			_player.flashlight._set_on(round_number == 1)
			_player.flashlight.charge = 1.0
			await _frames(20)
			for _call: int in 60:
				asked += 1
				if not presence._show_eyes():
					continue
				shown += 1
				with_beam += round_number
				var at: Vector3 = presence.global_position
				var distance: float = at.distance_to(_entity.player_eyes())
				nearest = minf(nearest, distance)
				furthest = maxf(furthest, distance)
				for lamp: LightFixture in lamps:
					if lamp.light.global_position.distance_to(at) < lamp.reach and _entity._senses.lamp_reaches(lamp.light.global_position, at + Vector3.DOWN * 0.9):
						in_lamp_light += 1
				if _entity._senses.is_light_on(at, 45.0, _entity.light_angle, _entity.light_weakest_charge, true):
					in_beam += 1
				if _player.get_node("Head/Camera").is_position_in_frustum(at):
					in_view += 1
				if not _entity._senses.is_clear_through_glass(_entity.player_eyes(), at):
					behind_wall += 1
				_eyes_away()
	_player.flashlight._set_on(false)
	print("eyes: shown %d times in %d askings from six places (%d of them with the flashlight on), %.1f to %.1f m off" % [shown, asked, with_beam, nearest, furthest])
	_say(shown >= 40, "eyes: they find places to show in the dark house (%d in %d askings)" % [shown, asked])
	_say(nearest >= _entity.eyes_least_distance and furthest <= _entity.eyes_most_distance + 0.5,
			"eyes: never nearer than %.0f m and never further than %.0f m (%.1f to %.1f m)" % [_entity.eyes_least_distance, _entity.eyes_most_distance, nearest, furthest])
	_say(in_lamp_light == 0, "eyes: never where a lit lamp's light reaches (%d)" % in_lamp_light)
	_say(in_beam == 0 and with_beam > 0, "eyes: with the flashlight on they still show, but never in its beam (%d shown, %d in the beam)" % [with_beam, in_beam])
	_say(in_view == 0 and behind_wall == 0, "eyes: always out of view at first, with nothing but perhaps a window in between (%d in view, %d behind something)" % [in_view, behind_wall])
	for lamp: LightFixture in lamps:
		lamp.queue_free()
	await _frames(3)
	# Watched in the dark they cost sanity, as before.
	_player.global_position = Vector3(28.5, 0.0, 22.0)
	_look_at(_player.global_position + Vector3(0, 1.6, -5))
	await _frames(20)
	var found: bool = _eyes_shown()
	_say(found and presence.gaze <= 0.0 and eyes.visible, "eyes: two points turn up in the dark, not where the player is looking")
	if not found:
		_entity.eyes_lit.disconnect(note)
		return
	var first_place: Vector3 = presence.global_position
	_entity._mind.sanity = 0.9
	await _frames(30)
	var unwatched: float = 0.9 - _entity.get_sanity()
	_look_at(first_place)
	_entity._mind.sanity = 0.9
	await _frames(30)
	var watched: float = 0.9 - _entity.get_sanity()
	_say(presence.place == EntityPresence.Place.EYES and presence.gaze > 0.0 and watched > unwatched + 0.001,
			"eyes: watched in the dark from %.0f m they cost sanity (%.2f%% in half a second, %.2f%% for the dark alone)" % [first_place.distance_to(_entity.player_eyes()), watched * 100.0, unwatched * 100.0])
	var size: float = eyes.scale.x * 0.04 / first_place.distance_to(_entity.player_eyes())
	_say(absf(size - 0.01) < 0.0005, "eyes: from there they are as big on screen as from 4 m (%.1f pixels wide each at 1080p)" % (size * 540.0 / tan(deg_to_rad(35.0))))
	# The flashlight's beam on them: gone that instant, and that step costs nothing.
	_log.clear()
	lit_at.clear()
	_player.flashlight._set_on(true)
	_player.flashlight.charge = 1.0
	var lit_frame: int = -1
	var gone_frame: int = -1
	var sanity_when_lit: float = 0.0
	for frame: int in 120:
		if presence.place != EntityPresence.Place.EYES:
			gone_frame = frame
			break
		if lit_frame < 0 and not presence.is_dark_at(presence.global_position):
			lit_frame = frame
			sanity_when_lit = _entity.get_sanity()
		await get_tree().physics_frame
	_say(lit_frame >= 0 and gone_frame >= 0 and gone_frame - lit_frame <= 1,
			"eyes: the flashlight's beam on them and they are gone in the same step (beam on them at step %d, gone at step %d)" % [lit_frame, gone_frame])
	_say(not eyes.visible and presence.place == EntityPresence.Place.NOWHERE and not _log.has("shuffled"), "eyes: gone at once, without darting off first")
	_say(lit_at.size() == 1 and lit_at[0].distance_to(first_place) < 0.01, "eyes: the signal eyes_lit says where they were")
	_say(_entity.get_sanity() >= sanity_when_lit, "eyes: the step the light falls on them costs no sanity")
	# Not back at once.
	_say(presence._stay_left >= _entity.jump_shortest and presence._stay_left <= _entity.jump_longest,
			"eyes: they are away for the usual %.0f to %.0f s (%.1f s)" % [_entity.jump_shortest, _entity.jump_longest, presence._stay_left])
	var back_early: bool = false
	for _frame: int in roundi(_entity.jump_shortest * 60.0) - 5:
		back_early = back_early or presence.place == EntityPresence.Place.EYES
		await get_tree().physics_frame
	_say(not back_early, "eyes: not back before that time is over")
	var back: bool = false
	for _frame: int in 60 * 90:
		_player.flashlight.charge = 1.0
		if presence.place == EntityPresence.Place.EYES:
			back = true
			break
		await get_tree().physics_frame
	_say(back and presence.global_position.distance_to(first_place) > 1.0 and presence.is_dark_at(presence.global_position),
			"eyes: later they are back somewhere else in the dark, with the flashlight still on")
	_player.flashlight._set_on(false)
	# A house light that reaches them does the same.
	for kind: String in ["res://scenes/props/lights/table_lamp.tscn", "res://scenes/props/furniture/living/tv_stand.tscn"]:
		_eyes_away()
		_look_at(_player.global_position + Vector3(0, 1.6, -5))
		await _frames(10)
		var place: Vector3 = Vector3.INF
		var light: LightFixture
		# Not where the nearest floor is round a corner or behind a wall from them: there its
		# light does not reach them, and they are right to stay.
		for _try: int in 20:
			if not _eyes_shown():
				break
			var at_eyes: Vector3 = presence.global_position
			# On the way to them, 1.5 m short, with its front toward them.
			var way: Vector3 = ((at_eyes - _entity.player_eyes()) * Vector3(1, 0, 1)).normalized()
			light = _bulb_lamp("EyesLight", _entity._navigation.closest(at_eyes - way * 1.5), kind)
			light.rotation.y = atan2(way.x, way.z)
			light.set_on(false)
			await _frames(2)
			var ray := PhysicsRayQueryParameters3D.create(light.light.global_position, at_eyes, 1)
			var own: Array[RID] = []
			for body: Node in light.find_children("*", "CollisionObject3D", true, false):
				own.append((body as CollisionObject3D).get_rid())
			var whole: Node = light
			if whole is CollisionObject3D:
				own.append((whole as CollisionObject3D).get_rid())
			ray.exclude = own
			var is_clear: bool = _player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
			if is_clear:
				place = at_eyes
				break
			light.queue_free()
			_eyes_away()
			await _frames(2)
		if place == Vector3.INF:
			_say(false, "eyes: a place to show them for the light of %s" % kind.get_file())
			continue
		lit_at.clear()
		_log.clear()
		light.set_on(false)
		await _frames(5)
		var still_there: bool = presence.place == EntityPresence.Place.EYES
		light.set_on(true)
		await _frames(2)
		_say(still_there and presence.place == EntityPresence.Place.NOWHERE and not eyes.visible and lit_at.size() == 1 and not _log.has("shuffled"),
				"eyes: a %s switched on beside them (not before) and they are gone within two steps" % ("lamp" if light is not Television else "TV"))
		var near_light: int = 0
		var any: int = 0
		for _call: int in 200:
			if presence._show_eyes():
				any += 1
				# In its light: within its reach, in front of it when it shines one way, nothing in between.
				var shown_at: Vector3 = presence.global_position
				var from_light: Vector3 = shown_at - light.light.global_position
				var in_front: bool = not light.light is SpotLight3D or rad_to_deg((-light.light.global_basis.z).angle_to(from_light)) <= (light.light as SpotLight3D).spot_angle
				if from_light.length() < light.reach and in_front and _entity._senses.lamp_reaches(light.light.global_position, shown_at + Vector3.DOWN * 0.9):
					near_light += 1
				_eyes_away()
		_say(near_light == 0, "eyes: and they do not show in its light while it is lit (%d of %d)" % [near_light, any])
		light.queue_free()
		await _frames(2)
	# Walked up to, they dart off as they always did when looked at too long.
	_eyes_away()
	_look_at(_player.global_position + Vector3(0, 1.6, -5))
	await _frames(10)
	if _eyes_shown():
		_log.clear()
		var place: Vector3 = presence.global_position
		var toward: Vector3 = (place - _entity.player_eyes()).normalized()
		_player.global_position += toward * (place.distance_to(_entity.player_eyes()) - _entity.eyes_least_distance * 0.5 + 0.5) * Vector3(1, 0, 1)
		_look_at(place)
		await _frames(4)
		_say(_log.has("shuffled"), "eyes: come within %.0f m and they dart off" % (_entity.eyes_least_distance * 0.5))
		await _frames(40)
	_eyes_away()
	_player.global_position = Vector3(28.5, 0.0, 22.0)
	_look_at(_player.global_position + Vector3(0, 1.6, -5))
	await _frames(10)
	if _eyes_shown():
		_log.clear()
		for _frame: int in 60 * 5:
			if _log.has("shuffled"):
				break
			_look_at(presence.global_position)
			await get_tree().physics_frame
		_say(_log.has("shuffled"), "eyes: looked at for %.1f s in the dark they dart off" % _entity.eyes_look_seconds)
		await _frames(40)
	_entity.eyes_lit.disconnect(note)
	presence.leave()


## How often the house as it is furnished offers a dark place far enough off.
func _check_eyes_in_placed_house() -> void:
	Progress.clear()
	get_tree().change_scene_to_file(_scene)
	await _frames(10)
	var entity: Entity = get_tree().current_scene.get_node("Entity")
	await entity.get_node("Navigation").ready_to_walk
	await _frames(5)
	for off: String in ["uses_figure", "uses_follower", "uses_house", "uses_stalker", "uses_bulb_bursts", "uses_lights_out", "can_hunt", "copies_furniture"]:
		entity.set(off, false)
	var player: PlayerController = get_tree().current_scene.get_node("Player")
	player.flashlight._set_on(false)
	var presence: EntityPresence = entity._presence
	var places: int = 0
	var at_once: int = 0
	var in_five_seconds: int = 0
	var nearest: float = INF
	for _place: int in 80:
		var stand: Vector3 = entity._navigation.random_point()
		if stand.y > 8.0:
			continue
		places += 1
		player.global_position = stand
		player.velocity = Vector3.ZERO
		presence.leave()
		presence._stay_left = 100000.0
		await _frames(3)
		for call: int in 10:
			if presence._show_eyes():
				nearest = minf(nearest, presence.global_position.distance_to(entity.player_eyes()))
				in_five_seconds += 1
				if call == 0:
					at_once += 1
				break
		presence.leave()
		presence._stay_left = 100000.0
	print("eyes: in the house as placed, from %d places where the player can stand: a place for them at the first asking from %d, within ten askings (5 s) from %d; nearest %.1f m" % [places, at_once, in_five_seconds, nearest])
	_say(in_five_seconds > 0 and nearest >= entity.eyes_least_distance, "eyes: the house as placed has dark places far enough off (from %d of %d places)" % [in_five_seconds, places])


# --- The rooms that change, and the slow one ---


## The level as placed, started afresh, with everything of the entity quiet that has a part
## of its own. With `clear` off what `Progress` holds stays, as on Continue.
func _placed_level(clear: bool = true) -> Entity:
	if clear:
		Progress.clear()
	get_tree().change_scene_to_file(_scene)
	await _frames(10)
	var entity: Entity = get_tree().current_scene.get_node("Entity")
	if not entity._navigation.is_ready:
		await entity._navigation.ready_to_walk
	await _frames(5)
	_quiet(entity)
	return entity


func _quiet(entity: Entity) -> void:
	entity.restart_when_caught = false
	entity.first_form_seconds = 100000.0
	entity._state_time = -100000.0
	entity.can_hunt = true
	entity.can_haunt = true
	entity.only_form = &"Crawler"
	entity.uses_tv = false
	entity.uses_figure = false
	entity.uses_follower = false
	entity.uses_stalker = false
	entity.uses_false_catch = false
	entity.uses_bulb_bursts = false
	entity.uses_lamp_standoff = false
	entity.uses_hiding_memory = false
	entity.uses_house = true
	entity.house_sanity_below = 0.0
	entity.uses_slow_one = false
	(entity.get_node("Forms/Crawler") as EntityCrawler).climbs_ceiling = false
	entity.uses_flashlight_lies = false
	entity._presence.leave()
	entity._presence._stay_left = 100000.0
	entity._presence._copy_left = 100000.0
	entity._changed_rooms.wait_left = 100000.0


func _put_player(player: PlayerController, at: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = at + Vector3.UP * 0.05


func _turn_player(player: PlayerController, point: Vector3) -> void:
	var head: Node3D = player.get_node("Head")
	var gap: Vector3 = point - head.global_position
	player.rotation.y = atan2(-gap.x, -gap.z)
	head.rotation.x = atan2(gap.y, Vector2(gap.x, gap.z).length())


## Everything that stands in a room: where each piece is, and which drawers are open.
func _room_state(rooms: EntityRooms, room: EntityRooms.Room) -> Dictionary:
	var state: Dictionary = {}
	for piece: Node3D in rooms._pieces(room.node):
		state[piece] = piece.global_transform
	for node: Node in get_tree().get_nodes_in_group(&"openables"):
		if room.node.is_ancestor_of(node):
			state[node] = node.get(&"is_open")
	return state


func _differences(before: Dictionary, after: Dictionary) -> Array:
	var changed: Array = []
	for key: Variant in before:
		var was: Variant = before[key]
		var now: Variant = after[key]
		if was is Transform3D:
			if not (was as Transform3D).is_equal_approx(now as Transform3D):
				changed.append(key)
		elif was != now:
			changed.append(key)
	return changed


## A walkable place in the room that lies furthest from this one.
func _far_from(entity: Entity, rooms: EntityRooms, room: EntityRooms.Room) -> Vector3:
	var best: Vector3 = Vector3.INF
	var far: float = 0.0
	for other: EntityRooms.Room in rooms._rooms:
		var spot: Vector3 = entity._navigation.closest(other.centre + Vector3.UP * 0.2)
		if spot.distance_to(other.centre) > 1.5 or rooms._room_at(spot + Vector3.UP * 0.5) != other:
			continue
		# On another floor if there is one: nothing of the room can be seen from there.
		var gap: float = spot.distance_to(room.centre) + (100.0 if absf(other.floor_y - room.floor_y) > 2.0 else 0.0)
		if gap > far:
			far = gap
			best = spot
	return best


## Asks for a change in one room and waits for it. Returns the seconds from the crash to
## the change, or -1 when nothing changed in `seconds`.
func _change_room(entity: Entity, room: Node3D, stage: int, seconds: float, events: Array) -> float:
	var rooms: EntityRooms = entity._changed_rooms
	events.clear()
	rooms.forget()
	rooms._queue.clear()
	rooms._try_left = 0.0
	entity.change_room(stage, room.name)
	var crashed_at: int = -1
	for frame: int in roundi(seconds * 60.0):
		await get_tree().physics_frame
		if crashed_at < 0 and events.has("crashed %s" % room.name):
			crashed_at = frame
		if events.has("changed %s %d" % [room.name, stage]):
			while rooms.is_checking():
				await get_tree().physics_frame
			await _frames(3)
			return (frame - crashed_at) / 60.0 if crashed_at >= 0 else 0.0
	rooms.forget()
	return -1.0


func _room_events(entity: Entity, events: Array) -> void:
	entity.room_crashed.connect(func(room: Node3D, _place: Vector3) -> void: events.append("crashed %s" % room.name))
	entity.room_changed.connect(func(room: Node3D, stage: int) -> void: events.append("changed %s %d" % [room.name, stage]))
	entity.room_entered_changed.connect(func(room: Node3D, stage: int) -> void: events.append("entered %s %d" % [room.name, stage]))


## Every way through the house that could be walked: the two sides of each door that is
## not locked, and a place in every room, all from the entrance hall.
func _ways(entity: Entity, rooms: EntityRooms) -> Dictionary:
	var navigation: EntityNavigation = entity._navigation
	var from: Vector3 = navigation.closest(Vector3(28.5, 0.0, 22.0))
	var ways: Dictionary = {}
	for door: Door in navigation.doors:
		if door.locked:
			continue
		var middle: Vector3 = door.global_position + door.global_basis.x.normalized() * door.width * 0.5
		for side: float in [-0.8, 0.8]:
			var spot: Vector3 = navigation.closest(middle + door.global_basis.z.normalized() * side)
			var points: PackedVector3Array = navigation.path(from, spot)
			ways["%s %+.1f" % [door.get_path(), side]] = spot.distance_to(middle) < 1.6 and not points.is_empty() and points[points.size() - 1].distance_to(spot) < 0.6
	for room: EntityRooms.Room in rooms._rooms:
		var spot: Vector3 = navigation.closest(room.centre + Vector3.UP * 0.2)
		var points: PackedVector3Array = navigation.path(from, spot)
		ways[String(room.node.name)] = spot.distance_to(room.centre) < 2.5 and not points.is_empty() and points[points.size() - 1].distance_to(spot) < 0.6
	return ways


func _check_rooms() -> void:
	var entity: Entity = await _placed_level()
	var level: Node = get_tree().current_scene
	var player: PlayerController = level.get_node("Player")
	var rooms: EntityRooms = entity._changed_rooms
	var events: Array = []
	_room_events(entity, events)
	entity._mind.sanity = 1.0
	await _frames(5)
	_say(rooms._find_rooms() and rooms._rooms.size() >= 10, "rooms: the level as placed has rooms with things in them (%d)" % rooms._rooms.size())
	if rooms._rooms.is_empty():
		return
	var homes: Dictionary = {}
	for room: EntityRooms.Room in rooms._rooms:
		print("rooms: %s is %.1f by %.1f m, %.1f high; in it %d chairs, %d other things to move, %d pictures, %d drawers and small doors" % [room.node.name, room.high.x - room.low.x, room.high.y - room.low.y, room.box.size.y - 0.1,
				rooms._of_kind(room, EntityRooms.Kind.CHAIR).size(), rooms._of_kind(room, EntityRooms.Kind.MOVABLE).size(), rooms._of_kind(room, EntityRooms.Kind.PICTURE).size(), rooms._openables(room).size()])
		for piece: Node3D in rooms._pieces(room.node):
			homes[String(level.get_node("Rooms").get_path_to(piece))] = piece.global_transform
	var ways_before: Dictionary = _ways(entity, rooms)
	var walked_before: int = ways_before.values().count(true)
	_say(walked_before >= ways_before.size() - 6 and walked_before > 30, "rooms: before anything changes it can walk to %d of %d doors and rooms" % [walked_before, ways_before.size()])
	# The time from one to the next, and the stage sanity gives.
	var least: float = INF
	var most: float = 0.0
	for _roll: int in 400:
		var wait: float = rooms.next_wait()
		least = minf(least, wait)
		most = maxf(most, wait)
	_say(least >= 240.0 and most <= 420.0 and most - least > 150.0, "rooms: 4 to 7 minutes from one room to the next (%.0f to %.0f s in 400 rolls)" % [least, most])
	_say(rooms.stage_for(1.0) == 0 and rooms.stage_for(0.86) == 0 and rooms.stage_for(0.85) == 1 and rooms.stage_for(0.61) == 1 and rooms.stage_for(0.6) == 2
			and rooms.stage_for(0.36) == 2 and rooms.stage_for(0.35) == 3 and rooms.stage_for(0.0) == 3,
			"rooms: sanity gives the stage: none above 85%, one thing to 60%, arranged to 35%, arranged for the player below")
	# The room looked at closely: chairs, a picture, a drawer, and the most wall to put
	# things against (some rooms of this house are open on three sides).
	var main_room: EntityRooms.Room = null
	var most_wall: int = 0
	for room: EntityRooms.Room in rooms._rooms:
		if rooms._of_kind(room, EntityRooms.Kind.CHAIR).size() >= 3 and not rooms._of_kind(room, EntityRooms.Kind.PICTURE).is_empty() and not rooms._openables(room).is_empty():
			var wall: int = 0
			var all: int = 0
			for index: int in 4:
				for sample: float in rooms._profile(room, index):
					all += 1
					if not is_nan(sample):
						wall += 1
			var chairs_here: int = rooms._of_kind(room, EntityRooms.Kind.CHAIR).size()
			if wall * 2 >= all and room.box.size.x < 24.0 and chairs_here > most_wall:
				most_wall = chairs_here
				main_room = room
	_say(main_room != null, "rooms: one room has three chairs or more, a picture and a drawer (%s)" % (main_room.node.name if main_room != null else &"none"))
	if main_room == null:
		return
	var away: Vector3 = _far_from(entity, rooms, main_room)
	_put_player(player, away)
	await _frames(10)
	# The switches, and a steady player.
	var stood_still: Array[String] = []
	for off: String in ["uses_changed_rooms", "uses_house", "can_haunt", "steady"]:
		entity._mind.sanity = 1.0 if off == "steady" else 0.5
		if off != "steady":
			entity.set(off, false)
		rooms.wait_left = 0.5
		events.clear()
		await _frames(150)
		if events.is_empty() and (is_equal_approx(rooms.wait_left, 0.5) or off == "steady"):
			stood_still.append(off)
		if off != "steady":
			entity.set(off, true)
		_quiet(entity)
	_say(stood_still.size() == 4, "rooms: nothing changes with Uses Changed Rooms, Uses House or Can Haunt off (the time stands still), nor for a player above 85%% %s" % [stood_still])
	# Never in a hunt: the time waits, and goes on afterwards.
	entity._mind.sanity = 0.8
	rooms.wait_left = 1.0
	events.clear()
	entity.take_form(&"Crawler")
	var formed: bool = false
	for _frame: int in 600:
		await get_tree().physics_frame
		if entity.state != Entity.State.GONE:
			formed = true
			break
	await _frames(240)
	var waited: bool = formed and rooms.wait_left > 0.9 and events.is_empty()
	entity.fade_away()
	entity._state_time = -100000.0
	entity._mind.sanity = 0.8
	_put_player(player, away)
	var came_after: bool = false
	for _frame: int in 60 * 40:
		await get_tree().physics_frame
		entity._mind.sanity = 0.8
		if not events.is_empty():
			came_after = true
			break
	_say(waited and came_after, "rooms: in a hunt the time to the next room stands still and nothing changes; afterwards it goes on (hunt %s, waited %s, changed after %s)" % [formed, waited, came_after])
	# That was the first one, by the clock: the crash first, the change after it, one thing.
	var first_room: Node3D = null
	for event: String in events:
		if event.begins_with("crashed "):
			first_room = level.get_node("Rooms").get_node(event.trim_prefix("crashed "))
	var first: EntityRooms.Room = null
	for room: EntityRooms.Room in rooms._rooms:
		if room.node == first_room:
			first = room
	if first != null:
		var before: Dictionary = _room_state(rooms, first)
		var same_until: bool = true
		var seconds: float = -1.0
		for frame: int in 60 * 30:
			await get_tree().physics_frame
			entity._mind.sanity = 0.8
			if events.has("changed %s 1" % first.node.name):
				seconds = frame / 60.0
				break
			same_until = same_until and _differences(before, _room_state(rooms, first)).is_empty()
		while rooms.is_checking():
			await get_tree().physics_frame
		var differ: Array = _differences(before, _room_state(rooms, first))
		_say(seconds > 0.0 and absf(seconds - entity.room_crash_seconds) < 0.7 and same_until and differ.size() == 1 and not rooms._is_player_near(first),
				"rooms: by the clock: the crash in %s, nothing touched for %.1f s, then one thing is off (%d: %s), the player %.0f m away" % [first.node.name, seconds, differ.size(), differ, player.global_position.distance_to(first.centre)])
		_say(entity.room_stage(first.node) == 1 and rooms.wait_left >= 240.0, "rooms: that room is at stage 1 and the next is 4 to 7 minutes off (%.0f s)" % rooms.wait_left)
	else:
		_say(false, "rooms: the first room that crashed is one of the level's %s" % [events])
	rooms.wait_left = 100000.0
	# Never with the player in the room, and never where they could see it.
	entity._mind.sanity = 1.0
	_put_player(player, entity._navigation.closest(main_room.centre))
	await _frames(10)
	var inside: float = await _change_room(entity, main_room.node, 2, 8.0, events)
	_say(inside < 0.0 and entity.room_stage(main_room.node) == 0, "rooms: the room the player stands in never changes (asked for 8 s)")
	# From a place outside it with its doors open, where a chair can be seen.
	for door: Door in entity._navigation.doors:
		if not door.locked and main_room.box.grow(0.6).has_point(door.global_position + Vector3.UP * 0.5):
			door.place(door.open_angle, false)
	await _frames(10)
	var lookout: Vector3 = Vector3.INF
	var chairs: Array[Node3D] = rooms._of_kind(main_room, EntityRooms.Kind.CHAIR)
	for _try: int in 400:
		var spot: Vector3 = entity._navigation.random_point_near(main_room.centre, 14.0)
		if absf(spot.y - main_room.floor_y) > 0.5 or main_room.box.grow(entity.room_keep_away + 0.3).has_point(spot + Vector3.UP * 0.5):
			continue
		_put_player(player, spot)
		for chair: Node3D in chairs:
			if rooms._is_box_in_sight(rooms._bounds(chair), rooms._rids(chair)):
				lookout = spot
				break
		if lookout != Vector3.INF:
			break
	if lookout != Vector3.INF:
		# Looking the other way makes no difference: they could turn.
		_turn_player(player, lookout + (lookout - main_room.centre))
		await _frames(5)
		var seen: float = await _change_room(entity, main_room.node, 2, 10.0, events)
		_say(seen < 0.0 and entity.room_stage(main_room.node) == 0 and not rooms._is_player_near(main_room),
				"rooms: a room the player could see into never changes, even with their back to it (%.1f m from its middle, asked for 10 s)" % (lookout.distance_to(main_room.centre)))
	else:
		print("rooms: found no place outside %s from which a chair in it can be seen" % main_room.node.name)
	for door: Door in entity._navigation.doors:
		if not door.locked:
			door.place(0.0, false)
	# Stage 2, measured.
	_put_player(player, away)
	await _frames(10)
	var openables: Array[Node3D] = rooms._openables(main_room)
	var pictures: Array[Node3D] = rooms._of_kind(main_room, EntityRooms.Kind.PICTURE)
	var picture_homes: Dictionary = {}
	for picture: Node3D in pictures:
		picture_homes[picture] = picture.global_transform
	var chair_homes: Dictionary = {}
	for chair: Node3D in chairs:
		chair_homes[chair] = chair.global_transform
	var second: float = await _change_room(entity, main_room.node, 2, 30.0, events)
	var open_now: int = 0
	for openable: Node3D in openables:
		if openable.get(&"is_open") == true:
			open_now += 1
	var tilts: PackedFloat32Array = []
	for picture: Node3D in pictures:
		var home: Transform3D = picture_homes[picture]
		var now: Transform3D = picture.global_transform
		tilts.append(rad_to_deg(home.basis.x.signed_angle_to(now.basis.x, home.basis.z)))
	var same_tilt: bool = not tilts.is_empty()
	for tilt: float in tilts:
		same_tilt = same_tilt and absf(tilt - tilts[0]) < 0.1 and absf(absf(tilt) - entity.room_picture_tilt) < 0.1
	var row: Array[Node3D] = []
	for chair: Node3D in chairs:
		if not chair.global_transform.is_equal_approx(chair_homes[chair]):
			row.append(chair)
	# A row: all on one line, all facing the same way, each with the wall at its back.
	var in_line: bool = row.size() >= 2
	var walled: int = 0
	for chair: Node3D in row:
		var back: Vector3 = -chair.global_basis.z.normalized()
		var middle: Vector3 = chair.global_transform * rooms._local_bounds(chair).get_center()
		in_line = in_line and chair.global_basis.z.angle_to(row[0].global_basis.z) < 0.01 \
				and absf((middle + back * rooms._local_bounds(chair).size.z * 0.5 - row[0].global_transform * rooms._local_bounds(row[0]).get_center() - back * rooms._local_bounds(row[0]).size.z * 0.5).dot(back)) < 0.05
		var depth: float = rooms._local_bounds(chair).size.z * 0.5
		if not rooms._ray(Vector3(middle.x, main_room.floor_y + 0.45, middle.z), Vector3(middle.x, main_room.floor_y + 0.45, middle.z) + back * (depth + 0.3), rooms._rids(chair)).is_empty():
			walled += 1
	_say(second >= 0.0 and open_now >= openables.size() - 2 and open_now > 0 and same_tilt and in_line and walled == row.size(),
			"rooms: stage 2 in %s: of %d drawers and small doors %d open (all that have room to), all %d pictures crooked the same way (%s degrees), %d of %d chairs in one row with the wall behind them (%d)" % [main_room.node.name, openables.size(), open_now, pictures.size(), tilts, row.size(), chairs.size(), walled])
	# Stage 3, measured.
	var way_in: Vector3 = rooms._way_in(main_room)
	var third: float = await _change_room(entity, main_room.node, 3, 30.0, events)
	var movable: Array[Node3D] = rooms._free_to_move(main_room, [EntityRooms.Kind.CHAIR, EntityRooms.Kind.MOVABLE])
	var at_walls: int = 0
	var facing: int = 0
	var chairs_free: int = 0
	var middle_bare: bool = true
	for piece: Node3D in movable:
		var middle: Vector3 = piece.global_transform * rooms._local_bounds(piece).get_center()
		var to_wall: float = minf(minf(middle.x - main_room.low.x, main_room.high.x - middle.x), minf(middle.z - main_room.low.y, main_room.high.y - middle.z))
		if to_wall < 1.0:
			at_walls += 1
		if Vector2(middle.x - main_room.centre.x, middle.z - main_room.centre.z).length() < 1.0:
			middle_bare = false
		if rooms._kind(piece) == EntityRooms.Kind.CHAIR:
			chairs_free += 1
			var toward: Vector3 = (way_in - middle) * Vector3(1, 0, 1)
			if piece.global_basis.z.angle_to(toward) < deg_to_rad(3.0):
				facing += 1
	_say(third >= 0.0 and at_walls >= movable.size() * 3 / 4 and at_walls >= 6 and middle_bare and facing >= chairs_free / 2 and facing >= 2,
			"rooms: stage 3 in %s: %d of %d things that can be moved stand along the walls, the middle is bare (%s), %d of %d chairs face the way in" % [main_room.node.name, at_walls, movable.size(), middle_bare, facing, chairs_free])
	# The chairs turn to the player, but only the ones they are not looking at.
	var stand: Vector3 = entity._navigation.closest(main_room.centre)
	_put_player(player, stand)
	# Looking a way that has some of the chairs on screen and some behind.
	var one_wall: Vector3 = Vector3(main_room.low.x, main_room.floor_y + 1.5, stand.z)
	for turn: int in 12:
		one_wall = stand + Vector3.UP * 1.5 + Vector3.RIGHT.rotated(Vector3.UP, turn * TAU / 12.0) * 4.0
		_turn_player(player, one_wall)
		var on_screen: int = 0
		var all_chairs: int = 0
		for piece: Node3D in movable:
			if rooms._kind(piece) == EntityRooms.Kind.CHAIR:
				all_chairs += 1
				var middle: Vector3 = piece.global_transform * rooms._local_bounds(piece).get_center()
				if entity._senses.angle_from_view(Vector3(middle.x, main_room.floor_y, middle.z)) < entity.room_chair_turn_angle:
					on_screen += 1
		if on_screen >= 2 and all_chairs - on_screen >= 2:
			break
	# Held at once: a chair may turn the moment it is off the screen.
	rooms._turn_left = 100.0
	await _frames(5)
	var before_turn: Dictionary = {}
	for piece: Node3D in movable:
		before_turn[piece] = piece.global_transform
	var watched: Array[Node3D] = []
	var unwatched: Array[Node3D] = []
	for piece: Node3D in movable:
		if rooms._kind(piece) != EntityRooms.Kind.CHAIR:
			continue
		var middle: Vector3 = piece.global_transform * rooms._local_bounds(piece).get_center()
		if entity._senses.angle_from_view(Vector3(middle.x, main_room.floor_y, middle.z)) < entity.room_chair_turn_angle:
			watched.append(piece)
		else:
			unwatched.append(piece)
	rooms._turn_left = 0.0
	await _frames(120)
	var kept_still: int = 0
	var turned: int = 0
	for piece: Node3D in watched:
		if piece.global_transform.is_equal_approx(before_turn[piece]):
			kept_still += 1
	for piece: Node3D in unwatched:
		var middle: Vector3 = piece.global_transform * rooms._local_bounds(piece).get_center()
		if piece.global_basis.z.angle_to((player.global_position - middle) * Vector3(1, 0, 1)) < deg_to_rad(9.0):
			turned += 1
	_say(events.has("entered %s 3" % main_room.node.name) and kept_still == watched.size() and not unwatched.is_empty() and turned >= unwatched.size() - 1,
			"rooms: with the player in the middle, the %d chairs on screen stay as they are (%d) and %d of the %d behind them turn to face them" % [watched.size(), kept_still, turned, unwatched.size()])
	_turn_player(player, stand + (stand - one_wall) * Vector3(1, 0, 1) + Vector3.UP * 1.5)
	await _frames(120)
	var turned_after: int = 0
	for piece: Node3D in watched:
		var middle: Vector3 = piece.global_transform * rooms._local_bounds(piece).get_center()
		if piece.global_basis.z.angle_to((player.global_position - middle) * Vector3(1, 0, 1)) < deg_to_rad(9.0):
			turned_after += 1
	_say(turned_after >= watched.size() - 1, "rooms: when the player turns round, the ones that were on screen turn too (%d of %d)" % [turned_after, watched.size()])
	# Worse, never better.
	_put_player(player, away)
	await _frames(10)
	entity._mind.sanity = 1.0
	var better: float = await _change_room(entity, main_room.node, 1, 6.0, events)
	_say(better < 0.0 and entity.room_stage(main_room.node) == 3, "rooms: a room at stage 3 never goes back, whatever is asked and with sanity full")
	# Every room of the house, as far as it goes.
	var changes: int = 0
	var changed_rooms: Dictionary = {String(main_room.node.name): 3}
	var began: int = Time.get_ticks_msec()
	entity.room_crash_seconds = 0.5
	for stage: int in [3]:
		for room: EntityRooms.Room in rooms._rooms:
			if entity.room_stage(room.node) >= stage:
				continue
			_put_player(player, _far_from(entity, rooms, room))
			await _frames(3)
			if await _change_room(entity, room.node, stage, 4.0 + entity.room_crash_seconds, events) >= 0.0:
				changes += 1
				changed_rooms[room.node.name] = stage
	print("rooms: %d changes took %d ms, %d rooms are changed now, %d taken back" % [changes, Time.get_ticks_msec() - began, changed_rooms.size(), rooms.times_taken_back])
	entity.room_crash_seconds = 4.0
	_put_player(player, away)
	await _frames(30)
	var ways_after: Dictionary = _ways(entity, rooms)
	var shut: PackedStringArray = []
	for way: String in ways_before:
		if ways_before[way] and not ways_after[way]:
			shut.append(way)
	_say(changed_rooms.size() >= 28 and shut.is_empty(), "rooms: after %d more changes, with %d rooms changed, every door and room it could walk to can still be walked to (%d ways, shut: %s)" % [changes, changed_rooms.size(), walked_before, shut])
	# Nothing stands in anything else, or in a wall.
	var stuck: PackedStringArray = []
	var moved_pieces: int = 0
	for room: EntityRooms.Room in rooms._rooms:
		for piece: Node3D in rooms._pieces(room.node):
			var path: String = String(level.get_node("Rooms").get_path_to(piece))
			if piece.global_transform.is_equal_approx(homes[path]) or rooms._kind(piece) == EntityRooms.Kind.PICTURE:
				continue
			moved_pieces += 1
			var own: Array[RID] = rooms._rids(piece)
			own.append(player.get_rid())
			if not rooms._is_free(piece, piece.global_transform, own, []):
				stuck.append("%s (in %s) at %s home %s stage %d" % [path, _in_the_way(rooms, piece, own), piece.global_transform, homes[path], entity.room_stage(room.node)])
			# Still on its floor and inside its room.
			elif absf(piece.global_position.y - (homes[path] as Transform3D).origin.y) > 0.01 or not room.box.grow(0.3).has_point(piece.global_transform * rooms._local_bounds(piece).get_center()):
				stuck.append(path + " (out of its room)")
	_say(stuck.is_empty() and moved_pieces >= 20, "rooms: none of the %d pieces that were moved stands in another piece, in a wall or outside its room %s" % [moved_pieces, stuck])
	# Never a bed, a wardrobe or a lamp, never a piece with something on it.
	var wrong: PackedStringArray = []
	for path: String in homes:
		var piece: Node3D = level.get_node("Rooms").get_node(path)
		if piece.global_transform.is_equal_approx(homes[path]):
			continue
		var scene: String = piece.scene_file_path.get_file().get_basename()
		if not (entity.room_chairs.has(scene) or entity.room_movables.has(scene) or entity.room_pictures.has(scene)):
			wrong.append(path)
	_say(wrong.is_empty(), "rooms: only chairs, small pieces and pictures were moved: no bed, wardrobe, lamp or anything else %s" % [wrong])
	# A hunt still begins in the changed house.
	var hunted: bool = false
	entity.take_form(&"Crawler")
	for _frame: int in 900:
		await get_tree().physics_frame
		if entity.state != Entity.State.GONE:
			hunted = true
			break
	entity.fade_away()
	entity._state_time = -100000.0
	_say(hunted, "rooms: it still takes form for a hunt in the changed house")
	# The net under all of it: a change that shuts a way off is taken back.
	var closet: EntityRooms.Room = null
	var closet_door: Door = null
	for room: EntityRooms.Room in rooms._rooms:
		if room.box.size.x > 7.0 or room.box.size.z > 7.0 or absf(room.floor_y) > 0.5:
			continue
		var doors_here: Array[Door] = []
		for door: Door in entity._navigation.doors:
			if not door.locked and room.box.grow(0.5).has_point(door.global_position + Vector3.UP * 0.5):
				doors_here.append(door)
		if doors_here.size() == 1 and ways_after.get(String(room.node.name), false):
			closet = room
			closet_door = doors_here[0]
	var blocks: Array[Node3D] = []
	for room: EntityRooms.Room in rooms._rooms:
		for piece: Node3D in rooms._pieces(room.node):
			if piece.scene_file_path.get_file().get_basename() in ["dining_table", "sideboard", "sofa"] and blocks.size() < 2 and absf(room.floor_y) < 0.5:
				blocks.append(piece)
	if closet != null and blocks.size() == 2:
		_put_player(player, _far_from(entity, rooms, closet))
		await _frames(5)
		var leaf: Vector3 = closet_door.global_position + closet_door.global_basis.x.normalized() * closet_door.width * 0.5
		var inward: Vector3 = closet_door.global_basis.z.normalized()
		var were: Array[Transform3D] = [blocks[0].global_transform, blocks[1].global_transform]
		var wall_off := EntityRooms.Plan.new()
		for index: int in 2:
			var side: float = 1.0 if index == 0 else -1.0
			wall_off.moves[blocks[index]] = Transform3D(Basis(Vector3.UP, atan2(inward.x, inward.z)), Vector3(leaf.x, closet.floor_y, leaf.z) + inward * 1.1 * side)
		var stage_was: int = entity.room_stage(closet.node)
		var back_before: int = rooms.times_taken_back
		rooms._apply(closet, 3, wall_off)
		await _frames(5)
		while rooms.is_checking():
			await get_tree().physics_frame
		# The ways are worked out once more with the pieces back.
		for _frame: int in 1800:
			await get_tree().physics_frame
			if entity._navigation.builds_in >= entity._navigation.builds_asked():
				break
		await _frames(10)
		var ways_then: Dictionary = _ways(entity, rooms)
		shut = []
		for way: String in ways_before:
			if ways_before[way] and not ways_then[way]:
				shut.append(way)
		_say(rooms.times_taken_back == back_before + 1 and blocks[0].global_transform.is_equal_approx(were[0]) and blocks[1].global_transform.is_equal_approx(were[1]) and entity.room_stage(closet.node) == stage_was and shut.is_empty(),
				"rooms: a change that walls off the door of %s is taken back: the pieces stand where they stood, the room's stage is as before, every way is open (taken back %d, shut: %s)" % [closet.node.name, rooms.times_taken_back - back_before, shut])
	else:
		print("rooms: no small room with one door and two big pieces to wall it off with")
	# Kept through a death.
	var kept_places: Dictionary = {}
	var kept_open: Dictionary = {}
	var kept_stages: Dictionary = {}
	for room: EntityRooms.Room in rooms._rooms:
		kept_stages[String(room.node.name)] = entity.room_stage(room.node)
		for piece: Node3D in rooms._pieces(room.node):
			var path: String = String(level.get_node("Rooms").get_path_to(piece))
			if not piece.global_transform.is_equal_approx(homes[path]):
				kept_places[path] = piece.global_transform
	for node: Node in get_tree().get_nodes_in_group(&"openables"):
		if level.get_node("Rooms").is_ancestor_of(node) and node.get(&"is_open") == true:
			kept_open[String(level.get_node("Rooms").get_path_to(node))] = true
	entity.restart_when_caught = true
	entity._catch()
	var again: Entity = await _level_again(entity)
	_say(again != null, "rooms: dying starts the level again")
	if again == null:
		return
	_quiet(again)
	level = get_tree().current_scene
	var same_places: int = 0
	for path: String in kept_places:
		if (level.get_node("Rooms").get_node(path) as Node3D).global_transform.is_equal_approx(kept_places[path]):
			same_places += 1
	var same_open: int = 0
	for path: String in kept_open:
		if level.get_node("Rooms").get_node(path).get(&"is_open") == true:
			same_open += 1
	var same_stages: bool = true
	for name: String in kept_stages:
		same_stages = same_stages and again.room_stage(level.get_node("Rooms").get_node(name)) == kept_stages[name]
	_say(same_places == kept_places.size() and same_open == kept_open.size() and same_stages and kept_places.size() >= 20,
			"rooms: after a death every changed room is as it was left: %d of %d pieces, %d of %d open drawers, the stages %s" % [same_places, kept_places.size(), same_open, kept_open.size(), same_stages])
	# The land outside is worked out a little after the house.
	for _frame: int in 60 * 30:
		if again._navigation.is_outdoors_ready:
			break
		await get_tree().physics_frame
	await _frames(30)
	again._changed_rooms._find_rooms()
	var ways_again: Dictionary = _ways(again, again._changed_rooms)
	shut = []
	for way: String in ways_before:
		if ways_before[way] and not ways_again.get(way, false):
			shut.append(way)
	_say(shut.is_empty(), "rooms: and it has worked out where it can walk with them as they stand (shut: %s)" % [shut])
	# A new game has none of it.
	var fresh: Entity = await _placed_level()
	level = get_tree().current_scene
	var at_home: int = 0
	for path: String in kept_places:
		if (level.get_node("Rooms").get_node(path) as Node3D).global_transform.is_equal_approx(homes[path]):
			at_home += 1
	var shut_again: int = 0
	for path: String in kept_open:
		if level.get_node("Rooms").get_node(path).get(&"is_open") != true:
			shut_again += 1
	var none_changed: bool = true
	for name: String in kept_stages:
		none_changed = none_changed and fresh.room_stage(level.get_node("Rooms").get_node(name)) == 0
	_say(at_home == kept_places.size() and shut_again == kept_open.size() and none_changed, "rooms: a new game has every piece where it was made (%d of %d), every drawer shut (%d of %d) and no room changed" % [at_home, kept_places.size(), shut_again, kept_open.size()])
	# A level without rooms has none of it and nothing goes wrong.
	level.get_node("Rooms").free()
	fresh._mind.sanity = 0.3
	fresh.change_room(3)
	await _frames(120)
	_say(not fresh._changed_rooms._find_rooms(), "rooms: in a level without Rooms nothing happens")


## Waits for the level to have started again after a death. Null when it has not.
func _level_again(old: Entity) -> Entity:
	for _frame: int in 60 * 30:
		await get_tree().physics_frame
		if not is_instance_valid(old):
			break
	await _frames(30)
	var again: Entity = get_tree().current_scene.get_node_or_null("Entity") if get_tree().current_scene != null else null
	if again == null or again == old:
		return null
	if not again._navigation.is_ready:
		await again._navigation.ready_to_walk
	await _frames(5)
	return again


## What is solid inside the box of a piece.
func _in_the_way(rooms: EntityRooms, piece: Node3D, own: Array[RID]) -> Array:
	var local: AABB = rooms._local_bounds(piece)
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(local.size.x - 0.06, 0.05), maxf(local.size.y - 0.14, 0.05), maxf(local.size.z - 0.06, 0.05))
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = piece.global_transform * Transform3D(Basis.IDENTITY, local.get_center() + Vector3.UP * 0.05)
	query.collision_mask = 3
	query.exclude = own
	var found: Array = []
	for hit: Dictionary in piece.get_world_3d().direct_space_state.intersect_shape(query, 4):
		found.append(String((hit["collider"] as Node).get_path()))
	return found


## Where the slow one started, measured against the rules: outside the room, out of sight,
## 8 to 15 m off by the way it has to walk.
func _slow_start(entity: Entity, player: PlayerController, room: AABB, place: Vector3) -> Dictionary:
	var navigation: EntityNavigation = entity._navigation
	var length: float = EntityNavigation.path_length(navigation.path(place, navigation.closest(player.global_position)))
	var seen: bool = false
	for height: float in [0.2, 0.9, 1.6]:
		seen = seen or entity._senses.is_clear_to_eyes(place + Vector3.UP * height)
	return {"length": length, "seen": seen, "inside": room.has_volume() and room.has_point(place + Vector3.UP * 0.5),
			"ok": length >= entity.slow_one_nearest - 0.3 and length <= entity.slow_one_farthest + 0.3 and not seen and not (room.has_volume() and room.has_point(place + Vector3.UP * 0.5))}


## Walks the player into a changed room as far as it takes for the slow one to be rolled for.
func _go_deep(entity: Entity, player: PlayerController, room: EntityRooms.Room, outside: Vector3) -> void:
	var navigation: EntityNavigation = entity._navigation
	_put_player(player, outside)
	await _frames(5)
	var way: PackedVector3Array = navigation.path(navigation.closest(outside), navigation.closest(room.centre))
	# Half a metre at a time, as someone walking in would.
	for index: int in range(1, way.size()):
		var steps: int = maxi(ceili(way[index - 1].distance_to(way[index]) / 0.5), 1)
		for step: int in range(1, steps + 1):
			_put_player(player, way[index - 1].lerp(way[index], float(step) / steps))
			await get_tree().physics_frame
	await _frames(5)


func _check_slow() -> void:
	var entity: Entity = await _placed_level()
	var level: Node = get_tree().current_scene
	var player: PlayerController = level.get_node("Player")
	var rooms: EntityRooms = entity._changed_rooms
	var slow: EntitySlow = entity._slow
	var navigation: EntityNavigation = entity._navigation
	var events: Array = []
	_room_events(entity, events)
	var came: Array[Vector3] = []
	var log: Array[String] = []
	# Measured the moment it comes: the player walks on.
	var starts: Array[Dictionary] = []
	var from_room: Array[AABB] = [AABB()]
	entity.slow_one_came.connect(func(place: Vector3) -> void:
		came.append(place)
		starts.append(_slow_start(entity, player, from_room[0], place)))
	entity.slow_one_stepped.connect(func(_place: Vector3) -> void: log.append("step"))
	entity.slow_one_hit.connect(func(_place: Vector3, left: float) -> void: log.append("hit %.1f" % left))
	entity.slow_one_died.connect(func(_place: Vector3) -> void: log.append("died"))
	entity.slow_one_caught.connect(func() -> void: log.append("caught"))
	for name: String in ["took_form", "noticed", "chasing", "jumped", "bulb_burst", "room_crashed", "house_stirred"]:
		if entity.has_signal(name):
			entity.connect(name, func(_a: Variant = null, _b: Variant = null) -> void: log.append("other " + name))
	entity.uses_slow_one = true
	entity._mind.sanity = 1.0
	rooms._find_rooms()
	await _frames(5)
	# The rules that are not chance.
	entity.slow_one_chance_first = 1.0
	slow._played = 599.0
	slow.consider(AABB(), 1)
	var too_soon: bool = not slow.is_wanted()
	slow._played = 601.0
	slow.consider(AABB(), 1)
	var soon_enough: bool = slow.is_wanted()
	slow._is_wanted = false
	_say(too_soon and soon_enough, "slow: never in the first 10 minutes of play (at 599 s no, at 601 s yes)")
	var refused: Array[String] = []
	for off: String in ["uses_slow_one", "can_hunt"]:
		entity.set(off, false)
		slow.consider(AABB(), 1)
		if not slow.is_wanted():
			refused.append(off)
		slow._is_wanted = false
		entity.set(off, true)
	_quiet(entity)
	entity.uses_slow_one = true
	entity.state = Entity.State.CHASE
	slow.consider(AABB(), 1)
	if not slow.is_wanted():
		refused.append("hunt")
	slow._is_wanted = false
	entity.state = Entity.State.GONE
	_say(refused.size() == 3, "slow: never with Uses Slow One or Can Hunt off, and never in a hunt %s" % [refused])
	# How often, by how far the room has changed.
	entity.slow_one_chance_first = 0.04
	var rates: PackedFloat32Array = []
	for stage: int in [1, 2, 3]:
		var times: int = 0
		for _roll: int in 8000:
			slow.consider(AABB(), stage)
			if slow.is_wanted():
				times += 1
			slow._is_wanted = false
		rates.append(times / 8000.0)
	_say(absf(rates[0] - 0.04) < 0.009 and absf(rates[1] - 0.1) < 0.014 and absf(rates[2] - 1.0 / 6.0) < 0.017,
			"slow: it comes 1 time in 25, 1 in 10 and 1 in 6 by how far the room has changed (%.3f, %.3f, %.3f in 8000 visits each)" % [rates[0], rates[1], rates[2]])
	# A room that has changed, big enough to come 3 m into.
	entity.room_crash_seconds = 0.5
	var room: EntityRooms.Room = null
	for candidate: EntityRooms.Room in rooms._rooms:
		if absf(candidate.floor_y) > 0.5 or candidate.box.size.x < 7.0 or candidate.box.size.z < 7.0 or candidate.box.size.x > 24.0:
			continue
		if navigation.closest(candidate.centre).distance_to(candidate.centre) > 1.5:
			continue
		_put_player(player, _far_from(entity, rooms, candidate))
		await _frames(3)
		if await _change_room(entity, candidate.node, 3, 6.0, events) >= 0.0:
			room = candidate
			break
	_say(room != null, "slow: a room of the ground floor has changed (%s)" % (room.node.name if room != null else &"none"))
	if room == null:
		return
	var outside: Vector3 = Vector3.INF
	for _try: int in 300:
		var spot: Vector3 = navigation.random_point_near(room.centre, 16.0)
		if absf(spot.y - room.floor_y) < 0.5 and not room.box.grow(1.0).has_point(spot + Vector3.UP * 0.5) and not navigation.is_on_outdoor_map(spot):
			outside = spot
			break
	# It comes: the real way, the player walking into the room.
	entity.slow_one_chance_first = 1.0
	entity.slow_one_chance_second = 1.0
	entity.slow_one_chance_third = 1.0
	slow._played = 1000.0
	events.clear()
	from_room[0] = room.box
	await _go_deep(entity, player, room, outside)
	for _frame: int in 60 * 8:
		if not came.is_empty():
			break
		await get_tree().physics_frame
	var first: Dictionary = starts[0] if not came.is_empty() else {}
	_say(not came.is_empty() and first["ok"] and entity.is_slow_one_about() and events.has("entered %s 3" % room.node.name),
			"slow: with the player well inside the changed room it starts outside it, unseen, by the walked way %.1f m off (inside the room %s, in sight %s) %s" % [first.get("length", -1.0), first.get("inside", "?"), first.get("seen", "?"), [slow.describe(), outside, player.global_position, events, rooms._is_deep, entity.state, entity.is_physical] if came.is_empty() else []])
	if came.is_empty():
		return
	var thing: SlowOne = slow.thing
	_say(thing.collision_layer == 8 and is_equal_approx(thing.health, 12.0) and is_equal_approx(thing.speed, 0.6) and is_equal_approx(thing.door_seconds, 3.0) and is_equal_approx(thing.hit_stops_seconds, 0.3),
			"slow: it is on layer 4, takes 12 bullets, walks 0.6 m/s, waits 3 s at a door and stops 0.3 s when hit")
	# While it is about nothing else happens, whatever the light. The player keeps away.
	var spots: PackedVector3Array = []
	for other: EntityRooms.Room in rooms._rooms:
		var spot: Vector3 = navigation.closest(other.centre + Vector3.UP * 0.2)
		if spot.distance_to(other.centre) < 1.5 and absf(other.floor_y) < 0.5 and not navigation.is_on_outdoor_map(spot):
			spots.append(spot)
	# A small room behind one door, to see it open that door.
	var closet: Vector3 = Vector3.INF
	var closet_door: Door = null
	for other: EntityRooms.Room in rooms._rooms:
		if other.box.size.x > 7.0 or other.box.size.z > 7.0 or absf(other.floor_y) > 0.5:
			continue
		var doors_here: Array[Door] = []
		for door: Door in navigation.doors:
			if not door.locked and other.box.grow(0.5).has_point(door.global_position + Vector3.UP * 0.5):
				doors_here.append(door)
		var spot: Vector3 = navigation.closest(other.centre + Vector3.UP * 0.2)
		if doors_here.size() == 1 and spot.distance_to(other.centre) < 1.5:
			closet = spot
			closet_door = doors_here[0]
	entity.uses_bulb_bursts = true
	entity._bulbs.wait_left = 5.0
	rooms.wait_left = 5.0
	entity._mind.sanity = 0.5
	entity._state_time = -50.0
	var sanity_was: float = entity.get_sanity()
	var state_time_was: float = entity._state_time
	player.flashlight._set_on(true)
	log.clear()
	var gave_up: bool = false
	var got_nearer: int = 0
	var legs: int = 0
	var walked: float = 0.0
	var walking_frames: int = 0
	var last_at: Vector3 = thing.global_position
	var at_door_frames: int = 0
	var door_waits: PackedFloat32Array = []
	var door_was_shut: bool = false
	var seconds: float = 0.0
	var closet_leg: int = -1
	for leg: int in 12:
		# Somewhere far from it, each time; once the room behind one shut door.
		var best: Vector3 = spots[0]
		for spot: Vector3 in spots:
			if EntityNavigation.path_length(navigation.path(thing.global_position, spot)) > EntityNavigation.path_length(navigation.path(thing.global_position, best)):
				best = spot
		# Not while it stands in there itself.
		if leg >= 2 and closet_leg < 0 and closet_door != null and thing.global_position.distance_to(closet) > 6.0:
			closet_leg = leg
			best = closet
			closet_door.place(0.0, false)
		_put_player(player, best)
		await _frames(3)
		var from: float = EntityNavigation.path_length(navigation.path(thing.global_position, navigation.closest(player.global_position)))
		for _frame: int in 60 * (200 if best == closet else 25):
			await get_tree().physics_frame
			seconds += 1.0 / 60.0
			_turn_player(player, thing.global_position + Vector3.UP * 1.2)
			gave_up = gave_up or not is_instance_valid(thing) or not thing.is_coming()
			if gave_up:
				break
			var moved: float = last_at.distance_to(thing.global_position)
			last_at = thing.global_position
			if thing.is_at_door():
				at_door_frames += 1
				door_was_shut = door_was_shut or (leg == closet_leg and thing._mover.door_ahead == closet_door)
			else:
				if at_door_frames > 0:
					door_waits.append(at_door_frames / 60.0)
				at_door_frames = 0
				if moved > 0.0001:
					walked += moved
					walking_frames += 1
			# In the closet it has to have opened the door first: that is what this one is for.
			var is_near: bool = thing.global_position.distance_to(player.global_position) < (1.6 if best == closet else 4.0)
			if is_near and (best != closet or closet_door.is_open):
				break
		if gave_up:
			break
		legs += 1
		var to: float = EntityNavigation.path_length(navigation.path(thing.global_position, navigation.closest(player.global_position)))
		if from - to > 6.0 or to < 5.0:
			got_nearer += 1
	var pace: float = walked / maxf(walking_frames / 60.0, 0.01)
	_say(not gave_up and legs == 12 and got_nearer >= 11 and seconds >= 300.0, "slow: it never gives up: %.0f s of the player keeping away, and on each of 12 stretches it is still coming and has got nearer (%d of %d)" % [seconds, got_nearer, legs])
	_say(absf(pace - 0.6) < 0.03, "slow: it walks at 0.6 m/s with the flashlight on it all the way (%.2f m/s over %.0f m)" % [pace, walked])
	var three: int = 0
	for wait: float in door_waits:
		if wait > 2.95 and wait < 3.7:
			three += 1
	_say(not door_waits.is_empty() and three == door_waits.size() and door_was_shut and (closet_door == null or closet_door.is_open),
			"slow: a shut door holds it 3 s, then it opens it and comes through as it swings (%d doors: %s s with the swing; the one shut behind the player %s, %s)" % [door_waits.size(), door_waits, door_was_shut, closet_door])
	var others: Array[String] = []
	for line: String in log:
		if line.begins_with("other"):
			others.append(line)
	_say(others.is_empty() and is_equal_approx(entity.get_sanity(), sanity_was) and is_equal_approx(entity._state_time, state_time_was) and is_equal_approx(entity._bulbs.wait_left, 5.0)
			and is_equal_approx(rooms.wait_left, 5.0) and entity.state == Entity.State.GONE and entity._presence.place == EntityPresence.Place.NOWHERE and log.count("step") > 100,
			"slow: in that time nothing else of the entity happened: no hunt, no haunting, no bulb, no room, every clock stood still, and sanity is what it was (%.3f, mostly in the dark behind the flashlight) %s" % [entity.get_sanity(), others])
	entity.uses_bulb_bursts = false
	rooms.wait_left = 100000.0
	# Hits: each stops it for a moment, nothing more.
	_put_player(player, navigation.closest(thing.global_position + (thing.global_position - player.global_position).normalized() * -9.0))
	await _frames(30)
	var stops: PackedFloat32Array = []
	for hit: int in 2:
		await _frames(60)
		var stood_at: Vector3 = thing.global_position
		if hit == 0:
			thing.take_shot(thing.global_position + Vector3.UP, Vector3.FORWARD)
		else:
			thing.take_blow(thing.global_position + Vector3.UP, 2.5)
		var frames: int = 0
		while frames < 180 and thing.global_position.distance_to(stood_at) < 0.001:
			await get_tree().physics_frame
			frames += 1
		stops.append(frames / 60.0)
	await _frames(60)
	var after_at: Vector3 = thing.global_position
	await _frames(120)
	var pace_after: float = after_at.distance_to(thing.global_position) / 2.0
	_say(absf(stops[0] - 0.3) < 0.06 and absf(stops[1] - 2.0) < 0.06 and is_equal_approx(thing.health, 8.5) and thing.is_coming() and (pace_after < 0.63 or thing.is_at_door()),
			"slow: a bullet takes 1 and a blow of 2.5 takes 2.5 (%.1f left), each stops it %.2f and %.2f s, and it comes on no faster (%.2f m/s)" % [thing.health, stops[0], stops[1], pace_after])
	for _shot: int in 8:
		thing.take_shot(thing.global_position + Vector3.UP, Vector3.FORWARD)
	var alive: bool = thing.is_coming() and is_equal_approx(thing.health, 0.5)
	thing.take_shot(thing.global_position + Vector3.UP, Vector3.FORWARD)
	await _frames(60)
	var lay_at: Vector3 = thing.global_position
	await _frames(180)
	_say(alive and log.has("died") and not entity.is_slow_one_about() and is_instance_valid(thing) and thing.state == SlowOne.State.DEAD and thing.collision_layer == 0
			and thing.global_position.is_equal_approx(lay_at) and thing.get_node("Body").rotation.x < -1.5,
			"slow: the last of its health kills it: it falls and lies there, and can no longer be hit or catch")
	_say(entity._state_time > state_time_was + 2.0, "slow: with it dead the entity's own time goes on")
	_put_player(player, _far_from(entity, rooms, room))
	await _frames(120)
	_say(not is_instance_valid(thing) and slow.thing == null, "slow: its body is gone once the player has left it far behind, out of sight")
	# Never twice in 20 minutes of play.
	var came_at: float = float(Progress.value_of(EntitySlow.LAST_KEY))
	slow._played = came_at + 1199.0
	slow.consider(AABB(), 3)
	var too_early: bool = not slow.is_wanted()
	slow._played = came_at + 1201.0
	var late_enough: bool = slow.may_come()
	_say(absf(came_at - 1000.0) < 5.0 and too_early and late_enough, "slow: never again within 20 minutes of play (1199 s after the last no, 1201 s yes)")
	# Twelve bullets, counted, on one sent for from the Testing tick.
	slow._played = came_at + 300.0
	came.clear()
	starts.clear()
	from_room[0] = AABB()
	log.clear()
	_put_player(player, navigation.closest(room.centre))
	player.flashlight._set_on(false)
	await _frames(10)
	entity.slow_one_now = true
	for _frame: int in 60 * 10:
		if not came.is_empty():
			break
		await get_tree().physics_frame
	var second: Dictionary = starts[0] if not came.is_empty() else {}
	_say(not came.is_empty() and second["ok"], "slow: Slow One Now sends one whatever the chance and the times, and it too starts unseen, %.1f m off by the walked way" % second.get("length", -1.0))
	if came.is_empty():
		return
	thing = slow.thing
	for _shot: int in 11:
		thing.take_shot(thing.global_position + Vector3.UP, Vector3.FORWARD)
	var after_eleven: bool = thing.is_coming() and not log.has("died")
	thing.take_shot(thing.global_position + Vector3.UP, Vector3.FORWARD)
	_say(after_eleven and log.has("died") and thing.state == SlowOne.State.DEAD and log.count("died") == 1, "slow: eleven bullets leave it coming, the twelfth kills it")
	slow.vanish()
	# The bat: half a bullet's worth, once every 2 s, by a player who stands where they are.
	came.clear()
	log.clear()
	entity.restart_when_caught = false
	_put_player(player, navigation.closest(room.centre))
	await _frames(10)
	entity.slow_one_now = true
	for _frame: int in 60 * 10:
		if not came.is_empty():
			break
		await get_tree().physics_frame
	if not came.is_empty():
		thing = slow.thing
		var blows: int = 0
		var nearest: float = INF
		var since: int = 120
		for _frame: int in 60 * 120:
			await get_tree().physics_frame
			since += 1
			var gap: Vector3 = thing.global_position - player.global_position
			var flat: float = Vector2(gap.x, gap.z).length()
			nearest = minf(nearest, flat)
			if flat <= 1.4 and since >= 120 and not thing.is_at_door():
				thing.take_blow(thing.global_position + Vector3.UP, 0.5)
				blows += 1
				since = 0
			if log.has("died") or log.has("caught"):
				break
		_say(blows == 24 and log.has("died") and not log.has("caught"),
				"slow: 24 blows of 0.5, one every 2 s from 1.4 m, kill it before it gets to a player who stands still (%d blows, never nearer than %.2f m)" % [blows, nearest])
	else:
		_say(false, "slow: one comes to be beaten")
	slow.vanish()
	# It reaches a player who stands still: a real death, never a false one, and the level starts again.
	slow._played = came_at + 2000.0
	came.clear()
	starts.clear()
	from_room[0] = room.box
	log.clear()
	entity.restart_when_caught = true
	entity.uses_false_catch = true
	entity.false_catch_next = true
	entity._mind.sanity = 0.5
	await _go_deep(entity, player, room, outside)
	for _frame: int in 60 * 8:
		if not came.is_empty():
			break
		await get_tree().physics_frame
	var third: Dictionary = starts[0] if not came.is_empty() else {}
	_say(not came.is_empty() and third["ok"], "slow: 2000 s of play later it comes again into the changed room (%.1f m off, unseen)" % third.get("length", -1.0))
	if came.is_empty():
		return
	var caught_after: float = -1.0
	# The player walked on after it came: its way counts from where both are now.
	var to_go: float = EntityNavigation.path_length(entity._navigation.path(entity._navigation.closest(slow.thing.global_position), entity._navigation.closest(player.global_position)))
	for frame: int in 60 * 90:
		await get_tree().physics_frame
		if log.has("caught"):
			caught_after = frame / 60.0
			break
	var played_then: float = slow.played_seconds()
	_say(caught_after > 0.0 and caught_after >= to_go / 0.6 - 3.0, "slow: it reaches a player who stands still and takes them (%.0f s for %.1f m)" % [caught_after, to_go])
	var again: Entity = await _level_again(entity)
	_say(again != null, "slow: that is a real death, also when the next catch was to be a false one: the level starts again")
	if again == null:
		return
	var slow_again: EntitySlow = again._slow
	again.slow_one_chance_third = 1.0
	slow_again.consider(AABB(), 3)
	_say(slow_again.played_seconds() >= played_then and slow_again.played_seconds() < played_then + 60.0 and slow_again.seconds_since_last() < 200.0 and not slow_again.is_wanted()
			and slow_again.thing == null and not again.is_slow_one_about(),
			"slow: after the death the time played goes on from where it was (%.0f s) and the 20 minutes still count (%.0f s since the last): none comes, and none is left in the level" % [slow_again.played_seconds(), slow_again.seconds_since_last()])


## What the ceiling did, step by step, for the checks below.
var _ceiling_drops: Array[Vector3] = []


## The Crawler on the ceiling: it goes up out of sight, drops behind who walks beneath,
## flees the beam, is shot down, stops at a shut door, and never leaves its body up there.
func _check_ceiling() -> void:
	_become("Crawler")
	var crawler: EntityCrawler = _entity.form as EntityCrawler
	var ceiling: EntityCeiling = _entity._ceiling
	_entity.dropped_from_ceiling.connect(func(at: Vector3) -> void:
		_ceiling_drops.append(at)
		_log.append("dropped"))
	_entity.climbed_ceiling.connect(func(_at: Vector3) -> void: _log.append("climbed"))
	_entity.ceiling_scratched.connect(func(_at: Vector3) -> void: _log.append("ceiling_scratch"))
	crawler.climbs_ceiling = true
	_say(is_equal_approx(crawler.ceiling_chance, 0.25) and is_equal_approx(crawler.ceiling_gather_seconds, 1.0) and is_equal_approx(crawler.ceiling_drop_radius, 1.2) and is_equal_approx(crawler.ceiling_most_height, 5.0),
			"ceiling: 1 time in 4, drops within 1.2 m, gathers itself for 1 s, ceilings up to 5 m")
	var far := Vector3(24, 4.85, 9)
	var room := Vector3(8, 0, 22)
	# How often: each time it has lost the player and begins to search.
	await _place(far, room, Entity.State.WANDER)
	var ups: int = 0
	for _roll: int in 400:
		_entity._start_chase()
		_entity._change_state(Entity.State.SEARCH)
		if ceiling.phase == EntityCeiling.Phase.SEEKING:
			ups += 1
		ceiling.phase = EntityCeiling.Phase.NONE
		# The same loss is not rolled for twice.
		_entity._change_state(Entity.State.INVESTIGATE)
		_entity._change_state(Entity.State.SEARCH)
		if ceiling.phase == EntityCeiling.Phase.SEEKING:
			ups += 1000
	_say(ups > 70 and ups < 130, "ceiling: of 400 times it lost the player it goes up %d times" % ups)
	# Off, and the other forms: never.
	crawler.ceiling_chance = 1.0
	crawler.climbs_ceiling = false
	_entity._start_chase()
	_entity._change_state(Entity.State.SEARCH)
	var never: bool = ceiling.phase == EntityCeiling.Phase.NONE
	crawler.climbs_ceiling = true
	for other: String in ["TallOne", "StillOne"]:
		_become(other)
		_entity._start_chase()
		_entity._change_state(Entity.State.SEARCH)
		ceiling.ask()
		never = never and ceiling.phase == EntityCeiling.Phase.NONE
	_become("Crawler")
	_say(never, "ceiling: never with Climbs Ceiling off, never the Tall One or the Still One")
	# Up a wall, out of sight. The player is in the same house and looks about.
	var climbs: int = 0
	var seen_going_up: int = 0
	var heights: PackedFloat32Array = []
	for run: int in 6:
		await _place([far, Vector3(8, 0.05, 30), Vector3(24, 0.05, 10)][run % 3], [room, room, Vector3(8, 0, 22)][run % 3], Entity.State.CHASE)
		_entity._last_seen = _entity.global_position
		_entity._change_state(Entity.State.SEARCH)
		for _frame: int in 60 * 10:
			await get_tree().physics_frame
			_player.rotation.y += 0.05
			if _log.has("climbed"):
				break
		if not _log.has("climbed"):
			continue
		climbs += 1
		for _frame: int in 55:
			if _ceiling_in_view():
				seen_going_up += 1
			await get_tree().physics_frame
		if ceiling.is_up():
			heights.append(_entity._body.global_position.y)
	var at_ceiling: bool = heights.size() >= 3
	for height: float in heights:
		at_ceiling = at_ceiling and height > 3.0 and height < 4.7
	_say(climbs >= 3 and seen_going_up == 0 and at_ceiling, "ceiling: it goes up in %d of 6 searches, seen doing it in %d steps, and hangs at %s m (the ceiling is at 4.5)" % [climbs, seen_going_up, heights])
	# It moves about up there and never touches the floor or passes a shut door.
	if await _get_up(far, room):
		_close_doors()
		_log.clear()
		var start: Vector3 = _entity.global_position
		var travelled: float = 0.0
		var last: Vector3 = start
		var through: int = 0
		var off_ceiling: int = 0
		var opened: int = _log.count("door_opened")
		crawler.ceiling_seconds = 100.0
		ceiling._up_left = 100.0
		for _frame: int in 60 * 40:
			await get_tree().physics_frame
			var here: Vector3 = _entity.global_position
			travelled += last.distance_to(here)
			for door: Door in _entity._navigation.doors:
				if not door.is_open and last.distance_to(here) > 0.0001 and EntityMover._crosses(door, last, here):
					through += 1
			last = here
			if ceiling.phase == EntityCeiling.Phase.HANGING and absf(ceiling._ceiling_over(here) - _entity._body.position.y) > 0.3 and ceiling._ceiling_over(here) < _entity._body.position.y:
				off_ceiling += 1
		_say(travelled > 15.0 and through == 0 and _log.count("door_opened") == opened and off_ceiling == 0 and ceiling.is_up() and _log.count("ceiling_scratch") >= 4,
				"ceiling: in 40 s it searches %.0f m of ceiling, passes no shut door (%d), opens none, is never above a lintel (%d steps) and scratches %d times" % [travelled, through, off_ceiling, _log.count("ceiling_scratch")])
		_say(_entity._hit.global_position.y < _entity._body.global_position.y - 0.5 and _entity.get_node("Shadow").global_position.y < _entity._body.global_position.y - 0.5 and absf(absf(_entity._body.rotation.z) - PI) < 0.3,
				"ceiling: the part a bullet can hit and its smoke hang with it, and it is upside down")
	else:
		_say(false, "ceiling: it got up to move about")
	crawler.ceiling_seconds = 30.0
	# Beneath it, without the flashlight: it lands behind, waits a second, then takes a player who stands.
	if await _get_up(far, room):
		_log.clear()
		_ceiling_drops.clear()
		_player.velocity = Vector3.ZERO
		_player.global_position = _entity.global_position + Vector3(0.3, -0.1, 0)
		_player.rotation.y = 0.7
		_player.get_node("Head").rotation.x = 0.0
		var began: float = await _wait_for("dropped", 3.0)
		var land: Vector3 = _ceiling_drops[0] if began >= 0.0 else Vector3.INF
		var gap: Vector3 = land - _player.global_position
		gap.y = 0.0
		var look: Vector3 = -_player.get_node("Head").global_basis.z
		var on_floor: bool = absf(_entity._body.global_position.y - _player.global_position.y) < 0.12 and is_zero_approx(_entity._body.hang)
		_say(began >= 0.4 and began < 0.7 and gap.length() > 1.4 and gap.length() < 2.4 and gap.normalized().dot(look) < 0.0 and on_floor,
				"ceiling: the player stops beneath it in the dark: %.2f s later it is on the floor %.1f m from them, behind them" % [began, gap.length()])
		var moved: float = 0.0
		var early: bool = false
		for _frame: int in 55:
			await get_tree().physics_frame
			moved = maxf(moved, _entity.global_position.distance_to(land))
			early = early or _log.has("caught")
		var caught: float = await _wait_for("caught", 5.0)
		_say(moved < 0.05 and not early and caught >= 0.0, "ceiling: it stays there for a second (%.2f m) and catches nobody, then takes a player who still stands there (%.1f s on)" % [moved, caught])
	else:
		_say(false, "ceiling: it got up to drop")
	# Lit: it does not drop, it makes off and comes down where it is not seen.
	if await _get_up(far, room):
		_log.clear()
		_player.velocity = Vector3.ZERO
		_player.global_position = _open_place_near(3.0)
		_player.flashlight._set_on(true)
		_look_at(_entity._body.global_position + Vector3.DOWN * 0.4)
		await _frames(20)
		var fled: bool = ceiling.is_fleeing()
		var from: Vector3 = _entity.global_position
		var lit_for: int = 0
		var fastest: float = 0.0
		var before: Vector3 = from
		for _frame: int in 60 * 20:
			await get_tree().physics_frame
			lit_for += 1 if _entity.is_lit and ceiling.is_up() else 0
			fastest = maxf(fastest, before.distance_to(_entity.global_position) * 60.0)
			before = _entity.global_position
			if not ceiling.is_on():
				break
		_say(fled and not _log.has("dropped") and fastest > 2.5 and lit_for < 60 * 4 and not ceiling.is_on() and from.distance_to(_entity.global_position) > 2.0,
				"ceiling: the beam finds it: it does not drop but makes off at %.1f m/s, is out of the beam after %.1f s and comes down %.1f m away" % [fastest, lit_for / 60.0, from.distance_to(_entity.global_position)])
		_say(_entity.is_physical and _entity.state != Entity.State.GONE and absf(_entity._body.position.y) < 0.4, "ceiling: and then it hunts on from the floor (%s)" % Entity.State.keys()[_entity.state])
	else:
		_say(false, "ceiling: it got up to be lit")
	# Shot down. The bullets are the pistol's own.
	if await _get_up(far, room):
		_entity._forget_shots()
		_log.clear()
		_player.velocity = Vector3.ZERO
		_player.global_position = _open_place_near(4.0)
		# A list of its own: in a whole run the part about shots still writes in _shots.
		var hits_heard: Array[int] = []
		var count: Callable = func(_p: Vector3, hits: int) -> void: hits_heard.append(hits)
		_entity.entity_shot.connect(count)
		await _frames(2)
		for _shot: int in 3:
			_shoot_at(_entity._body.global_position + Vector3.DOWN * 0.45)
		var down_in: int = 0
		while _entity._body.hang > 0.0 and down_in < 120:
			await get_tree().physics_frame
			down_in += 1
		await _frames(5)
		_entity.entity_shot.disconnect(count)
		_say(hits_heard == [1, 2, 3] and _entity.is_staggered() and down_in < 40 and absf(_entity._body.position.y) < 0.4 and not _log.has("dropped"),
				"ceiling: three bullets %s bring it down in %.2f s, staggered on the floor" % [hits_heard, down_in / 60.0])
	else:
		_say(false, "ceiling: it got up to be shot")
	# Whatever else ends it leaves no body up there.
	var left_up: Array[String] = []
	for ending: String in ["fade", "form", "stagger", "backs away", "well", "can hunt", "caught"]:
		# Now and then a search finds no wall out of sight: that is no fault, so once more.
		if not await _get_up(far, room) and not await _get_up(far, room):
			left_up.append(ending + ": never got up")
			continue
		match ending:
			"fade":
				_entity.fade_away()
			"form":
				_become("TallOne")
			"stagger":
				_entity.stagger()
			"backs away":
				_entity.back_away()
			"well":
				_entity.chase_from_well()
			"can hunt":
				_entity.can_hunt = false
			"caught":
				_entity._catch()
		await _frames(110)
		var body: EntityBody = crawler.body
		if ceiling.is_on() or not is_zero_approx(body.hang) or absf(body.position.y) > 0.4:
			left_up.append("%s: %.1f m up, hang %.1f" % [ending, body.position.y, body.hang])
		_entity.can_hunt = true
		_entity._well.cancel()
		_become("Crawler")
	_say(left_up.is_empty(), "ceiling: no body stays up there after a fade, another form, a stagger, backing away, the well's chase, Can Hunt off or a catch %s" % [left_up])
	# Its time up there ends too.
	if await _get_up(far, room):
		ceiling._up_left = 0.0
		_log.clear()
		var came: int = 0
		while ceiling.is_on() and came < 60 * 12:
			await get_tree().physics_frame
			came += 1
		_say(not ceiling.is_on() and absf(crawler.body.position.y) < 0.4 and not _log.has("dropped"), "ceiling: when its time is over it comes down out of sight (%.1f s) and the search goes on" % (came / 60.0))
	# Too high, too low, no wall, outside: it stays down.
	crawler.ceiling_most_height = 4.0
	var too_high: bool = not await _get_up(far, room, 4.0)
	crawler.ceiling_most_height = 5.0
	crawler.ceiling_least_height = 4.9
	var too_low: bool = not await _get_up(far, room, 4.0)
	crawler.ceiling_least_height = 2.2
	_say(too_high and too_low, "ceiling: it stays on the floor where the ceiling is higher than Ceiling Most Height or lower than Ceiling Least Height")
	crawler.ceiling_chance = 0.25
	crawler.climbs_ceiling = false
	await _place(far, room, Entity.State.GONE)


## Has it up on the ceiling near a place, by its own way of getting there.
func _get_up(player_at: Vector3, entity_at: Vector3, seconds: float = 20.0) -> bool:
	await _place(player_at, entity_at, Entity.State.CHASE)
	_entity._last_seen = _entity.global_position
	_entity._change_state(Entity.State.SEARCH)
	_entity._ceiling.ask()
	for _frame: int in int(seconds * 60.0):
		await get_tree().physics_frame
		_entity._state_time = 0.0
		if _entity._ceiling.phase == EntityCeiling.Phase.HANGING:
			return true
	return false


## On the floor so far from it, with nothing between the player there and what hangs above.
func _open_place_near(metres: float) -> Vector3:
	var hangs: Vector3 = _entity._body.global_position + Vector3.DOWN * 0.45
	for turn: int in 16:
		var spot: Vector3 = _entity.global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 16.0) * metres
		var there: Vector3 = _entity._navigation.closest(spot)
		if there.distance_to(spot) < 0.3 and _entity._senses.first_hit(there + Vector3.UP * 1.4, hangs, []).is_empty():
			return there + Vector3.DOWN * 0.1
	return _entity.global_position


## Any part of the climbing body is on the player's screen with nothing in between.
func _ceiling_in_view() -> bool:
	var camera: Camera3D = _player.get_node("Head/Camera")
	for down: float in [0.1, 0.5, 0.9]:
		var point: Vector3 = _entity._body.global_position + (Vector3.DOWN if _entity._body.hang > 0.5 else Vector3.UP) * down
		if camera.is_position_in_frustum(point) and _entity._senses.is_clear_to_eyes(point):
			return true
	return false


## The flashlight lies: each of the four kinds, in the level as placed. It comes and goes
## outside the beam, is only a look, and costs a little once, when the player looks back.
func _check_lies() -> void:
	var entity: Entity = await _placed_level()
	var level: Node = get_tree().current_scene
	var player: PlayerController = level.get_node("Player")
	var lies: EntityLies = entity._lies
	var log: Array[String] = []
	entity.flashlight_lied.connect(func(kind: StringName, _p: Vector3) -> void: log.append("lied " + kind))
	entity.flashlight_lie_missed.connect(func(kind: StringName, _p: Vector3) -> void: log.append("missed " + kind))
	entity._mind.sanity = 0.59
	player.flashlight._set_on(true)
	player.flashlight.charge = 1.0
	# The switch and the sanity.
	lies.due = 0.0
	await _frames(60)
	var stood_still: bool = is_zero_approx(lies.due)
	entity.uses_flashlight_lies = true
	entity._mind.sanity = 0.65
	await _frames(60)
	stood_still = stood_still and is_zero_approx(lies.due)
	_say(stood_still and is_equal_approx(lies.wait_seconds(0.6), 300.0) and is_equal_approx(lies.wait_seconds(0.0), 180.0) and lies.wait_seconds(0.3) < 245.0,
			"lies: every 5 minutes just below 60%% sanity, every 3 with none left (%.0f s at 30%%), never above it or switched off" % lies.wait_seconds(0.3))
	entity._mind.sanity = 0.5
	await _frames(120)
	_say(absf(lies.due - 2.0 / lies.wait_seconds(0.5)) < 0.002, "lies: below it the time goes on")
	lies.due = 0.0
	entity.uses_flashlight_lies = false
	var bodies: int = 0
	var popped: Array[String] = []
	var too_near: int = 0
	var hidden: int = 0
	var made: Dictionary = {}
	var wrong: Array[String] = []
	for kind: StringName in EntityLies.KINDS:
		made[kind] = 0
		for run: int in 40:
			if made[kind] >= 3:
				break
			# Somewhere in the house, looking about, till there is one.
			var spot: Vector3 = entity._navigation.random_point()
			if kind == &"Wall":
				spot = _hall_spot(entity)
			if entity._navigation.is_on_outdoor_map(spot) or entity._navigation.is_up(spot):
				continue
			_put_player(player, spot)
			player.get_node("Head").rotation.x = 0.0
			player.rotation.y = randf() * TAU
			await _frames(8)
			log.clear()
			lies.phase = EntityLies.Phase.NONE
			lies.ask(kind)
			entity._mind.sanity = 0.5
			for frame: int in 60 * 4:
				await get_tree().physics_frame
				if lies.is_on():
					break
				if frame % 60 == 59:
					player.rotation.y += 1.7
			if not lies.is_on():
				lies.vanish()
				continue
			# By the beam as it was when it came: it may be swinging on already.
			var by_beam: bool = false
			for point: Vector3 in lies.points:
				by_beam = by_beam or rad_to_deg(lies._beam_was.angle_to(point - player.flashlight.global_position)) <= entity.light_angle + 8.0
			if lies.points.is_empty() or by_beam:
				popped.append("%s came in the beam" % kind)
			if lies._distance() < 3.9:
				too_near += 1
			if lies._hides_something():
				hidden += 1
			if not lies.look.find_children("*", "CollisionObject3D", true, false).is_empty() or lies.look is CollisionObject3D:
				bodies += 1
			var middle: Vector3 = lies.box.get_center()
			var door: Door = lies._door
			var was_open: bool = door != null and door.is_open
			var leaf: Node3D = lies._hidden[0] if door != null else null
			# One pass of the beam, 150 degrees a second, over it and on.
			var ended: Array = await _sweep(entity, player, lies, middle, 1.0)
			if not log.has("lied " + kind):
				# Something stood between this point of the pass and it.
				lies.vanish()
				continue
			made[kind] += 1
			if ended[0] != "":
				popped.append("%s %s" % [kind, ended[0]])
			if lies.is_on() or lies.look != null:
				wrong.append("%s still there after the pass" % kind)
			if door != null and (door.is_open != was_open or not leaf.visible):
				wrong.append("the real door changed")
			var kept: float = entity.get_sanity()
			var lost_before: bool = log.has("missed " + kind)
			await _sweep(entity, player, lies, middle, -1.0, 0.5)
			await _sweep(entity, player, lies, middle, 1.0, 0.5)
			var lost: float = kept - entity.get_sanity()
			if log.count("missed " + kind) != 1 or log.count("lied " + kind) != 1 or (not lost_before and absf(lost - 0.05) > 0.002):
				wrong.append("%s: looked back %d times, lost %.3f" % [kind, log.count("missed " + kind), lost])
	_say(made[&"Corner"] >= 2 and made[&"Door"] >= 2 and made[&"Furniture"] >= 2 and made[&"Wall"] >= 1, "lies: each of the four shows on one pass of the beam %s" % [made])
	_say(popped.is_empty(), "lies: all of them come and go outside the beam %s" % [popped])
	_say(wrong.is_empty(), "lies: on the next pass there is nothing; that costs 5%% of sanity once, and the real doors are as they were %s" % [wrong])
	_say(bodies == 0 and too_near == 0 and hidden == 0, "lies: nothing solid (%d), never within 3 m (%d), never before anything real (%d)" % [bodies, too_near, hidden])
	# Held still on it, walked up to, a hunt, Can Haunt off.
	for ending: String in ["held still", "walked up to", "hunt", "off"]:
		var got: bool = false
		for run: int in 120:
			var spot: Vector3 = entity._navigation.random_point()
			if entity._navigation.is_on_outdoor_map(spot) or entity._navigation.is_up(spot):
				continue
			_put_player(player, spot)
			player.rotation.y = randf() * TAU
			player.get_node("Head").rotation.x = 0.0
			await _frames(8)
			lies.phase = EntityLies.Phase.NONE
			lies.ask(&"Door" if ending != "held still" else &"Furniture")
			for _frame: int in 60 * 2:
				await get_tree().physics_frame
				if lies.is_on():
					break
			if lies.is_on():
				got = true
				break
			lies.vanish()
		if not got:
			_say(false, "lies: one stands there to be %s" % ending)
			continue
		var leaf: Node3D = lies._hidden[0] if lies._door != null else null
		log.clear()
		match ending:
			"held still":
				var point: Vector3 = lies.box.get_center()
				var held: int = -1
				var dark: bool = false
				for frame: int in 120:
					_turn_player(player, point)
					await get_tree().physics_frame
					if not lies.is_on():
						held = frame
						dark = player.flashlight.is_blacked_out()
						break
				_say(held >= 0 and held < 60 and dark, "lies: a beam held still on one fails for a moment and it is gone (after %.2f s, dark %s)" % [held / 60.0, dark])
			"walked up to":
				_put_player(player, entity._navigation.closest(lies.box.get_center() + Vector3.DOWN) + Vector3(0.4, 0, 0.4))
				await _frames(5)
				_say(not lies.is_on() and leaf.visible, "lies: walked up to, it is gone and the real door shows")
			"hunt":
				entity._clear_tricks()
				_say(not lies.is_on() and leaf.visible, "lies: when a hunt begins it is gone and the real door shows")
			"off":
				entity.can_haunt = false
				_say(not lies.is_on() and leaf.visible, "lies: with Can Haunt off it is gone")
				lies.ask()
				await _frames(120)
				_say(not lies.is_on(), "lies: and none comes")
				entity.can_haunt = true
	# Not with another trick on.
	lies.phase = EntityLies.Phase.NONE
	lies.ask()
	var both: bool = false
	entity._house.phase = EntityHouse.Phase.values()[1]
	for _frame: int in 30:
		lies.update(1.0 / 60.0, not entity._is_trick_on())
		both = both or lies.is_on()
	entity._house.phase = EntityHouse.Phase.IDLE
	lies.vanish()
	_say(not both, "lies: none comes while another trick is on")


## A place in a hall: walls close on both sides and a long way to go.
func _hall_spot(entity: Entity) -> Vector3:
	var spot: Vector3 = entity._navigation.random_point()
	for _try: int in 600:
		var eyes: Vector3 = spot + Vector3.UP * 1.4
		for way: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			var side: Vector3 = way.cross(Vector3.UP)
			if not entity._navigation.is_on_outdoor_map(spot) and not entity._navigation.is_up(spot) \
					and not entity._lies._wall_hit(eyes, side * 4.0).is_empty() and not entity._lies._wall_hit(eyes, -side * 4.0).is_empty() \
					and (entity._senses.first_hit(eyes, eyes + way * 9.0, []).is_empty() or entity._senses.first_hit(eyes, eyes - way * 9.0, []).is_empty()):
				return spot
		spot = entity._navigation.random_point()
	return spot


## Turns the player so that the beam passes over a point, from 60 degrees before it to 60
## degrees past it. Says how a lie went, if it went while the beam was on it.
func _sweep(entity: Entity, player: PlayerController, lies: EntityLies, point: Vector3, way: float, seconds: float = 0.8) -> Array:
	var said: String = ""
	var steps: int = roundi(seconds * 60.0)
	_turn_player(player, point)
	var middle: float = player.rotation.y
	# Round to where the pass begins, without crossing the point.
	for step: int in 50:
		player.rotation.y = lerp_angle(player.rotation.y, middle - way * deg_to_rad(75.0), 1.0) if step == 0 else player.rotation.y
		await get_tree().physics_frame
	for step: int in steps + 1:
		player.rotation.y = middle + way * deg_to_rad(lerpf(-75.0, 75.0, float(step) / steps))
		var was_on: bool = lies.is_on()
		await get_tree().physics_frame
		if was_on and not lies.is_on() and lies._is_in_beam(2.0) and not player.flashlight.is_blacked_out():
			said = "went in the beam"
	await _frames(25)
	return [said]
