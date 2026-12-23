class_name Death
extends Node
## What happens when something kills the player: one of the death scenes plays through
## their eyes, the screen stays black for a moment, and the level starts again (the
## story then puts them back at the last checkpoint).
## It is the node `Death` on the player. Anything that kills calls
## `kill(killer, kind)`. It also listens by itself to every enemy in the level that has
## `restart_when_caught` and a signal `caught` or `caught_player`: when that is on as the
## signal comes, it turns it off and takes over. An enemy with it off is left alone.
## A catch that is not a real death: an enemy with a method `is_catch_false()` that returns
## true gets everything up to the black the same, then no new level: its `wake_elsewhere()`
## is called in the dark, and the player is given back.

signal started
signal finished
## After a catch that was not a real death: the player is back.
signal woke

## The kind for something without a body: no scene, the dark comes at once.
const UNSEEN: StringName = &"unseen"

## The ways to die. One that fits the killer is picked each time.
@export var scenes: Array[PackedScene] = []
@export_range(0.0, 10.0, 0.1, "suffix:s") var dark_seconds: float = 1.4
## Off: the level does not start again, for tests.
@export var restart: bool = true
## Off: enemies keep their own way of ending it.
@export var listen_to_enemies: bool = true
@export_group("Waking after a catch that was not a death")
## The black fades away like eyes opening.
@export_range(0.0, 10.0, 0.1, "suffix:s") var wake_fade_seconds: float = 1.4
## How long the view takes to come into focus, counted from the same moment.
@export_range(0.0, 20.0, 0.1, "suffix:s") var wake_blur_seconds: float = 4.0
## How far out of focus it starts. 0 is sharp.
@export_range(0.0, 6.0, 0.1) var wake_blur: float = 4.5

var is_dying: bool = false
static var _last: PackedScene
var _enemy: Node3D
var _scene: DeathScene
var _hidden_killer: Node3D
var _camera_before: Transform3D
var _pistol_was_shown: bool = true
var _eyes: Tween

@onready var _player: PlayerController = get_parent()
@onready var _black: ColorRect = $Screen/Black
@onready var _blur: ColorRect = $Screen/Blur


func _ready() -> void:
	_black.hide()
	_blur.hide()
	if listen_to_enemies:
		_listen.call_deferred()


func _listen() -> void:
	for enemy: Node in Progress.level_of(self).find_children("*", "Node3D", true, false):
		if enemy.get(&"restart_when_caught") == null:
			continue
		for signal_name: StringName in [&"caught", &"caught_player"]:
			if enemy.has_signal(signal_name):
				enemy.connect(signal_name, _on_caught.bind(enemy))


func _on_caught(enemy: Node3D) -> void:
	if enemy.get(&"restart_when_caught") != true:
		return
	enemy.set(&"restart_when_caught", false)
	_enemy = enemy
	var form: Node = enemy.get(&"form") as Node
	# Something without a body gives no scene: the dark comes at once.
	if enemy.get(&"is_physical") == false:
		kill(null, UNSEEN)
	else:
		kill(enemy, form.name if form != null else enemy.name)


## `killer` is hidden while the scene plays its own. `kind` says which scenes fit.
func kill(killer: Node3D, kind: StringName = &"") -> void:
	if is_dying:
		return
	is_dying = true
	_stop_waking()
	started.emit()
	for screen: Node in get_tree().get_nodes_in_group(&"open_screen"):
		screen.call(&"close")
	_player.set_physics_process(false)
	_player.set_process_unhandled_input(false)
	_player.set_process(false)
	_player.velocity = Vector3.ZERO
	(_player.get_node("HUD") as CanvasLayer).hide()
	_pistol_was_shown = _player.pistol.visible
	_player.pistol.hide()
	_player.pistol.process_mode = Node.PROCESS_MODE_DISABLED
	var scene: DeathScene = null if kind == UNSEEN else _pick(kind)
	var camera: Camera3D = _player.get_node("Head/Camera")
	_camera_before = camera.transform
	_scene = scene
	if scene != null:
		if killer != null and killer.visible:
			killer.hide()
			_hidden_killer = killer
		_player.get_parent().add_child(scene)
		var toward: Vector3 = -_player.global_basis.z
		if killer != null:
			toward = killer.global_position - _player.global_position
		scene.global_position = _player.global_position
		scene.rotation.y = atan2(-toward.x, -toward.z)
		await scene.play(camera)
	_black.show()
	await get_tree().create_timer(dark_seconds, false).timeout
	finished.emit()
	if is_instance_valid(_enemy) and _enemy.has_method(&"is_catch_false") and _enemy.call(&"is_catch_false") == true:
		_wake()
	elif restart:
		get_tree().reload_current_scene()


## Gives the player back after a catch that was not a real death. Still in the dark, the
## enemy puts them where they wake; then the black goes.
func _wake() -> void:
	if _scene != null:
		_scene.queue_free()
		_scene = null
	(_player.get_node("Head/Camera") as Camera3D).transform = _camera_before
	if is_instance_valid(_hidden_killer):
		_hidden_killer.show()
	_hidden_killer = null
	var enemy: Node3D = _enemy
	_enemy = null
	if enemy.has_method(&"wake_elsewhere"):
		await enemy.call(&"wake_elsewhere")
	enemy.set(&"restart_when_caught", true)
	_player.velocity = Vector3.ZERO
	_player.set_physics_process(true)
	_player.set_process_unhandled_input(true)
	_player.set_process(true)
	(_player.get_node("HUD") as CanvasLayer).show()
	_player.pistol.visible = _pistol_was_shown
	_player.pistol.process_mode = Node.PROCESS_MODE_INHERIT
	is_dying = false
	await _open_eyes()
	woke.emit()


## The black fades and the view comes slowly into focus. The player can already move.
func _open_eyes() -> void:
	_set_blur(wake_blur)
	_blur.show()
	_eyes = create_tween().set_parallel()
	_eyes.tween_property(_black, "modulate:a", 0.0, wake_fade_seconds).set_trans(Tween.TRANS_SINE)
	_eyes.tween_method(_set_blur, wake_blur, 0.0, wake_blur_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _eyes.finished
	_stop_waking()
	_black.hide()


func _set_blur(amount: float) -> void:
	(_blur.material as ShaderMaterial).set_shader_parameter(&"amount", amount)


## Also when something kills for real while the eyes are still opening.
func _stop_waking() -> void:
	if _eyes != null:
		_eyes.kill()
		_eyes = null
	_blur.hide()
	_black.modulate.a = 1.0


func _pick(kind: StringName) -> DeathScene:
	var order: Array[PackedScene] = scenes.duplicate()
	order.shuffle()
	# Not the same one twice in a row, when there is another.
	if order.size() > 1 and order[0] == _last:
		order.push_back(order.pop_front())
	# A scene made for this killer comes before one that fits anyone.
	for made_for_it: bool in [true, false]:
		for packed: PackedScene in order:
			var scene: DeathScene = packed.instantiate()
			if scene.fits(kind) and scene.killers.is_empty() != made_for_it:
				_last = packed
				return scene
			scene.free()
	return null
