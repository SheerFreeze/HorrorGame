extends Node
## Plays the route by itself, from waking up to the end of the phone call: walks it with the
## real player, uses what it finds, dies, and comes back at the checkpoint.
## Run: godot --headless --fixed-fps 60 --path . res://tests/route_check.tscn
## -- --part=journal tries the journal. -- --part=arrival plays the cutscene of arriving, which no other part does.
## In parts, side by side: -- --part=room, -- --part=fight, -- --part=downstairs, -- --part=door (only in parts).
## --tape-first plays the tape before trying the hanger. It stops at the first dead end.

const LEVEL: String = "res://scenes/test/route_test.tscn"

var _level: Node3D
var _player: PlayerController
var _entity: Entity
var _failed: int = 0
var _log: Array[String] = []
## room, fight or downstairs. Empty: all of it in one go.
var _part: String = ""
var _tape_first: bool = OS.get_cmdline_user_args().has("--tape-first")


func _ready() -> void:
	get_tree().create_timer(900.0).timeout.connect(func() -> void: get_tree().quit(2))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			_part = argument.trim_prefix("--part=")
	_run.call_deferred()


func _run() -> void:
	Progress.clear()
	Inventory.clear()
	Progress.message_shown.connect(func(text: String) -> void: _log.append(text))
	if _part == "journal":
		get_tree().current_scene = null
		get_tree().change_scene_to_file(LEVEL)
		await _new_level()
		Progress.remember_place(&"hall_thing_dead", Transform3D(Basis.IDENTITY, Vector3(8.0, 4.8, 13.0)))
		await _start_at(&"landing", Vector3(19.0, 4.85, 12.57), [&"woke_up", &"closet_latch_lifted", &"hall_thing_dead", &"landing",
				&"outside_door_tried", &"phone_tried", &"phone_rang", &"body_found_gone", &"call_heard", &"outside_key", &"car_keys_gone", &"cellar_locks_seen"])
		await _check_journal()
		print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
		get_tree().quit(_failed)
		return
	if _part == "arrival":
		await _check_arrival()
		print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
		get_tree().quit(_failed)
		return
	get_tree().current_scene = null
	get_tree().change_scene_to_file(LEVEL)
	await _new_level()
	if _part == "" or _part == "room":
		await _check_opening()
		await _check_locked_room()
		await _check_closet()
	if _part == "fight":
		await _start_at(&"start", Vector3(15.7, 4.82, 3.3), [&"woke_up", &"hanger", &"hanger_lost", &"tape_heard",
				&"closet_latch_lifted", &"unlocked Door_ChildsCloset_to_ChildsRoom"])
		await (_level.get_node("Route/Opening") as Opening).finished
		_player.global_position = Vector3(5.85, 4.85, 5.2)
	if _part == "" or _part == "fight":
		await _check_dying()
		await _check_first_kill()
	if _part == "door":
		await _start_at(&"landing", Vector3(5.85, 4.85, 5.2), [&"woke_up", &"closet_latch_lifted", &"unlocked Door_ChildsCloset_to_ChildsRoom"])
		await _check_door_in_between()
		await _check_hiding()
	if _part == "downstairs":
		Progress.remember_place(&"hall_thing_dead", Transform3D(Basis.IDENTITY, Vector3(8.0, 4.8, 13.0)))
		await _start_at(&"landing", Vector3(19.0, 4.85, 12.57), [&"woke_up", &"closet_latch_lifted", &"hall_thing_dead", &"landing"])
		_say((_level.get_node("Route/LeftHall/HallThing") as HallThing).state == HallThing.State.DEAD, "the body still lies there after a restart")
	if _part == "" or _part == "downstairs":
		await _check_downstairs()
		await _check_missing_body()
		await _check_dying_later()
	if _part == "wayout":
		Progress.remember_place(&"hall_thing_dead", Transform3D(Basis.IDENTITY, Vector3(8.0, 4.8, 13.0)))
		await _start_at(&"landing", Vector3(19.0, 4.85, 12.57), [&"woke_up", &"closet_latch_lifted", &"hall_thing_dead", &"landing",
				&"outside_door_tried", &"phone_tried", &"phone_rang", &"body_found_gone", &"call_heard"])
	if _part == "" or _part == "wayout":
		await _check_way_out()
	if _part == "outside":
		Progress.remember_place(&"hall_thing_dead", Transform3D(Basis.IDENTITY, Vector3(8.0, 4.8, 13.0)))
		await _start_at(&"landing", Vector3(19.0, 4.85, 12.57), [&"woke_up", &"closet_latch_lifted", &"hall_thing_dead", &"landing",
				&"outside_door_tried", &"phone_tried", &"phone_rang", &"body_found_gone", &"call_heard"])
	if _part == "" or _part == "outside":
		await _check_outside()
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(_failed)


## Starts the level again as if this much had been done.
func _start_at(checkpoint: StringName, place: Vector3, done: Array[StringName]) -> void:
	for id: StringName in done:
		Progress.add(id)
	Inventory.clear()
	Inventory.pick_up(load("res://resources/items/pistol.tres"))
	Inventory.pick_up(load("res://resources/items/ammo.tres"), 13)
	Progress.save_checkpoint(checkpoint, Transform3D(Basis.IDENTITY, place), _level)
	get_tree().reload_current_scene()
	await _new_level()
	await _frames(5)


func _new_level() -> void:
	while get_tree().current_scene == null or get_tree().current_scene == _level:
		await get_tree().process_frame
	_level = get_tree().current_scene
	_player = Progress.find_player(_level)
	_entity = _level.find_children("*", "Entity", true, false)[0]
	await _frames(3)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _check_opening() -> void:
	var opening: Opening = _level.get_node("Route/Opening")
	var door: Door = Progress.find_door(_level, opening.door_name)
	_say(door.is_open and not door.locked and absf(door.target_degrees()) > 5.0, "the bedroom door starts open a crack")
	_say(not _entity.can_hunt and _entity.get("can_haunt") != true, "the entity stays away (can_haunt is %s)" % _entity.get("can_haunt"))
	_say(Inventory.weapon == null, "no gun in bed")
	var heard: Array[String] = []
	opening.hand_touched_door.connect(func() -> void: heard.append("hand"))
	opening.hand_let_go.connect(func() -> void: heard.append("let go"))
	door.creaking.connect(func(_speed: float) -> void: heard.append("creaking"))
	door.swing_started.connect(func(_shut: bool) -> void: heard.append("swing_started"))
	door.swing_ended.connect(func(is_shut: bool) -> void: heard.append("shut" if is_shut else "stopped"))
	door.locked_shut.connect(func() -> void: heard.append("locked"))
	opening.flashlight_taken.connect(func() -> void: heard.append("flashlight"))
	opening.gun_taken.connect(func() -> void:
		heard.append("gun"))
	await opening.woke_up
	_say(door.is_open and heard.is_empty() and not _player.flashlight.is_on, "he wakes in the dark, and nothing has happened yet")
	_say(not (opening.get_node("HallLight") as Light3D).visible and not opening.has_node("HandLight"), "no light in the hall, and none on the hand")
	var clock: Node3D = opening.get_node("Clock")
	var camera: Camera3D = _player.get_node("Head/Camera")
	_say((clock.global_position - camera.global_position).angle_to(-camera.global_basis.z) < deg_to_rad(6.0), "he wakes looking at the clock")
	_say((clock.get_node("Digits") as Label3D).text == "2:30", "which says 2:30 (%s)" % (clock.get_node("Digits") as Label3D).text)
	var clocks: Array[Node] = _level.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node.has_method(&"set_time") and node.has_method(&"get_hour"))
	_say(clocks.all(func(node: Node) -> bool: return node.call(&"get_hour") == 2), "and so do the %d other clocks" % clocks.size())
	var press: InputEventAction = InputEventAction.new()
	press.action = &"flashlight"
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(3)
	_say(not _player.flashlight.is_on, "in bed he has no flashlight: its key does nothing")
	var began: int = Engine.get_physics_frames()
	await opening.flashlight_taken
	_say(_player.flashlight.is_on and door.is_open and not opening.is_staring, "he takes the flashlight from the bag first, the door still open")
	_say(_player.global_position.distance_to(opening.get_node("SitPoint").global_position) < 2.0, "sitting on the edge of the bed")
	await _frames(20)
	_say(_player.is_processing_unhandled_input() and not _player.is_physics_processing(), "now the light is his to look round with, though he cannot walk yet")
	_look_at(clock.global_position)
	await _frames(180)
	_say(not opening.is_staring and door.is_open and not heard.has("hand"), "looking elsewhere for three seconds, nothing happens")
	_look_at(door.to_global(Vector3(door.width - 0.05, opening.hand_height, 0.0)))
	await _frames(40)
	_say(opening.is_staring and not _player.is_processing_unhandled_input(), "the moment the light finds the door, the view is taken")
	await opening.hand_touched_door
	_say(opening.is_staring, "his light is on the door, and the view is held on the hand")
	var hand_at: Vector3 = (door.get_node("Hinge") as Node3D).to_global(Vector3(door.width - 0.05, opening.hand_height, 0.0))
	opening.look_aside(Vector2(4000.0, -3000.0))
	await _frames(2)
	var off: float = rad_to_deg((hand_at - camera.global_position).angle_to(-camera.global_basis.z))
	_say(off > 1.0 and off < opening.stare_reach + opening.stare_sway + 0.5, "a hard pull on the mouse turns it only %.1f degrees off the hand" % off)
	await _frames(240)
	hand_at = (door.get_node("Hinge") as Node3D).to_global(Vector3(door.width - 0.05, opening.hand_height, 0.0))
	off = rad_to_deg((hand_at - camera.global_position).angle_to(-camera.global_basis.z))
	_say(off < opening.stare_sway + 0.5, "and it comes back onto the hand as the door closes (%.1f degrees off)" % off)
	await opening.finished
	_say(not opening.is_staring and _player.is_processing_unhandled_input(), "then the player looks around freely again")
	print("      from the look to walking: %.1f s" % ((Engine.get_physics_frames() - began) / 60.0))
	_say(heard == ["flashlight", "hand", "creaking", "let go", "shut", "locked", "gun"], "in this order: %s" % [heard])
	_say(Inventory.weapon != null and Inventory.rounds == 13 and Inventory.bag.count_of(&"ammo") == 13, "thirteen rounds and a box of thirteen more")
	_say(absf((_player.get_node("Head/Camera") as Camera3D).fov - 70.0) < 1.5, "the view is wide again")
	_say(Progress.checkpoint_id() == &"start", "this is the first checkpoint")


func _check_locked_room() -> void:
	var door: Door = Progress.find_door(_level, "Door_Bedroom2_to_Outside")
	_say(await _walk([Vector3(15.7, 0, 4.2), Vector3(15.9, 0, 8.3)]), "walks to the bedroom door")
	_look_at(door.to_global(Vector3(0.7, 1.4, 0.0)))
	await _frames(5)
	_say(_player._prompt.text.contains("Locked from the outside"), "it says it is locked from the outside")
	await _press("interact")
	for i: int in 3:
		_player.pistol.shoot()
		await _frames(20)
	_say(Inventory.rounds == 10, "three shots leave ten rounds")
	var holes: int = door.get_node("Hinge").get_children().filter(
			func(node: Node) -> bool: return node.scene_file_path.contains("bullet_hole")).size()
	_say(holes == 6 and door.locked and not door.is_open, "three holes on both sides, and it stays shut (%d)" % holes)
	await _frames(400)
	_say(_log.has("No signal on my phone."), "the phone has no signal")
	_say(Progress.find_door(_level, "Door_YourCloset_to_Bedroom2").is_ajar(), "the draught moves the closet door")


func _check_closet() -> void:
	_say(await _walk([Vector3(15.7, 0, 5.6), Vector3(10.2, 0, 5.2), Vector3(8.9, 0, 4.9)]), "walks to your closet")
	await _use_door("Door_YourCloset_to_Bedroom2", true)
	_say(await _walk([Vector3(8.85, 0, 1.83)]), "goes into your closet")
	await _use("Route/LockedRoom/ClothesOverHole", Vector3(0, -0.8, 0))
	_say((_level.get_node("Route/LockedRoom/ClothesOverHole") as Movable).is_moved, "the clothes hide the hole and can be pushed aside")
	var latch: Door = Progress.find_door(_level, "Door_ChildsCloset_to_ChildsRoom")
	Input.action_press("crawl")
	await _frames(60)
	_say(await _walk([Vector3(5.85, 0, 1.83)], 40.0), "crawls through the hole")
	Input.action_release("crawl")
	await _frames(60)
	var closet: String = "Route/ChildsCloset/"
	_look_at(Vector3(5.85, 5.5, 3.6))
	await _frames(5)
	_say(_player._prompt.text.contains("Latched on the other side"), "the closet is latched")
	await _walk([Vector3(6.1, 0, 1.3)])
	await _use(closet + "ClothesPile", Vector3(0, 0.1, 0))
	await _use(closet + "Hanger", Vector3(0, 0.03, 0))
	_say(Progress.has(&"hanger"), "finds the hanger under the clothes")
	if not _tape_first:
		await _try_hanger()
		await _frames(300)
		_say(latch.locked, "the hanger alone does not open it")
	await _walk([Vector3(5.2, 0, 1.3)])
	await _use(closet + "Blanket", Vector3(0, 0.1, 0))
	await _use(closet + "Shoebox/Lid", Vector3(0, 0.02, 0))
	var tape: TapePlayer = _level.get_node(closet + "Shoebox/TapePlayer")
	tape.stand_in_seconds = 3.0
	await _use(closet + "Shoebox/TapePlayer", Vector3(0, 0.05, 0))
	_say(tape.is_playing, "the tape plays")
	_say(latch.locked, "still latched while it plays")
	await tape.cut_off
	if _tape_first:
		await _frames(300)
		_say(latch.locked, "the tape alone does not open it")
		await _try_hanger()
	await _frames(60)
	_say(latch.locked, "a moment of silence first")
	await _frames(250)
	_say(not latch.locked and latch.is_ajar(), "then the latch lifts by itself")
	await _leave_closet()


func _try_hanger() -> void:
	await _walk([Vector3(5.85, 0, 2.6)])
	_look_at(Vector3(6.0, 6.5, 3.56))
	await _frames(5)
	_say(_player._prompt.text.contains("Try the latch"), "also with the eyes at the top of the door")
	_look_at(Vector3(6.2, 5.75, 3.56))
	await _frames(5)
	_say(_player._prompt.text.contains("Try the latch"), "the hanger can be tried")
	var game: LatchGameScreen = _level.get_node("Route/ChildsCloset/LatchPick/Game")
	await _press("interact")
	_say(game.visible and game.is_in_group(&"open_screen"), "the crack is looked at up close")
	game.shake = 0.0
	game.stays_after_pull = 0.3
	game.steer(LatchGameScreen.HAND + Vector2(200, 0))
	game.grip()
	_say(not game.is_held, "the hanger is taken only with the mouse on it")
	game.steer(LatchGameScreen.HAND)
	game.grip()
	game.steer(Vector2(315, 200))
	await _frames(40)
	_say(not game.is_held and game.tip() == LatchGameScreen.HAND, "touching the door makes it slip back out")
	await _hook_the_latch(game)
	game.steer(Vector2(530, 60))
	await _frames(30)
	_say(game.lifted() < 0.05 and game.good_tries == 0, "lifting fast lets the latch slip off")
	game.let_go()
	for i: int in 3:
		_say(not Progress.has(&"hanger_lost"), "try %d fails" % (i + 1))
		await _hook_the_latch(game)
		var up: float = game.tip().y
		var tries: int = game.good_tries
		while game.good_tries == tries and up > 60.0:
			up -= 1.5
			game.steer(Vector2(530, up))
			await _frames(1)
		_say(game.good_tries == i + 1, "a slow lift gets the latch up")
		await _frames(20)
		_say(game.lifted() < 0.05, "and it drops back")
		if i < 2:
			game.let_go()
	await _frames(40)
	_say(not game.visible and not game.is_in_group(&"open_screen"), "the close look ends by itself")
	_say(Progress.has(&"hanger_lost"), "the third time something pulls it away")


func _leave_closet() -> void:
	var latch: Door = Progress.find_door(_level, "Door_ChildsCloset_to_ChildsRoom")
	await _walk([Vector3(5.85, 0, 2.3)])
	if latch.is_open and latch.is_ajar() or not latch.is_open:
		latch.interact(_player)
	await _frames(80)
	_say(await _walk([Vector3(5.85, 0, 2.9), Vector3(5.85, 0, 5.2)], 30.0), "walks out into the child's room")
	_say((_level.get_node("Route/LeftHall/HangerOnPillow") as Node3D).visible, "the hanger lies on the pillow")


func _go_into_hall() -> HallThing:
	var thing: HallThing = _level.get_node("Route/LeftHall/HallThing")
	_say(thing.state == HallThing.State.WAITING and not thing.visible, "nothing stands in the hall")
	await _walk([Vector3(5.2, 0, 7.6), Vector3(3.66, 0, 8.6)])
	await _use_door("Door_ChildsRoom_to_LeftHall", true)
	_say(await _walk([Vector3(3.66, 0, 12.6)]), "goes out into the left hall")
	await _frames(10)
	_say(thing.state != HallThing.State.WAITING, "something sets off")
	return thing


## Writes down what the thing does and when, in seconds from the first footstep.
func _follow(thing: HallThing) -> Array[String]:
	var seen: Array[String] = []
	var began: int = Engine.get_physics_frames()
	var note: Callable = func(what: String) -> void:
		if seen.is_empty() or seen[-1] != what:
			seen.append(what)
			print("      %s at %.1f s" % [what, (Engine.get_physics_frames() - began) / 60.0])
	thing.stepped.connect(func() -> void: note.call("walks" if thing.state == HallThing.State.WALKING else "runs"))
	thing.screamed.connect(func() -> void: note.call("screams"))
	thing.caught_player.connect(func() -> void: note.call("catches"))
	return seen


func _check_dying() -> void:
	var slowest: Array[float] = [100.0]
	var seen: Array[String] = _follow(_level.get_node("Route/LeftHall/HallThing"))
	await _go_into_hall()
	_say(not Progress.has(&"landing"), "no landing checkpoint yet")
	var thing: HallThing = _level.get_node("Route/LeftHall/HallThing")
	while thing.state in [HallThing.State.WALKING, HallThing.State.COMING]:
		slowest[0] = minf(slowest[0], thing.velocity.length())
		await get_tree().physics_frame
	await _new_level()
	await _frames(20)
	_say(seen == ["walks", "screams", "runs", "catches"] and slowest[0] > 1.0, "it catches a player who does nothing: %s, never slower than %.1f m/s" % [seen, slowest[0]])
	_say(Inventory.rounds == 13 and Inventory.bag.count_of(&"ammo") == 13, "the ammo is back")
	var opening: Opening = _level.get_node("Route/Opening")
	var door: Door = Progress.find_door(_level, "Door_Bedroom2_to_Outside")
	_say(opening.is_playing and door.locked and not door.is_open, "wakes in bed, the door already shut and locked")
	await opening.finished
	_say(_player.global_position.distance_to(Vector3(15.7, 4.8, 3.3)) < 0.4, "stands beside the bed, without the hand")
	_say(not Progress.find_door(_level, "Door_ChildsCloset_to_ChildsRoom").locked, "the child's closet is still open")
	_say(not _level.has_node("Route/ChildsCloset/LatchPick"), "nothing to do again there")
	_say(await _walk([Vector3(15.7, 0, 5.6), Vector3(10.2, 0, 5.2), Vector3(8.9, 0, 4.9)]), "walks back")
	await _use_door("Door_YourCloset_to_Bedroom2", true)
	await _walk([Vector3(8.85, 0, 1.83)])
	Input.action_press("crawl")
	await _frames(60)
	_say(await _walk([Vector3(5.85, 0, 1.83)], 40.0), "crawls straight through")
	Input.action_release("crawl")
	await _frames(60)
	await _leave_closet()


## Shutting the door of the child's room on it does not help.
func _check_door_in_between() -> void:
	var thing: HallThing = _level.get_node("Route/LeftHall/HallThing")
	var seen: Array[String] = _follow(thing)
	var door: Door = Progress.find_door(_level, "Door_ChildsRoom_to_LeftHall")
	_player.global_position = Vector3(5.85, 4.85, 5.2)
	thing.start()
	_say(not door.is_open, "the door between them is shut")
	var opened: Array[bool] = [false]
	door.swing_started.connect(func(_from_shut: bool) -> void: opened[0] = true)
	await _new_level()
	await _frames(20)
	_say(opened[0] and seen[-1] == "catches", "it opens a shut door and gets the player")


## Under the bed and in the child's closet it gets the player. It does not fit through the hole
## to the other closet: it goes away, and comes again when the player is back in the hall.
func _check_hiding() -> void:
	var thing: HallThing = _level.get_node("Route/LeftHall/HallThing")
	var caught: Array[bool] = [false]
	var caught_note: Callable = func() -> void: caught[0] = true
	thing.caught_player.connect(caught_note)
	var places: Dictionary[String, Vector3] = {
		"under the child's bed": (_level.get_node("Rooms/ChildsRoom/ChildsBed") as Node3D).global_position,
		"in the child's closet": Vector3(5.85, 4.8, 1.0),
		"in the corner of it": Vector3(4.8, 4.8, 0.5),
		"in the hole behind it": Vector3(7.31, 4.8, 1.83),
	}
	for place: String in places:
		thing = _level.get_node("Route/LeftHall/HallThing")
		caught[0] = false
		if not thing.caught_player.is_connected(caught_note):
			thing.caught_player.connect(caught_note)
		await _crawl_to(places[place])
		thing.start()
		await _new_level()
		Input.action_release("crawl")
		_say(caught[0], "it gets a player %s" % place)
		await _frames(60)
	thing = _level.get_node("Route/LeftHall/HallThing")
	await _crawl_to(Vector3(9.8, 4.8, 1.0))
	thing.start()
	var left: int = 60 * 40
	while (thing.state != HallThing.State.WAITING or thing.visible) and left > 0:
		await _frames(1)
		left -= 1
	_say(left > 0, "it cannot get into your closet, and goes away")
	thing.start()
	while thing.state != HallThing.State.LEAVING:
		await _frames(1)
	_player.global_position = Vector3(1.5, 4.85, 8.0)
	await _frames(20)
	_say(thing.state == HallThing.State.COMING, "it turns back when the player comes out behind it")
	await _new_level()
	thing = _level.get_node("Route/LeftHall/HallThing")
	await _frames(60)
	Input.action_release("crawl")
	_player.global_position = Vector3(3.66, 4.85, 11.4)
	await _frames(10)
	_say(thing.state == HallThing.State.WALKING and thing.visible, "back in the hall, it comes again")
	await _new_level()
	_say(true, "and gets the player")


func _crawl_to(place: Vector3) -> void:
	Input.action_press("crawl")
	await _frames(60)
	_player.global_position = place + Vector3.UP * 0.05
	await _frames(30)


func _check_first_kill() -> void:
	var seen: Array[String] = _follow(_level.get_node("Route/LeftHall/HallThing"))
	var thing: HallThing = await _go_into_hall()
	var began: int = Engine.get_physics_frames()
	# Without a window the gun cannot aim, so it shoots as straight as when aiming.
	_player.pistol.spread_hip = _player.pistol.spread_aimed
	while thing.state != HallThing.State.DEAD and Engine.get_physics_frames() - began < 1800:
		_look_at(thing.global_position + Vector3.UP * 1.2)
		if thing.state == HallThing.State.COMING:
			_player.pistol.shoot()
		await _frames(18)
		if not is_instance_valid(thing):
			_say(false, "the player is quick enough to kill it")
			_stuck()
			return
	_say(seen.has("runs"), "it still came running, even with every shot a hit")
	print("      killed %.1f m away" % thing.global_position.distance_to(_player.global_position))
	_say(thing.state == HallThing.State.DEAD, "it can be killed (%d rounds left)" % Inventory.rounds)
	_say((_level.get_node("Route/MissingBody/Pool") as Node3D).is_visible_in_tree(), "blood under it")
	var pistol: Pistol = _player.pistol
	var left: int = Inventory.rounds
	pistol.reload()
	await _frames(int((pistol.clip_seconds + pistol.round_seconds * 2.5) * 60.0))
	_say(Inventory.rounds == left + 2 and pistol.is_reloading, "rounds go in one by one (%d, then %d)" % [left, Inventory.rounds])
	pistol.shoot()
	await _frames(int(pistol.clip_seconds * 60.0) + 20)
	_say(not pistol.is_reloading and Inventory.rounds + Inventory.bag.count_of(&"ammo") == left + 13, "the trigger breaks it off, and no round is lost")
	pistol.round_seconds = 0.05
	pistol.reload()
	await _frames(150)
	_say(Inventory.rounds == 13 and Inventory.bag.count_of(&"ammo") == left, "a part-empty gun is topped up to thirteen")
	_say(await _walk([Vector3(12.0, 0, 11.4), Vector3(18.7, 0, 12.6)], 40.0), "walks past it to the landing")
	_say(Progress.checkpoint_id() == &"landing", "the landing is a checkpoint")
	var door: Door = Progress.find_door(_level, "Door_Bedroom2_to_Outside")
	_say(await _walk([Vector3(18.8, 0, 8.5)]), "stands outside the bedroom door")
	_say(door.get_prompt() == "Unlock" and door.get_node("Hinge").get_child_count() > 2, "the key is in the lock on this side")


func _check_downstairs() -> void:
	_say(await _walk([Vector3(19.5, 0, 11.3), Vector3(23.4, 0, 11.0), Vector3(23.4, 0, 23.0), Vector3(23.4, 0, 26.5), Vector3(30.7, 0, 30.6)], 60.0), "goes down to the front door")
	var ringing: Phone = _level.get_node("Route/Phones/Bedroom1")
	var tried: Array[String] = ["Door_EntranceHall_to_Outside", "Door_Outside_to_BackHall", "Door_Mudroom_to_Outside"]
	_say(tried.all(func(door_name: String) -> bool: return Progress.find_door(_level, door_name).locked), "all three outside doors are locked")
	_look_at(Progress.find_door(_level, tried[0]).to_global(Vector3(1.4, 1.4, 0.0)))
	await _frames(5)
	await _press("interact")
	_say(Progress.has(&"outside_door_tried"), "the front door only shakes")
	await _frames(400)
	_say(not ringing.is_ringing, "nothing rings yet")
	await _walk([Vector3(33.2, 0, 30.9)])
	await _use("Route/Phones/EntranceHall", Vector3.ZERO)
	_say(Progress.has(&"phone_tried"), "the phone can be picked up")
	await _frames(150)
	_say(not ringing.is_ringing, "still quiet with the phone in the hand")
	var thing_there: bool = _level.has_node("Route/LeftHall/HallThing")
	await _frames(480)
	_say(thing_there and ringing.is_ringing, "then the phone upstairs rings")
	_say(not _level.has_node("Route/LeftHall/HallThing"), "and the body is gone")
	_say(not _entity.can_hunt, "the entity is still away")


func _check_missing_body() -> void:
	var ringing: Phone = _level.get_node("Route/Phones/Bedroom1")
	_say(await _walk([Vector3(23.4, 0, 29.0), Vector3(23.4, 0, 23.0), Vector3(23.4, 0, 11.0), Vector3(19.5, 0, 11.3), Vector3(19.2, 0, 13.0)], 60.0), "goes back up")
	_look_at(Vector3(8.8, 5.0, 13.2))
	_say(await _walk([Vector3(15.0, 0, 13.2), Vector3(8.8, 0, 13.8)]), "walks down the left hall")
	_say(Progress.has(&"body_found_gone") and ringing.is_ringing, "sees it is gone, and the phone rings on")
	var missing: MissingBody = _level.get_node("Route/MissingBody")
	_say(missing.get_node("Pool").visible and missing.get_node("Trail").visible, "the blood and a trail are left")
	_say(_entity.can_hunt, "from here on the entity is there")
	_entity.set_physics_process(false)
	await _walk([Vector3(8.8, 0, 14.8)])
	await _use_door("Door_LeftHall_to_Bedroom1", true)
	_say(await _walk([Vector3(8.8, 0, 17.6), Vector3(11.2, 0, 17.6)]), "goes into Bedroom 1")
	await _use("Route/Phones/Bedroom1", Vector3(0, 0.1, 0))
	_say(not ringing.is_ringing, "it stops ringing when he picks it up")
	await ringing.growl_ended
	await _frames(400)
	_say(Progress.has(&"call_heard") and not ringing.is_up, "something growls on the line, then it is dead")


func _check_dying_later() -> void:
	_player.flashlight.charge = 0.1
	_entity.set_physics_process(true)
	_entity._catch()
	await _new_level()
	await _frames(10)
	_say(_player.global_position.distance_to(Vector3(19.0, 4.85, 12.57)) < 0.4, "comes back at the landing")
	_say(not (_level.get_node("Route/Opening") as Opening).is_playing and _player.is_physics_processing(), "and can move at once")
	_say(_player.flashlight.charge > 0.3 and Inventory.rounds == 13, "with what they carried there")
	_say(Progress.has(&"call_heard") and not _level.has_node("Route/LeftHall/HallThing"), "what was done stays done")
	_say(not (_level.get_node("Route/Phones/Bedroom1") as Phone).is_ringing, "the phone stays quiet")
	_say(_entity.can_hunt, "the entity is there")


## The torn note, the key box and the door key. The walks between them are not played:
## the player is put in front of each thing.
func _check_way_out() -> void:
	_entity.set_physics_process(false)
	var table: TornNoteScreen = _level.get_node("Route/TornNote")
	var code: PackedInt32Array = TornNoteScreen.code_for(&"key_box_code")
	print("      the number this game: %s" % [code])
	_say(code.size() == 3 and code[0] != code[1] and code[1] != code[2] and code[0] != code[2], "three different digits")
	var pieces: Array[TornPiece] = [table.get_node("Screen/Table/Piece1"), table.get_node("Screen/Table/Piece2"), table.get_node("Screen/Table/Piece3")]
	_player.global_position = Vector3(11.3, 4.85, 17.6)
	await _use("Route/WayOut/PieceByThePhone", Vector3(0, 0.02, 0))
	_say(table.visible and pieces[0].visible and not pieces[1].visible and not pieces[2].visible, "the piece by the phone opens the table, with only that piece on it")
	_say(pieces[0].digit == code[0], "it shows the first digit")
	_say(not get_tree().paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "the game runs on and the mouse is free")
	(_level.get_node("Route/WayOut/KeyBox") as KeyBox).interact(_player)
	_say(_log.has(table.number_needed_text), "pulled at too early, the key box says it needs a number")
	await _press("interact")
	# Without a window the mouse cannot be caught, so that half is not checked here.
	_say(not table.visible and not table.is_in_group(&"open_screen"), "E puts it away")
	var fridge: Node3D = _level.find_child("Fridge", true, false)
	fridge.call("open_door")
	await _frames(90)
	# Beside the open door, where it cannot push him.
	await _stand_at(fridge.to_global(Vector3(-0.15, 0.05, 1.6)))
	await _use("Route/WayOut/PieceInTheFridge", Vector3(0, 0.02, 0))
	_say(Progress.has(&"note_piece_2"), "a piece lies in the fridge")
	table.close()
	var study: Door = Progress.find_door(_level, "Door_Study_to_GreatRoom")
	_say(study.locked, "the study is locked")
	_player.global_position = Vector3(33.6, 0.05, 31.2)
	await _use("Route/WayOut/StudyKey", Vector3.ZERO)
	_player.global_position = Vector3(5.1, 0.05, 12.7)
	_look_at(study.to_global(Vector3(0.7, 1.3, 0.0)))
	await _frames(5)
	await _press("interact")
	await _frames(10)
	_say(Progress.has(&"study_key") and not study.locked, "its key opens it")
	_player.global_position = Vector3(5.3, 0.05, 1.9)
	await _frames(10)
	await _use("Route/WayOut/PieceInTheStudy", Vector3(0, 0.02, 0))
	_say(pieces.all(func(piece: TornPiece) -> bool: return piece.visible), "all three pieces lie on the table")
	_say(pieces[1].digit == code[1] and pieces[2].digit == code[2], "each with its digit")
	pieces[2].dragged.emit(pieces[0].position - pieces[2].position)
	pieces[2].dropped.emit()
	_say(not table.is_joined(0) and not table.is_joined(1), "the last piece does not fit the first")
	pieces[1].dragged.emit(pieces[0].position - pieces[1].position + Vector2(40, 30))
	pieces[1].dropped.emit()
	_say(not table.is_joined(0), "a piece dropped too far off does not snap")
	pieces[1].dragged.emit(Vector2(-30, -18))
	pieces[1].dropped.emit()
	_say(table.is_joined(0) and pieces[1].position == pieces[0].position, "dropped close, it snaps to its neighbour")
	pieces[2].dragged.emit(pieces[1].position - pieces[2].position + Vector2(-9, 12))
	pieces[2].dropped.emit()
	var before: Vector2 = pieces[0].position
	pieces[1].dragged.emit(Vector2(25, 0))
	_say(table.is_joined(1) and pieces[0].position == before + Vector2(25, 0) and pieces[2].position == pieces[0].position, "the whole note moves as one")
	table.close()
	var box: KeyBox = _level.get_node("Route/WayOut/KeyBox")
	var side: Door = Progress.find_door(_level, "Door_Mudroom_to_Outside")
	_player.global_position = Vector3(56.0, 0.05, 28.95)
	await _frames(10)
	_say(box.code == "%d%d%d" % [code[0], code[1], code[2]], "the key box has this game's number")
	_log.clear()
	box.interact(_player)
	_say(not _log.has(table.number_needed_text), "with the note whole, pulling at the box says nothing about a number")
	box.set_shown("000")
	_say(not box.is_open, "a wrong number opens nothing")
	box.set_shown(box.code)
	await _frames(90)
	_say(Progress.has(&"key_box_open"), "the right number opens it")
	_say(side.locked, "the side door is still locked")
	await _use("Route/WayOut/KeyBox/Key", Vector3.ZERO)
	_say(Progress.has(&"outside_key"), "the door key is inside")
	_player.global_position = Vector3(56.0, 0.05, 27.8)
	_look_at(side.to_global(Vector3(0.7, 1.3, 0.0)))
	await _frames(5)
	await _press("interact")
	await _frames(10)
	_say(not side.locked, "it opens the side door")
	# The entity may not have found the player yet here, so the level starts again as it does after dying.
	get_tree().reload_current_scene()
	await _new_level()
	await _frames(10)
	table = _level.get_node("Route/TornNote")
	_say(TornNoteScreen.code_for(&"key_box_code") == code, "after dying the number is the same")
	_say(table.is_joined(0) and table.is_joined(1) and not _level.has_node("Route/WayOut/PieceInTheStudy"), "the note stays found and put together")
	_say(Progress.has(&"key_box_open") and Progress.has(&"outside_key") and not _level.has_node("Route/WayOut/KeyBox/Key"), "the box stays open and the key stays taken")
	var kept: Dictionary = Progress.to_data()
	var number: Variant = Progress.value_of(&"key_box_code")
	Progress.clear()
	_say(not Progress.has(&"outside_key") and not Progress.has_checkpoint(), "a new game forgets it all")
	Progress.from_data(str_to_var(var_to_str(kept)))
	_say(Progress.has(&"outside_key") and Progress.checkpoint_id() == &"landing" and Progress.value_of(&"key_box_code") == number,
			"and a saved game brings it back, the number too")


## Looks at a thing and uses it.
func _use(path: String, offset: Vector3) -> void:
	var thing: Node3D = _level.get_node(path)
	_look_at(thing.to_global(offset))
	await _frames(5)
	if _player._prompt.text == "":
		_say(false, "%s can be reached" % path)
		_stuck()
	await _press("interact")
	await _frames(70)


func _use_door(door_name: String, wanted_open: bool) -> void:
	var door: Door = Progress.find_door(_level, door_name)
	if door.is_open != wanted_open or door.is_ajar():
		door.interact(_player)
	await _frames(80)


## The car keys gone, the mud to the cellar door, its three locks, the note, the car, the
## bucket, the well and the run back to the house.
func _check_outside() -> void:
	var mud: Node3D = _level.get_node("Route/MudTrail")
	var hanging: Node3D = _level.get_node("Route/CarKeys/KeyRack/Keys")
	var had_key: bool = Progress.has(&"outside_key")
	if not had_key:
		_say(not mud.visible and hanging.visible, "no mud yet, and the car keys hang by the front door")
		await _stand_at(Vector3(32.55, 0.05, 30.9))
		await _use("Route/CarKeys/KeyRack", Vector3.ZERO)
		_say(not Progress.has(&"car_keys_gone"), "they are still there")
		Progress.add(&"outside_key")
	await _frames(3)
	_say(mud.visible and not hanging.visible, "with the door key in hand: mud in the house, and the keys are off the rack")
	await _stand_at(Vector3(32.55, 0.05, 30.9))
	await _use("Route/CarKeys/KeyRack", Vector3.ZERO)
	_say(Progress.has(&"car_keys_gone"), "he sees they are gone")
	var cellar: Door = Progress.find_door(_level, "Door_RearHall_to_CellarStair")
	await _stand_at(Vector3(44.25, 0.05, 13.4))
	_look_at(Vector3(44.25, 1.2, 14.55))
	await _frames(5)
	_say(_player._prompt.text.contains("3 locks"), "the cellar door has three locks")
	await _press("interact")
	await _frames(20)
	_say(Progress.has(&"cellar_locks_seen") and cellar.locked, "and stays locked")
	await _stand_at(Vector3(4.85, 0.05, 1.9))
	await _use("Route/Cellar/KeysNote", Vector3.ZERO)
	_say(Progress.has(&"cellar_keys_note"), "the note about the keys lies in the study")
	(_player.get_node("NotePage") as NotePage).close()
	await _stand_at(Vector3(36.4, 0.1, 66.0))
	await _use("Route/CarKeys/Car", Vector3(1.0, 0, 0))
	_say(Progress.has(&"car_tried"), "the car is locked")
	var run: StormRun = _level.get_node("Route/Outside/StormRun")
	await _stand_at(Vector3(150.0, 0.1, 132.7))
	await _use("Route/Outside/WellDraw", Vector3(0, 0.9, -1.3))
	_say(Progress.has(&"well_seen") and not Progress.has(&"cellar_key_well") and not run.is_running, "the well gives nothing without a bucket")
	await _stand_at(Vector3(136.2, 0.1, -55.0))
	await _use("Route/Outside/Bucket", Vector3.ZERO)
	_say(Progress.has(&"well_bucket"), "the bucket is in the barn")
	await _stand_at(Vector3(150.0, 0.1, 132.7))
	_entity.can_hunt = true
	# The stand-in first: it is the one this check can wait for.
	run.uses_entity = false
	await _use("Route/Outside/WellDraw", Vector3(0, 0.9, -1.3))
	await _frames(260)
	_say(Progress.has(&"cellar_key_well") and Progress.checkpoint_id() == &"well", "the bucket brings up a key, and the game is saved there")
	_say(run.is_running and not _entity.can_hunt, "something rises from the well, and the entity keeps out")
	var caught: Array[bool] = [false]
	run.caught_player.connect(func() -> void: caught[0] = true)
	var waited: int = 0
	while not caught[0] and waited < 900:
		await _frames(1)
		waited += 1
	_say(caught[0], "standing there, it gets him")
	await _new_level()
	await _frames(10)
	run = _level.get_node("Route/Outside/StormRun")
	_say(_player.global_position.distance_to(Vector3(150, 0, 135)) < 4.0 and Progress.has(&"cellar_key_well"), "he starts again at the well with the key")
	_say(run.is_running, "and it comes again")
	await _frames(60)
	_say(run.is_entity_chasing, "this time it is the entity that climbs out")
	var side: Door = Progress.find_door(_level, "Door_Mudroom_to_Outside")
	var front: Door
	_player.global_position = Vector3(58.6, 0.1, 27.8)
	await _frames(5)
	if side.locked:
		side.interact(_player)
		await _frames(10)
	_say(not side.locked, "the door key still opens the side door")
	if not side.is_open:
		side.interact(_player)
	await _frames(90)
	_say(await _walk([Vector3(54.6, 0, 27.8)]), "runs in through the side door")
	await _frames(30)
	_say(run.is_running and not Progress.has(&"storm_run_done"), "inside is not enough with the door open")
	front = Progress.find_door(_level, "Door_EntranceHall_to_Outside")
	front.unlock_door()
	front.interact(_player)
	side.interact(_player)
	await _frames(120)
	_say(run.is_running and not side.is_open, "the door is shut, and it is still coming")
	# The entity is still far off in the grass; this is the blow it gives the door when it gets there.
	_entity.door_hit.emit(side)
	await _frames(120)
	_say(not run.is_running and Progress.has(&"storm_run_done"), "it hits the door he shut himself, and that ends it")
	_say(not front.is_open, "a door left open elsewhere slams shut")
	_say(side.locked and front.locked and front.key_id == &"" and side.key_id == &"", "the outside doors stay shut, key or no key")
	_say(Progress.checkpoint_id() == &"after_storm", "the game is saved inside")
	cellar = Progress.find_door(_level, "Door_RearHall_to_CellarStair")
	await _stand_at(Vector3(44.25, 0.05, 13.4))
	_look_at(Vector3(44.25, 1.2, 14.55))
	await _frames(5)
	_say(_player._prompt.text.contains("Unlock"), "the well key fits one lock")
	await _press("interact")
	await _frames(20)
	_look_at(Vector3(44.25, 1.2, 14.55))
	await _frames(5)
	_say(_player._prompt.text.contains("2 locks") and cellar.locked, "two locks are left and the door stays locked")
	get_tree().reload_current_scene()
	await _new_level()
	await _frames(10)
	run = _level.get_node("Route/Outside/StormRun")
	front = Progress.find_door(_level, "Door_EntranceHall_to_Outside")
	_say(not run.is_running and front.locked and front.key_id == &"", "after dying later the doors are still shut and nothing comes")
	_say(_player.global_position.distance_to(Vector3(54.6, 0, 27.8)) < 2.0, "and he comes back inside")
	await _stand_at(Vector3(44.25, 0.05, 13.4))
	_look_at(Vector3(44.25, 1.2, 14.55))
	await _frames(5)
	_say(_player._prompt.text.contains("2 locks"), "the opened lock stays open")


func _stand_at(place: Vector3) -> void:
	_player.global_position = place
	_player.velocity = Vector3.ZERO
	await _frames(8)


## Takes the hanger, goes through the gap and stops under the latch.
func _hook_the_latch(game: LatchGameScreen) -> void:
	game.steer(LatchGameScreen.HAND)
	game.grip()
	for point: Vector2 in [Vector2(430, 301), Vector2(530, 262)]:
		game.steer(point)
		await _frames(45)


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
				_stuck()
				print("      stuck at %s on the way to %s" % [_player.global_position, point])
				return false
		Input.action_release("move_forward")
	await _frames(15)
	return true


## No use going on from here.
func _stuck() -> void:
	print("RESULT: FAIL (stopped at a dead end)")
	get_tree().quit.call_deferred(1)


func _look_at(point: Vector3) -> void:
	var gap: Vector3 = point - (_player.get_node("Head") as Node3D).global_position
	_player.rotation.y = atan2(-gap.x, -gap.z)
	_player.set_view(_player.rotation.y, atan2(gap.y, Vector2(gap.x, gap.z).length()))


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame


func _say(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


## The cutscene before the night, which is left out of every other part.
func _check_arrival() -> void:
	Arrival.always = true
	get_tree().current_scene = null
	get_tree().change_scene_to_file(LEVEL)
	while get_tree().current_scene == null:
		await get_tree().process_frame
	_level = get_tree().current_scene
	_player = Progress.find_player(_level)
	var arrival: Arrival = _level.get_node("Route/Arrival")
	var opening: Opening = _level.get_node("Route/Opening")
	var keys: Node3D = _level.get_node("Route/CarKeys/KeyRack/Keys")
	var bag: Node3D = opening.get_node("Bag")
	var car: Node3D = _level.find_child("YourCar", true, false)
	var digits: Label3D = opening.get_node("Clock/Digits")
	var seen: Array[String] = []
	# A stand-in for the night look, in case this level has none yet: the cutscene drives the first it finds.
	var sky_script: GDScript = GDScript.new()
	sky_script.source_code = "extends Node\nvar evening: float = 0.0\n"
	sky_script.reload()
	var night: Node = get_tree().get_first_node_in_group(&"night_look")
	# The first scene has begun by the time the level can be asked.
	_say(arrival.is_playing and (arrival.get_node("Scenes/Road") as Node3D).visible, "a new game begins on the road")
	seen.append("Road")
	_say(not car.visible and not keys.visible and not bag.visible, "driving up: no parked car yet, no keys on the rack, no bag by the bed")
	_say(_player.collision_layer == 0 and not (_player.get_node("HUD") as CanvasLayer).visible, "nothing in the house notices him, and the screen is bare")
	arrival.scene_began.connect(func(scene_name: StringName) -> void:
		seen.append(String(scene_name))
		if scene_name == &"Keys":
			_say(car.visible and not keys.visible, "indoors the car stands parked, and the rack is still empty"))
	arrival.keys_hung.connect(func() -> void:
		seen.append("keys hung")
		_say(keys.visible, "he hangs the keys up"))
	arrival.bag_put_down.connect(func() -> void:
		seen.append("bag down")
		_say(bag.visible, "he puts the bag down by the bed"))
	arrival.eyes_closing.connect(func() -> void:
		seen.append("eyes close")
		var camera: Camera3D = _player.get_node("Head/Camera")
		_say(digits.text == "8:41" and (digits.global_position - camera.global_position).angle_to(-camera.global_basis.z) < deg_to_rad(5.0), "his eyes close on the clock, which says %s" % digits.text))
	var began: int = Engine.get_physics_frames()
	await arrival.finished
	print("      the arriving takes %.1f s" % ((Engine.get_physics_frames() - began) / 60.0))
	if night != null:
		_say(is_zero_approx(night.get(&"evening")), "and it is night")
	_say(seen == ["Road", "Parking", "Keys", "keys hung", "Bag", "bag down", "Bed", "eyes close"], "in this order: %s" % [seen])
	await opening.woke_up
	_say(digits.text == "2:30", "he wakes, and the clock says %s" % digits.text)
	_say(_player.collision_layer != 0 and (_player.get_node("HUD") as CanvasLayer).visible and absf((_player.get_node("Head/Camera") as Camera3D).fov - 70.0) < 0.5, "he is himself again: solid, with his screen and his wide view")
	_say(keys.visible and bag.visible and car.visible, "the keys, the bag and the car are where he left them")
	await opening.finished
	# Once more, skipped.
	Progress.clear()
	Inventory.clear()
	var stand_in: Node = null
	if night == null:
		stand_in = Node.new()
		stand_in.set_script(sky_script)
		stand_in.add_to_group(&"night_look")
		get_tree().root.add_child(stand_in)
	get_tree().reload_current_scene()
	await _new_level()
	arrival = _level.get_node("Route/Arrival")
	opening = _level.get_node("Route/Opening")
	night = get_tree().get_first_node_in_group(&"night_look")
	await _frames(90)
	_say(arrival.is_playing, "a new game plays it again")
	var evening: float = night.get(&"evening")
	_say(evening > 0.8 and not (arrival.get_node("Dusk") as Light3D).visible, "the sky is at dusk (%.2f) and its own stand-in light is off" % evening)
	arrival.skip()
	began = Engine.get_physics_frames()
	await opening.woke_up
	_say((Engine.get_physics_frames() - began) / 60.0 < 8.0 and not arrival.is_playing, "skipped, he wakes a few seconds later")
	_say(is_zero_approx(night.get(&"evening")), "and it is night")
	_say((opening.get_node("Clock/Digits") as Label3D).text == "2:30" and (opening.get_node("Bag") as Node3D).visible, "at 2:30, with the bag by the bed")
	if stand_in != null:
		stand_in.queue_free()
	Arrival.always = false


## The journal: thoughts that come, get clearer and are crossed out, and notes kept to read again.
func _check_journal() -> void:
	var journal: Journal = _level.get_node("Route/Journal")
	var told: Array[StringName] = []
	journal.written.connect(func(kind: StringName) -> void: told.append(kind))
	var names: Array = journal.thoughts().map(func(thought: Dictionary) -> String: return thought["name"])
	_say(names == ["LockedIn", "GetOut", "PhoneRings", "SpareKey", "CarKeys", "CellarLocks"], "the thoughts so far are written, in order: %s" % [names])
	var open_ones: Array = journal.thoughts().filter(func(thought: Dictionary) -> bool: return not thought["done"])
	_say(open_ones.size() == 1 and open_ones[0]["name"] == &"CellarLocks", "all crossed out but the step he is on")
	_say(open_ones[0]["clearer"] == "", "with only the vague line at first")
	journal.add_time(200.0)
	_say(journal.thoughts()[-1]["clearer"] == "" and told.is_empty(), "still only that after 200 seconds")
	journal.add_time(50.0)
	_say(journal.thoughts()[-1]["clearer"] != "" and told == [&"clearer"], "after four minutes a clearer line is written under it")
	_say((journal.get_node("Sign") as Label).visible, "and a small sign says so")
	_say(journal.thoughts()[0]["clearer"] == "", "a step that was done quickly never got its clearer line")
	_say(Journal.notes().is_empty(), "no notes yet")
	# Without a window the mouse is never caught, so the key itself is only tried in a drawing test.
	journal.open()
	await _frames(3)
	_say(journal.is_open and not (_player.get_node("HUD") as CanvasLayer).visible and journal.is_in_group(&"open_screen"), "it opens over the game, which Esc would shut first")
	_say(_player.is_physics_processing(), "and the game goes on behind it")
	var press: InputEventAction = InputEventAction.new()
	press.action = &"journal"
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(3)
	_say(not journal.is_open and (_player.get_node("HUD") as CanvasLayer).visible, "its key shuts it")
	var note: Note = _level.get_node("Route/Cellar/KeysNote")
	note.interact(_player)
	await _frames(3)
	var page: NotePage = _player.get_node("NotePage")
	_say(page.visible and Journal.notes().size() == 1 and told.has(&"note"), "a note that is read is kept")
	_say(journal.thoughts().size() == 7 and journal.thoughts()[5]["done"] and told.has(&"thought"), "reading it crosses out one thought and writes the next")
	page.close()
	note.interact(_player)
	page.close()
	_say(Journal.notes().size() == 1, "reading it twice keeps it once")
	journal.open()
	await _frames(3)
	var list: VBoxContainer = journal.get_node("Screen/Margin/Columns/Notes/Scroll/List")
	_say(list.get_child_count() == 1 and (list.get_child(0) as Button).text == note.title, "it is in the list by its title")
	(list.get_child(0) as Button).pressed.emit()
	await _frames(3)
	_say(not journal.is_open and page.visible and (page.get_node("Screen/Side/Paper/Lines/Text") as Label).text == note.text, "choosing it holds the same note up again")
	page.close()
	# What it knows comes back from a saved game.
	var saved: Dictionary = Progress.to_data()
	Progress.clear()
	Progress.from_data(saved)
	_say(Journal.notes().size() == 1 and journal.thoughts()[5]["clearer"] != "", "a saved game brings the notes and the clearer line back")
	_entity._catch()
	await _new_level()
	await _frames(10)
	journal = _level.get_node("Route/Journal")
	_say(Journal.notes().size() == 1 and journal.thoughts().size() == 7 and not journal.is_open, "and so does dying")
