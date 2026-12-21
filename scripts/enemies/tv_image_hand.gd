extends TvImage
## A hand that slaps against the inside of the glass, with somebody dim behind it. It is
## the hand from under the furniture (entity_hand.tscn), only posed and pressed flat.

## How far behind the glass it starts, in metres.
@export var from_depth: float = 0.35
## Degrees each finger is spread.
@export var spread: float = 9.0
## How much wider the fingers are pressed.
@export var pressed: float = 1.7
## Degrees the finger joints bend to the side, each its own way.
@export var crooked: float = 13.0

var _hand_at: Vector3 = Vector3.ZERO

@onready var _hand: Node3D = $Hand


func _ready() -> void:
	super()
	_hand.set_physics_process(false)
	_hand.visible = true
	_hand_at = _hand.position
	(_hand.get_node("Arm") as Node3D).position = Vector3(0.0, 0.02, 0.5)
	(_hand.get_node("Wrist/Palm") as Node3D).scale *= Vector3(1.35, 1.0, 1.35)
	for bone: Node in _hand.find_children("Bone", "MeshInstance3D", true, false):
		(bone as Node3D).scale.x *= pressed
	var bend: int = 0
	for joint: Node in _hand.find_children("Joint*", "Node3D", true, false):
		bend += 1
		(joint as Node3D).rotation.y = deg_to_rad(crooked) * sin(bend * 2.4)
	var fingers: Array[Node] = _hand.get_node("Wrist/Fingers").get_children()
	for i: int in fingers.size():
		var finger: Node3D = fingers[i] as Node3D
		finger.rotate_y(deg_to_rad(spread * signf(-finger.position.x) * absf(finger.position.x) / 0.03))


func animate(rush: float) -> void:
	super(rush)
	# It hits the glass early and then presses.
	var hit: float = minf(rush * 1.4, 1.0)
	_hand.position = _hand_at + Vector3.FORWARD * from_depth * (1.0 - hit)
	for joint: Node in _hand.find_children("Joint*", "Node3D", true, false):
		(joint as Node3D).rotation.x = deg_to_rad(-22.0 * (1.0 - hit) + 3.0)
