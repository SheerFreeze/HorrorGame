@tool
class_name HouseBuilder
extends Node3D
## Builds the farmhouse gray-box from the floor plan in the build doc
## (House layout, Option B). Plain blocks at real-world sizes.
##
## Plan coordinates, in metres, match the doc's floor plans:
##   plan x -> Godot X (left to right)
##   plan y -> Godot Z (0 = back of the house, 17 = front door)
##   height -> Godot Y (0 = ground floor level)
## The nodes are generated on load (in the editor too) and never saved into
## the scene, so this script is the single source of truth for the layout.

const WALL_T: float = 0.15
const SLAB_T: float = 0.3
const DOOR_H: float = 2.1

## Per floor and part of the house: [floor level, wall height].
const LEVELS: Dictionary = {
	"ground": {"main": [0.0, 2.7], "ell": [0.0, 2.7], "wing": [-0.54, 2.7]},
	"upper": {"main": [3.0, 2.5], "ell": [3.0, 2.2], "wing": [2.46, 2.5]},
}

## [name, part, x, y, width, depth]
const GROUND_ROOMS: Array = [
	["Mudroom", "ell", 0.0, 0.0, 5.8, 2.0],
	["Kitchen", "ell", 0.0, 2.0, 5.8, 3.5],
	["Butler's pantry", "ell", 0.0, 5.5, 3.0, 2.5],
	["Half bath", "ell", 3.0, 5.5, 1.6, 2.5],
	["Back stair", "ell", 4.6, 5.5, 1.2, 2.5],
	["Back hall", "ell", 5.8, 0.0, 1.2, 8.0],
	["Dining room", "main", 0.0, 8.0, 5.8, 4.5],
	["Parlor", "main", 0.0, 12.5, 5.8, 4.5],
	["Center hall", "main", 5.8, 8.0, 2.4, 9.0],
	["Sitting room", "main", 8.2, 8.0, 5.8, 4.5],
	["Library", "main", 8.2, 12.5, 5.8, 4.5],
	["Wing hall", "wing", 14.0, 3.0, 1.2, 8.0],
	["Owner's room", "wing", 15.2, 3.0, 4.8, 4.5],
	["Storage", "wing", 15.2, 7.5, 4.8, 3.5],
]

## [x, y, "v" (wall runs along plan y) or "h" (wall runs along plan x), width, part, height]
## Height defaults to DOOR_H when left out.
const GROUND_DOORS: Array = [
	[6.4, 0.0, "h", 1.0, "ell"],     # back door
	[5.8, 1.0, "v", 0.9, "ell"],     # mudroom - back hall
	[2.0, 2.0, "h", 0.9, "ell"],     # mudroom - kitchen
	[5.8, 4.0, "v", 0.9, "ell"],     # kitchen - back hall
	[1.5, 5.5, "h", 0.9, "ell"],     # kitchen - butler's pantry
	[3.8, 5.5, "h", 0.7, "ell"],     # kitchen - half bath
	[5.8, 7.5, "v", 0.8, "ell"],     # back hall - back stair
	[1.5, 8.0, "h", 0.9, "main"],    # butler's pantry - dining room
	[6.4, 8.0, "h", 1.2, "main"],    # center hall - back hall
	[5.8, 9.8, "v", 0.9, "main"],    # center hall - dining room
	[2.9, 12.5, "h", 1.8, "main"],   # pocket doors, dining - parlor
	[5.8, 14.8, "v", 0.9, "main"],   # center hall - parlor
	[8.2, 9.4, "v", 0.9, "main"],    # center hall - sitting room
	[8.2, 16.4, "v", 0.8, "main"],   # center hall - library
	[7.0, 17.0, "h", 1.0, "main"],   # front door
	[14.0, 9.6, "v", 0.9, "wing", 2.64],  # sitting room - wing hall, 3 steps down
	[15.2, 5.2, "v", 0.9, "wing"],   # wing hall - owner's room
	[15.2, 9.2, "v", 0.9, "wing"],   # wing hall - storage
]

const UPPER_ROOMS: Array = [
	["Crawl space", "ell", 0.0, 0.0, 1.0, 11.0],
	["Sewing room", "ell", 1.0, 0.0, 4.8, 4.0],
	["Box room", "ell", 1.0, 4.0, 3.6, 4.0],
	["Back stair landing", "ell", 4.6, 4.0, 1.2, 1.5],
	["Back stair", "ell", 4.6, 5.5, 1.2, 2.5],
	["Back hall", "ell", 5.8, 0.0, 1.2, 8.0],
	["Master bath", "main", 1.0, 8.0, 1.8, 3.0],
	["Hall bath", "main", 2.8, 8.0, 3.0, 3.0],
	["Master bedroom", "main", 0.0, 11.0, 5.8, 6.0],
	["Master closet", "main", 0.0, 11.0, 1.8, 1.4],
	["Upper hall", "main", 5.8, 8.0, 2.4, 9.0],
	["Bedroom 2 (your room)", "main", 8.2, 8.0, 5.8, 4.5],
	["Bedroom 3 (child's room)", "main", 8.2, 12.5, 5.8, 4.5],
	["Your closet", "main", 11.4, 11.6, 2.6, 0.9],
	["Child's closet", "main", 11.4, 12.5, 2.6, 0.9],
	["Wing hall", "wing", 14.0, 3.0, 1.2, 8.0],
	["Sealed room", "wing", 15.2, 3.0, 4.8, 8.0],
]

const UPPER_DOORS: Array = [
	[5.8, 2.0, "v", 0.9, "ell"],     # back hall - sewing room
	[5.2, 5.5, "h", 0.9, "ell"],     # top of back stair - landing
	[5.8, 4.75, "v", 0.8, "ell"],    # landing - back hall
	[4.6, 4.75, "v", 0.8, "ell"],    # landing - box room
	[6.4, 8.0, "h", 1.2, "main"],    # upper hall - back hall
	[5.8, 9.5, "v", 0.8, "main"],    # upper hall - hall bath
	[5.8, 14.0, "v", 0.9, "main"],   # upper hall - master bedroom
	[2.4, 11.0, "h", 0.7, "main"],   # master bedroom - master bath (jib door)
	[0.9, 12.4, "h", 0.7, "main"],   # master bedroom - master closet
	[8.2, 9.4, "v", 0.9, "main"],    # upper hall - bedroom 2
	[8.2, 16.3, "v", 0.8, "main"],   # upper hall - bedroom 3
	[12.0, 11.6, "h", 0.7, "main"],  # bedroom 2 - your closet
	[12.4, 13.4, "h", 0.6, "main", 1.2],  # bedroom 3 - child's closet, child-height door
	[13.1, 12.5, "h", 0.6, "main", 0.5],  # the hole smashed between the closets
	[1.0, 2.0, "v", 0.6, "ell", 0.7],     # hatch: sewing room - crawl space
	[1.0, 6.0, "v", 0.6, "ell", 0.7],     # hatch: box room - crawl space
	[0.5, 11.0, "h", 0.6, "main", 0.7],   # hatch: crawl space - master closet
	[15.2, 7.0, "v", 0.9, "wing"],   # wing hall - sealed room
	# No opening at (14.0, 9.6): the door from bedroom 2 into the wing is bricked up.
]

## Floor slabs: [x, y, width, depth, top]
const FLOOR_SLABS: Array = [
	[0.0, 0.0, 7.0, 8.0, 0.0],      # kitchen ell
	[0.0, 8.0, 14.0, 9.0, 0.0],     # main block
	[14.0, 3.0, 6.0, 8.0, -0.54],   # 1910 wing, three steps down
	[2.0, 17.0, 10.0, 2.0, 0.0],    # front porch
	[0.0, 0.0, 7.0, 8.0, 3.0],      # upper floor, ell
	[0.0, 8.0, 14.0, 9.0, 3.0],     # upper floor, main block
	[14.0, 3.0, 6.0, 8.0, 2.46],    # upper floor, wing
]

## Holes cut through the upper floor for the stairs: [x, y, width, depth]
const STAIR_HOLES: Array = [
	[7.1, 11.0, 1.1, 5.0],   # main stair
	[4.6, 5.5, 1.2, 2.5],    # back stair
]

## Ceilings over the upper floor and the low crawl space: [x, y, width, depth, underside]
const CEILINGS: Array = [
	[0.0, 8.0, 14.0, 9.0, 5.5],
	[0.0, 0.0, 7.0, 8.0, 5.2],
	[14.0, 3.0, 6.0, 8.0, 4.96],
	[0.0, 0.0, 1.0, 11.0, 3.9],
]

var _wall_material: StandardMaterial3D
var _floor_material: StandardMaterial3D
var _stair_material: StandardMaterial3D
var _ground_material: StandardMaterial3D


func _ready() -> void:
	build()


func build() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_make_materials()
	_build_outside_ground()
	_build_slabs()
	_build_walls("ground", GROUND_ROOMS, GROUND_DOORS)
	_build_walls("upper", UPPER_ROOMS, UPPER_DOORS)
	# Main stair: in the center hall, foot at the front (y 16), top at the back (y 11).
	_build_stair(7.1, 8.2, 11.0, 16.0, 0.0, 3.0, "z", 17)
	# Back stair: steep, foot by the main block (y 8), top over the kitchen (y 5.5).
	_build_stair(4.6, 5.8, 5.5, 8.0, 0.0, 3.0, "z", 12)
	# Three steps down from the sitting room into the 1910 wing.
	_build_stair(14.0, 14.84, 9.15, 10.05, -0.54, 0.0, "x", 3)


func _make_materials() -> void:
	_wall_material = _material(Color(0.78, 0.76, 0.72))
	_floor_material = _material(Color(0.45, 0.42, 0.38))
	_stair_material = _material(Color(0.55, 0.48, 0.4))
	_ground_material = _material(Color(0.22, 0.26, 0.18))


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material


func _build_outside_ground() -> void:
	var ground := CSGBox3D.new()
	ground.name = "OutsideGround"
	ground.size = Vector3(120.0, 0.2, 120.0)
	ground.position = Vector3(10.0, -0.12, 8.0)
	ground.material = _ground_material
	ground.use_collision = true
	add_child(ground)


func _build_slabs() -> void:
	var combiner := CSGCombiner3D.new()
	combiner.name = "FloorsAndCeilings"
	combiner.use_collision = true
	add_child(combiner)
	for slab: Array in FLOOR_SLABS:
		_add_box(combiner, slab[0], slab[1], slab[2], slab[3], slab[4] - SLAB_T, slab[4], _floor_material)
	for ceiling: Array in CEILINGS:
		var underside: float = ceiling[4]
		_add_box(combiner, ceiling[0], ceiling[1], ceiling[2], ceiling[3], underside, underside + 0.15, _wall_material)
	for hole: Array in STAIR_HOLES:
		var cut := _add_box(combiner, hole[0], hole[1], hole[2], hole[3], 2.5, 3.2, _floor_material)
		cut.operation = CSGShape3D.OPERATION_SUBTRACTION


func _build_walls(floor_name: String, rooms: Array, doors: Array) -> void:
	var combiner := CSGCombiner3D.new()
	combiner.name = floor_name.capitalize() + "Walls"
	combiner.use_collision = true
	add_child(combiner)
	var levels: Dictionary = LEVELS[floor_name]
	var seen: Dictionary = {}
	for room: Array in rooms:
		var level: Array = levels[room[1]]
		var base: float = level[0]
		var height: float = level[1]
		var x: float = room[2]
		var y: float = room[3]
		var w: float = room[4]
		var d: float = room[5]
		_add_wall(combiner, seen, Vector2(x, y), Vector2(x + w, y), base, height)
		_add_wall(combiner, seen, Vector2(x, y + d), Vector2(x + w, y + d), base, height)
		_add_wall(combiner, seen, Vector2(x, y), Vector2(x, y + d), base, height)
		_add_wall(combiner, seen, Vector2(x + w, y), Vector2(x + w, y + d), base, height)
		_add_label(room[0], Vector3(x + w * 0.5, base + 1.9, y + d * 0.5))
	# Openings are cut after every wall exists, so each cut goes through all of them.
	for door: Array in doors:
		var base: float = levels[door[4]][0]
		var height: float = door[5] if door.size() > 5 else DOOR_H
		var cut := CSGBox3D.new()
		cut.operation = CSGShape3D.OPERATION_SUBTRACTION
		var width: float = door[3]
		if door[2] == "v":
			cut.size = Vector3(WALL_T * 3.0, height, width)
		else:
			cut.size = Vector3(width, height, WALL_T * 3.0)
		cut.position = Vector3(door[0], base + height * 0.5, door[1])
		combiner.add_child(cut)


func _add_wall(parent: Node3D, seen: Dictionary, a: Vector2, b: Vector2, base: float, height: float) -> void:
	var key: String = "%.2f,%.2f,%.2f,%.2f,%.2f,%.2f" % [a.x, a.y, b.x, b.y, base, height]
	if seen.has(key):
		return
	seen[key] = true
	var box := CSGBox3D.new()
	var length: float = a.distance_to(b)
	if is_equal_approx(a.x, b.x):
		box.size = Vector3(WALL_T, height, length + WALL_T)
	else:
		box.size = Vector3(length + WALL_T, height, WALL_T)
	box.position = Vector3((a.x + b.x) * 0.5, base + height * 0.5, (a.y + b.y) * 0.5)
	box.material = _wall_material
	parent.add_child(box)


func _add_box(parent: Node3D, x: float, y: float, w: float, d: float, bottom: float, top: float, material: Material) -> CSGBox3D:
	var box := CSGBox3D.new()
	box.size = Vector3(w, top - bottom, d)
	box.position = Vector3(x + w * 0.5, (bottom + top) * 0.5, y + d * 0.5)
	box.material = material
	parent.add_child(box)
	return box


## A stair inside a rectangle. It rises toward smaller y (axis "z") or smaller x
## (axis "x"). Steps are for looks; walking uses an invisible ramp, which is
## smoother than climbing box steps with a CharacterBody3D.
func _build_stair(x0: float, x1: float, y0: float, y1: float, low: float, high: float, axis: String, steps: int) -> void:
	var stair := Node3D.new()
	stair.name = "Stair"
	add_child(stair)
	var rise: float = (high - low) / steps
	var run_total: float = (y1 - y0) if axis == "z" else (x1 - x0)
	var run: float = run_total / steps
	for i: int in steps:
		var step := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		var top: float = low + rise * (i + 1)
		var block_height: float = top - (low - 0.05)
		if axis == "z":
			mesh.size = Vector3(x1 - x0, block_height, run)
			step.position = Vector3((x0 + x1) * 0.5, top - block_height * 0.5, y1 - run * (i + 0.5))
		else:
			mesh.size = Vector3(run, block_height, y1 - y0)
			step.position = Vector3(x1 - run * (i + 0.5), top - block_height * 0.5, (y0 + y1) * 0.5)
		mesh.material = _stair_material
		step.mesh = mesh
		stair.add_child(step)

	var body := StaticBody3D.new()
	body.name = "Ramp"
	stair.add_child(body)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var slope_length: float = sqrt(run_total * run_total + (high - low) * (high - low))
	var angle: float = atan2(high - low, run_total)
	var basis: Basis
	var middle := Vector3((x0 + x1) * 0.5, (low + high) * 0.5, (y0 + y1) * 0.5)
	if axis == "z":
		shape.size = Vector3(x1 - x0, 0.2, slope_length)
		basis = Basis(Vector3.RIGHT, angle)
	else:
		shape.size = Vector3(slope_length, 0.2, y1 - y0)
		basis = Basis(Vector3.BACK, -angle)
	collision.shape = shape
	collision.transform = Transform3D(basis, middle - basis.y * 0.1)
	body.add_child(collision)


func _add_label(text: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.003
	label.font_size = 48
	label.modulate = Color(1.0, 1.0, 1.0, 0.6)
	label.no_depth_test = false
	add_child(label)
