extends Node
## Tries the entity in the real level without anyone playing.
## Run: godot --headless --fixed-fps 60 --path . res://tests/entity_check.tscn
## (--fixed-fps lets it run faster than real time.)

var _level: Node3D
var _entity: Entity
var _player: PlayerController
var _lamp: LightFixture
var _log: Array[String] = []
var _failed: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_level = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	# The one in the main scene, or a new one if it has been taken out.
	_entity = _level.get_node_or_null("Entity")
	if _entity == null:
		_entity = (load("res://scenes/enemies/entity.tscn") as PackedScene).instantiate()
		_entity.name = "Entity"
		_level.add_child(_entity)
	_entity.restart_when_caught = false
	_entity.first_form_seconds = 100000.0
	# A wardrobe against the back wall of the great room, doors toward the room.
	var wardrobe: Node3D = (load("res://scenes/props/furniture/bedroom/wardrobe.tscn") as PackedScene).instantiate()
	wardrobe.name = "Wardrobe"
	wardrobe.position = Vector3(8, 0, 14)
	_level.add_child(wardrobe)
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
	_entity.shuffled.connect(func(_p: Vector3) -> void: _log.append("shuffled"))
	_entity.jumped.connect(func(_p: Vector3, _l: bool) -> void: _log.append("jumped"))
	_entity.held_by_lamp.connect(func(_l: LightFixture) -> void: _log.append("held_by_lamp"))
	_entity.lamp_blown.connect(func(_l: LightFixture) -> void: _log.append("lamp_blown"))
	_entity.door_opened.connect(func(_d: Door) -> void: _log.append("door_opened"))
	var began: int = Time.get_ticks_msec()
	await _entity.get_node("Navigation").ready_to_walk
	print("walkable area ready after %d ms" % (Time.get_ticks_msec() - began))
	await _frames(5)
	# Parts can run on their own, side by side: -- --part=hunt, hide or haunt.
	var part: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			part = argument.trim_prefix("--part=")
	if part in ["", "hunt"]:
		_check_routes()
		await _check_forming()
		await _check_door_and_catch()
		await _check_stairs()
		await _check_light()
	if part in ["", "hide"]:
		await _check_hiding()
		await _check_wardrobe()
		await _check_noise()
	if part in ["", "haunt"]:
		await _check_lamps()
		await _check_presence()
		await _check_other_lights()
		await _check_television()
		await _check_starting_over()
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
	_log.clear()
	_entity.lose_sanity(1.0)
	var took: float = await _wait_for("took_form", 5.0)
	_say(took >= 0.0, "takes form by itself (%.1f s)" % took)
	if took >= 0.0:
		_say(not _entity._senses.player_could_see(_entity.global_position), "forms out of sight, %.1f m away" % _entity._senses.distance_to_player())


func _check_door_and_catch() -> void:
	await _place(Vector3(12.4, 4.85, 6.5), Vector3(24, 4.8, 9), Entity.State.CHASE)
	var reached: float = await _wait_for("door_reached", 10.0)
	var opened: float = await _wait_for("door_opened", 10.0)
	_say(reached >= 0.0 and opened >= 2.8, "a closed bedroom door holds it (reached after %.1f s, held %.1f s)" % [reached, opened])
	var caught: float = await _wait_for("caught", 15.0)
	_say(caught >= 0.0, "comes in and catches the player %.1f s later" % caught)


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
	_entity._last_seen = _entity._navigation.closest(Vector3(8, 0, 18))
	_entity._was_chasing = true
	_entity._change_state(Entity.State.INVESTIGATE)
	var gone: float = await _wait_for("lost", 60.0)
	_say(gone >= 0.0 and not _log.has("caught"), "does not find a player shut in the wardrobe (%.1f s) %s" % [gone, _log])
	await _place(inside, Vector3(8, 0, 19), Entity.State.GONE)
	await _frames(30)
	_entity._start_chase()
	_say(await _wait_for("caught", 10.0) >= 0.0, "when it saw the player get into the wardrobe, it takes them")


func _check_starting_over() -> void:
	# The level is started again from its scene file, so give it one with the entity in it.
	get_tree().change_scene_to_file("res://scenes/main.tscn")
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
	_say(_lamp.is_lit(), "the lamp comes back when it has left")
	# The player stands by the lit lamp and it comes for them.
	await _place(Vector3(8, 0.05, 21.5), Vector3(8, 0, 30.5), Entity.State.CHASE)
	_entity.lamp_pop_chance = 0.0
	var held: float = await _wait_for("held_by_lamp", 10.0)
	var edge: float = _entity._lamps._distance(_lamp)
	var blown: float = await _wait_for("lamp_blown", 10.0)
	_say(held >= 0.0 and blown > 3.8 and blown < 4.3, "a lit lamp stops it %.1f m away for %.1f s, then the bulb blows" % [edge, blown])
	_say(_lamp.is_broken and not _log.has("caught"), "the player is safe until then")
	_say(await _wait_for("caught", 10.0) >= 0.0, "then it comes on and catches the player")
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
	_say(_lamp.is_lit(), "lamps come back when it fades")
	_entity.lamp_pop_chance = 0.3


func _check_presence() -> void:
	# It hides in the lamp and the player looks straight at it.
	_lamp.repair()
	_lamp.set_on(true)
	await _place(Vector3(8, 0.05, 20.5), Vector3(8, 0, 30.5), Entity.State.GONE)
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
	_entity._presence.hide_in(_lamp)
	_look_at(_player.global_position + Vector3(0, 1.6, -5))
	await _frames(60 * 8)
	_say(_lamp.is_lit() and _entity._presence.place == EntityPresence.Place.LAMP, "the bulb is safe while nobody looks")
	_lamp.interact(_player)
	await _frames(2)
	_say(_entity._presence.place == EntityPresence.Place.NOWHERE, "switching the lamp off drives it out")
	# Eyes in the dark: they turn up out of view, and dart off when looked at.
	_log.clear()
	var found: bool = false
	for _i: int in 200:
		if _entity._presence._show_eyes():
			found = true
			break
		await get_tree().physics_frame
	_say(found and _entity._presence.gaze <= 0.0, "eyes turn up in the dark, not where the player is looking")
	for _i: int in 60 * 5:
		if _log.has("shuffled"):
			break
		_look_at(_entity._presence.global_position)
		await get_tree().physics_frame
	_say(_log.has("shuffled"), "the eyes dart off after being looked at")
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
		_say(light.is_lit(), kind + ": comes back when it is gone")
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
