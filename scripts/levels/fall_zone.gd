class_name FallZone
extends Area3D
## A player who falls into this area dies: the dark comes at once and the level starts again.
## Put it well below anything they can walk off. Scene use: the node `Fall` in scenes/levels/realm/realm_entry.tscn.

signal player_fell


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if not body is PlayerController:
		return
	player_fell.emit()
	var death: Death = body.get_node_or_null("Death") as Death
	if death != null:
		death.kill(null, Death.UNSEEN)
