extends TvImage
## Roaches all over the inside of the glass, seen from below.

@export var count: int = 230
## Half the width and height they cover, in metres.
@export var half_size: Vector2 = Vector2(0.36, 0.2)
## Metres they run while the image is up.
@export var run: float = 0.05

var _places: Array[Transform3D] = []

@onready var _swarm: MultiMeshInstance3D = $Swarm


func _ready() -> void:
	super()
	_swarm.multimesh = _swarm.multimesh.duplicate()
	_swarm.multimesh.instance_count = count


func begin(tv: Television, entity: Entity) -> void:
	super(tv, entity)
	_places.clear()
	for i: int in count:
		var at := Vector3(randf_range(-half_size.x, half_size.x), randf_range(-half_size.y, half_size.y), randf_range(-0.03, 0.0))
		# On the glass, belly toward the viewer.
		var way: Vector3 = Vector3.UP.rotated(Vector3.BACK, randf() * TAU)
		_places.append(Transform3D(Basis.looking_at(way, Vector3.FORWARD).scaled_local(Vector3.ONE * randf_range(0.9, 1.7)), at))


func animate(rush: float) -> void:
	super(rush)
	for i: int in _places.size():
		var place: Transform3D = _places[i]
		place.origin -= place.basis.z.normalized() * run * rush * (0.3 + 0.7 * fmod(i * 0.618, 1.0))
		_swarm.multimesh.set_instance_transform(i, place)
