extends Node
## Plays the first route by itself: walks it with the real player, uses what it finds,
## gets caught, and comes back at the checkpoint.
## Run: godot --headless --fixed-fps 60 --path . res://tests/route_check.tscn

const LEVEL: String = "res://scenes/test/route_test.tscn"

var _level: Node3D
var _player: PlayerController
var _entity: Entity
var _failed: int = 0
var _log: Array[String] = []


func _ready() -> void:
	get_tree().create_timer(600.0).timeout.connect(func() -> void: get_tree().quit(2))
	_run.call_deferred()


func _run() -> void:
	Progress.clear()
	Progress.note_opened.connect(func(_a: String, _b: String) -> void: _log.append("note"))
	Progress.message_shown.connect(func(text: String) -> void: _log.append(text))
	get_tree().current_scene = null
	get_tree().change_scene_to_file(LEVEL)
	await _new_level()
	await _check_opening()
	await _check_closets()
	await _check_landing()
	await _check_downstairs()
	await _check_caught()
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(_failed)


func _new_level() -> void:
	while get_tree().current_scene == null or get_tree().current_scene == _level:
		await get_tree().process_frame
	_level = get_tree().current_scene
	_player = Progress.find_player(_level)
	_entity = _level.find_children("*", "Entity", true, false)[0]
	# Out of the way until it is its turn.
	_entity.set_physics_process(false)
	await _frames(3)


func _check_opening() -> void:
	var opening: Opening = _level.get_node("Route/Opening")
	var door: Door = Progress.find_door(_level, opening.door_name)
	_say(door.is_open and not door.locked and absf(door.target_degrees()) > 5.0, "the bedroom door starts open a crack")
	_say(opening.is_playing, "the opening plays")
	var heard: Array[String] = []
	door.creaking.connect(func(_speed: float) -> void: heard.append("creaking"))
	door.swing_started.connect(func(_shut: bool) -> void: heard.append("swing_started"))
	door.swing_ended.connect(func(is_shut: bool) -> void: heard.append("shut" if is_shut else "stopped"))
	door.locked_shut.connect(func() -> void: heard.append("locked"))
	await opening.woke_up
	await _frames(120)
	_say(door.is_open, "the door waits until it is looked at")
	var target: Vector3 = door.to_global(Vector3(0.7, 1.25, 0.0))
	_look_at(target)
	var began: int = Engine.get_physics_frames()
	await door.swing_ended
	print("      it shut %.1f s after the look" % ((Engine.get_physics_frames() - began) / 60.0))
	_say(not door.is_open and not door.locked, "it shuts before it locks")
	await opening.finished
	_say(door.locked, "then it locks")
	_say(heard == ["creaking", "shut", "locked"], "the door says so in that order: %s" % [heard])
	_look_at(door.to_global(Vector3(0.7, 1.25, 0.0)))
	_say(door.get_prompt() == "Locked from the outside", "from inside it says it is locked from the outside")
	door.interact(_player)
	_say(door.locked, "it cannot be unlocked from inside")


func _check_closets() -> void:
	_say(await _walk([Vector3(15.7, 0, 4.2), Vector3(8.9, 0, 4.9)]), "walks to your closet")
	await _use_door("Door_YourCloset_to_Bedroom2", true)
	_say(await _walk([Vector3(8.85, 0, 1.83)]), "goes into your closet")
	var latch: Door = Progress.find_door(_level, "Door_ChildsCloset_to_ChildsRoom")
	_say(latch.locked, "the child's closet is latched")
	Input.action_press("crawl")
	await _frames(60)
	_say(await _walk([Vector3(5.85, 0, 1.83)], 40.0), "crawls through the hole")
	Input.action_release("crawl")
	await _frames(400)
	_say(not latch.locked and latch.is_open, "the latch lifts by itself")
	_say(latch.is_ajar() and latch.get_prompt() == "Open", "open a crack, E opens it further")
	latch.interact(_player)
	_say(latch.is_open and not latch.is_ajar(), "one push opens it wide")
	await _frames(80)
	Input.action_press("crouch")
	await _frames(40)
	_say(await _walk([Vector3(5.85, 0, 2.9), Vector3(5.85, 0, 5.2)], 30.0), "comes out in the child's room")
	Input.action_release("crouch")
	await _frames(40)


func _check_landing() -> void:
	await _walk([Vector3(3.66, 0, 8.6)])
	await _use_door("Door_ChildsRoom_to_LeftHall", true)
	_say(not Progress.has_checkpoint(), "no checkpoint yet")
	_say(await _walk([Vector3(3.66, 0, 12.5), Vector3(18.7, 0, 13.0)]), "walks through the left hall to the landing")
	_say(Progress.has_checkpoint(), "the landing is a checkpoint")
	var door: Door = Progress.find_door(_level, "Door_Bedroom2_to_Outside")
	_say(await _walk([Vector3(18.8, 0, 8.5)]), "stands outside the bedroom door")
	_say(door.get_prompt() == "Unlock", "from outside the lock turns")
	door.interact(_player)
	_say(not door.locked, "the bedroom door unlocks from outside")


func _check_downstairs() -> void:
	_say(await _walk([Vector3(19.5, 0, 11.3), Vector3(23.4, 0, 11.0), Vector3(23.4, 0, 23.0), Vector3(23.4, 0, 26.5), Vector3(13.4, 0, 26.2)], 60.0), "goes down the stairs to the table")
	_say(_player.global_position.y < 0.3, "is on the main floor")
	_look_at((_level.get_node("Route/GreatRoomTable/WelcomeNote") as Node3D).global_position + Vector3.UP * 0.04)
	await _frames(5)
	_say(_player._prompt.text.contains("Read the note"), "the note can be reached")
	await _press("interact")
	await _frames(5)
	_say(_log.has("note") and get_tree().paused, "the note opens and the game waits")
	await _press("interact")
	_say(not get_tree().paused, "E puts it down again")
	_look_at((_level.get_node("Route/GreatRoomTable/CellarKey") as Node3D).global_position + Vector3.UP * 0.05)
	await _frames(5)
	var cellar: Door = Progress.find_door(_level, "Door_RearHall_to_CellarStair")
	cellar.interact(_player)
	_say(cellar.locked, "the cellar stays locked without its key")
	await _press("interact")
	await _frames(5)
	_say(Progress.has(&"cellar_key"), "the key is taken")
	_say(await _walk([Vector3(20.0, 0, 27.0), Vector3(41.3, 0, 27.0), Vector3(41.3, 0, 13.4), Vector3(44.26, 0, 13.3)], 60.0), "walks to the cellar door")
	_say(cellar.get_prompt() == "Unlock", "the key fits")
	cellar.interact(_player)
	cellar.interact(_player)
	await _frames(80)
	# Shut slowly by the story, grabbed halfway, then shut and locked for real.
	cellar.shut(10.0)
	cellar.lock_door()
	await _frames(60)
	_say(not cellar.locked, "a door never locks while it is still open")
	cellar.interact(_player)
	await _frames(80)
	_say(cellar.is_open and not cellar.locked, "the player can grab it halfway")
	cellar.shut(60.0)
	cellar.lock_door()
	await _frames(150)
	_say(cellar.locked, "otherwise it locks when it is shut")
	cellar.unlock_door()
	cellar.interact(_player)
	await _frames(80)
	_say(await _walk([Vector3(44.26, 0, 16.0), Vector3(44.26, 0, 27.4)], 40.0), "goes down into the cellar")
	_say(Progress.has(&"cellar_reached"), "the route ends in the cellar")


func _check_caught() -> void:
	_player.flashlight.charge = 0.1
	_say(_entity.restart_when_caught, "being caught starts the level again")
	_entity.set_physics_process(true)
	_entity._catch()
	await _new_level()
	await _frames(10)
	var back: Vector3 = (_level.get_node("Route/LandingCheckpoint/ReturnPoint") as Node3D).global_position
	_say(_player.global_position.distance_to(back) < 0.3, "comes back at the landing")
	_say(not (_level.get_node("Route/Opening") as Opening).is_playing, "the opening does not play again")
	_say(_player.is_physics_processing(), "the player can move")
	_say(_player.flashlight.charge > 0.3, "the flashlight is as it was")
	_say(not Progress.has(&"cellar_key") and _level.has_node("Route/GreatRoomTable/CellarKey"), "the key is back on the table")
	_say(Progress.find_door(_level, "Door_Bedroom2_to_Outside").locked, "the bedroom door is locked again")
	_say(Progress.find_door(_level, "Door_RearHall_to_CellarStair").locked, "the cellar is locked again")
	_say(not Progress.find_door(_level, "Door_ChildsCloset_to_ChildsRoom").locked, "the closet door is still open")
	_say(await _walk([Vector3(19.5, 0, 11.3)]), "walks on from there")


func _use_door(door_name: String, wanted_open: bool) -> void:
	var door: Door = Progress.find_door(_level, door_name)
	if door.is_open != wanted_open:
		door.interact(_player)
	await _frames(80)


func _press(action: String) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await get_tree().process_frame
		await get_tree().process_frame


## Walks through the points in a straight line. False when it gets stuck.
func _walk(points: Array[Vector3], seconds: float = 25.0) -> bool:
	for point: Vector3 in points:
		var left: float = seconds * 60.0
		while Vector2(point.x - _player.global_position.x, point.z - _player.global_position.z).length() > 0.15:
			_player.rotation.y = atan2(_player.global_position.x - point.x, _player.global_position.z - point.z)
			Input.action_press("move_forward")
			await get_tree().physics_frame
			left -= 1.0
			if left <= 0.0:
				Input.action_release("move_forward")
				print("      stuck at %s on the way to %s" % [_player.global_position, point])
				return false
		Input.action_release("move_forward")
	await _frames(15)
	return true


func _look_at(point: Vector3) -> void:
	var gap: Vector3 = point - (_player.get_node("Head") as Node3D).global_position
	_player.rotation.y = atan2(-gap.x, -gap.z)
	(_player.get_node("Head") as Node3D).rotation.x = atan2(gap.y, Vector2(gap.x, gap.z).length())


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame


func _say(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1
