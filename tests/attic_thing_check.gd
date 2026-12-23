extends Node3D
## Checks the attic's things where they lie in the maze: hidden under their sheets, out when the player
## walks up or an ambush calls them, coming round the walls slower than a walk and catching a player who
## stops, roused by the flashlight, back under the sheet when the player is gone, down for good after
## enough shots.
## Run headless: godot --headless --path . --fixed-fps 60 res://tests/attic_thing_check.tscn
## One part only, so parts can run side by side: -- --part=hidden, ambush, sprint or shots

const FLOOR: float = 8.55

var _failed: int = 0
var _plan: Dictionary
var _path: Array[Vector3] = []
var _player: PlayerController
var _flashlight: Flashlight
var _house: Node3D
var _first: AtticThing
var _second: AtticThing
var _ambush: AtticAmbush


func _ready() -> void:
	get_tree().create_timer(280.0).timeout.connect(func() -> void: get_tree().quit(1))
	_plan = JSON.parse_string(FileAccess.get_file_as_string("res://tests/attic_maze.json"))
	for cell: Array in _plan["path"]:
		_path.append(Vector3(_plan["x0"] + (cell[0] + 0.5) * _plan["cell"], FLOOR, _plan["z0"] + (cell[1] + 0.5) * _plan["cell"]))
	_player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	(_player.get_node("Death") as Node).set("listen_to_enemies", false)
	add_child(_player)
	_player.set_physics_process(false)
	_flashlight = _player.find_children("*", "Flashlight", true, false)[0]

	if _wants("hidden"):
		await _part_hidden()
	if _wants("ambush"):
		await _part_ambush()
	if _wants("sprint"):
		await _part_sprint()
	if _wants("shots"):
		await _part_shots()
	Progress.clear()
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _part_hidden() -> void:
	# Hidden.
	await _fresh()
	_put_player(_path[1])
	await _wait(1.0)
	var body: Node3D = _first.get_node("Body")
	_check("both lie hidden under their sheets, out of reach", _first.state == AtticThing.State.HIDDEN and _second.state == AtticThing.State.HIDDEN and not body.visible and _first.collision_layer == 0 and _first.get_node_or_null("Cover") != null)
	_first.take_shot(_first.global_position, Vector3.FORWARD)
	_check("a hidden one cannot be shot", _first.health == 10 and _first.state == AtticThing.State.HIDDEN)

	# Every one that is placed.
	var things: Array[Node] = _house.get_node("AtticMaze/Monsters").get_children()
	var ids: Dictionary[StringName, bool] = {}
	var bad: String = ""
	for node: Node in things:
		var thing: AtticThing = node as AtticThing
		ids[thing.dead_id] = true
		var from: Vector3 = thing.global_position + Vector3(0.0, 0.9, 0.0)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - thing.global_basis.z * 2.4, 1))
		if thing.state != AtticThing.State.HIDDEN or not hit.is_empty() or thing.dead_id == &"":
			bad += " " + thing.name
	_check("all %d lie hidden with open floor to crawl out onto, each with its own name" % things.size(), bad == "" and ids.size() == things.size() and things.size() >= 9, bad)
	bad = ""
	var called: int = 0
	for node: Node in _house.get_node("AtticMaze/Ambushes").get_children():
		var ambush: AtticAmbush = node as AtticAmbush
		for path: NodePath in ambush.things:
			var thing: AtticThing = ambush.get_node_or_null(path) as AtticThing
			called += 1
			if thing == null or thing.wake_distance > 0.0 or (thing.call("_find_path", thing.global_position, ambush.global_position) as PackedVector3Array).is_empty():
				bad += " " + ambush.name
	_check("every ambush calls a thing that can walk to it", bad == "" and called >= 4, bad)
	var pickups: int = 0
	for node: Node in _house.get_node("AtticMaze/Pickups").get_children():
		if node is ItemPickup and (node as ItemPickup).item != null:
			pickups += 1
	_check("three batteries and three boxes of rounds lie in their dead ends", pickups == 6, str(pickups))

	# Walking up to the one in the dead end.
	var home: Vector3 = _first.global_position
	var into: Vector3 = _cell(10, 0)
	_put_player(_cell(11, 0))
	await _wait(1.0)
	_check("7 m off it stays hidden", _first.state == AtticThing.State.HIDDEN, str(_first.global_position.distance_to(_player.global_position)))
	_first.rush_distance = 0.5
	_first.wake_distance = 8.5
	_put_player(home + (into - home).normalized() * 8.2)
	_player.rotation.y = atan2(-(into - home).x, -(into - home).z)
	await _wait(0.3)
	_check("walking up to it makes the sheet move", _first.state == AtticThing.State.CRAWLING_OUT and body.visible and _first.collision_layer == 8, str(_first.state))
	await _wait(_first.crawl_seconds + 0.15)
	_check("it crawls out toward the way in and stands", (_first.state == AtticThing.State.SNEAKING) and (_first.global_position - home).dot((into - home).normalized()) > 0.8 and absf(body.rotation.x) < 0.05, "%s %s" % [_first.state, _first.global_position - home])
	await _wait(0.4)
	_check("in the dark behind the player it only sneaks", _first.state == AtticThing.State.SNEAKING)
	_flashlight.turn_on()
	_look_at(_first)
	await _wait(0.6)
	_check("the flashlight on it makes it rush", _first.state == AtticThing.State.RUSHING, str(_first.state))
	_flashlight.call("_set_on", false)


func _part_ambush() -> void:
	# The ambush: one comes out behind and follows round the walls.
	await _fresh()
	var caught: Array[int] = [0]
	_second.caught_player.connect(func() -> void: caught[0] += 1)
	_first.wake_distance = 0.0
	_put_player(_ambush.global_position + Vector3(0.0, 0.0, 0.0))
	await _wait(0.3)
	_check("walking through the ambush calls out the one behind", _ambush.is_sprung and _second.state == AtticThing.State.CRAWLING_OUT, str(_second.state))
	var gap_at_start: float = _second.global_position.distance_to(_player.global_position)
	var walked: float = await _walk_on(6, 1.8, 14.0, caught)
	_check("a walking player keeps ahead of it", caught[0] == 0 and walked > 20.0, "caught %d after %.1f m" % [caught[0], walked])
	for i: int in 60 * 60:
		if caught[0] > 0:
			break
		await get_tree().physics_frame
	_check("it finds its way round the walls to a player who stops, and catches them", caught[0] == 1, "caught %d after %.1f m, began %.1f m behind, now %.1f m" % [caught[0], walked, gap_at_start, _second.global_position.distance_to(_player.global_position)])


func _part_sprint() -> void:
	await _fresh()
	var caught: Array[int] = [0]
	_second.caught_player.connect(func() -> void: caught[0] += 1)
	_first.wake_distance = 0.0
	_put_player(_ambush.global_position)
	await _wait(0.3)
	await _walk_on(6, 3.2, 20.0, caught)
	_check("a sprinting player keeps ahead of it", caught[0] == 0 and _second.global_position.distance_to(_player.global_position) > 4.0, "caught %d, gap %.1f" % [caught[0], _second.global_position.distance_to(_player.global_position)])

	# Gone down the hatch.
	_second.give_up_seconds = 1.0
	var hid: Array[int] = [0]
	_second.hid_again.connect(func() -> void: hid[0] += 1)
	var nest: Vector3 = _second.get("_home").origin
	_player.global_position = Vector3(50.0, 4.8, 13.0)
	for i: int in 60 * 90:
		if hid[0] > 0:
			break
		await get_tree().physics_frame
	_check("with the player gone it goes back under its sheet", hid[0] == 1 and _second.state == AtticThing.State.HIDDEN and _second.global_position.distance_to(nest) < 0.1 and not (_second.get_node("Body") as Node3D).visible, "%s %s" % [_second.global_position, nest])


func _part_shots() -> void:
	# Blows with the bat, by a player who stands still: at the bat's best pace, then a late one.
	for pace: float in [2.0, 2.3]:
		var caught: Array[int] = [0]
		await _bat_fight(caught)
		_first.take_blow(_first.global_position, 0.5)
		_check("%.1f s: a blow hurts it and rouses it" % pace, _first.health == 9 and _first.state == AtticThing.State.RUSHING, str(_first.health))
		await _wait(0.8)
		_check("%.1f s: it is knocked back out of reach and stands" % pace, absf(_gap() - 2.9) < 0.25, "%.2f m" % _gap())
		await _wait(pace - 0.8)
		var gaps: String = ""
		var in_reach: bool = true
		for i: int in 4:
			gaps += " %.2f" % _gap()
			in_reach = in_reach and _gap() < 1.7
			_first.take_blow(_first.global_position, 0.5)
			await _wait(pace)
		_check("%.1f s: it is in the bat's reach at every swing, and never catches the player" % pace, in_reach and caught[0] == 0 and _first.state == AtticThing.State.RUSHING, "gaps%s, caught %d" % [gaps, caught[0]])
		_first.take_blow(_first.global_position, 0.5)
		_check("%.1f s: the sixth drops it" % pace, _first.state == AtticThing.State.DEAD)
	var caught_after: Array[int] = [0]
	await _bat_fight(caught_after)
	_first.take_blow(_first.global_position, 0.5)
	await _wait(6.0)
	_check("a player who stops swinging is caught", caught_after[0] == 1)

	# Shots.
	await _fresh()
	_put_player(_cell(11, 0))
	_first.come_out()
	await _wait(_first.crawl_seconds + 0.2)
	for i: int in 9:
		_first.take_shot(_first.global_position, Vector3.FORWARD)
	_check("a shot makes it rush, and nine leave it up", _first.state == AtticThing.State.RUSHING and _first.health == 1 and _first.collision_layer == 8, str(_first.state))
	_first.take_shot(_first.global_position, Vector3.FORWARD)
	_check("the tenth drops it", _first.state == AtticThing.State.DEAD and _first.collision_layer == 0 and Progress.has(&"attic_thing_01_dead"))
	_house.queue_free()
	await get_tree().process_frame
	_load_house()
	await _wait(0.3)
	_put_player(_cell(10, 0))
	await _wait(1.0)
	_check("it stays down when the level starts again", _first.state == AtticThing.State.DEAD and (_first.get_node("Body") as Node3D).visible)


## A fresh one, out of its sheet and come within the bat's reach of a player who stands still.
func _bat_fight(caught: Array[int]) -> void:
	await _fresh()
	_first.caught_player.connect(func() -> void: caught[0] += 1)
	_put_player(_cell(11, 0))
	_first.come_out()
	for i: int in 60 * 20:
		if _first.state == AtticThing.State.RUSHING and _gap() < 1.5:
			break
		await get_tree().physics_frame


func _gap() -> float:
	return _first.global_position.distance_to(_player.global_position)


func _wants(part: String) -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			return argument == "--part=" + part
	return true


func _fresh() -> void:
	if _house != null:
		_house.queue_free()
		await get_tree().process_frame
	Progress.clear()
	_put_player(_path[1])
	_load_house()
	await _wait(0.3)


func _load_house() -> void:
	_house = (load("res://scenes/levels/house/house.tscn") as PackedScene).instantiate()
	add_child(_house)
	_first = _house.get_node("AtticMaze/Monsters/AtticThing01")
	_second = _house.get_node("AtticMaze/Monsters/AtticThing02")
	_ambush = _house.get_node("AtticMaze/Ambushes/Ambush01")
	_first.restart_when_caught = false
	_second.restart_when_caught = false


func _cell(x: int, z: int) -> Vector3:
	return Vector3(_plan["x0"] + (x + 0.5) * _plan["cell"], FLOOR, _plan["z0"] + (z + 0.5) * _plan["cell"])


func _put_player(at: Vector3) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO


func _look_at(thing: Node3D) -> void:
	var way: Vector3 = thing.global_position - _player.global_position
	_player.rotation.y = atan2(-way.x, -way.z)


## Moves the player on along the way through the maze from a square of it, at a speed, looking where
## they go. Returns how far they got.
func _walk_on(from: int, speed: float, seconds: float, caught: Array[int]) -> float:
	var walked: float = 0.0
	var next: int = from
	for i: int in int(seconds * 60.0):
		if caught[0] > 0 or next >= _path.size() - 1:
			break
		var gap: Vector3 = _path[next] - _player.global_position
		var step: float = speed / 60.0
		if gap.length() <= step:
			_player.global_position = _path[next]
			next += 1
		else:
			_player.global_position += gap.normalized() * step
			_player.rotation.y = atan2(-gap.x, -gap.z)
		walked += step
		await get_tree().physics_frame
	return walked


func _wait(seconds: float) -> void:
	for i: int in int(seconds * 60.0):
		await get_tree().physics_frame


func _check(what: String, is_good: bool, note: String = "") -> void:
	if not is_good:
		_failed += 1
	print("%s  %s%s" % ["ok  " if is_good else "FAIL", what, "" if is_good or note == "" else "  [%s]" % note.left(300)])
