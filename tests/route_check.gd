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
## What is done by the time he can go outside.
const OUTSIDE_DONE: Array[StringName] = [&"woke_up", &"closet_latch_lifted", &"hall_thing_dead", &"landing", &"outside_door_tried",
		&"phone_tried", &"phone_rang", &"body_found_gone", &"call_heard", &"outside_key", &"car_keys_gone", &"cellar_locks_seen"]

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
	if _part == "clock":
		get_tree().current_scene = null
		get_tree().change_scene_to_file(LEVEL)
		await _new_level()
		Progress.remember_place(&"hall_thing_dead", Transform3D(Basis.IDENTITY, Vector3(8.0, 4.8, 13.0)))
		await _start_at(&"landing", Vector3(19.0, 4.85, 12.57), OUTSIDE_DONE)
		await _check_clock_puzzle()
		Progress.clear()
		Progress.remember_place(&"hall_thing_dead", Transform3D(Basis.IDENTITY, Vector3(8.0, 4.8, 13.0)))
		var after_run: Array[StringName] = [&"cellar_key_well", &"storm_run_done"]
		after_run.append_array(OUTSIDE_DONE)
		await _start_at(&"after_storm", Vector3(19.0, 0.05, 12.57), after_run)
		await _check_storm_trip()
		print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
		get_tree().quit(_failed)
		return
	if _part == "safe":
		get_tree().current_scene = null
		get_tree().change_scene_to_file(LEVEL)
		await _new_level()
		Progress.remember_place(&"hall_thing_dead", Transform3D(Basis.IDENTITY, Vector3(8.0, 4.8, 13.0)))
		await _start_at(&"landing", Vector3(19.0, 4.85, 12.57), OUTSIDE_DONE)
		await _check_switch_safe()
		print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
		get_tree().quit(_failed)
		return
	if _part == "bat":
		get_tree().current_scene = null
		get_tree().change_scene_to_file(LEVEL)
		await _new_level()
		Progress.remember_place(&"hall_thing_dead", Transform3D(Basis.IDENTITY, Vector3(8.0, 4.8, 13.0)))
		await _start_at(&"landing", Vector3(19.0, 4.85, 12.57), OUTSIDE_DONE)
		await _check_bat()
		print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
		get_tree().quit(_failed)
		return
	if _part == "lane":
		get_tree().current_scene = null
		get_tree().change_scene_to_file(LEVEL)
		await _new_level()
		Progress.remember_place(&"hall_thing_dead", Transform3D(Basis.IDENTITY, Vector3(8.0, 4.8, 13.0)))
		await _start_at(&"landing", Vector3(19.0, 4.85, 12.57), OUTSIDE_DONE)
		await _check_lit_lane()
		await _check_beer()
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
	# Past the first kill he has already tried his own phone.
	if done.has(&"hall_thing_dead"):
		Progress.add(&"cellphone_tried")
	if done.has(&"call_heard"):
		Progress.add(&"paper_by_phone_seen")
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
	opening.hand_reached_in.connect(func() -> void: heard.append("reach"))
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
	_say((door.get_node("Hinge") as Node3D).find_children("*", "DoorHand", true, false).is_empty() and not heard.has("reach"), "and no hand is at the door yet")
	await opening.hand_reached_in
	var the_hand: DoorHand = (door.get_node("Hinge") as Node3D).find_children("*", "DoorHand", true, false)[0]
	_say(opening.is_staring and door.is_open and the_hand.is_out(), "then, in his light, a hand starts to come round the door")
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
	_say(heard == ["flashlight", "reach", "hand", "creaking", "let go", "shut", "locked", "gun"], "in this order: %s" % [heard])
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
	_say(not Progress.has(&"cellphone_tried"), "he has not tried his own phone yet")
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
	var hand: Array[String] = []
	game.hand_came.connect(func() -> void: hand.append("came"))
	game.hand_gripped.connect(func() -> void: hand.append("gripped"))
	game.pulled_away.connect(func() -> void: hand.append("tore it away"))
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
		if i == 2:
			game.let_go()
			_say(game.is_held and game.lifted() > 0.5, "the hand comes: the hanger cannot be let go of")
			if _tape_first:
				await _frames(27)
				await _press("interact")
				_say(not game.visible and Progress.has(&"hanger_lost"), "stepping back while the hand has it does not save the hanger")
				return
			await _frames(65)
		await _frames(20)
		_say(game.lifted() < 0.05, "and it drops back")
		if i < 2:
			game.let_go()
	await _frames(40)
	_say(not game.visible and not game.is_in_group(&"open_screen"), "the close look ends by itself")
	_say(hand == ["came", "gripped", "tore it away"], "a hand comes, takes the wire and tears it away: %s" % [hand])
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
	var cellphone: Cellphone = _level.get_node("Route/Cellphone")
	var names: Array = (_level.get_node("Route/Journal") as Journal).thoughts().map(func(thought: Dictionary) -> String: return thought["name"])
	_say(not Progress.has(&"cellphone_tried") and not names.has("GetOut"), "for a moment nothing more happens")
	await cellphone.no_signal_seen
	_say((cellphone.get_node("Phone") as Control).visible and Progress.has(&"cellphone_tried"), "then he takes out his own phone: no signal")
	await cellphone.put_away
	_say(_log[-1].contains("phone") and not (cellphone.get_node("Phone") as Control).visible, "he puts it away and says: %s" % _log[-1])
	names = (_level.get_node("Route/Journal") as Journal).thoughts().map(func(thought: Dictionary) -> String: return thought["name"])
	_say(names.has("GetOut") and _player.is_processing_unhandled_input(), "the journal now speaks of a way out and a phone, and he could move all the while")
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
	_say(_player._prompt.text.ends_with("Open"), "nothing says so before it is tried: %s" % _player._prompt.text)
	await _press("interact")
	_say(Progress.has(&"outside_door_tried"), "the front door only shakes")
	await _frames(5)
	_say(_player._prompt.text.ends_with("Locked"), "and then it says that it is locked")
	_say(Progress.find_door(_level, tried[1]).get_prompt() == "Open" and Progress.find_door(_level, tried[2]).get_prompt() == "Open", "the other two still give nothing away")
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
	_say(Progress.has(&"paper_by_phone_seen") and _log[-1].contains("piece of paper"), "then he notices the torn piece of paper by that phone")
	_say(_level.get_node("Route/WayOut/PieceByThePhone").global_position.distance_to(ringing.global_position) < 0.5, "and it does lie there")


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
	await _stand_at(fridge.to_global(Vector3(-0.15, 0.05, 1.6)))
	var stuck: Node3D = _level.get_node("Route/WayOut/OnTheFridge/PieceOnTheFreezer")
	var front: MeshInstance3D = fridge.get_node("Freezer")
	var gap: float = fridge.to_local(stuck.global_position).z - (front.position.z + front.get_aabb().end.z)
	_say(gap >= 0.0 and gap < 0.01, "a piece is stuck to the outside of the freezer door")
	await _use("Route/WayOut/OnTheFridge/PieceOnTheFreezer", Vector3(0, 0.02, 0))
	_say(Progress.has(&"note_piece_2"), "with the fridge shut it can be taken")
	table.close()
	var study: Door = Progress.find_door(_level, "Door_Study_to_GreatRoom")
	_say(study.locked, "the study is locked")
	_player.global_position = Vector3(32.4, 0.05, 31.2)
	var study_key: Node3D = _level.get_node("Route/WayOut/StudyKey")
	var hook: Node3D = _level.get_node("Route/CarKeys/KeyRack/Hook3")
	_say(absf(study_key.global_position.x - hook.global_position.x) < 0.03 and study_key.global_position.y < hook.global_position.y, "the study key hangs from a hook of the key rack")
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
	await _check_order_locks()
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
	await _open_the_barn_road()
	await _stand_at(Vector3(136.2, 0.1, -55.0))
	await _use("Route/Outside/Bucket", Vector3.ZERO)
	_say(Progress.has(&"well_bucket"), "the bucket is in the barn")
	var mill_gate: LaneGate = _level.get_node("Route/Outside/Lanes/GateWindmill")
	await _stand_at(mill_gate.to_global(Vector3(0.6, 0.1, -1.6)))
	await _use("Route/Outside/Lanes/GateWindmill/Right", Vector3(-1.4, 1.3, 0.0))
	_say(mill_gate.is_open, "with the bucket the windmill's gate opens")
	await _stand_at(Vector3(136.2, 0.1, -55.0))
	await _find_the_rope()
	await _stand_at(Vector3(150.0, 0.1, 132.7))
	_entity.can_hunt = true
	# The stand-in first: it is the one this check can wait for.
	run.uses_entity = false
	await _use("Route/Outside/WellDraw", Vector3(0, 0.9, -1.3))
	await _frames(260)
	_say(Progress.has(&"cellar_key_well") and Progress.checkpoint_id() == &"well", "the bucket brings up a key, and the game is saved there")
	_say(Progress.has(&"garage_key"), "and the key of the garage with it")
	var road: LaneLights = _level.get_node("Route/Outside/Lanes/BarnRoad")
	var dying: int = 0
	while road.lamps().any(func(lamp: LightFixture) -> bool: return lamp.is_lit()) and dying < 240:
		await _frames(1)
		dying += 1
	_say(dying < 240, "the power is out: the barn road is dark")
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
	var left: Node3D = _level.get_node("Route/Outside/HangingShape")
	_say((left.get_node("LeftBehind") as Node3D).visible and not (left.get_node("Shape") as Node3D).visible, "in the orchard there is still only the empty sheet")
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


## The barn road: a gate he opens, a lane that kills in the dark, and a lever for its lights.
func _open_the_barn_road() -> void:
	var gate: LaneGate = _level.get_node("Route/Outside/Lanes/GateBarnRoad")
	var road: LaneLights = _level.get_node("Route/Outside/Lanes/BarnRoad")
	var hunts: Array[int] = [0]
	var back: Array[int] = [0]
	road.hunt_sent.connect(func() -> void: hunts[0] += 1)
	road.turned_back.connect(func() -> void: back[0] += 1)
	await _stand_at(Vector3(79.6, 0.1, -18.2))
	_look_at(Vector3(79.6, 1.2, -30.0))
	Input.action_press("move_forward")
	await _frames(120)
	Input.action_release("move_forward")
	_say(_player.global_position.z > -20.0, "the gate across the barn road is shut")
	await _stand_at(Vector3(79.6, 0.1, -18.2))
	await _use("Route/Outside/Lanes/GateBarnRoad/Right", Vector3(-1.2, 1.3, 0.0))
	await _frames(100)
	_say(gate.is_open and Progress.has(&"gate_barn_road_open"), "he opens it himself")
	_say(await _walk([Vector3(78.5, 0, -25.0)]), "and walks through")
	_say(road.is_in_lane and _log.back().contains("turn back"), "in the dark lane he says that he should turn back")
	await _frames(120)
	_say(hunts[0] == 0, "nothing comes yet")
	_say(await _walk([Vector3(78.5, 0, -18.0)]), "he walks back out")
	await _frames(int(road.warning_seconds * 60.0) + 30)
	_say(back[0] == 1 and hunts[0] == 0, "turned back in time, nothing comes")
	await _stand_at(Vector3(79.0, 0.1, -28.0))
	await _frames(int(road.warning_seconds * 60.0) + 20)
	_say(hunts[0] == 1, "stayed in the dark, it is sent")
	await _stand_at(Vector3(75.2, 0.1, -17.9))
	_entity.fade_away()
	_entity.can_hunt = true
	await _use("Route/Outside/Lanes/BarnRoad/Lever", Vector3(0, 1.4, 0.2))
	_say(road.is_lit and Progress.has(&"lane_barn_lit"), "the lever goes down")
	_say(not road.lamps()[0].is_lit(), "it hums first")
	await _frames(int((road.hum_seconds + road.step_seconds * 1.5) * 60.0) - 60)
	_say(road.lamps()[0].is_lit() and not road.lamps()[-1].is_lit(), "the lights come on one after another")
	await _frames(int(road.step_seconds * 60.0 * road.lamps().size()))
	_say(road.lamps().all(func(lamp: LightFixture) -> bool: return lamp.is_lit()), "until the whole road is lit")
	await _stand_at(Vector3(79.0, 0.1, -28.0))
	await _frames(int(road.warning_seconds * 60.0) + 60)
	_say(hunts[0] == 1 and not _entity.is_physical, "in the lit lane nothing hunts him")
	_say(await _walk([Vector3(81.0, 0, -31.0), Vector3(103.0, 0, -54.0)]), "he can walk the whole road to the barn")
	var mill: LaneGate = _level.get_node("Route/Outside/Lanes/GateWindmill")
	await _stand_at(mill.to_global(Vector3(0.6, 0.1, -1.6)))
	await _use("Route/Outside/Lanes/GateWindmill/Right", Vector3(-1.4, 1.3, 0.0))
	_say(not mill.is_open and _log.back().contains("barn first"), "the windmill's gate stays shut, and he says what comes first")
	await _stand_at(Vector3(136.2, 0.1, -55.0))
	_say(_entity.can_hunt, "out of the lane it may hunt again")


## What happens in the lit lane: each costs sanity only for what the player does.
func _check_lit_lane() -> void:
	_entity.set_physics_process(false)
	var road: LaneLights = _level.get_node("Route/Outside/Lanes/BarnRoad")
	var scares: LaneScares = road.get_node("Scares")
	scares.shortest_wait = 900.0
	scares.longest_wait = 900.0
	scares._wait_left = 900.0
	await _stand_at(Vector3(78.6, 0.1, -25.0))
	_say(not scares.begin(&"Steps"), "in the dark lane there are no scares")
	road.is_deadly = false
	road._turn_on()
	await _frames(int((road.hum_seconds + road.step_seconds * 6.0) * 60.0))
	await _stand_at(Vector3(78.6, 0.1, -23.0))
	_look_at(Vector3(82.0, 1.6, -36.0))
	await _frames(3)
	var before: float = _entity.get_sanity()
	_say(scares.begin(&"Pole"), "a pole ahead can go dark")
	var dark: LightFixture = scares._lamp
	await _frames(5)
	_say(dark != null and not dark.is_lit() and scares._figure.visible, "it is dark, and something stands under it")
	_look_at(Vector3(78.6, 1.6, 0.0))
	before = _entity.get_sanity()
	await _frames(60)
	_say(is_equal_approx(_entity.get_sanity(), before), "looking away costs nothing")
	_look_at(scares._figure.global_position + Vector3.UP * 1.4)
	await _frames(90)
	_say(before - _entity.get_sanity() > 0.02 and before - _entity.get_sanity() < 0.04, "looking at it costs: %.3f" % (before - _entity.get_sanity()))
	await _frames(int(scares.pole_seconds * 60.0) - 130)
	_say(scares.kind == &"" and dark.is_lit() and not scares._figure.visible, "then the light is back and nobody is there")
	_say(scares.begin(&"Pole"), "it can happen again")
	dark = scares._lamp
	before = _entity.get_sanity()
	_player.global_position = scares._figure.global_position + Vector3(1.0, 0.1, 1.0)
	_look_at(_player.global_position + Vector3(0.0, 1.0, 10.0))
	await _frames(5)
	_say(scares.kind == &"" and dark.is_lit() and absf(before - _entity.get_sanity() - scares.pole_enter_cost) < 0.01, "walking into its dark costs more, and ends it")
	await _stand_at(Vector3(78.6, 0.1, -24.0))
	_look_at(Vector3(80.0, 1.6, -31.0))
	await _frames(3)
	var steps: Array[Vector3] = []
	scares.follower_stepped.connect(func(place: Vector3, _loud: float, _surface: FootstepSurface) -> void: steps.append(place))
	before = _entity.get_sanity()
	_say(scares.begin(&"Steps"), "footsteps can begin behind him")
	_say(await _walk([Vector3(80.0, 0, -31.0)]), "he walks on")
	_say(steps.size() >= 6 and steps[-1].z > _player.global_position.z + 2.0, "%d steps behind him" % steps.size())
	_say(before - _entity.get_sanity() < 0.001, "walking on costs nothing")
	var after_him: int = steps.size()
	await _frames(150)
	_say(steps.size() - after_him <= 2, "they stop when he stops")
	_say(before - _entity.get_sanity() > 0.02, "standing still with them costs: %.3f" % (before - _entity.get_sanity()))
	before = _entity.get_sanity()
	_player.rotation.y += PI
	await _frames(3)
	_say(scares.kind == &"" and before - _entity.get_sanity() < 0.002, "turning round ends them, costs nothing, and nobody is there")
	await _stand_at(Vector3(78.6, 0.1, -24.0))
	before = _entity.get_sanity()
	await _frames(int(scares.linger_after * 60.0) - 180)
	_say(before - _entity.get_sanity() < 0.0005, "standing a moment is free: %.4f, %.1f s" % [before - _entity.get_sanity(), scares._lingered])
	await _frames(400)
	_say(_entity.get_sanity() < before, "standing about is not")
	_entity.lose_sanity(-1.0)


## The beer: out of the fridge, drunk from the bag.
func _check_beer() -> void:
	var fridge: Fridge = _level.find_children("*", "Fridge", true, false)[0] as Fridge
	var beer: ItemPickup = _level.get_node("Route/Beers/InFridge/Beer01")
	await _stand_at(fridge.to_global(Vector3(-0.1, 0.05, 1.5)))
	_look_at(beer.to_global(Vector3(0.0, 0.12, 0.0)))
	await _frames(5)
	_say(not _player._prompt.text.contains("beer"), "the fridge is shut")
	fridge.open_door()
	await _frames(120)
	_look_at(beer.to_global(Vector3(0.0, 0.12, 0.0)))
	await _frames(5)
	_say(_player._prompt.text.contains("beer"), "open, the beer can be reached: %s" % _player._prompt.text)
	await _press("interact")
	_say(Inventory.bag.count_of(&"beer") == 1, "it goes in the bag")
	for path: String in ["Beer03", "Beer04"]:
		var other: ItemPickup = _level.get_node("Route/Beers/" + path)
		await _stand_at(other.global_position * Vector3(1, 0, 1) + (Vector3(0, 0.1, 1.2) if path == "Beer03" else Vector3(-1.0, 0.1, 0.0)))
		_look_at(other.to_global(Vector3(0.0, 0.12, 0.0)))
		await _frames(5)
		_say(_player._prompt.text.contains("beer"), "%s can be reached" % path)
		await _press("interact")
	_say(Inventory.bag.count_of(&"beer") == 3, "three in the bag")
	_entity.lose_sanity(0.6)
	var before: float = _entity.get_sanity()
	var kind: Item = Inventory.bag.items[_slot_of(&"beer")]
	var bag: BagScreen = _player.get_node("BagScreen")
	bag.open()
	(bag.get_node("Screen/Sides/Bag/Slots").get_child(_slot_of(&"beer")) as ItemSlot).pressed.emit()
	_say(_player.drink.is_drinking and not bag.visible and Inventory.bag.count_of(&"beer") == 2, "clicked in the bag, he drinks one")
	await _frames(60)
	_say(not _player.pistol.can_shoot and not _player.can_sprint and not _player.drink.start(kind), "meanwhile he can neither shoot nor sprint")
	await _frames(int(_player.drink.seconds * 60.0) - 50)
	_say(absf(_entity.get_sanity() - before - 0.25) < 0.01, "it gives a quarter of his sanity back: %.2f" % (_entity.get_sanity() - before))
	_say(_player.pistol.can_shoot and _player.can_sprint and _player.drink.drunk == 0.0, "one does nothing else to him")
	_player.drink.start(kind)
	await _frames(int(_player.drink.seconds * 60.0) + 400)
	_say(_player.drink.drunk > 0.9 and Inventory.bag.count_of(&"beer") == 1, "a second one so soon, and the view sways")
	await _frames(int(_player.drink.drunk_seconds * 60.0) - 380)
	_say(_player.drink.drunk == 0.0 and (_player.get_node("Head/Camera") as Camera3D).rotation.z == 0.0, "after a while that is over")
	_player.drink.start(kind)
	await _frames(40)
	_player.get_node("Death").emit_signal(&"started")
	_say(not _player.drink.is_drinking and not (_player.drink.get_node("Bottle") as Node3D).visible, "dying, he drops it")


## The well's rope: not on its hook at the windmill, but on a tree in the orchard.
func _find_the_rope() -> void:
	_look_at((_level.get_node("Route/Outside/WorkList") as Node3D).global_position)
	await _frames(5)
	_say(_player._prompt.text.contains("Read the list"), "a list hangs on the wall beside it")
	await _press("interact")
	_say(Progress.has(&"well_rope_note"), "it can be read")
	(_player.get_node("NotePage") as NotePage).close()
	await _stand_at(Vector3(150.0, 0.1, 132.7))
	await _use("Route/Outside/WellDraw", Vector3(0, 0.9, -1.3))
	_say(not Progress.has(&"cellar_key_well") and _log.back().contains("nothing to lower it on"), "the bucket alone is not enough at the well")
	var shape: HangingShape = _level.get_node("Route/Outside/HangingShape")
	var tree: Vector3 = shape.global_position
	var knot: Vector3 = tree + Vector3(0.12, 1.3, 0.1)
	await _stand_at(tree + Vector3(0.1, 0.1, 1.5))
	_look_at(knot)
	await _frames(5)
	await _press("interact")
	_say(shape.loosened() == 0.0 and _log.back().contains("not touching"), "found first, he does not touch the knot")
	await _stand_at(Vector3(74.0, 0.1, -100.0))
	await _use("Route/Outside/EmptyHook", Vector3.ZERO)
	_say(Progress.has(&"rope_hook_empty"), "the hook at the windmill is empty")
	await _stand_at(tree + Vector3(0.1, 0.1, 1.5))
	_look_at(knot)
	await _frames(5)
	_say(_player._prompt.text.contains("Hold to work"), "now the knot can be worked at")
	await _hold_use(120)
	var half: float = shape.loosened()
	await _frames(60)
	_say(half > 0.2 and half < 0.6 and shape.loosened() == half and not Progress.has(&"orchard_shape_down"), "letting go stops it and keeps what was done: %.2f" % half)
	await _hold_use(int(shape.knot_seconds * 60.0) - 90)
	await _frames(60)
	_say(Progress.has(&"orchard_shape_down") and not Progress.has(&"well_rope"), "held on, it comes down")
	_look_at(shape.to_global(Vector3(1.5, 0.15, 0.4)))
	await _frames(5)
	_say(_player._prompt.text.contains("Take the rope"), "the rope lies there: %s" % _player._prompt.text)
	await _press("interact")
	_say(Progress.has(&"well_rope"), "he has the rope")
	_player.global_position = tree + Vector3(3.0, 0.1, 25.0)
	_look_at(tree + Vector3(2.0, 0.2, 0.0))
	await _frames(40)
	_say(not Progress.has(&"orchard_shape_gone"), "it lies there as long as he looks")
	_look_at(tree + Vector3(3.0, 1.0, 60.0))
	await _frames(20)
	_say(Progress.has(&"orchard_shape_gone") and not (shape.get_node("Shape") as Node3D).visible and (shape.get_node("LeftBehind") as Node3D).visible, "once he turns away it is gone, and the sheet is empty")


func _hold_use(frames: int) -> void:
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(frames)
	event = InputEventAction.new()
	event.action = "interact"
	event.pressed = false
	Input.parse_input_event(event)
	await _frames(3)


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
	_say(journal.thoughts().size() == 8 and journal.thoughts()[5]["done"] and told.has(&"thought"), "reading it crosses out one thought and writes the next two")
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
	_say(Journal.notes().size() == 1 and journal.thoughts().size() == 8 and not journal.is_open, "and so does dying")


## The second house key: the watch down the drain, the wrench from the garage, the hands of
## the grandfather clock and the strongbox across the house.
func _check_clock_puzzle() -> void:
	var time: Vector2i = WatchScreen.time_for()
	_say(time.y % 5 == 0 and not [2, 3, 4, 5, 6].has(time.x), "the watch's time is on a five-minute mark and not one the clocks pass in the night: %d:%02d" % [time.x, time.y])
	_say(WatchScreen.time_for() == time, "and it stays the same")
	var sink: Node3D = _level.get_node("Rooms/HallBath/Sink")
	var puzzle: Node3D = _level.get_node("Route/ClockPuzzle")
	var drain_watch: Node3D = puzzle.get_node("DrainWatch")
	_say(drain_watch.global_position.distance_to(sink.global_position) < 0.05 and drain_watch.global_basis.z.dot(sink.global_basis.z) > 0.99, "the drain and the pipe are where the upstairs sink stands")
	var front: Vector3 = sink.to_global(Vector3(0.0, 0.05, 1.3))
	await _stand_at(front)
	await _use("Route/ClockPuzzle/DrainWatch/Drain", Vector3.ZERO)
	_say(Progress.has(&"drain_seen") and _log[-1].contains("drain"), "something is down the drain")
	_look_at(puzzle.get_node("DrainWatch/Pipe").global_position)
	await _frames(5)
	_say(not _player._prompt.text.contains("pipe"), "the pipe cannot be reached while the cupboard is shut: %s" % _player._prompt.text)
	(sink.get_node("Door1") as CabinetDoor).open(0.05)
	(sink.get_node("Door2") as CabinetDoor).open(0.05)
	await _frames(30)
	await _stand_at(front)
	await _use("Route/ClockPuzzle/DrainWatch/Pipe", Vector3.ZERO)
	_say(Progress.has(&"pipe_tried") and not Progress.has(&"drain_watch") and _log[-1].contains("wrench"), "by hand the pipe will not turn: he needs a wrench")
	var trip: StormTrip = _level.get_node("Route/Outside/StormTrip")
	_say(not trip.is_running, "no trip in a storm: the doors are not shut for the night")
	var wrench: Node3D = puzzle.get_node("Wrench")
	await _stand_at(wrench.global_position + Vector3(0.0, -0.85, 1.1))
	_say(_player.is_on_floor() and _player.global_position.distance_to(wrench.global_position) < 1.6, "he can stand at the bench in the garage")
	await _use("Route/ClockPuzzle/Wrench", Vector3(0.0, 0.03, 0.0))
	_say(Progress.has(&"wrench") and not is_instance_valid(wrench), "the wrench is his")
	await _stand_at(front)
	await _use("Route/ClockPuzzle/DrainWatch/Pipe", Vector3.ZERO)
	var watch: WatchScreen = _level.get_node("Route/WatchScreen")
	var watch_face: DialFace = watch.get_node("Screen/Face")
	_say(Progress.has(&"drain_watch") and watch.visible, "with it the pipe comes apart, and he holds the watch up")
	_say(Vector2i(watch_face.hour, watch_face.minute) == time and watch_face.is_watch, "its hands show the time, and nothing writes it out")
	_say(not _log.any(func(text: String) -> bool: return text.contains("%d:%02d" % [time.x, time.y])), "not in any line either")
	await _press("interact")
	await _frames(5)
	_say(not watch.visible, "E puts it away")
	_say(puzzle.get_node_or_null("DrainWatch/Drain") == null and (puzzle.get_node("DrainWatch/Pipe") as DrainPipe).get_prompt() == "", "nothing more to do at the sink")
	var journal: Journal = _level.get_node("Route/Journal")
	var kept: Array = Journal.notes().map(func(note: Dictionary) -> String: return note["id"])
	_say(kept.has("drain_watch"), "the journal keeps the watch: %s" % [kept])
	journal.open()
	await _frames(3)
	journal.read_again(kept.find("drain_watch"))
	await _frames(3)
	_say(not journal.is_open and watch.visible, "and from there it is held up again")
	watch.close()
	Progress.add(&"note_piece_2")
	var table: TornNoteScreen = _level.get_node("Route/TornNote")
	table.open()
	await _frames(3)
	table.close()
	kept = Journal.notes().map(func(note: Dictionary) -> String: return note["id"])
	_say(kept.has("torn_note"), "the torn note is kept as well, once a piece is found")
	journal.open()
	await _frames(3)
	journal.read_again(kept.find("torn_note"))
	await _frames(3)
	_say(table.visible and (table.get_node("Screen/Table/Piece2") as Control).visible and not (table.get_node("Screen/Table/Piece1") as Control).visible,
			"and from the journal its table is laid out again, with the pieces he has")
	table.close()
	# The clock.
	var clock: GrandfatherClock = _level.find_children("*", "GrandfatherClock", true, false)[0]
	var setter: ClockSetter = puzzle.get_node("ClockSetter")
	var box: Strongbox = puzzle.get_node("Strongbox")
	var sets: Array = []
	setter.hands_set.connect(func(hour: int, minute: int, is_right: bool) -> void: sets.append([hour, minute, is_right]))
	_say(setter.global_position.distance_to(clock.global_position) < 0.01, "the setter has put itself on the grandfather clock")
	await _stand_at(clock.to_global(Vector3(0.0, 0.05, 1.2)))
	var sanity: float = _entity.get_sanity()
	await _use("Route/ClockPuzzle/ClockSetter", Vector3(0.0, 2.25, 0.1))
	var face: DialFace = setter.get_node("Layer/Screen/Face")
	_say(setter.is_open and face.can_set and setter.is_in_group(&"open_screen"), "E on its face shows the face close up")
	_say(face.hour == clock.get_hour(), "with the hands where the clock has them: %d:%02d" % [face.hour, face.minute])
	await _press("interact")
	await _frames(5)
	_say(not setter.is_open and sets.is_empty() and _entity.get_sanity() > sanity - 0.03, "stepping back without touching the hands costs nothing")
	# Dragging the long hand to the 3 and the short one to the 9.
	setter.open()
	var middle: Vector2 = face.size * 0.5
	for drag: Array in [[middle + Vector2(0.0, -200.0), middle + Vector2(200.0, 0.0)], [middle + Vector2(10.0, -60.0), middle + Vector2(-80.0, 0.0)]]:
		face.set_hands(12, 0) if drag[0].y < middle.y - 100.0 else null
		var press: InputEventMouseButton = InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = drag[0]
		face._gui_input(press)
		var move: InputEventMouseMotion = InputEventMouseMotion.new()
		move.position = drag[1]
		face._gui_input(move)
		var release: InputEventMouseButton = InputEventMouseButton.new()
		release.button_index = MOUSE_BUTTON_LEFT
		release.position = drag[1]
		face._gui_input(release)
	_say(face.minute == 15 and face.hour == 9, "the hands are dragged: the long one in steps of five, the short one from hour to hour (%d:%02d)" % [face.hour, face.minute])
	var wrong: Vector2i = Vector2i(time.x, (time.y + 5) % 60)
	face.turn_to(wrong.x, wrong.y)
	sanity = _entity.get_sanity()
	setter.close()
	await _frames(5)
	_say(sets == [[wrong.x, wrong.y, false]] and clock.get_hour() == wrong.x, "stepping back sets the clock to a wrong time")
	_say(_entity.get_sanity() < sanity - 0.07, "that costs sanity: %.2f to %.2f" % [sanity, _entity.get_sanity()])
	_say(not Progress.has(&"clock_time_set") and not box.is_open, "and nothing opens")
	await _stand_at(box.to_global(Vector3(0.0, 0.05, 1.1)))
	await _use("Route/ClockPuzzle/Strongbox", Vector3(0.0, 0.2, 0.18))
	_say(Progress.has(&"strongbox_tried") and not Progress.has(&"cellar_key_house_2") and _log[-1].contains("keyhole"), "across the house the strongbox is still shut")
	setter.open()
	face.turn_to(time.x, time.y)
	sanity = _entity.get_sanity()
	setter.close()
	await _frames(60)
	_say(sets.size() == 2 and sets[1][2] and Progress.has(&"clock_time_set"), "the watch's time on the clock is the right one")
	_say(_entity.get_sanity() < sanity - 0.07, "and it costs the same, so the clock gives nothing away")
	_say(box.is_open and (box.get_node("Lid") as Node3D).rotation_degrees.x < -90.0, "the strongbox stands open, though he is nowhere near it")
	await _stand_at(box.to_global(Vector3(0.0, 0.05, 1.1)))
	await _use("Route/ClockPuzzle/Strongbox", Vector3(0.0, 0.2, 0.18))
	_say(Progress.has(&"cellar_key_house_2") and not (box.get_node("Key") as Node3D).visible, "and the second cellar key is in it")
	_say(box.get_prompt() == "", "then it is empty")
	Progress.save_checkpoint(&"landing", Transform3D(Basis.IDENTITY, Vector3(19.0, 4.85, 12.57)), _level)
	get_tree().reload_current_scene()
	await _new_level()
	await _frames(10)
	box = _level.get_node("Route/ClockPuzzle/Strongbox")
	_say(box.is_open and not (box.get_node("Key") as Node3D).visible, "after dying it still stands open and empty")
	_say(_level.get_node_or_null("Route/ClockPuzzle/DrainWatch/Drain") == null and _level.get_node_or_null("Route/ClockPuzzle/Wrench") == null, "and the watch and the wrench are not there to be taken twice")
	_say(WatchScreen.time_for() == time, "the time is the same")


## The doors are shut for the night and he still has no wrench: one trip out, hunted.
func _check_storm_trip() -> void:
	var trip: StormTrip = _level.get_node("Route/Outside/StormTrip")
	var doors: Array[Door] = []
	for door_name: String in ["Door_EntranceHall_to_Outside", "Door_Outside_to_BackHall", "Door_Mudroom_to_Outside"]:
		doors.append(Progress.find_door(_level, door_name))
	var heard: Array[String] = []
	trip.started.connect(func() -> void: heard.append("started"))
	trip.went_out.connect(func() -> void: heard.append("out"))
	trip.hunt_sent.connect(func() -> void: heard.append("hunt"))
	trip.came_in.connect(func() -> void: heard.append("in"))
	trip.ended.connect(func() -> void: heard.append("ended"))
	trip.message_after = 0.2
	trip.first_hunt_after = 0.5
	trip.hunt_every = 1.0
	await _frames(20)
	_say(not trip.is_running and doors.all(func(door: Door) -> bool: return door.locked and door.key_id == &""), "after the run every outside door is shut for the night")
	doors[0].interact(_player)
	await _frames(20)
	_say(doors[0].locked, "and the key does nothing")
	Progress.add(&"pipe_tried")
	await _frames(30)
	_say(trip.is_running and heard == ["started"], "once he has tried the pipe he has to go out for the wrench")
	_say(_log[-1].contains("garage"), "a line says so: %s" % _log[-1])
	_say(doors.all(func(door: Door) -> bool: return door.key_id == &"outside_key"), "and the doors take their key again")
	doors[0].interact(_player)
	await _frames(20)
	_say(not doors[0].locked, "the front door unlocks")
	var asked: Array[bool] = [false]
	await _stand_at(Vector3(-30.0, 0.05, 40.0))
	await _frames(20)
	_say(heard == ["started", "out"], "outside: %s" % [heard])
	_entity.fade_away()
	await _frames(100)
	asked[0] = heard.count("hunt") >= 1
	_say(asked[0], "out there the entity is sent to hunt him")
	await _frames(90)
	_say(heard.count("hunt") >= 2, "and again while he stays out: %s" % [heard])
	await _stand_at(Vector3(19.0, 0.05, 12.57))
	await _frames(30)
	_say(heard.has("in") and trip.is_running, "back inside without the wrench, nothing is over")
	doors[0].interact(_player)
	await _frames(60)
	Progress.add(&"wrench")
	await _frames(30)
	_say(doors[0].is_open and trip.is_running, "nor with the wrench while a door stands open")
	doors[0].interact(_player)
	await _frames(120)
	_say(not trip.is_running and heard[-1] == "ended" and Progress.has(&"storm_trip_done"), "inside with the wrench and the doors shut: it is over")
	_say(doors.all(func(door: Door) -> bool: return door.locked and door.key_id == &""), "and the doors are shut for good")
	Progress.save_checkpoint(&"after_storm", Transform3D(Basis.IDENTITY, Vector3(19.0, 0.05, 12.57)), _level)
	get_tree().reload_current_scene()
	await _new_level()
	await _frames(30)
	trip = _level.get_node("Route/Outside/StormTrip")
	_say(not trip.is_running and Progress.find_door(_level, "Door_EntranceHall_to_Outside").locked, "and stay so after dying")


## The keys come in a fixed order: the barn's key lies in the attic, the garage's is down the well.
func _check_order_locks() -> void:
	var barn: Door = Progress.find_door(_level, "Door_Barn")
	var garage: Door = Progress.find_door(_level, "Door_GarageSide")
	_say(barn.locked and garage.locked and not barn.is_open and not garage.is_open, "the barn and the garage are locked")
	await _stand_at(barn.to_global(Vector3(0.6, 0.05, 1.2)))
	barn.interact(_player)
	await _frames(20)
	_say(barn.locked and Progress.has(&"barn_door_tried"), "the barn stays shut without its key")
	var barn_key: Node3D = _level.get_node("Route/Outside/BarnKey")
	var attic_key: Node3D = _level.get_node("House/AtticMaze/KeyPlace/Key")
	_say(barn_key.global_position.distance_to(attic_key.global_position) < 0.4, "its key lies beside the cellar key in the attic")
	(barn_key as KeyItem).interact(_player)
	await _frames(5)
	barn.interact(_player)
	await _frames(20)
	_say(not barn.locked, "with it the barn unlocks")
	barn.interact(_player)
	await _frames(90)
	_say(barn.is_open, "and opens")
	await _stand_at(garage.to_global(Vector3(0.5, 0.05, 1.2)))
	garage.interact(_player)
	await _frames(20)
	_say(garage.locked and garage.key_id == &"garage_key" and Progress.has(&"garage_door_tried"), "the garage stays shut until the well gives its key")


## The safe behind the picture: the photos, the wall switches, and the attic hatch's key.
func _check_switch_safe() -> void:
	var safe: SwitchSafe = _level.get_node("Route/SwitchSafe/Safe")
	var picture: Movable = _level.get_node("Route/SwitchSafe/Picture")
	var hatch: AtticHatch = _level.find_child("AtticHatch", true, false)
	var wanted: Array[bool] = safe.pattern()
	_say(wanted.size() == 6 and wanted.count(true) == 3 and safe.pattern() == wanted, "three of its six rooms have to be on, and that stays: %s" % [wanted])
	_say(hatch.is_locked(), "the attic hatch is locked")
	hatch.interact(_player)
	await _frames(5)
	_say(not hatch.is_open and not hatch.is_moving and Progress.has(&"attic_hatch_tried"), "pulling at it does nothing")
	for room: StringName in safe.room_names:
		var has_light: bool = _room_switch(room) != null and not _room_switch(room)._worked_lights().is_empty()
		_say(has_light and not SwitchSafe.is_room_on(_level, room), "%s has a wall switch with a light, off at first" % room)
	await _stand_at(Vector3(2.5, 0.05, 1.6))
	_look_at(safe.to_global(Vector3(0.0, 0.0, 0.05)))
	await _frames(5)
	_say(_player._prompt.text.contains("picture"), "a picture hangs over the safe: %s" % _player._prompt.text)
	await _press("interact")
	await _frames(70)
	_say(picture.is_moved and Progress.has(&"safe_picture_moved"), "it is moved aside")
	await _use("Route/SwitchSafe/Safe", Vector3(0.0, 0.0, 0.05))
	_say(Progress.has(&"switch_safe_tried") and not safe.is_open and _log[-1].contains("safe"), "behind it a safe that will not open")
	await _stand_at(Vector3(1.6, 0.05, 2.5))
	await _use("Route/SwitchSafe/PhotoBox", Vector3(0.0, 0.14, 0.0))
	var photos: PhotosScreen = _level.get_node("Route/PhotosScreen")
	var photo: HousePhoto = photos.get_node("Screen/Photo")
	_say(photos.visible and Progress.has(&"house_photos"), "a box of photos in the same room is held up")
	var kept: Array = Journal.notes().map(func(note: Dictionary) -> String: return note["id"])
	_say(kept.has("house_photos"), "and the journal keeps them")
	var shown: Dictionary[StringName, bool] = {}
	var count: int = 0
	for side: int in 4:
		for window: Dictionary in photo.windows_of(side):
			count += 1
			shown[window["room"]] = shown.get(window["room"], false) or window["lit"]
	_say(count >= 25, "the four photos show the windows of the house: %d" % count)
	var is_shown_right: bool = true
	for index: int in safe.room_names.size():
		is_shown_right = is_shown_right and shown.get(safe.room_names[index], not wanted[index]) == wanted[index]
	_say(is_shown_right, "lit where a room has to be on, dark where it has to be off")
	_say(shown.keys().filter(func(room: StringName) -> bool: return shown[room]).size() == 3, "and no other window is lit")
	photos.turn(1)
	_say(photo.side == HousePhoto.Face.RIGHT, "the next photo is another side")
	await _press("interact")
	await _frames(5)
	_say(not photos.visible, "E puts them away")
	# All right but one.
	for index: int in safe.room_names.size():
		if wanted[index] and index != wanted.find(true):
			_room_switch(safe.room_names[index]).interact(_player)
	await _frames(60)
	_say(not safe.is_open, "one room still wrong: nothing opens")
	# A blown bulb in a room that is on changes nothing.
	var last: StringName = safe.room_names[wanted.rfind(true)]
	for light: LightFixture in _room_switch(last)._worked_lights():
		light.pop()
	await _frames(10)
	_say(SwitchSafe.is_room_on(_level, last) and not _room_switch(last).is_room_lit(), "a bulb blows in a room that is on: its switch still counts")
	_room_switch(safe.room_names[wanted.find(true)]).interact(_player)
	await _frames(120)
	_say(safe.is_open and Progress.has(&"switch_safe_open") and (safe.get_node("Door") as Node3D).rotation_degrees.y < -90.0, "with the last switch the safe stands open")
	var rounds: int = _count_of("ammo")
	await _stand_at(Vector3(2.5, 0.05, 1.6))
	await _use("Route/SwitchSafe/Safe", Vector3(0.0, 0.0, 0.05))
	_say(Progress.has(&"attic_hatch_key") and _count_of("ammo") == rounds + 6 and _count_of("battery") == 1, "in it the attic hatch's key, six rounds and a battery")
	_say(safe.get_prompt() == "" and not hatch.is_locked(), "then it is empty, and the hatch can be pulled down")
	# Changing the switches afterwards shuts nothing.
	_room_switch(safe.room_names[wanted.find(false)]).interact(_player)
	Progress.save_checkpoint(&"landing", Transform3D(Basis.IDENTITY, Vector3(19.0, 4.85, 12.57)), _level)
	get_tree().reload_current_scene()
	await _new_level()
	await _frames(40)
	safe = _level.get_node("Route/SwitchSafe/Safe")
	_say(safe.is_open and safe.get_prompt() == "" and safe.pattern() == wanted, "after dying it stands open and empty, and the pattern is the same")
	_say((_level.get_node("Route/SwitchSafe/Picture") as Movable).is_moved, "and the picture is still aside")


func _room_switch(room: StringName) -> WallSwitch:
	for node: Node in _level.get_node("Rooms/%s" % room).get_children():
		if node is WallSwitch:
			return node as WallSwitch
	return null


func _count_of(item_name: String) -> int:
	var total: int = 0
	for slot: int in Inventory.bag.items.size():
		if Inventory.bag.items[slot] != null and Inventory.bag.items[slot].resource_path.get_file().get_basename() == item_name:
			total += Inventory.bag.counts[slot]
	return total


## Stands in for a monster that only knows bullets.
class ShotTarget extends StaticBody3D:
	var shots: int = 0

	func take_shot(_point: Vector3, _direction: Vector3) -> void:
		shots += 1


## Stands in for a monster that knows blows.
class BlowTarget extends StaticBody3D:
	var blows: Array[float] = []

	func take_blow(_point: Vector3, strength: float) -> void:
		blows.append(strength)

	func take_shot(_point: Vector3, _direction: Vector3) -> void:
		blows.append(-1.0)


## The bat in the mudroom: finding it, changing weapons, and the slow swing.
func _check_bat() -> void:
	_entity.set_physics_process(false)
	var bat: Bat = _player.bat
	var lying: ItemPickup = _level.get_node("Route/Bat")
	# From beside the coat rack: its pole hides the bat from the middle of the room.
	await _stand_at(Vector3(45.8, 0.05, 24.9))
	_say(lying.global_position.y > 0.7 and lying.to_global(Vector3(0.0, 0.82, 0.0)).y < 0.05, "the bat stands on its barrel, handle up")
	_look_at(lying.to_global(Vector3(0.0, 0.5, 0.0)))
	await _frames(5)
	_say(_player._prompt.text.contains("bat"), "the bat can be reached behind the coat rack: %s" % _player._prompt.text)
	await _press("interact")
	await _frames(60)
	_say(not is_instance_valid(lying) and Inventory.bag.count_of(&"bat") == 1 and Inventory.weapon.id == &"pistol", "it goes into the bag, the pistol stays in the hand")
	_say(not bat.visible, "and it is not seen")
	Inventory.hold(_slot_of(&"bat"))
	await _frames(5)
	bat.swing()
	_say(bat.phase == Bat.Phase.IDLE, "taken in the hand, it has to come up first")
	await _frames(45)
	_say(bat.visible and not _player.pistol.visible and Inventory.bag.count_of(&"pistol") == 1, "then he holds the bat, and the pistol is in the bag")
	# The first target knows bullets only.
	await _stand_at(Vector3(51.0, 0.05, 28.0))
	_player.rotation.y = 0.0
	(_player.get_node("Head") as Node3D).rotation.x = 0.0
	var target: ShotTarget = _put_target(ShotTarget.new(), 1.2)
	await _frames(3)
	var ended: Array[String] = []
	bat.landed.connect(func(_point: Vector3, _into: Node, was_target: bool) -> void: ended.append("hit" if was_target else "wall"))
	bat.missed.connect(func() -> void: ended.append("miss"))
	bat.swing()
	await _frames(54)
	_say(ended.is_empty(), "nine tenths of a second after the click nothing has landed yet")
	await _frames(9)
	_say(ended == ["hit"] and target.shots == 0, "after a second the first blow lands: half a bullet")
	Input.action_press("sprint")
	_say(_player.current_gait() == PlayerController.Gait.WALK, "he cannot sprint now")
	bat.swing()
	_say(bat.phase == Bat.Phase.RECOVERING, "nor swing again")
	await _frames(63)
	_say(_player.current_gait() == PlayerController.Gait.SPRINT and bat.phase == Bat.Phase.IDLE, "a second later he can do both")
	Input.action_release("sprint")
	bat.swing()
	await _frames(130)
	_say(target.shots == 1, "two blows are one bullet's worth")
	target.queue_free()
	# One that knows blows, off to the side, and then too far.
	var other: BlowTarget = _put_target(BlowTarget.new(), 1.3)
	other.position.x += 0.4
	await _frames(3)
	bat.swing()
	await _frames(130)
	_say(other.blows == [0.5], "something that takes blows gets take_blow with 0.5, also a little to the side: %s" % [other.blows])
	other.position.z -= 0.6
	await _frames(3)
	ended.clear()
	bat.swing()
	await _frames(130)
	_say(other.blows.size() == 1 and ended == ["miss"], "past its reach it meets nothing")
	other.queue_free()
	await _fight_attic_thing(bat, 0, 3.0, true, "clicking at once")
	await _fight_attic_thing(bat, 15, 3.0, true, "clicking a quarter of a second late each time")
	await _fight_attic_thing(bat, 0, 1.5, false, "starting the first swing too late")
	_player.global_position = Vector3(51.0, 0.05, 28.0)
	# Changing in the middle of a swing.
	bat.swing()
	await _frames(20)
	ended.clear()
	Inventory.hold(_slot_of(&"pistol"))
	await _frames(90)
	_say(ended.is_empty() and not bat.visible and _player.can_sprint and _player.pistol.visible, "changing to the pistol breaks off a swing")
	# Dying: carried at the checkpoint it stays his, taken since then it lies there again.
	Progress.save_checkpoint(&"landing", Transform3D(Basis.IDENTITY, Vector3(19.0, 4.85, 12.57)), _level)
	get_tree().reload_current_scene()
	await _new_level()
	await _frames(20)
	_say(Inventory.bag.count_of(&"bat") == 1 and not _level.has_node("Route/Bat"), "after dying he still has it, and no second one stands there")


## A real attic thing against the real bat. The player stands still, keeps their eyes on it
## and begins the first swing once it is `starts_at` metres away.
func _fight_attic_thing(bat: Bat, late_frames: int, starts_at: float, should_win: bool, how: String) -> void:
	var thing: AtticThing = (load("res://scenes/enemies/attic_thing.tscn") as PackedScene).instantiate()
	thing.wake_distance = 0.0
	# Being caught is only counted here, it does not start the level again.
	thing.restart_when_caught = false
	thing.position = Vector3(47.5, 0.05, 27.8)
	thing.rotation.y = -PI / 2.0
	_level.add_child(thing)
	await _stand_at(Vector3(54.0, 0.05, 27.8))
	var count: Dictionary[String, int] = {"blows": 0, "swings": 0, "caught": 0}
	var on_landed: Callable = func(_point: Vector3, _into: Node, was_target: bool) -> void: count["blows"] += int(was_target)
	var on_swing: Callable = func() -> void: count["swings"] += 1
	bat.landed.connect(on_landed)
	bat.swing_started.connect(on_swing)
	thing.caught_player.connect(func() -> void: count["caught"] += 1)
	thing.come_out()
	var waited: int = 0
	var frames: int = 0
	var gap: float = 99.0
	while frames < 2400 and thing.state != AtticThing.State.DEAD and count["caught"] == 0:
		await get_tree().physics_frame
		frames += 1
		_look_at(thing.global_position + Vector3(0.0, 1.2, 0.0))
		gap = Vector2(thing.global_position.x - _player.global_position.x, thing.global_position.z - _player.global_position.z).length()
		if bat.phase != Bat.Phase.IDLE or (count["swings"] == 0 and gap > starts_at):
			waited = 0
			continue
		waited += 1
		if waited > late_frames:
			bat.swing()
	var told: String = "%d blows of %d swings in %.0f s, caught %d" % [count["blows"], count["swings"], frames / 60.0, count["caught"]]
	if should_win:
		_say(thing.state == AtticThing.State.DEAD and count["blows"] == 6 and count["swings"] == 6 and count["caught"] == 0, "%s, the sixth blow drops an attic thing: %s" % [how, told])
	else:
		_say(count["caught"] == 1 and thing.state != AtticThing.State.DEAD, "%s, it gets the player: %s" % [how, told])
	bat.landed.disconnect(on_landed)
	bat.swing_started.disconnect(on_swing)
	thing.queue_free()
	await _frames(130)


func _put_target(target: StaticBody3D, away: float) -> StaticBody3D:
	target.collision_layer = 8
	target.collision_mask = 0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.2
	capsule.height = 1.8
	shape.shape = capsule
	target.add_child(shape)
	_level.add_child(target)
	target.global_position = _player.global_position + Vector3(0.0, 0.9, -away)
	return target


func _slot_of(id: StringName) -> int:
	for slot: int in Inventory.bag.items.size():
		if Inventory.bag.items[slot] != null and Inventory.bag.items[slot].id == id:
			return slot
	return -1
