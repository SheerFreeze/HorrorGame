class_name Fireball
extends Node3D
## A ball of fire thrown up from below, over the path and down the other side, again and again at a
## steady beat. Touching it kills. Scene: scenes/levels/realm/fireball.tscn (origin on the path where
## it crosses, -Z the way the player walks). It flies from `From` to `To`: move them.

signal launched
signal passed
signal hit_player

## Seconds from one ball to the next.
@export_range(0.5, 20.0, 0.1, "suffix:s") var every: float = 2.4
## Seconds a ball is in the air.
@export_range(0.2, 10.0, 0.05, "suffix:s") var flight_seconds: float = 1.5
## How high its arc rises above the line from From to To.
@export_range(0.0, 60.0, 0.5, "suffix:m") var arc_height: float = 11.0
## Seconds before the first ball, to keep two of them out of step.
@export_range(0.0, 20.0, 0.1, "suffix:s") var first_after: float = 0.5
@export var starts_running: bool = false

var is_running: bool = false

var _wait: float = 0.0
var _flight: float = -1.0

@onready var _ball: Node3D = $Ball
@onready var _hurt: Area3D = $Ball/Hurt
@onready var _from: Node3D = $From
@onready var _to: Node3D = $To


func _ready() -> void:
	_ball.hide()
	_hurt.body_entered.connect(_on_hurt)
	if starts_running:
		start()


func start() -> void:
	is_running = true
	_wait = first_after


func stop() -> void:
	is_running = false


func _process(delta: float) -> void:
	if _flight >= 0.0:
		_flight += delta / flight_seconds
		if _flight >= 1.0:
			_flight = -1.0
			_ball.hide()
			passed.emit()
		else:
			_ball.position = _from.position.lerp(_to.position, _flight) + Vector3.UP * arc_height * 4.0 * _flight * (1.0 - _flight)
		return
	if not is_running:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = every - flight_seconds
		_flight = 0.0
		_ball.position = _from.position
		_ball.show()
		launched.emit()


func _on_hurt(body: Node3D) -> void:
	if not body is PlayerController or _flight < 0.0:
		return
	var death: Death = body.get_node_or_null("Death") as Death
	if death != null and not death.is_dying:
		hit_player.emit()
		death.kill(null, Death.UNSEEN)
