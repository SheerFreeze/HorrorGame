class_name TvImage
extends SubViewport
## One frightening image for the entity's TV (entity_tv.gd). It is only drawn for the
## moment it is on the screen. To add one: put a SubViewport with this script under the
## entity's Tv node and put anything in it, 2D or 3D with a camera. Its node name is the
## name the sound gets. The image lurches at the viewer by the numbers below.

## How far a 2D image is zoomed in when it comes on, and when it goes.
@export var zoom_from: float = 1.0
@export var zoom_to: float = 1.5
## How far the camera of a 3D image rushes forward, in metres.
@export var camera_rush: float = 0.0
@export var camera: Camera3D

var _camera_at: Vector3 = Vector3.ZERO


func _ready() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	if camera != null:
		_camera_at = camera.position


## It is about to be shown on this TV.
func begin(_tv: Television, _entity: Entity) -> void:
	render_target_update_mode = SubViewport.UPDATE_ALWAYS


## `rush` goes from 0 to 1, fast at first.
func animate(rush: float) -> void:
	var zoom: float = lerpf(zoom_from, zoom_to, rush)
	var middle: Vector2 = Vector2(size) * 0.5
	canvas_transform = Transform2D(0.0, Vector2.ONE * zoom, 0.0, middle - middle * zoom)
	if camera != null and camera_rush != 0.0:
		camera.position = _camera_at - camera.basis.z * camera_rush * rush


## It is off the screen again.
func end() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED
