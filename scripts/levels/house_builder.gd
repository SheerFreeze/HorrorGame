@tool
class_name HouseBuilder
extends Node3D
## Builds the farmhouse gray-box from the floor plan in the build doc
## (House layout, Option B, scaled up). Plain blocks at real-world sizes.
##
## Plan coordinates, in metres, match the doc's floor plans:
##   plan x -> Godot X (left to right)
##   plan y -> Godot Z (0 = back of the house, 24 = front wall, porch beyond)
##   height -> Godot Y (0 = ground floor level)
## The nodes are generated on load (in the editor too) and never saved into the
## scene, so this script is the single source of truth for the layout. To take
## the shape into Blender, use the "Export GLB for Blender" button in the
## Inspector; it writes assets/models/house_graybox.glb.

const DoorScript: GDScript = preload("res://scripts/props/door.gd")

const WALL_T: float = 0.15
const SLAB_T: float = 0.3
const DOOR_H: float = 2.2

## Per floor and part of the house: [floor level, wall height].
const LEVELS: Dictionary = {
	"cellar": {"main": [-2.6, 2.3], "ell": [-2.6, 2.3], "wing": [-1.74, 0.9]},
	"ground": {"main": [0.0, 3.0], "ell": [0.0, 3.0], "wing": [-0.54, 3.0]},
	"upper": {"main": [3.3, 2.8], "ell": [3.3, 2.4], "wing": [2.76, 2.8]},
}

## Door kinds: "door" hinged, "double" two hinged leaves, "locked" a door that
## stays shut when story_locks is on, "cellar" the cellar door, "hatch" a small
## hinged panel, "open" an opening with no door.
const LOCKED_MESSAGES: Dictionary = {
	"locked": "Locked",
	"cellar": "Locked. The deadbolt needs the owner's key",
	"front": "It will not open",
	"owner": "Owner's wing: no guests",
}

## [name, part, x, y, width, depth]
const CELLAR_ROOMS: Array = [
	["Root cellar", "ell", 0.0, 0.0, 6.0, 8.5],
	["Boiler room", "ell", 0.0, 8.5, 6.0, 2.5],
	["Coal bin", "ell", 6.0, 0.0, 4.0, 5.2],
	["Cellar stair", "ell", 6.0, 5.2, 1.2, 3.4],
	["Cold store", "ell", 7.2, 5.2, 2.8, 3.4],
	["Stair foot", "ell", 6.0, 8.6, 4.0, 2.4],
	["Main cellar", "main", 0.0, 11.0, 20.0, 13.0],
	["Bricked-up room", "main", 14.0, 18.0, 6.0, 6.0],
	["Crawl space under the wing", "wing", 20.0, 4.0, 8.0, 11.0],
	["Tunnel to the garage", "wing", 28.0, 9.1, 12.0, 0.8],
]

## [x, y, axis, width, part, height, kind]. Axis "v": the wall runs along plan y;
## "h": it runs along plan x.
const CELLAR_DOORS: Array = [
	[6.6, 8.6, "h", 1.2, "ell", 2.3, "open"],     # cellar stair - stair foot
	[8.0, 11.0, "h", 2.0, "main", 2.3, "open"],   # stair foot - main cellar
	[8.6, 8.6, "h", 0.8, "ell", 2.0, "door"],     # stair foot - cold store
	[8.6, 5.2, "h", 0.8, "ell", 2.0, "door"],     # cold store - coal bin
	[6.0, 2.6, "v", 0.8, "ell", 2.0, "door"],     # coal bin - root cellar
	[3.0, 8.5, "h", 0.8, "ell", 2.0, "door"],     # root cellar - boiler room
	[6.0, 9.8, "v", 0.8, "ell", 2.0, "door"],     # boiler room - stair foot
	[20.0, 13.5, "v", 0.8, "wing", 0.9, "open"],  # main cellar - crawl space
	[28.0, 9.5, "v", 0.8, "wing", 0.9, "open"],   # crawl space - tunnel
	# The bricked-up room has no way in yet.
]

const GROUND_ROOMS: Array = [
	["Mudroom, laundry", "ell", 0.0, 0.0, 8.4, 3.0],
	["Kitchen", "ell", 0.0, 3.0, 6.0, 5.5],
	["Kitchen passage", "ell", 6.0, 3.0, 2.4, 1.4],
	["Cellar stair", "ell", 6.0, 4.4, 1.2, 2.2],
	["Pantry closet", "ell", 7.2, 4.4, 1.2, 2.2],
	["Back stair", "ell", 6.0, 6.6, 2.4, 4.4],
	["Half bath", "ell", 0.0, 8.5, 2.6, 2.5],
	["Butler's pantry", "ell", 2.6, 8.5, 3.4, 2.5],
	["Back hall", "ell", 8.4, 0.0, 1.6, 11.0],
	["Dining room", "main", 0.0, 11.0, 8.4, 6.5],
	["Parlor", "main", 0.0, 17.5, 8.4, 6.5],
	["Center hall", "main", 8.4, 11.0, 3.2, 13.0],
	["Sitting room", "main", 11.6, 11.0, 8.4, 6.5],
	["Library", "main", 11.6, 17.5, 8.4, 6.5],
	["Wing hall", "wing", 20.0, 4.0, 1.6, 11.0],
	["Owner's room", "wing", 21.6, 4.0, 6.4, 6.0],
	["Owner's storage", "wing", 21.6, 10.0, 6.4, 5.0],
]

const GROUND_DOORS: Array = [
	[9.2, 0.0, "h", 1.0, "ell", 2.2, "door"],       # back door
	[8.4, 1.5, "v", 0.9, "ell", 2.2, "door"],       # mudroom - back hall
	[3.0, 3.0, "h", 0.9, "ell", 2.2, "door"],       # mudroom - kitchen
	[6.0, 3.7, "v", 1.0, "ell", 2.2, "open"],       # kitchen - kitchen passage
	[8.4, 3.7, "v", 0.9, "ell", 2.2, "door"],       # kitchen passage - back hall
	[6.0, 4.8, "v", 0.8, "ell", 2.0, "cellar"],     # THE cellar door, in the kitchen
	[8.4, 5.5, "v", 0.8, "ell", 2.0, "door"],       # back hall - pantry closet
	[6.6, 6.6, "h", 1.2, "ell", 1.4, "open"],       # head room for the cellar stair under the landing
	[8.4, 10.4, "v", 0.9, "ell", 2.2, "door"],      # back hall - foot of the back stair
	[1.3, 8.5, "h", 0.8, "ell", 2.2, "door"],       # kitchen - half bath
	[4.3, 8.5, "h", 0.9, "ell", 2.2, "door"],       # kitchen - butler's pantry
	[4.3, 11.0, "h", 0.9, "main", 2.2, "door"],     # butler's pantry - dining room
	[9.2, 11.0, "h", 1.6, "main", 2.4, "open"],     # center hall - back hall
	[8.4, 14.0, "v", 1.4, "main", 2.4, "double"],   # center hall - dining room
	[4.2, 17.5, "h", 2.4, "main", 2.4, "open"],     # pocket doors, dining - parlor
	[8.4, 20.5, "v", 1.4, "main", 2.4, "double"],   # center hall - parlor
	[11.6, 13.0, "v", 1.4, "main", 2.4, "double"],  # center hall - sitting room
	[11.6, 23.0, "v", 1.2, "main", 2.4, "double"],  # center hall - library
	[10.0, 24.0, "h", 1.2, "main", 2.4, "front"],   # front door
	[20.0, 13.5, "v", 0.9, "wing", 2.74, "owner"],  # sitting room - wing hall, 3 steps down
	[21.6, 7.0, "v", 0.9, "wing", 2.2, "owner"],    # wing hall - owner's room
	[21.6, 12.5, "v", 0.9, "wing", 2.2, "owner"],   # wing hall - owner's storage
]

const UPPER_ROOMS: Array = [
	["Crawl space", "ell", 0.0, 0.0, 1.0, 11.0],
	["Crawl space", "main", 0.0, 11.0, 1.0, 3.0],
	["Sewing room", "ell", 1.0, 0.0, 5.0, 5.0],
	["Box room", "ell", 1.0, 5.0, 5.0, 6.0],
	["Storage room", "ell", 6.0, 0.0, 2.4, 6.6],
	["Back stair", "ell", 6.0, 6.6, 2.4, 3.2],
	["Back stair landing", "ell", 6.0, 9.8, 2.4, 1.2],
	["Back hall", "ell", 8.4, 0.0, 1.6, 11.0],
	["Hall bath", "main", 1.0, 11.0, 7.4, 3.0],
	["Walk-in closet", "main", 0.0, 14.0, 3.0, 3.5],
	["Master bath", "main", 3.0, 14.0, 5.4, 3.5],
	["Master bedroom", "main", 0.0, 17.5, 8.4, 6.5],
	["Upper hall", "main", 8.4, 11.0, 3.2, 13.0],
	["Bedroom 2 (your room)", "main", 11.6, 11.0, 8.4, 6.5],
	["Bedroom 3 (child's room)", "main", 11.6, 17.5, 8.4, 6.5],
	["Your closet", "main", 16.4, 15.5, 3.6, 2.0],
	["Child's closet", "main", 16.4, 17.5, 3.6, 2.0],
	["Wing hall", "wing", 20.0, 4.0, 1.6, 11.0],
	["Sealed room", "wing", 21.6, 4.0, 6.4, 11.0],
]

const UPPER_DOORS: Array = [
	[8.4, 3.0, "v", 0.9, "ell", 2.1, "door"],       # back hall - storage room
	[6.0, 2.5, "v", 0.9, "ell", 2.1, "door"],       # storage room - sewing room
	[3.5, 5.0, "h", 0.9, "ell", 2.1, "door"],       # sewing room - box room
	[6.0, 10.4, "v", 0.9, "ell", 2.1, "door"],      # back stair landing - box room
	[8.4, 10.4, "v", 1.0, "ell", 2.2, "open"],      # back stair landing - back hall
	[6.55, 9.8, "h", 1.1, "ell", 2.4, "open"],      # top of the back stair
	[9.2, 11.0, "h", 1.6, "main", 2.4, "open"],     # upper hall - back hall
	[8.4, 12.5, "v", 0.9, "main", 2.2, "door"],     # upper hall - hall bath
	[8.4, 20.5, "v", 1.0, "main", 2.2, "door"],     # upper hall - master bedroom
	[1.5, 17.5, "h", 0.9, "main", 2.2, "door"],     # master bedroom - walk-in closet
	[5.7, 17.5, "h", 0.8, "main", 2.2, "door"],     # master bedroom - master bath (jib door)
	[11.6, 12.5, "v", 1.0, "main", 2.2, "door"],    # upper hall - bedroom 2
	[11.6, 23.0, "v", 1.0, "main", 2.2, "door"],    # upper hall - bedroom 3
	[17.6, 15.5, "h", 0.8, "main", 2.1, "door"],    # bedroom 2 - your closet
	[17.6, 19.5, "h", 0.7, "main", 1.2, "door"],    # bedroom 3 - child's closet, child height
	[19.3, 17.5, "h", 0.6, "main", 0.5, "open"],    # the hole smashed between the closets
	[1.0, 2.5, "v", 0.6, "ell", 0.7, "hatch"],      # hatch: sewing room - crawl space
	[1.0, 8.0, "v", 0.6, "ell", 0.7, "hatch"],      # hatch: box room - crawl space
	[0.5, 14.0, "h", 0.6, "main", 0.7, "hatch"],    # hatch: crawl space - walk-in closet
	[21.6, 9.5, "v", 0.9, "wing", 2.2, "owner"],    # wing hall - sealed room
	# No opening at (20.0, 13.5): the door from bedroom 2 into the wing is bricked up.
]

## Walls that are not room edges: [ax, ay, bx, by, bottom, top]
const EXTRA_WALLS: Array = [
	[7.2, 7.64, 7.2, 9.8, 0.0, 4.3],     # between the two flights of the back stair
	[7.2, 6.6, 7.2, 7.64, 0.0, 1.45],    # under the back stair landing, beside the cellar stair
	[6.0, 8.6, 7.2, 8.6, 0.0, 2.3],      # cupboard under the upper flight, front
	[6.0, 9.8, 7.2, 9.8, 0.0, 3.0],      # cupboard under the upper flight, back
]

## Floor slabs: [x, y, width, depth, top, thickness]
const FLOOR_SLABS: Array = [
	[0.0, 0.0, 10.0, 11.0, -2.6, 0.3],    # cellar, ell
	[0.0, 11.0, 20.0, 13.0, -2.6, 0.3],   # cellar, main block
	[20.0, 4.0, 8.0, 11.0, -1.74, 0.3],   # crawl space under the wing
	[28.0, 9.1, 12.0, 0.8, -1.74, 0.3],   # tunnel
	[0.0, 0.0, 10.0, 11.0, 0.0, 0.3],     # ground, kitchen ell
	[0.0, 11.0, 20.0, 13.0, 0.0, 0.3],    # ground, main block
	[20.0, 4.0, 8.0, 11.0, -0.54, 0.3],   # ground, 1910 wing, three steps down
	[5.0, 24.0, 10.0, 3.0, 0.0, 0.3],     # front porch
	[6.0, 6.6, 2.4, 1.04, 1.65, 0.2],     # back stair half landing
	[0.0, 0.0, 10.0, 11.0, 3.3, 0.3],     # upper floor, ell
	[0.0, 11.0, 20.0, 13.0, 3.3, 0.3],    # upper floor, main block
	[20.0, 4.0, 8.0, 11.0, 2.76, 0.3],    # upper floor, wing
]

## Holes through floors for stairs: [x, y, width, depth, bottom, top]
const FLOOR_HOLES: Array = [
	[10.4, 17.4, 1.2, 4.6, 2.9, 3.4],   # main stair
	[6.0, 6.6, 2.4, 3.2, 2.9, 3.4],     # back stair
	[6.0, 5.2, 1.2, 3.4, -0.5, 0.1],    # cellar stair
]

## Ceilings: [x, y, width, depth, underside]
const CEILINGS: Array = [
	[0.0, 11.0, 20.0, 13.0, 6.1],
	[0.0, 0.0, 10.0, 11.0, 5.7],
	[20.0, 4.0, 8.0, 11.0, 5.56],
	[0.0, 0.0, 1.0, 14.0, 4.2],          # low crawl space behind the knee wall
	[28.0, 9.1, 12.0, 0.8, -0.84],       # tunnel roof
]

## Set true once the story needs it: locked doors then refuse to open.
@export var story_locks: bool = false
@export_tool_button("Rebuild", "Reload") var rebuild_button: Callable = build
@export_tool_button("Export GLB for Blender", "Save") var export_button: Callable = export_glb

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
	_build_walls("cellar", CELLAR_ROOMS, CELLAR_DOORS, [])
	_build_walls("ground", GROUND_ROOMS, GROUND_DOORS, EXTRA_WALLS)
	_build_walls("upper", UPPER_ROOMS, UPPER_DOORS, [])
	# Main stair: against the right wall of the center hall, foot at the front.
	_build_stair(10.4, 11.6, 17.4, 22.0, 0.0, 3.3, "-z", 18, true)
	# Back stair, first flight: up from the back hall to the half landing.
	_build_stair(7.3, 8.4, 7.64, 9.8, 0.0, 1.65, "-z", 9, true)
	# Back stair, second flight: turns back from the landing up to the top landing.
	_build_stair(6.0, 7.1, 7.64, 9.8, 1.65, 3.3, "+z", 9, false)
	# Cellar stair: down from the kitchen door, running under the back stair.
	_build_stair(6.0, 7.2, 5.2, 8.6, -2.6, 0.0, "-z", 14, true)
	# Three steps down from the sitting room into the 1910 wing.
	_build_stair(20.0, 20.84, 13.05, 13.95, -0.54, 0.0, "-x", 3, true)
	# Step up from the main cellar into the crawl space under the wing.
	_build_stair(18.4, 20.0, 13.05, 13.95, -2.6, -1.74, "+x", 5, true)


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
	ground.size = Vector3(160.0, 0.2, 160.0)
	ground.position = Vector3(14.0, -0.12, 12.0)
	ground.material = _ground_material
	ground.use_collision = true
	add_child(ground)


func _build_slabs() -> void:
	var combiner := CSGCombiner3D.new()
	combiner.name = "FloorsAndCeilings"
	combiner.use_collision = true
	add_child(combiner)
	for slab: Array in FLOOR_SLABS:
		var top: float = slab[4]
		_add_box(combiner, slab[0], slab[1], slab[2], slab[3], top - slab[5], top, _floor_material)
	for ceiling: Array in CEILINGS:
		var underside: float = ceiling[4]
		_add_box(combiner, ceiling[0], ceiling[1], ceiling[2], ceiling[3], underside, underside + 0.15, _wall_material)
	for hole: Array in FLOOR_HOLES:
		var cut := _add_box(combiner, hole[0], hole[1], hole[2], hole[3], hole[4], hole[5], _floor_material)
		cut.operation = CSGShape3D.OPERATION_SUBTRACTION


func _build_walls(floor_name: String, rooms: Array, doors: Array, extra_walls: Array) -> void:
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
		_add_label(room[0], Vector3(x + w * 0.5, base + minf(1.9, height - 0.3), y + d * 0.5))
	for wall: Array in extra_walls:
		var bottom: float = wall[4]
		var top: float = wall[5]
		_add_wall(combiner, seen, Vector2(wall[0], wall[1]), Vector2(wall[2], wall[3]), bottom, top - bottom)
	# Openings are cut after every wall exists, so each cut goes through all of them.
	for door: Array in doors:
		var base: float = levels[door[4]][0]
		var width: float = door[3]
		var height: float = door[5]
		var cut := CSGBox3D.new()
		cut.operation = CSGShape3D.OPERATION_SUBTRACTION
		if door[2] == "v":
			cut.size = Vector3(WALL_T * 3.0, height, width)
		else:
			cut.size = Vector3(width, height, WALL_T * 3.0)
		cut.position = Vector3(door[0], base + height * 0.5, door[1])
		combiner.add_child(cut)
		_add_door(door, base)


func _add_door(door: Array, base: float) -> void:
	var kind: String = door[6]
	if kind == "open":
		return
	var x: float = door[0]
	var y: float = door[1]
	var width: float = door[3]
	var height: float = door[5]
	var vertical: bool = door[2] == "v"
	# Hinge at the low end of the opening; panel runs along +X, turned to +Z for "v" walls.
	var yaw: float = -90.0 if vertical else 0.0
	var start: Vector3 = Vector3(x, base, y - width * 0.5) if vertical else Vector3(x - width * 0.5, base, y)
	if kind == "double":
		var end: Vector3 = Vector3(x, base, y + width * 0.5) if vertical else Vector3(x + width * 0.5, base, y)
		_spawn_door(start, yaw, width * 0.5, height, kind)
		_spawn_door(end, yaw + 180.0, width * 0.5, height, kind)
	else:
		_spawn_door(start, yaw, width, height, kind)


func _spawn_door(at: Vector3, yaw_degrees: float, width: float, height: float, kind: String) -> void:
	var door: Door = DoorScript.new()
	door.width = width
	door.height = height
	if kind == "hatch":
		door.thickness = 0.03
		door.open_angle = 85.0
	if LOCKED_MESSAGES.has(kind):
		door.locked = story_locks
		door.locked_message = LOCKED_MESSAGES[kind]
	door.position = at
	door.rotation.y = deg_to_rad(yaw_degrees)
	add_child(door)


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


## A straight flight inside a rectangle, rising toward "-z", "+z", "-x" or "+x".
## Steps are for looks; walking uses an invisible ramp, which is smoother than
## climbing box steps with a CharacterBody3D. Solid steps fill down to the
## bottom; open ones are just treads, for flights with something underneath.
func _build_stair(x0: float, x1: float, y0: float, y1: float, low: float, high: float, toward: String, steps: int, solid: bool) -> void:
	var stair := Node3D.new()
	stair.name = "Stair"
	add_child(stair)
	var along_z: bool = toward.ends_with("z")
	var direction: float = 1.0 if toward.begins_with("+") else -1.0
	var run_total: float = (y1 - y0) if along_z else (x1 - x0)
	var run: float = run_total / steps
	var rise: float = (high - low) / steps
	# Where the bottom of the flight is, along its axis.
	var low_end: float
	if along_z:
		low_end = y0 if direction > 0.0 else y1
	else:
		low_end = x0 if direction > 0.0 else x1
	for i: int in steps:
		var top: float = low + rise * (i + 1)
		var block_height: float = (top - (low - 0.05)) if solid else 0.05
		var centre: float = low_end + direction * run * (i + 0.5)
		var step := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		if along_z:
			mesh.size = Vector3(x1 - x0, block_height, run)
			step.position = Vector3((x0 + x1) * 0.5, top - block_height * 0.5, centre)
		else:
			mesh.size = Vector3(run, block_height, y1 - y0)
			step.position = Vector3(centre, top - block_height * 0.5, (y0 + y1) * 0.5)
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
	if along_z:
		shape.size = Vector3(x1 - x0, 0.2, slope_length)
		basis = Basis(Vector3.RIGHT, -direction * angle)
	else:
		shape.size = Vector3(slope_length, 0.2, y1 - y0)
		basis = Basis(Vector3.BACK, direction * angle)
	collision.shape = shape
	var middle := Vector3((x0 + x1) * 0.5, (low + high) * 0.5, (y0 + y1) * 0.5)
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
	add_child(label)


## Writes the walls, floors, ceilings and stairs to a GLB at real-world scale, as
## a reference to model the real house over in Blender. Doors are left out:
## they stay separate Door nodes in Godot.
func export_glb() -> void:
	var root := Node3D.new()
	root.name = "HouseGraybox"
	for child: Node in get_children():
		if child is CSGShape3D:
			var mesh: ArrayMesh = (child as CSGShape3D).bake_static_mesh()
			if mesh != null:
				var instance := MeshInstance3D.new()
				instance.name = child.name
				instance.mesh = mesh
				root.add_child(instance)
		elif child.name.begins_with("Stair"):
			for step: Node in child.get_children():
				if step is MeshInstance3D:
					var copy := step.duplicate() as MeshInstance3D
					root.add_child(copy)
	for node: Node in root.get_children():
		node.owner = root
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var path: String = ProjectSettings.globalize_path("res://assets/models/house_graybox.glb")
	var error: Error = document.append_from_scene(root, state)
	if error == OK:
		error = document.write_to_filesystem(state, path)
	root.free()
	if error == OK:
		print("House gray-box exported to ", path)
	else:
		push_error("House gray-box export failed: %s" % error_string(error))
