extends Node
## Checks the run along the realm's path: the stop, the path falling behind, the things to dodge,
## the ways to die, and starting again at the foot of the stairs.
## Run headless: godot --headless --fixed-fps 60 --path . res://tests/realm_escape_check.tscn

const LEVEL: PackedScene = preload("res://scenes/test/descent_test.tscn")
const ROCK: PackedScene = preload("res://scenes/levels/realm/falling_rock.tscn")
const ROOF: PackedScene = preload("res://scenes/levels/realm/roof_slab.tscn")
const FIRE: PackedScene = preload("res://scenes/levels/realm/fireball.tscn")

var _failed: int = 0
var _level: Node3D
var _player: PlayerController
var _descent: Descent
var _realm: Node3D
var _entry: Node3D
var _escape: RealmEscape
var _death: Death
var _events: Array[String] = []
var _least_gap: float = INF
var _is_measuring: bool = false
var _frames: int = 0


func _ready() -> void:
	get_tree().create_timer(260.0).timeout.connect(func() -> void:
		print("FAIL  ran out of time")
		get_tree().quit(1))
	Progress.clear()
	await _start_level()
	await _to_the_bottom()
	_check("the checkpoint at the foot of the stairs was taken", Progress.checkpoint_id() == &"realm_path_start")
	await _run()
	await _deaths()
	await _again()
	Input.action_release("move_forward")
	Input.action_release("sprint")
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _physics_process(_delta: float) -> void:
	_frames += 1
	if _is_measuring and _escape != null and is_instance_valid(_escape) and _escape.is_running:
		_least_gap = minf(_least_gap, _escape.call("_along_of", _player.global_position) - _escape.front())


func _start_level() -> void:
	_level = LEVEL.instantiate()
	add_child(_level)
	_player = _level.get_node("Player")
	_descent = _level.get_node("Descent")
	_death = _player.get_node("Death")
	_death.restart = false
	_realm = _descent.get_node("Realm")
	await _wait(0.3)


func _to_the_bottom() -> void:
	_descent.start_loading()
	while not _descent.is_realm_ready:
		await _wait(0.1)
	_descent.close_way_back()
	(_descent.get_node("Ambush") as StairAmbush).end()
	_find_realm()
	_player.global_position = _realm.to_global(Vector3(-2.0, 0.1, 0))
	await _wait(0.5)


func _find_realm() -> void:
	_entry = _realm.get_node("RealmEntry")
	_escape = _entry.get_node("Escape")
	for event: String in ["shake_started", "looked_back", "stairs_fell", "reached_door"]:
		_escape.connect(event, func() -> void: _events.append(event))


## The whole run, as a player who knows it: sprint, step round the rocks, crawl under the slab, wait for the fire.
func _run() -> void:
	var hazards: Node3D = _entry.get_node("Hazards")
	var seen: Dictionary[String, bool] = {}
	for rock: String in ["Rock_1", "Rock_2", "Rock_3"]:
		(hazards.get_node(rock) as FallingRock).fell.connect(func() -> void: seen[rock] = true)
		(hazards.get_node(rock) as FallingRock).hit_player.connect(func() -> void: seen["hit by " + rock] = true)
	var roof: RoofSlab = hazards.get_node("RoofSlab")
	roof.landed.connect(func() -> void: seen["roof"] = true)
	roof.hit_player.connect(func() -> void: seen["hit by the roof"] = true)
	for fire: String in ["Fire_1", "Fire_2"]:
		(hazards.get_node(fire) as Fireball).launched.connect(func() -> void: seen[fire] = true)
		(hazards.get_node(fire) as Fireball).hit_player.connect(func() -> void: seen["hit by " + fire] = true)

	var slabs: Array[Node3D] = []
	for node: Node in _entry.get_node("Path").get_children():
		if node.name.begins_with("Slab_"):
			slabs.append(node)
	_check("the path is loose slabs, each a body of its own", slabs.size() >= 20 and slabs[0] is StaticBody3D, str(slabs.size()))
	var first: Vector3 = slabs[4].global_position
	var begin: Vector3 = slabs[0].global_position
	var landing: Node3D = slabs[-1]
	var stairs: Node3D = _descent.get_node("Stairs")
	var stairs_at: float = stairs.position.y

	# The calm walk, up to the stop.
	var time: float = 0.0
	var index: int = 0
	Input.action_press("sprint")
	while not _player.is_held() and index < slabs.size():
		if await _go(slabs[index].to_global(Vector3(0, 0.35, 0)), 15.0, true):
			index += 1
	_check("the player is stopped a short way along", _player.is_held() and _events == ["shake_started"], "%s at slab %d" % [str(_events), index + 1])
	_check("nothing has fallen before the stop", not _escape.is_running and is_instance_valid(slabs[0]) and slabs[0].global_position.distance_to(begin) < 0.01)
	var stop_at: Vector3 = _player.global_position
	var held: float = 0.0
	Input.action_press("move_forward")
	while _player.is_held() and held < 12.0:
		await _wait(0.1)
		held += 0.1
	Input.action_release("move_forward")
	_check("they are held for a few seconds and cannot walk on", held > 3.0 and held < 7.0 and _player.global_position.distance_to(stop_at) < 0.3, "%.1f s" % held)
	var rock: Node3D = _entry.get_node("StairRock")
	var toward: Vector3 = (rock.global_position - _player.global_position)
	toward.y = 0.0
	_check("their view was turned back to the stairs", _events.has("looked_back") and (-_player.global_basis.z).dot(toward.normalized()) > 0.8, str(_events))
	_check("the stairs have broken off and are falling", _events.has("stairs_fell") and stairs.position.y < stairs_at - 1.0 and _escape.is_running, "%.1f" % (stairs.position.y - stairs_at))
	_check("the first slabs are gone already", not is_instance_valid(slabs[0]) or slabs[0].global_position.y < begin.y - 10.0)

	# The run.
	_is_measuring = true
	var start: int = _frames
	var stops: Array[Dictionary] = _stops(slabs, index, hazards)
	var good: bool = true
	for stop: Dictionary in stops:
		if _death.is_dying:
			good = false
			break
		match stop["kind"]:
			"crawl":
				Input.action_press("crawl")
				good = await _go(stop["point"], 25.0) and good
				Input.action_release("crawl")
			"fire":
				var fire: Fireball = stop["fire"]
				Input.action_release("move_forward")
				await fire.passed
				good = await _go(stop["point"], 15.0) and good
			_:
				good = await _go(stop["point"], 15.0) and good
		if not good:
			print("      stopped on the way to %s, at %s" % [stop["point"], _player.global_position])
			break
	time = (_frames - start) / 60.0
	_is_measuring = false
	Input.action_release("move_forward")
	await _wait(0.3)
	_check("reaches the door alive", good and not _death.is_dying and _events.has("reached_door"), str(seen))
	print("      the run from the stop took %.1f s; the falling was never nearer than %.1f m" % [time, _least_gap])
	_check("the falling path never caught a player who made no mistake", _least_gap > 3.0, "%.1f m" % _least_gap)
	_check("all three rocks fell, the roof came down and both fires flew", seen.get("Rock_1", false) and seen.get("Rock_2", false) and seen.get("Rock_3", false) and seen.get("roof", false) and seen.get("Fire_1", false) and seen.get("Fire_2", false), str(seen))
	_check("nothing hit them", seen.keys().filter(func(key: String) -> bool: return key.begins_with("hit")).is_empty(), str(seen))
	_check("the path behind is gone", not is_instance_valid(slabs[4]) or slabs[4].global_position.y < first.y - 30.0)
	_check("the falling has stopped and the landing at the door still stands", _escape.is_over and not _escape.is_running and is_instance_valid(landing))
	var camera: Camera3D = _player.get_node("Head/Camera")
	_check("the view is still again", camera.h_offset == 0.0 and camera.v_offset == 0.0)


## Where to go, in order: every slab left, and between them the way past each thing to dodge.
func _stops(slabs: Array[Node3D], from: int, hazards: Node3D) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var extra: Array[Dictionary] = []
	for hazard: Node in hazards.get_children():
		var place: Node3D = hazard as Node3D
		if hazard is FallingRock:
			var side: float = -1.5 if place.name != "Rock_2" else 1.5
			extra.append({"at": place, "stops": [{"kind": "go", "point": place.to_global(Vector3(side, 0.3, 2.0))}, {"kind": "go", "point": place.to_global(Vector3(side, 0.0, -1.5))}]})
		elif hazard is RoofSlab:
			extra.append({"at": place, "stops": [{"kind": "go", "point": place.to_global(Vector3(0, 0.3, 1.7))}, {"kind": "crawl", "point": place.to_global(Vector3(0, -0.1, -1.7))}]})
		elif hazard is Fireball:
			extra.append({"at": place, "stops": [{"kind": "go", "point": place.to_global(Vector3(0, 0.3, 2.6))}, {"kind": "fire", "fire": hazard, "point": place.to_global(Vector3(0, -0.2, -2.4))}]})
	for index: int in range(from, slabs.size()):
		var here: Vector3 = slabs[index].global_position
		var after: Array[Dictionary] = []
		for entry: Dictionary in extra:
			var place: Vector3 = (entry["at"] as Node3D).global_position
			if _nearest(slabs, place) != index:
				continue
			var is_before: bool = index > 0 and place.distance_to(slabs[index - 1].global_position) < place.distance_to(slabs[mini(index + 1, slabs.size() - 1)].global_position)
			if is_before:
				found.append_array(entry["stops"])
			else:
				after.append_array(entry["stops"])
		# A slab's middle is left out where something to dodge stands on it.
		var is_free: bool = true
		for entry: Dictionary in extra:
			if (entry["at"] as Node3D).global_position.distance_to(here) < 3.5:
				is_free = false
		if is_free:
			found.append({"kind": "go", "point": slabs[index].to_global(Vector3(0, 0.35, 0))})
		found.append_array(after)
	return found


func _nearest(slabs: Array[Node3D], place: Vector3) -> int:
	var best: int = 0
	for index: int in slabs.size():
		if slabs[index].global_position.distance_to(place) < slabs[best].global_position.distance_to(place):
			best = index
	return best


## Each thing kills on its own, tried on the landing at the door.
func _deaths() -> void:
	var door: Node3D = _entry.get_node("ExitDoor")
	var spot: Vector3 = _entry.get_node("Escape/DoorReach").global_position + Vector3(0, -1.4, 0)
	var rock: FallingRock = ROCK.instantiate()
	rock.starts_armed = true
	_level.add_child(rock)
	rock.global_position = spot
	_player.global_position = spot + Vector3(0, 0.1, 0)
	await _wait(0.3)
	rock.call("_on_trigger", _player)
	await _until_dying(6.0)
	_check("standing under a rock as it falls kills", _death.is_dying)
	await _alive_again()
	rock.queue_free()

	var fire: Fireball = FIRE.instantiate()
	fire.starts_running = true
	_level.add_child(fire)
	fire.global_position = spot
	_player.global_position = spot + Vector3(0, 0.1, 0)
	await _until_dying(8.0)
	_check("standing in a fireball's way kills", _death.is_dying)
	await _alive_again()
	fire.queue_free()

	var roof: RoofSlab = ROOF.instantiate()
	roof.starts_armed = true
	roof.settles_on_ground = false
	_level.add_child(roof)
	roof.global_position = spot
	_player.global_position = spot + Vector3(0, 0.1, 0)
	await _wait(0.3)
	roof.call("_on_trigger", _player)
	await _until_dying(6.0)
	_check("standing under the roof as it lands kills", _death.is_dying)
	await _alive_again()
	roof.queue_free()
	_check("the door is still there", is_instance_valid(door))

	# The long fall.
	var zone: FallZone = _entry.get_node("Fall")
	var fall: Array[String] = []
	zone.player_fell.connect(func() -> void: fall.append("fell"))
	zone.terminal_velocity_reached.connect(func() -> void: fall.append("terminal"))
	zone.hit_lava.connect(func() -> void: fall.append("lava"))
	_player.global_position = _realm.to_global(Vector3(-30.0, -5.0, 20.0))
	var waited: float = 0.0
	while fall.is_empty() and waited < 12.0:
		await _wait(0.1)
		waited += 0.1
	_check("stepping off starts the long fall, not the dark at once", fall == ["fell"] and not _death.is_dying and zone.is_falling, "%s after %.1f s" % [str(fall), waited])
	await _wait(2.5)
	var head: Node3D = _player.get_node("Head")
	_check("they tip over to look down and fall at a body's speed", head.rotation.x < deg_to_rad(-70.0) and zone.speed >= 20.0 and zone.speed <= 56.0 and not _death.is_dying, "%.0f degrees, %.0f m/s" % [rad_to_deg(head.rotation.x), zone.speed])
	_check("the wind streams past", (zone.get_node("Wind") as CPUParticles3D).emitting)
	waited = 0.0
	while not _death.is_dying and waited < 25.0:
		await _wait(0.1)
		waited += 0.1
	var lava: float = _entry.global_position.y - zone.depth
	_check("the fall lasts about as long as it is set to, and ends in the lava and the dark", _death.is_dying and fall == ["fell", "terminal", "lava"] and absf(waited + 2.5 - zone.fall_seconds) < 2.0 and _player.global_position.y < lava + 200.0, "%s, %.1f s, %.0f m over the lava" % [str(fall), waited + 2.5, _player.global_position.y - lava])
	await _wait(2.0)


## The level starts again: the player is at the foot of the stairs in the realm, and there is no stop this time.
func _again() -> void:
	_level.free()
	_events.clear()
	await _start_level()
	await _wait(0.4)
	_check("the realm is in at once when the level starts again", _descent.is_realm_ready and _realm.get_child_count() == 2 and _descent.is_way_back_closed, str(_realm.get_child_count()))
	_find_realm()
	var start: Vector3 = _realm.to_global(Vector3(-2.5, 0.05, 0))
	_check("the player stands at the start of the path, looking along it", _player.global_position.distance_to(start) < 1.0 and (-_player.global_basis.z).dot(-_realm.global_basis.x) > 0.95, str(_realm.to_local(_player.global_position)))
	var camera: Camera3D = _player.get_node("Head/Camera")
	_check("the view has the realm's air", camera.environment == _descent.realm_environment and camera.far >= 200000.0)
	_check("the house is gone", _level.get_node_or_null("StandInHouse") == null or _level.get_node("StandInHouse").get_child_count() == 0)
	_check("the flashlight works", not _player.flashlight.is_blacked_out())
	_check("the path is whole and nothing falls while they stand", not _escape.is_running and _entry.get_node("Path").get_child_count() >= 20)
	await _go(_realm.to_global(Vector3(-8.0, 0.1, 0)), 10.0)
	await _wait(0.3)
	_check("a few steps in, the path starts to fall, with no stop", _escape.is_running and not _player.is_held() and _events.has("stairs_fell") and not _events.has("shake_started"), str(_events))
	var slab: Node3D = _entry.get_node("Path/Slab_04")
	await _go(slab.to_global(Vector3(0, 0.35, 0)), 15.0)
	_check("they can run on", not _death.is_dying and not _player.is_held())


func _until_dying(seconds: float) -> void:
	var waited: float = 0.0
	while not _death.is_dying and waited < seconds:
		await _wait(0.1)
		waited += 0.1


func _alive_again() -> void:
	await _wait(_death.dark_seconds + 0.4)
	_death.is_dying = false
	(_death.get_node("Screen/Black") as CanvasItem).hide()
	_player.set_physics_process(true)
	_player.set_process(true)
	_player.set_process_unhandled_input(true)


## Sprints (or crawls, if that key is down) to a point. With `until_held`, being stopped on the way ends it.
func _go(target: Vector3, seconds: float, until_held: bool = false) -> bool:
	var left: float = seconds
	while Vector2(_player.global_position.x - target.x, _player.global_position.z - target.z).length() > 0.3:
		if _death.is_dying or (until_held and _player.is_held()):
			Input.action_release("move_forward")
			return false
		_player.rotation.y = atan2(_player.global_position.x - target.x, _player.global_position.z - target.z)
		Input.action_press("move_forward")
		await get_tree().physics_frame
		left -= 1.0 / Engine.physics_ticks_per_second
		if left <= 0.0:
			Input.action_release("move_forward")
			return false
	return true


func _check(what: String, is_good: bool, note: String = "") -> void:
	if not is_good:
		_failed += 1
	print("%s  %s%s" % ["ok  " if is_good else "FAIL", what, "" if note == "" else "  [%s]" % note])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
