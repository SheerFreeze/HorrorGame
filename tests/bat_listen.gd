extends Node
## For listening, not a check: the great room without the story and the entity, the bat in the hand,
## a red post that sounds like a body in front of the player, and walls and furniture all round.
## Run with a window: godot --path . res://tests/bat_listen.tscn

class Post extends StaticBody3D:
	func take_blow(_point: Vector3, _strength: float) -> void:
		pass


func _ready() -> void:
	Progress.clear()
	Inventory.clear()
	var level: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for unwanted: String in ["Route", "Entity"]:
		var node: Node = level.get_node_or_null(unwanted)
		if node != null:
			node.free()
	add_child(level)
	var player: PlayerController = level.get_node("Player")
	player.global_position = Vector3(6, 0.1, 22)
	player.rotation.y = 0.0
	Inventory.pick_up(load("res://resources/items/bat.tres") as Item)

	var post := Post.new()
	post.collision_layer = 9
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 1.8, 0.4)
	shape.shape = box
	post.add_child(shape)
	var look := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box.size
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.6, 0.05, 0.05)
	red.emission_enabled = true
	red.emission = Color(0.25, 0.02, 0.02)
	mesh.material = red
	look.mesh = mesh
	post.add_child(look)
	add_child(post)
	post.global_position = player.global_position + Vector3(0.0, 0.9, -1.6)

	var layer := CanvasLayer.new()
	add_child(layer)
	var label := Label.new()
	label.position = Vector2(24, 20)
	label.text = "left mouse: swing    red post: a body    anything else: a wall    F: flashlight"
	layer.add_child(label)
