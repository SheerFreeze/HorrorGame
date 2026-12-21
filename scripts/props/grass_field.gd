@tool
class_name GrassField
extends Node3D
## A field of tall grass the player walks through but cannot see through.
## The node's origin is the field's north-west corner; it covers `size` metres
## along +X and +Z. Clumps are drawn with MultiMeshes in square tiles so far
## tiles can fade out. Nothing is saved into the scene: the clumps are made
## again whenever the scene loads or a setting changes.

@export var size: Vector2 = Vector2(40.0, 40.0):
	set(value):
		size = value
		_queue_rebuild()
## Clumps per square metre.
@export_range(0.2, 8.0, 0.1) var density: float = 3.0:
	set(value):
		density = value
		_queue_rebuild()
@export var min_height: float = 2.1:
	set(value):
		min_height = value
		_queue_rebuild()
@export var max_height: float = 2.7:
	set(value):
		max_height = value
		_queue_rebuild()
## Width of one clump of blades.
@export var clump_width: float = 0.9:
	set(value):
		clump_width = value
		_queue_rebuild()
@export var base_color: Color = Color(0.22, 0.24, 0.12):
	set(value):
		base_color = value
		_queue_rebuild()
@export var tip_color: Color = Color(0.58, 0.55, 0.32):
	set(value):
		tip_color = value
		_queue_rebuild()
@export var tile_size: float = 25.0:
	set(value):
		tile_size = value
		_queue_rebuild()
## Tiles farther than this from the camera are not drawn.
@export var draw_distance: float = 160.0:
	set(value):
		draw_distance = value
		_queue_rebuild()
@export var random_seed: int = 7:
	set(value):
		random_seed = value
		_queue_rebuild()

var _tiles: Node3D
var _rebuild_queued: bool = false


func _ready() -> void:
	_rebuild()


func _queue_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	if _tiles != null:
		_tiles.queue_free()
	_tiles = Node3D.new()
	_tiles.name = "Tiles"
	add_child(_tiles)  # no owner: never saved

	var mesh: ArrayMesh = _make_clump_mesh()
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	var tiles_x: int = maxi(1, ceili(size.x / tile_size))
	var tiles_z: int = maxi(1, ceili(size.y / tile_size))
	for tx: int in tiles_x:
		for tz: int in tiles_z:
			var x0: float = tx * tile_size
			var z0: float = tz * tile_size
			var w: float = minf(tile_size, size.x - x0)
			var d: float = minf(tile_size, size.y - z0)
			var count: int = int(w * d * density)
			var multimesh := MultiMesh.new()
			multimesh.transform_format = MultiMesh.TRANSFORM_3D
			multimesh.mesh = mesh
			multimesh.instance_count = count
			for i: int in count:
				var turn := Basis(Vector3.UP, rng.randf() * TAU)
				var height: float = rng.randf_range(min_height, max_height)
				turn = turn.scaled(Vector3(rng.randf_range(0.8, 1.2), height, rng.randf_range(0.8, 1.2)))
				turn = Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.12)) * turn
				var origin := Vector3(x0 + rng.randf() * w, 0.0, z0 + rng.randf() * d)
				multimesh.set_instance_transform(i, Transform3D(turn, origin))
			var tile := MultiMeshInstance3D.new()
			tile.multimesh = multimesh
			tile.visibility_range_end = draw_distance
			tile.visibility_range_end_margin = 10.0
			tile.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_tiles.add_child(tile)


## One clump: three tapered blades crossing at 60 degrees, 1 m tall (scaled per clump).
func _make_clump_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = clump_width * 0.5
	for k: int in 3:
		var angle: float = k * PI / 3.0
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var lean := Vector3(-dir.z, 0.0, dir.x) * 0.15
		var a: Vector3 = -dir * half
		var b: Vector3 = dir * half
		var c: Vector3 = dir * half * 0.2 + Vector3.UP + lean
		var e: Vector3 = -dir * half * 0.2 + Vector3.UP + lean
		var normal: Vector3 = Vector3(-dir.z, 0.3, dir.x).normalized()
		for v: Array in [[a, base_color], [b, base_color], [c, tip_color], [a, base_color], [c, tip_color], [e, tip_color]]:
			st.set_color(v[1])
			st.set_normal(normal)
			st.add_vertex(v[0])
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.95
	st.set_material(material)
	return st.commit()
