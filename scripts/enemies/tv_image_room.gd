extends TvImage
## The room as the TV sees it: the player in front of it, and something right behind
## them. It looks into the real room, so the furniture is right. The two figures only
## show here: they are on a layer of their own that the player's camera leaves out
## while they stand there.

const FIGURE_LAYER: int = 1 << 19

## How far the camera stands in front of the screen, in metres.
@export var in_front: float = 0.06
## Where the thing stands, seen from the player: to their side, up, and behind.
@export var behind: Vector3 = Vector3(0.24, 0.1, -0.34)
## How far it leans over the player's shoulder in the end, in metres.
@export var lean: float = 0.3

var _player_camera: Camera3D
var _thing_at: Vector3 = Vector3.ZERO

@onready var _figures: Node3D = $Figures
@onready var _thing: Node3D = $Figures/Thing


func _ready() -> void:
	super()
	_figures.visible = false
	for node: Node in _figures.find_children("*", "GeometryInstance3D", true, false):
		var part: GeometryInstance3D = node as GeometryInstance3D
		part.layers = FIGURE_LAYER
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for hand: Node3D in [$Figures/HandLeft, $Figures/HandRight]:
		# Only posed: they lie on the player's shoulders.
		hand.set_physics_process(false)
		hand.top_level = false
		hand.visible = true
		(hand.get_node("Arm") as Node3D).visible = false


func begin(tv: Television, entity: Entity) -> void:
	super(tv, entity)
	var feet: Vector3 = entity.player_position()
	var eyes: Vector3 = entity.player_eyes()
	camera.global_position = tv.screen.global_position + tv.screen.global_basis.z.normalized() * in_front
	camera.look_at(Vector3(eyes.x, eyes.y + 0.14, eyes.z))
	# The figures stand with their front to the TV.
	var front: Vector3 = camera.global_position - feet
	front.y = 0.0
	_figures.global_transform = Transform3D(Basis.looking_at(-front.normalized()), feet + Vector3.UP * (eyes.y - feet.y - 1.65))
	_thing_at = behind
	_thing.position = _thing_at
	_figures.visible = true
	_player_camera = tv.get_viewport().get_camera_3d()
	if _player_camera != null:
		_player_camera.cull_mask &= ~FIGURE_LAYER


func animate(rush: float) -> void:
	super(rush)
	_thing.position = _thing_at + Vector3(-0.06, -0.08, lean) * rush


func end() -> void:
	super()
	_figures.visible = false
	if is_instance_valid(_player_camera):
		_player_camera.cull_mask |= FIGURE_LAYER
	_player_camera = null
