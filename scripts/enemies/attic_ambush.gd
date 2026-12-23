class_name AtticAmbush
extends Area3D
## A spot the player walks through that calls hidden things out behind them.
## Scene: scenes/enemies/attic_ambush.tscn (origin on the floor; resize `Shape` to fill the way).
## Pick the things it calls in `Things`: anything with `come_out()`, such as an AtticThing.

signal sprung

## The things this calls out, each after `Seconds Apart` more.
@export var things: Array[NodePath] = []
@export_range(0.0, 30.0, 0.1, "suffix:s") var wait_seconds: float = 0.0
@export_range(0.0, 30.0, 0.1, "suffix:s") var seconds_apart: float = 1.5
## Off: it works every time the player walks through.
@export var once: bool = true

var is_sprung: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		spring()


## Calls the things out now, as if the player had walked through.
func spring() -> void:
	if is_sprung and once:
		return
	is_sprung = true
	sprung.emit()
	var wait: float = wait_seconds
	for path: NodePath in things:
		var thing: Node = get_node_or_null(path)
		if thing == null or not thing.has_method("come_out"):
			continue
		if wait <= 0.0:
			thing.call("come_out")
		else:
			get_tree().create_timer(wait).timeout.connect(thing.call.bind("come_out"))
		wait += seconds_apart
