class_name FallZone
extends Area3D
## A player who drops into this area falls all the way: head down, faster and faster, wind
## streaming past, through the smoke and into the lava. Then the dark, and the level starts again.
## Scene use: the node `Fall` in scenes/levels/realm/realm_entry.tscn. Put it a little below anything
## they can walk off. Its child `Wind` is the streaks: it is kept under the player's eyes.

signal player_fell
## The fall has reached the speed a body falls at.
signal terminal_velocity_reached
signal hit_lava

## How far below this node's parent the lava lies.
@export_range(10.0, 20000.0, 1.0, "suffix:m") var depth: float = 9144.0
## How long the whole fall lasts. A real one from that height takes about three minutes,
## so after the first part the floor comes up far faster than it should.
@export_range(1.0, 60.0, 0.5, "suffix:s") var fall_seconds: float = 12.0
@export_range(5.0, 120.0, 1.0, "suffix:m/s") var terminal_speed: float = 55.0
## The share of the fall that goes at a body's own speed, before the floor starts to rush up.
@export_range(0.0, 0.9, 0.01) var true_share: float = 0.4
## Seconds the view takes to tip over to look down.
@export_range(0.1, 5.0, 0.1, "suffix:s") var tip_seconds: float = 1.4
## How wide the view opens by the end, in degrees more.
@export_range(0.0, 40.0, 1.0, "suffix:°") var wider_view: float = 18.0
@export_range(0.0, 0.3, 0.001) var buffet: float = 0.035

## Metres per second, while falling.
var speed: float = 0.0
var is_falling: bool = false

@onready var _wind: CPUParticles3D = $Wind


func _ready() -> void:
	_wind.emitting = false
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if not body is PlayerController or is_falling:
		return
	var death: Death = body.get_node_or_null("Death") as Death
	if death != null and death.is_dying:
		return
	player_fell.emit()
	_dive(body, death)


func _dive(player: PlayerController, death: Death) -> void:
	is_falling = true
	var camera: Camera3D = player.get_node("Head/Camera")
	var head: Node3D = player.get_node("Head")
	var lava: float = (get_parent() as Node3D).global_position.y - depth
	var distance: float = maxf(player.global_position.y - lava, 1.0)
	var start_speed: float = absf(player.velocity.y)
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	player.velocity = Vector3.ZERO
	var yaw: float = player.rotation.y
	var pitch: float = head.rotation.x
	var fov: float = camera.fov
	var time: float = 0.0
	var is_terminal: bool = false
	# What a body covers by itself in that time, and how hard the rest has to rush to end on time.
	var rush_from: float = fall_seconds * true_share
	var reach: float = maxf((terminal_speed - start_speed) / 9.8, 0.0)
	var alone: float = terminal_speed * fall_seconds - (terminal_speed - start_speed) * reach / 2.0
	var rush: float = 3.0 * maxf(distance - alone, 0.0) / pow(fall_seconds - rush_from, 3.0)
	_wind.emitting = true
	while player.global_position.y > lava + 20.0 and time < fall_seconds * 1.5:
		var delta: float = get_process_delta_time()
		time += delta
		# A body's own fall first; then the floor rushes up so the whole thing lasts Fall Seconds.
		speed = minf(start_speed + 9.8 * time, terminal_speed) + rush * pow(maxf(time - rush_from, 0.0), 2.0)
		if not is_terminal and speed >= terminal_speed:
			is_terminal = true
			terminal_velocity_reached.emit()
		player.global_position.y -= speed * delta
		var tipped: float = smoothstep(0.0, tip_seconds, time)
		yaw += 0.35 * delta
		player.set_view(yaw, lerpf(pitch, deg_to_rad(-82.0), tipped))
		var share: float = clampf(speed / terminal_speed, 0.0, 1.0)
		var rushing: float = smoothstep(rush_from, fall_seconds, time)
		camera.h_offset = randf_range(-buffet, buffet) * share
		camera.v_offset = randf_range(-buffet, buffet) * share
		camera.fov = fov + wider_view * rushing
		_wind.global_position = camera.global_position + Vector3.DOWN * 14.0
		_wind.speed_scale = lerpf(0.4, 1.2, share) + 1.2 * rushing
		await get_tree().process_frame
	_wind.emitting = false
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	hit_lava.emit()
	if death != null:
		death.kill(null, Death.UNSEEN)
