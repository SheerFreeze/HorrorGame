extends Node
## Checks the stairs down to the realm: the player can walk them, and loading and taking away are spread over frames.
## Run headless: godot --headless --fixed-fps 60 --path . res://tests/descent_check.tscn

const LEVEL: PackedScene = preload("res://scenes/test/descent_test.tscn")

var _failed: int = 0
var _level: Node3D
var _player: PlayerController
var _descent: Descent
var _events: Array[String] = []
## The most nodes that left the house, and the most parts that came, in one frame.
var _most_gone: int = 0
var _most_came: int = 0
var _frames_going: int = 0
var _steps: int = 0


func _ready() -> void:
	get_tree().create_timer(230.0).timeout.connect(func() -> void:
		print("FAIL  ran out of time")
		get_tree().quit(1))
	Progress.clear()
	await _check_repacked()
	_level = LEVEL.instantiate()
	add_child(_level)
	_player = _level.get_node("Player")
	_descent = _level.get_node("Descent")
	for event: String in ["load_started", "way_back_closed", "attack_point_reached", "realm_ready", "arrived", "unload_finished"]:
		_descent.connect(event, func() -> void: _events.append(event))
	var ambush: StairAmbush = _descent.get_node("Ambush")
	var creature: Node3D = ambush.get_node("Creature")
	var glow: Light3D = ambush.get_node("Glow")
	var light: Flashlight = _player.flashlight
	light.turn_on()
	ambush.reached_player.connect(func() -> void: _events.append("reached_player"))
	ambush.creature_stepped.connect(func(_place: Vector3) -> void: _steps += 1)
	_watch()
	await _wait(0.5)
	var realm: Node3D = _descent.get_node("Realm")
	var house: Node = _level.get_node("StandInHouse")
	var pieces: int = _count(house)
	_check("nothing happens before the player moves", _events.is_empty() and realm.get_child_count() == 0)
	_check("the seal is open and the bottom is shut at the start", not _blocks("Seal") and _blocks("EndWall"))

	var point: Callable = func(name: String) -> Vector3: return (_descent.get_node("Points/" + name) as Node3D).global_position
	var top: Vector3 = _descent.to_global(Vector3(2.6, 0, 0))
	_check("walks to the top of the stairs", await _walk([top]))
	_check("loading has started there", _events.has("load_started"))
	var back: Node3D = _descent.get_node("Checkpoint/ReturnPoint")
	_check("the checkpoint in the mouth was taken, and looks down the way in", Progress.has(&"descent_mouth") and (-back.global_basis.z).dot(_descent.global_basis.x) > 0.99 and _descent.to_local(back.global_position).x < 2.0)
	var landing_1: Vector3 = _descent.to_global(Vector3(12.6, -5.04, 0))
	var rain: Node3D = _level.get_node("Rain")
	_check("the rain is drawn at the top", rain.visible)
	_check("walks down the first flight", await _walk([landing_1], 20.0), "at %s" % _player.global_position)
	_check("underground the rain is no longer drawn", not rain.visible and (_descent.get_node("RainCover") as RainCover).is_covered)
	_check("the house is all still there on the first flight", _count(house) == pieces and not _events.has("way_back_closed"))
	var landing_2: Vector3 = _descent.to_global(Vector3(12.6, -11.16, 12.6))
	_check("walks down the second flight", await _walk([landing_2], 20.0), "at %s" % _player.global_position)
	# The walk is run faster than a clock here, the loading is not: give it the seconds a real walk down two flights takes.
	var load_began: int = Time.get_ticks_msec()
	while not _events.has("realm_ready") and Time.get_ticks_msec() - load_began < 12000:
		await get_tree().process_frame
	print("      waited %.1f real seconds more for the realm" % ((Time.get_ticks_msec() - load_began) / 1000.0))
	_check("the realm is in before the second bend, both parts", _events.has("realm_ready") and realm.get_child_count() == 2, str(_events))
	_check("never two parts in one frame", _most_came == 1, str(_most_came))
	_check("the bottom has opened", not _blocks("EndWall"))
	_check("the way back is still open on the second landing", not _blocks("Seal"))
	_check("the flashlight flickers by now, but still shines", ambush.is_flickering and light.flicker_always and not light.is_blacked_out() and not creature.visible)
	_check("walks on to the attack point", await _walk([point.call("AttackPoint")], 20.0), "at %s" % _player.global_position)
	_check("the way back closed first, then the attack point", _events.find("way_back_closed") >= 0 and _events.find("way_back_closed") < _events.find("attack_point_reached"), str(_events))
	_check("the seal is shut", _blocks("Seal"))
	var camera: Camera3D = _player.get_node("Head/Camera")
	_check("the player's view has the realm's air and sees far", camera.environment == _descent.realm_environment and camera.environment != null and camera.far >= 200000.0, str(camera.far))
	_check("the flashlight has failed and the glow is coming up", light.is_blacked_out() and ambush.has_flashlight_failed and glow.visible)
	_check("the flicker got worse on the way", light.flicker_rate > 2.0, str(light.flicker_rate))
	var first_gap: float = ambush.creature_distance()
	_check("the creature is there, well below", creature.visible and first_gap > 5.0 and creature.global_position.y < _player.global_position.y - 2.0, str(first_gap))
	await _wait(5.0)
	var gap: float = ambush.creature_distance()
	_check("it comes up slowly", gap < first_gap - 1.0 and gap > first_gap - 3.0, "%.2f then %.2f" % [first_gap, gap])
	_check("the flashlight stays dark", light.is_blacked_out())
	_check("the glow stays faint", glow.light_energy > 0.0 and glow.light_energy <= ambush.glow_energy + 0.001, str(glow.light_energy))
	await _fight(ambush, creature, light)
	var bottom: Vector3 = point.call("Arrival")
	_check("walks to the bottom", await _walk([bottom], 20.0), "at %s" % _player.global_position)
	_check("arrived", _events.has("arrived"))
	await _wait(1.0)
	_check("the house is gone", not is_instance_valid(house) and _events.has("unload_finished"))
	_check("it went a few pieces at a time", _most_gone <= 12 and _frames_going >= 10, "%d at most in a frame, over %d frames, %d nodes" % [_most_gone, _frames_going, pieces])
	_check("walks out onto the realm's floor", await _walk([realm.to_global(Vector3(-4.0, 0, 0))], 12.0), "at %s" % _player.global_position)
	_check("stands on it", _player.is_on_floor() and absf(_player.global_position.y - realm.global_position.y) < 0.2, str(_player.global_position.y))
	# The path: one horseshoe, down to the door. Every slab in turn, at a sprint.
	var entry: Node3D = realm.get_node("RealmEntry")
	var door: Node3D = entry.get_node("ExitDoor")
	_check("the door is off to the side of the start and below it", absf(realm.to_local(door.global_position).z) > 30.0 and realm.to_local(door.global_position).y < -20.0 and absf(realm.to_local(door.global_position).x) < 15.0, str(realm.to_local(door.global_position)))
	(_player.get_node("Death") as Death).restart = false
	_player.global_position = realm.to_global(Vector3(-2.0, 0.1, 0))
	await _wait(0.3)
	_check("cannot go back up past the seal", not await _walk([landing_2, landing_1, top], 45.0))
	Input.action_release("move_forward")
	Input.action_release("sprint")
	# Stepping off the path is a long fall, and it kills.
	var death: Death = _player.get_node("Death")
	death.restart = false
	var fell: Array[bool] = [false]
	var zone: FallZone = realm.get_node("RealmEntry/Fall")
	zone.fall_seconds = 3.0
	zone.player_fell.connect(func() -> void: fell[0] = true)
	_player.global_position = realm.to_global(Vector3(-30.0, 1.0, 20.0))
	var falling: float = 0.0
	while not death.is_dying and falling < 25.0:
		await _wait(0.2)
		falling += 0.2
	_check("falling off kills", fell[0] and death.is_dying, "%.1f s, at %s" % [falling, realm.to_local(_player.global_position)])
	while falling < 35.0 and (death.get_node("Screen/Black") as CanvasItem).visible == false:
		await _wait(0.2)
		falling += 0.2
	await _wait(2.0)
	death.is_dying = false
	_player.set_physics_process(true)
	_player.set_process(true)
	_player.set_process_unhandled_input(true)
	# With the restart on, a kill by the creature goes to the player's own death scene.
	ambush.restart_when_killed = true
	var done: Array[bool] = [false]
	death.finished.connect(func() -> void: done[0] = true)
	ambush.call("_kill")
	var waited: float = 0.0
	while not done[0] and waited < 20.0:
		await _wait(0.2)
		waited += 0.2
	_check("a kill is handed to the player's death scene, which runs to its end", death.is_dying and done[0], "%.1f s" % waited)
	print("events: %s" % str(_events))
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


## The fight on the stairs: shots, the struggle, dying and driving it off.
func _fight(ambush: StairAmbush, creature: Node3D, light: Flashlight) -> void:
	var seen: Array[String] = []
	for event: String in ["driven_off", "key_pressed_right", "broke_free", "killed_player", "ended"]:
		ambush.connect(event, func() -> void: seen.append(event))
	ambush.restart_when_killed = false
	var pistol: Pistol = _player.get_node("Head/Camera/Pistol")
	var flash: Light3D = pistol.get_node("Flash")

	# A hit knocks it back.
	var before: float = ambush.creature_distance()
	ambush.take_shot(creature.global_position, Vector3.DOWN)
	await _wait(0.5)
	var after: float = ambush.creature_distance()
	_check("a hit knocks it back down", ambush.hits == 1 and after > before + 1.0, "%.2f then %.2f" % [before, after])
	await _wait(0.2)
	_check("it stands still a moment after a hit", absf(ambush.creature_distance() - after) < 0.05)
	await _wait(2.0)
	_check("then it comes on again", ambush.creature_distance() < after - 0.3, str(ambush.creature_distance()))

	# A real shot from the pistol in the player's hand.
	Inventory.weapon = load("res://resources/items/pistol.tres") as Item
	Inventory.rounds = 13
	pistol.spread_hip = 0.0
	await _wait(0.6)
	var into: Array[Node] = []
	pistol.hit.connect(func(_point: Vector3, body: Node) -> void: into.append(body))
	_check("on the flat at the bottom the stairs' ceiling hides all but its legs", not _sees(creature, 1.3) and _sees(creature, 0.3))
	_check("it comes into sight on the stairs", await _shoot_when_seen(pistol, creature))
	_check("a bullet from the pistol reaches it", ambush.hits == 2 and into.size() == 1 and into[0].name == "HitBody", "hits %d, into %s" % [ambush.hits, str(into)])
	_check("the muzzle flash is the light, and reaches it", flash.visible and flash.global_position.distance_to(creature.global_position + Vector3.UP * 1.2) < (flash as OmniLight3D).omni_range, "%.1f m" % flash.global_position.distance_to(creature.global_position))
	await _wait(0.3)
	# The flash waits for a drawn frame before it goes, and a headless run draws none.
	var is_drawing: bool = DisplayServer.get_name() != "headless"
	_check("the flash is gone again and the flashlight is still dark", (not flash.visible or not is_drawing) and light.is_blacked_out())

	# It reaches the player: the struggle.
	ambush.climb_speed = 2.0
	_check("it reaches the player and takes hold", await _until_struggle(ambush) and _events.has("reached_player") and _player.is_held(), "%.2f m" % ambush.creature_distance())
	var key: Label = ambush.get_node("Screen/Key")
	_check("a key is shown with its time", key.visible and key.text != "" and (ambush.get_node("Screen/Time") as Control).visible and ambush.asked_actions.has(ambush.asked_action), key.text)
	var hits_before: int = ambush.hits
	ambush.take_shot(creature.global_position, Vector3.DOWN)
	_check("shots do nothing while it has hold", ambush.hits == hits_before)
	var held_at: Vector3 = _player.global_position
	Input.action_press("move_forward")
	await _wait(0.4)
	Input.action_release("move_forward")
	_check("the player cannot walk away", _player.global_position.distance_to(held_at) < 0.05)
	for press: int in ambush.presses:
		await _press(ambush.asked_action)
	_check("the right keys tear free", seen.has("broke_free") and seen.count("key_pressed_right") == ambush.presses and not ambush.is_struggling and not _player.is_held() and not key.visible, str(seen))
	await _wait(0.6)
	_check("it is thrown back down", ambush.creature_distance() > 3.5, str(ambush.creature_distance()))

	# The second time it has hold: a wrong key.
	_check("it comes again", await _until_struggle(ambush))
	var wrong: StringName = &"move_left" if ambush.asked_action != &"move_left" else &"move_right"
	await _press(wrong)
	_check("a wrong key kills", ambush.has_killed and seen.has("killed_player") and not ambush.is_struggling, str(seen))
	await _wait(1.0)
	_check("dead, it comes no nearer and nothing more is asked", not ambush.is_struggling and not key.visible)

	# Again from the bottom: too slow.
	seen.clear()
	ambush.end()
	ambush.send_creature()
	_check("sent again, it starts from the bottom", ambush.creature_distance() > 8.0 and not ambush.has_killed and ambush.hits == 0, str(ambush.creature_distance()))
	_check("it comes again after that", await _until_struggle(ambush))
	await _wait(ambush.press_seconds + 0.3)
	_check("too slow kills", ambush.has_killed and seen.has("killed_player"), str(seen))

	# Again from the bottom: enough shots drive it off.
	seen.clear()
	ambush.end()
	ambush.send_creature()
	await _wait(0.3)
	var shots: Array[String] = []
	for shot: int in ambush.hits_to_drive_off:
		var rounds: int = Inventory.rounds
		var found: int = into.size()
		var ready: float = pistol.get("_wait_left")
		var was_seen: bool = await _shoot_when_seen(pistol, creature)
		shots.append("seen %s, %d rounds, fired %s, into %s, at %.1f m, wait %.3f, coming %s, hold %s" % [was_seen, rounds, Inventory.rounds < rounds, into.back().get_path() if into.size() > found else "nothing", ambush.creature_distance(), ready, ambush.is_creature_coming, ambush.is_struggling])
		await _wait(pistol.shot_seconds + 0.1)
	_check("enough hits drive it off", ambush.is_driven_off and seen.has("driven_off") and ambush.hits == ambush.hits_to_drive_off, "hits %d; %s" % [ambush.hits, " | ".join(shots)])
	_check("the flashlight is still dark right after", light.is_blacked_out())
	await _wait(ambush.flashlight_back_seconds + 4.0)
	_check("then it is gone and the flashlight works again", seen.has("ended") and not creature.visible and not light.is_blacked_out() and not light.flicker_always and is_equal_approx(light.flicker_rate, 1.0), str(light.flicker_rate))
	_check("its steps were told", _steps > 5, str(_steps))
	Inventory.weapon = null
	Inventory.rounds = 0


func _aim_at(creature: Node3D) -> void:
	var view: Vector2 = _player.view_toward(creature.global_position + Vector3.UP * 1.3)
	_player.set_view(view.x, view.y)


## Is there a clear line from the eyes to the creature, this high above its feet?
func _sees(creature: Node3D, height: float) -> bool:
	var eyes: Vector3 = (_player.get_node("Head/Camera") as Node3D).global_position
	var ray := PhysicsRayQueryParameters3D.create(eyes, creature.global_position + Vector3.UP * height, 0b1001, [_player.get_rid()])
	var found: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(ray)
	return not found.is_empty() and (found["collider"] as Node).name == "HitBody"


## Waits until its chest can be seen, then aims and pulls the trigger. False if it never shows.
func _shoot_when_seen(pistol: Pistol, creature: Node3D) -> bool:
	var waited: float = 0.0
	while not _sees(creature, 1.3):
		await get_tree().physics_frame
		waited += 1.0 / 60.0
		if waited > 30.0:
			return false
	_aim_at(creature)
	await get_tree().physics_frame
	pistol.shoot()
	return true


func _until_struggle(ambush: StairAmbush) -> bool:
	var waited: float = 0.0
	while not ambush.is_struggling and waited < 40.0:
		await _wait(0.1)
		waited += 0.1
	return ambush.is_struggling


## Presses a key for one frame, as a player would.
func _press(action: StringName) -> void:
	await get_tree().process_frame
	Input.action_press(action)
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(action)
	await get_tree().process_frame


## Counts, every frame, how much came and went.
func _watch() -> void:
	var house: Node = _level.get_node("StandInHouse")
	var realm: Node = _descent.get_node("Realm")
	var before: int = _count(house)
	var parts: int = 0
	while is_instance_valid(_descent):
		await get_tree().process_frame
		var now: int = _count(house) if is_instance_valid(house) else 0
		if now < before:
			_most_gone = maxi(_most_gone, before - now)
			_frames_going += 1
		before = now
		_most_came = maxi(_most_came, realm.get_child_count() - parts)
		parts = realm.get_child_count()


func _count(node: Node) -> int:
	return node.find_children("*", "", true, false).size() + 1


func _blocks(wall: String) -> bool:
	var shape: CollisionShape3D = _descent.get_node(wall + "/Collision")
	return not shape.disabled and (_descent.get_node(wall) as Node3D).visible


## Walks with the real keys, as a player would, sprinting. False if a point is not reached in time.
func _walk(points: Array[Vector3], seconds: float = 12.0) -> bool:
	Input.action_press("sprint")
	for target: Vector3 in points:
		var left: float = seconds
		while Vector2(_player.global_position.x - target.x, _player.global_position.z - target.z).length() > 0.35 or absf(_player.global_position.y - target.y) > 1.2:
			_player.rotation.y = atan2(_player.global_position.x - target.x, _player.global_position.z - target.z)
			Input.action_press("move_forward")
			await get_tree().physics_frame
			left -= 1.0 / Engine.physics_ticks_per_second
			if left <= 0.0:
				Input.action_release("move_forward")
				return false
	Input.action_release("move_forward")
	return true


## Other checks save the level again as a file of their own and load that, also twice. The stairs must
## then still be joined to their ambush once, not twice (Godot says "already connected" otherwise).
func _check_repacked() -> void:
	var level: Node = LEVEL.instantiate()
	var packed: PackedScene = PackedScene.new()
	packed.pack(level)
	level.free()
	var path: String = "user://descent_check_repacked_%d.tscn" % OS.get_process_id()
	ResourceSaver.save(packed, path)
	var good: bool = true
	var note: String = ""
	for _round: int in 2:
		var copy: Node = (ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate()
		add_child(copy)
		await get_tree().process_frame
		var descent: Descent = copy.get_node("Descent")
		var ambush: StairAmbush = descent.get_node("Ambush")
		var closed: int = descent.way_back_closed.get_connections().filter(func(link: Dictionary) -> bool: return (link["callable"] as Callable).get_object() == ambush).size()
		var attack: int = descent.attack_point_reached.get_connections().filter(func(link: Dictionary) -> bool: return (link["callable"] as Callable).get_object() == ambush).size()
		good = good and closed == 1 and attack == 1
		note += "%d and %d  " % [closed, attack]
		copy.free()
		await get_tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check("a level saved again and loaded twice joins the stairs to the ambush once each time", good, note)


func _check(what: String, is_good: bool, note: String = "") -> void:
	if not is_good:
		_failed += 1
	print("%s  %s%s" % ["ok  " if is_good else "FAIL", what, "" if is_good or note == "" else "  [%s]" % note])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
