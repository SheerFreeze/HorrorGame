extends "res://tests/ui/ui_check.gd"
## Being hurt: how many hits it takes, the moment after a hit, and dying at 0.
## Run: godot --headless --path . -s res://tests/ui/health_check.gd

func _run() -> void:
	await _begin()
	change_scene_to_file(_level_file())
	await _wait(40)
	var player: Node3D = current_scene.get_node("Player")
	var health: Node = player.get_node("Health")
	var death: Node = player.get_node("Death")
	var biter := Node3D.new()
	biter.name = "Biter"
	current_scene.add_child(biter)
	biter.global_position = player.global_position - player.global_basis.z * 1.2
	var hits: Array[float] = []
	health.connect(&"was_hurt", func(_amount: float, _by: Node3D, left: float) -> void: hits.append(left))
	_check("whole at the start", health.get(&"left") == 100.0)
	_check("a hit counts", health.call(&"hurt", 20.0, biter) == true and health.get(&"left") == 80.0)
	var edges: Control = health.get_node("Screen/Edges")
	await _wait(3)
	_check("the edges of the view show it", edges.visible)
	_check("a second one at once does nothing", health.call(&"hurt", 20.0, biter) == false and health.get(&"left") == 80.0)
	await create_timer(1.2).timeout
	_check("nor after 1.2 s", health.call(&"hurt", 20.0, biter) == false)
	await create_timer(0.5).timeout
	_check("after 1.7 s it does, and nothing came back by itself", health.call(&"hurt", 20.0, biter) == true and health.get(&"left") == 60.0)
	health.set(&"safe_seconds", 0.0)
	health.set(&"_safe_left", 0.0)
	health.call(&"hurt", 20.0, biter)
	health.call(&"hurt", 20.0, biter)
	_check("four hits of 20: still alive", health.get(&"left") == 20.0 and death.get(&"is_dying") == false)
	health.call(&"hurt", 20.0, biter)
	_check("the fifth kills, by the one that did it", death.get(&"is_dying") == true and not biter.visible)
	_check("dying: hits do nothing", health.call(&"hurt", 20.0, biter) == false)
	await _wait(3)
	_check("they leave the death scene alone", not edges.visible)
	_check("each hit was told once: %s" % [hits], hits == [80.0, 60.0, 40.0, 20.0, 0.0])
	await create_timer(9.5).timeout
	var again: Node = current_scene.get_node_or_null("Player") if current_scene != null else null
	_check("the level starts again with a whole player", again != null and again != player and again.get_node("Health").get(&"left") == 100.0)
	if again != null:
		health = again.get_node("Health")
		death = again.get_node("Death")
		_check("and clear edges", not (health.get_node("Screen/Edges") as Control).visible)
		death.set(&"restart", false)
		health.set(&"safe_seconds", 0.0)
		health.call(&"hurt", 35.0, null)
		health.call(&"hurt", 35.0, null)
		var alive: bool = death.get(&"is_dying") == false
		health.call(&"hurt", 35.0, null)
		_check("two hits of 35 leave him alive, the third kills", alive and death.get(&"is_dying") == true)
	_finish()
