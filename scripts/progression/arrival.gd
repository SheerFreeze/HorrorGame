class_name Arrival
extends Node3D
## The beginning, before the night: he drives up the road as it gets dark, parks, hangs his
## car keys by the front door, puts his bag down by the bed and lies down. He looks at the
## clock, and his eyes close. Seen through his eyes, as short scenes with fades.
## The scenes are the nodes under `Scenes`, played from the top: move, copy or delete them.
## The `Opening` plays this first. It does not play in a check (a run of a scene in
## `tests/`), nor after dying. The key for Use skips it.
## All of it is stand-in: no hands, the keys and the bag just appear.
## The evening is the night look's own (the node in the group `night_look`, its `evening`
## from 1 for dusk to 0 for night). Where the level has none, the light `Dusk` stands in.

signal started
signal scene_began(scene_name: StringName)
## He hangs the keys up.
signal keys_hung
## He puts the bag down.
signal bag_put_down
## The last fade: his eyes close.
signal eyes_closing
signal finished(was_skipped: bool)

## Off: the game starts with waking up.
@export var plays: bool = true
## What the clocks say when he lies down.
@export_range(1, 12) var evening_hour: int = 8
@export_range(0, 59) var evening_minute: int = 41
## How much evening is left in the sky when he drives up, and when he lies down. 1 is dusk, 0 is night.
@export_range(0.0, 1.0, 0.01) var evening_at_start: float = 1.0
@export_range(0.0, 1.0, 0.01) var evening_at_end: float = 0.45
@export_group("What appears")
## His car keys on the rack: hidden until he hangs them up.
@export var keys: NodePath
## His bag by the bed: hidden until he puts it down.
@export var bag: NodePath
## His parked car: hidden while he is still driving it. Empty: the node called YourCar.
@export var car: NodePath

## A check that wants to see it sets this before the level loads.
static var always: bool = false

var is_playing: bool = false

var _time: float = 0.0
var _is_skipping: bool = false

@onready var _scenes: Node3D = $Scenes
@onready var _car_inside: Node3D = $CarInside
@onready var _dusk: Light3D = $Dusk
@onready var _black: ColorRect = $Screen/Black
@onready var _skip: Label = $Screen/Skip


func _ready() -> void:
	_car_inside.hide()
	_dusk.hide()
	_black.color.a = 0.0
	_skip.hide()
	set_process(false)


## True in a game that is played, false in a check.
func is_wanted() -> bool:
	if always:
		return true
	if not plays or DisplayServer.get_name() == "headless":
		return false
	for argument: String in OS.get_cmdline_args():
		if argument.contains("res://tests/"):
			return false
	return true


## Every clock in the level: anything that has `set_time(hour, minute)`.
static func set_clocks(level: Node, hour: int, minute: int) -> void:
	for node: Node in level.find_children("*", "", true, false):
		if node.has_method(&"set_time"):
			node.call(&"set_time", hour, minute)


func _process(delta: float) -> void:
	_time += delta


func _unhandled_input(event: InputEvent) -> void:
	if is_playing and event.is_action_pressed("interact"):
		skip()


func skip() -> void:
	if is_playing:
		_is_skipping = true


## Plays it and gives the player back where the last scene ends, with the screen black.
func play(player: PlayerController) -> void:
	var level: Node = Progress.level_of(self)
	var camera: Camera3D = player.get_node("Head/Camera")
	var head: Node3D = player.get_node("Head")
	var hud: CanvasLayer = player.get_node("HUD")
	var keys_node: Node3D = get_node_or_null(keys) as Node3D
	var bag_node: Node3D = get_node_or_null(bag) as Node3D
	var car_node: Node3D = get_node_or_null(car) as Node3D
	if car_node == null:
		car_node = level.find_child("YourCar", true, false) as Node3D
	var fov: float = camera.fov
	var layer: int = player.collision_layer
	var things: Array[Node3D] = [keys_node, bag_node]
	var things_shown: Array[bool] = []
	for thing: Node3D in things:
		things_shown.append(thing != null and thing.visible)
		if thing != null:
			thing.hide()

	is_playing = true
	_is_skipping = false
	_black.color.a = 1.0
	_skip.text = "%s   Skip" % Settings.key_name("interact")
	_skip.show()
	# Nothing in the house notices him on the way: he is not really walking it.
	player.collision_layer = 0
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	player.flashlight.set_process_unhandled_input(false)
	player.pistol.can_shoot = false
	hud.hide()
	set_clocks(level, evening_hour, evening_minute)
	set_process(true)
	started.emit()

	var list: Array[Node] = _scenes.get_children()
	var night: Node = get_tree().get_first_node_in_group(&"night_look")
	if night != null and not "evening" in night:
		night = null
	var whole: float = 0.0
	var played: float = 0.0
	for one: Node in list:
		if one is ArrivalScene:
			whole += (one as ArrivalScene).seconds()
	for index: int in list.size():
		var scene: ArrivalScene = list[index] as ArrivalScene
		if scene == null or _is_skipping:
			continue
		var is_last: bool = index == list.size() - 1
		scene.show()
		_dusk.visible = scene.outdoors and night == null
		_car_inside.visible = scene.in_car
		if car_node != null:
			car_node.visible = not scene.in_car
		scene_began.emit(scene.name)
		_time = 0.0
		var has_brought: bool = scene.brings == ArrivalScene.Brings.NOTHING
		var has_closed: bool = false
		while _time < scene.seconds() and not _is_skipping:
			var eyes: Transform3D = scene.eyes_at(_time)
			player.global_position = eyes.origin - Vector3.UP * head.position.y
			var turned: Vector3 = eyes.basis.get_euler()
			player.set_view(turned.y, turned.x)
			if scene.in_car:
				_car_inside.global_transform = Transform3D(Basis(Vector3.UP, scene.from.global_rotation.y), eyes.origin)
			if scene.fov_at_end > 0.0:
				camera.fov = lerpf(fov, scene.fov_at_end, scene.moved_at(_time))
			_black.color.a = scene.black_at(_time)
			if night != null:
				night.set(&"evening", lerpf(evening_at_start, evening_at_end, (played + _time) / maxf(whole, 0.01)))
			if not has_brought and _time >= scene.brings_after:
				has_brought = true
				_bring(scene.brings, keys_node, bag_node)
			if is_last and not has_closed and _time >= scene.seconds() - scene.fade_out:
				has_closed = true
				eyes_closing.emit()
			await get_tree().process_frame
		played += scene.seconds()
		scene.hide()
		_black.color.a = 1.0

	if night != null:
		night.set(&"evening", 0.0)
	set_process(false)
	_skip.hide()
	_dusk.hide()
	_car_inside.hide()
	if car_node != null:
		car_node.show()
	for index: int in things.size():
		if things[index] != null:
			things[index].visible = things_shown[index]
	camera.fov = fov
	hud.show()
	player.collision_layer = layer
	player.flashlight.set_process_unhandled_input(true)
	player.set_process_unhandled_input(true)
	is_playing = false
	finished.emit(_is_skipping)
	# The one who asked keeps the screen black from here.
	_black.color.a = 0.0


func _bring(what: ArrivalScene.Brings, keys_node: Node3D, bag_node: Node3D) -> void:
	if what == ArrivalScene.Brings.KEYS:
		if keys_node != null:
			keys_node.show()
		keys_hung.emit()
	elif what == ArrivalScene.Brings.BAG:
		if bag_node != null:
			bag_node.show()
		bag_put_down.emit()
