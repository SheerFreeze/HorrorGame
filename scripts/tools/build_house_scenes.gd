extends SceneTree
## One-off tool: writes the farmhouse gray-box as normal, editable scenes from the
## floor plan in the build doc (House layout, Option B, scaled up).
##
##   scenes/levels/house/house.tscn         the whole house + outside ground
##   scenes/levels/house/cellar.tscn        one scene per floor; every wall,
##   scenes/levels/house/ground_floor.tscn  opening, slab, stair, door and room
##   scenes/levels/house/upper_floor.tscn   label is its own named node
##   resources/materials/graybox_*.tres     shared gray-box materials
##
## After this has run, the saved scenes are the source of truth: edit them in
## the editor. Running this again OVERWRITES the four scenes, so it refuses
## unless you pass --force:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://scripts/tools/build_house_scenes.gd -- --force
##
## Plan coordinates, in metres: plan x -> Godot X, plan y -> Godot Z (0 = back
## of the house, 24 = front wall), height -> Godot Y (0 = ground floor level).

const OUT_DIR: String = "res://scenes/levels/house/"
const MATERIAL_DIR: String = "res://resources/materials/"
const DOOR_SCENE: String = "res://scenes/props/door.tscn"
const STAIR_SCRIPT: String = "res://scripts/props/stair.gd"

const WALL_T: float = 0.15

## Per floor and part of the house: [floor level, wall height].
const LEVELS: Dictionary = {
	"cellar": {"main": [-2.6, 2.3], "ell": [-2.6, 2.3], "wing": [-1.74, 0.9]},
	"ground": {"main": [0.0, 3.0], "ell": [0.0, 3.0], "wing": [-0.54, 3.0]},
	"upper": {"main": [3.3, 2.8], "ell": [3.3, 2.4], "wing": [2.76, 2.8]},
}

const LOCKED_MESSAGES: Dictionary = {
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
	["Crawl space", "wing", 20.0, 4.0, 8.0, 11.0],
	["Tunnel", "wing", 28.0, 9.1, 12.0, 0.8],
]

## [x, y, axis, width, part, height, kind]. Axis "v": the wall runs along plan y;
## "h": along plan x. Kinds: door, double, hatch, open, or a LOCKED_MESSAGES key.
const CELLAR_DOORS: Array = [
	[6.6, 8.6, "h", 1.2, "ell", 2.3, "open"],
	[8.0, 11.0, "h", 2.0, "main", 2.3, "open"],
	[8.6, 8.6, "h", 0.8, "ell", 2.0, "door"],
	[8.6, 5.2, "h", 0.8, "ell", 2.0, "door"],
	[6.0, 2.6, "v", 0.8, "ell", 2.0, "door"],
	[3.0, 8.5, "h", 0.8, "ell", 2.0, "door"],
	[6.0, 9.8, "v", 0.8, "ell", 2.0, "door"],
	[20.0, 13.5, "v", 0.8, "wing", 0.9, "open"],
	[28.0, 9.5, "v", 0.8, "wing", 0.9, "open"],
]

const GROUND_ROOMS: Array = [
	["Mudroom", "ell", 0.0, 0.0, 8.4, 3.0],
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
	[9.2, 0.0, "h", 1.0, "ell", 2.2, "door"],
	[8.4, 1.5, "v", 0.9, "ell", 2.2, "door"],
	[3.0, 3.0, "h", 0.9, "ell", 2.2, "door"],
	[6.0, 3.7, "v", 1.0, "ell", 2.2, "open"],
	[8.4, 3.7, "v", 0.9, "ell", 2.2, "door"],
	[6.0, 4.8, "v", 0.8, "ell", 2.0, "cellar"],
	[8.4, 5.5, "v", 0.8, "ell", 2.0, "door"],
	[6.6, 6.6, "h", 1.2, "ell", 1.4, "open"],
	[8.4, 10.4, "v", 0.9, "ell", 2.2, "door"],
	[1.3, 8.5, "h", 0.8, "ell", 2.2, "door"],
	[4.3, 8.5, "h", 0.9, "ell", 2.2, "door"],
	[4.3, 11.0, "h", 0.9, "main", 2.2, "door"],
	[9.2, 11.0, "h", 1.6, "main", 2.4, "open"],
	[8.4, 14.0, "v", 1.4, "main", 2.4, "double"],
	[4.2, 17.5, "h", 2.4, "main", 2.4, "open"],
	[8.4, 20.5, "v", 1.4, "main", 2.4, "double"],
	[11.6, 13.0, "v", 1.4, "main", 2.4, "double"],
	[11.6, 23.0, "v", 1.2, "main", 2.4, "double"],
	[10.0, 24.0, "h", 1.2, "main", 2.4, "front"],
	[20.0, 13.5, "v", 0.9, "wing", 2.74, "owner"],
	[21.6, 7.0, "v", 0.9, "wing", 2.2, "owner"],
	[21.6, 12.5, "v", 0.9, "wing", 2.2, "owner"],
]

const UPPER_ROOMS: Array = [
	["Crawl space", "ell", 0.0, 0.0, 1.0, 11.0],
	["Crawl space end", "main", 0.0, 11.0, 1.0, 3.0],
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
	["Bedroom 2", "main", 11.6, 11.0, 8.4, 6.5],
	["Bedroom 3", "main", 11.6, 17.5, 8.4, 6.5],
	["Your closet", "main", 16.4, 15.5, 3.6, 2.0],
	["Child's closet", "main", 16.4, 17.5, 3.6, 2.0],
	["Wing hall", "wing", 20.0, 4.0, 1.6, 11.0],
	["Sealed room", "wing", 21.6, 4.0, 6.4, 11.0],
]

const UPPER_DOORS: Array = [
	[8.4, 3.0, "v", 0.9, "ell", 2.1, "door"],
	[6.0, 2.5, "v", 0.9, "ell", 2.1, "door"],
	[3.5, 5.0, "h", 0.9, "ell", 2.1, "door"],
	[6.0, 10.4, "v", 0.9, "ell", 2.1, "door"],
	[8.4, 10.4, "v", 1.0, "ell", 2.2, "open"],
	[6.55, 9.8, "h", 1.1, "ell", 2.4, "open"],
	[9.2, 11.0, "h", 1.6, "main", 2.4, "open"],
	[8.4, 12.5, "v", 0.9, "main", 2.2, "door"],
	[8.4, 20.5, "v", 1.0, "main", 2.2, "door"],
	[1.5, 17.5, "h", 0.9, "main", 2.2, "door"],
	[5.7, 17.5, "h", 0.8, "main", 2.2, "door"],
	[11.6, 12.5, "v", 1.0, "main", 2.2, "door"],
	[11.6, 23.0, "v", 1.0, "main", 2.2, "door"],
	[17.6, 15.5, "h", 0.8, "main", 2.1, "door"],
	[17.6, 19.5, "h", 0.7, "main", 1.2, "door"],
	[19.3, 17.5, "h", 0.6, "main", 0.5, "open"],
	[1.0, 2.5, "v", 0.6, "ell", 0.7, "hatch"],
	[1.0, 8.0, "v", 0.6, "ell", 0.7, "hatch"],
	[0.5, 14.0, "h", 0.6, "main", 0.7, "hatch"],
	[21.6, 9.5, "v", 0.9, "wing", 2.2, "owner"],
]

## Walls that are not room edges: [name, ax, ay, bx, by, bottom, top]
const GROUND_EXTRA_WALLS: Array = [
	["Wall_BackStair_BetweenFlights", 7.2, 7.64, 7.2, 9.8, 0.0, 4.3],
	["Wall_BackStair_UnderLanding", 7.2, 6.6, 7.2, 7.64, 0.0, 1.45],
	["Wall_UnderStairCupboard_Front", 6.0, 8.6, 7.2, 8.6, 0.0, 2.3],
	["Wall_UnderStairCupboard_Back", 6.0, 9.8, 7.2, 9.8, 0.0, 3.0],
]

## Slabs: [name, x, y, width, depth, top, thickness]
const CELLAR_SLABS: Array = [
	["Slab_CellarEll", 0.0, 0.0, 10.0, 11.0, -2.6, 0.3],
	["Slab_CellarMain", 0.0, 11.0, 20.0, 13.0, -2.6, 0.3],
	["Slab_CrawlSpace", 20.0, 4.0, 8.0, 11.0, -1.74, 0.3],
	["Slab_Tunnel", 28.0, 9.1, 12.0, 0.8, -1.74, 0.3],
	["Ceiling_Tunnel", 28.0, 9.1, 12.0, 0.8, -0.69, 0.15],
]
const GROUND_SLABS: Array = [
	["Slab_Ell", 0.0, 0.0, 10.0, 11.0, 0.0, 0.3],
	["Slab_Main", 0.0, 11.0, 20.0, 13.0, 0.0, 0.3],
	["Slab_Wing", 20.0, 4.0, 8.0, 11.0, -0.54, 0.3],
	["Slab_Porch", 5.0, 24.0, 10.0, 3.0, 0.0, 0.3],
	["Slab_BackStairHalfLanding", 6.0, 6.6, 2.4, 1.04, 1.65, 0.2],
]
const UPPER_SLABS: Array = [
	["Slab_Ell", 0.0, 0.0, 10.0, 11.0, 3.3, 0.3],
	["Slab_Main", 0.0, 11.0, 20.0, 13.0, 3.3, 0.3],
	["Slab_Wing", 20.0, 4.0, 8.0, 11.0, 2.76, 0.3],
	["Ceiling_Main", 0.0, 11.0, 20.0, 13.0, 6.25, 0.15],
	["Ceiling_Ell", 0.0, 0.0, 10.0, 11.0, 5.85, 0.15],
	["Ceiling_Wing", 20.0, 4.0, 8.0, 11.0, 5.71, 0.15],
	["Ceiling_CrawlSpace", 0.0, 0.0, 1.0, 14.0, 4.35, 0.15],
]

## Holes cut through slabs: [name, x, y, width, depth, bottom, top]
const GROUND_HOLES: Array = [
	["Hole_CellarStair", 6.0, 5.2, 1.2, 3.4, -0.5, 0.1],
]
const UPPER_HOLES: Array = [
	["Hole_MainStair", 10.4, 17.4, 1.2, 4.6, 2.9, 3.4],
	["Hole_BackStair", 6.0, 6.6, 2.4, 3.2, 2.9, 3.4],
]

## Stairs: [name, x0, x1, y0, y1, low, high, rises toward, steps, solid]
const CELLAR_STAIRS: Array = [
	["Stair_UpIntoCrawlSpace", 18.4, 20.0, 13.05, 13.95, -2.6, -1.74, "+x", 5, true],
]
const GROUND_STAIRS: Array = [
	["Stair_Main", 10.4, 11.6, 17.4, 22.0, 0.0, 3.3, "-z", 18, true],
	["Stair_BackLowerFlight", 7.3, 8.4, 7.64, 9.8, 0.0, 1.65, "-z", 9, true],
	["Stair_BackUpperFlight", 6.0, 7.1, 7.64, 9.8, 1.65, 3.3, "+z", 9, false],
	["Stair_Cellar", 6.0, 7.2, 5.2, 8.6, -2.6, 0.0, "-z", 14, true],
	["Stair_DownIntoWing", 20.0, 20.84, 13.05, 13.95, -0.54, 0.0, "-x", 3, true],
]

var _materials: Dictionary = {}
var _door_scene: PackedScene
var _stair_script: GDScript


func _initialize() -> void:
	var force: bool = OS.get_cmdline_user_args().has("--force")
	if FileAccess.file_exists(OUT_DIR + "house.tscn") and not force:
		push_error("house.tscn already exists. Edit the scenes in the editor, or pass -- --force to overwrite them.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MATERIAL_DIR))
	_make_materials()
	_door_scene = load(DOOR_SCENE)
	_stair_script = load(STAIR_SCRIPT)

	_save(_build_floor("Cellar", "cellar", CELLAR_ROOMS, CELLAR_DOORS, [], CELLAR_SLABS, [], CELLAR_STAIRS), "cellar.tscn")
	_save(_build_floor("GroundFloor", "ground", GROUND_ROOMS, GROUND_DOORS, GROUND_EXTRA_WALLS, GROUND_SLABS, GROUND_HOLES, GROUND_STAIRS), "ground_floor.tscn")
	_save(_build_floor("UpperFloor", "upper", UPPER_ROOMS, UPPER_DOORS, [], UPPER_SLABS, UPPER_HOLES, []), "upper_floor.tscn")
	_save(_build_house(), "house.tscn")
	print("House scenes written to ", OUT_DIR)
	quit()


func _make_materials() -> void:
	var colors: Dictionary = {
		"wall": Color(0.78, 0.76, 0.72),
		"floor": Color(0.45, 0.42, 0.38),
		"stair": Color(0.55, 0.48, 0.4),
		"ground": Color(0.22, 0.26, 0.18),
	}
	for key: String in colors:
		var path: String = MATERIAL_DIR + "graybox_%s.tres" % key
		if not FileAccess.file_exists(path):
			var material := StandardMaterial3D.new()
			material.albedo_color = colors[key]
			material.roughness = 0.9
			ResourceSaver.save(material, path)
		_materials[key] = load(path)


func _build_house() -> Node3D:
	var root := Node3D.new()
	root.name = "House"
	for file: String in ["cellar.tscn", "ground_floor.tscn", "upper_floor.tscn"]:
		var floor_scene: PackedScene = load(OUT_DIR + file)
		var instance: Node = floor_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		_add(root, instance, root)
	var ground := CSGBox3D.new()
	ground.name = "OutsideGround"
	ground.size = Vector3(160.0, 0.2, 160.0)
	ground.position = Vector3(14.0, -0.12, 12.0)
	ground.material = _materials["ground"]
	ground.use_collision = true
	_add(root, ground, root)
	return root


func _build_floor(root_name: String, floor_name: String, rooms: Array, doors: Array, extra_walls: Array, slabs: Array, holes: Array, stairs: Array) -> Node3D:
	var root := Node3D.new()
	root.name = root_name
	var levels: Dictionary = LEVELS[floor_name]

	var slab_combiner := CSGCombiner3D.new()
	slab_combiner.name = "Floors"
	slab_combiner.use_collision = true
	_add(root, slab_combiner, root)
	for slab: Array in slabs:
		var top: float = slab[5]
		var box := _box(slab[0], slab[1], slab[2], slab[3], slab[4], top - slab[6], top, "floor")
		_add(slab_combiner, box, root)
	for hole: Array in holes:
		var cut := _box(hole[0], hole[1], hole[2], hole[3], hole[4], hole[5], hole[6], "floor")
		cut.operation = CSGShape3D.OPERATION_SUBTRACTION
		_add(slab_combiner, cut, root)

	var walls := CSGCombiner3D.new()
	walls.name = "Walls"
	walls.use_collision = true
	_add(root, walls, root)
	var labels := Node3D.new()
	labels.name = "RoomLabels"
	_add(root, labels, root)
	var seen: Dictionary = {}
	for room: Array in rooms:
		var level: Array = levels[room[1]]
		var base: float = level[0]
		var height: float = level[1]
		var x: float = room[2]
		var y: float = room[3]
		var w: float = room[4]
		var d: float = room[5]
		var label: String = _node_name(room[0])
		_wall(walls, root, seen, "Wall_%s_Back" % label, Vector2(x, y), Vector2(x + w, y), base, height)
		_wall(walls, root, seen, "Wall_%s_Front" % label, Vector2(x, y + d), Vector2(x + w, y + d), base, height)
		_wall(walls, root, seen, "Wall_%s_Left" % label, Vector2(x, y), Vector2(x, y + d), base, height)
		_wall(walls, root, seen, "Wall_%s_Right" % label, Vector2(x + w, y), Vector2(x + w, y + d), base, height)
		var text := Label3D.new()
		text.name = "Label_" + label
		text.text = room[0]
		text.position = Vector3(x + w * 0.5, base + minf(1.9, height - 0.3), y + d * 0.5)
		text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		text.pixel_size = 0.003
		text.font_size = 48
		text.modulate = Color(1.0, 1.0, 1.0, 0.6)
		_add(labels, text, root)
	for extra: Array in extra_walls:
		var bottom: float = extra[5]
		var top: float = extra[6]
		_wall(walls, root, seen, extra[0], Vector2(extra[1], extra[2]), Vector2(extra[3], extra[4]), bottom, top - bottom)

	var door_parent := Node3D.new()
	door_parent.name = "Doors"
	_add(root, door_parent, root)
	var used_names: Dictionary = {}
	for door: Array in doors:
		var base: float = levels[door[4]][0]
		var link: String = _unique(used_names, _link_name(rooms, door))
		var width: float = door[3]
		var height: float = door[5]
		var cut := CSGBox3D.new()
		cut.name = "Opening_" + link
		cut.operation = CSGShape3D.OPERATION_SUBTRACTION
		if door[2] == "v":
			cut.size = Vector3(WALL_T * 3.0, height, width)
		else:
			cut.size = Vector3(width, height, WALL_T * 3.0)
		cut.position = Vector3(door[0], base + height * 0.5, door[1])
		_add(walls, cut, root)
		_place_door(door_parent, root, door, base, link)

	if not stairs.is_empty():
		var stair_parent := Node3D.new()
		stair_parent.name = "Stairs"
		_add(root, stair_parent, root)
		for stair: Array in stairs:
			_place_stair(stair_parent, root, stair)
	return root


func _wall(parent: Node, root: Node, seen: Dictionary, wall_name: String, a: Vector2, b: Vector2, base: float, height: float) -> void:
	var key: String = "%.2f,%.2f,%.2f,%.2f,%.2f,%.2f" % [a.x, a.y, b.x, b.y, base, height]
	if seen.has(key):
		return
	seen[key] = true
	var box := CSGBox3D.new()
	box.name = wall_name
	var length: float = a.distance_to(b)
	if is_equal_approx(a.x, b.x):
		box.size = Vector3(WALL_T, height, length + WALL_T)
	else:
		box.size = Vector3(length + WALL_T, height, WALL_T)
	box.position = Vector3((a.x + b.x) * 0.5, base + height * 0.5, (a.y + b.y) * 0.5)
	box.material = _materials["wall"]
	_add(parent, box, root)


func _box(box_name: String, x: float, y: float, w: float, d: float, bottom: float, top: float, material_key: String) -> CSGBox3D:
	var box := CSGBox3D.new()
	box.name = box_name
	box.size = Vector3(w, top - bottom, d)
	box.position = Vector3(x + w * 0.5, (bottom + top) * 0.5, y + d * 0.5)
	box.material = _materials[material_key]
	return box


func _place_door(parent: Node, root: Node, door: Array, base: float, link: String) -> void:
	var kind: String = door[6]
	if kind == "open":
		return
	var x: float = door[0]
	var y: float = door[1]
	var width: float = door[3]
	var height: float = door[5]
	var vertical: bool = door[2] == "v"
	# Hinge at the low end of the opening; the panel runs along +X, turned to +Z on "v" walls.
	var yaw: float = -90.0 if vertical else 0.0
	var start := Vector3(x, base, y - width * 0.5) if vertical else Vector3(x - width * 0.5, base, y)
	if kind == "double":
		var end := Vector3(x, base, y + width * 0.5) if vertical else Vector3(x + width * 0.5, base, y)
		_spawn_door(parent, root, "Door_%s_LeftLeaf" % link, start, yaw, width * 0.5, height, kind)
		_spawn_door(parent, root, "Door_%s_RightLeaf" % link, end, yaw + 180.0, width * 0.5, height, kind)
	else:
		_spawn_door(parent, root, "Door_" + link, start, yaw, width, height, kind)


func _spawn_door(parent: Node, root: Node, door_name: String, at: Vector3, yaw_degrees: float, width: float, height: float, kind: String) -> void:
	var door: Node3D = _door_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	door.name = door_name
	door.set("width", width)
	door.set("height", height)
	if kind == "hatch":
		door.set("thickness", 0.03)
		door.set("open_angle", 85.0)
	if LOCKED_MESSAGES.has(kind):
		# Stays unlocked while the gray-box is being explored; the message is ready for the story.
		door.set("locked_message", LOCKED_MESSAGES[kind])
	door.position = at
	door.rotation.y = deg_to_rad(yaw_degrees)
	_add(parent, door, root)


## Places a Stair node. Its foot is at the origin and it rises toward local -Z,
## so it is turned to face the direction it climbs.
func _place_stair(parent: Node, root: Node, stair: Array) -> void:
	var x0: float = stair[1]
	var x1: float = stair[2]
	var y0: float = stair[3]
	var y1: float = stair[4]
	var low: float = stair[5]
	var toward: String = stair[7]
	var node: Node3D = _stair_script.new()
	node.name = stair[0]
	var along_z: bool = toward.ends_with("z")
	node.set("width", (x1 - x0) if along_z else (y1 - y0))
	node.set("run_length", (y1 - y0) if along_z else (x1 - x0))
	node.set("rise", stair[6] - low)
	node.set("steps", stair[8])
	node.set("solid", stair[9])
	match toward:
		"-z":
			node.position = Vector3(x0, low, y1)
		"+z":
			node.position = Vector3(x1, low, y0)
			node.rotation.y = PI
		"-x":
			node.position = Vector3(x1, low, y1)
			node.rotation.y = PI * 0.5
		"+x":
			node.position = Vector3(x0, low, y0)
			node.rotation.y = -PI * 0.5
	_add(parent, node, root)
	node.call("rebuild", root)


## "Door_Kitchen_to_HalfBath": the rooms on either side of an opening.
func _link_name(rooms: Array, door: Array) -> String:
	var x: float = door[0]
	var y: float = door[1]
	var a: Vector2
	var b: Vector2
	if door[2] == "v":
		a = Vector2(x - 0.3, y)
		b = Vector2(x + 0.3, y)
	else:
		a = Vector2(x, y - 0.3)
		b = Vector2(x, y + 0.3)
	return "%s_to_%s" % [_room_at(rooms, a), _room_at(rooms, b)]


func _room_at(rooms: Array, point: Vector2) -> String:
	var best: String = "Outside"
	var best_area: float = INF
	for room: Array in rooms:
		var rect := Rect2(room[2], room[3], room[4], room[5])
		if rect.has_point(point) and rect.get_area() < best_area:
			best = _node_name(room[0])
			best_area = rect.get_area()
	return best


func _unique(used: Dictionary, base_name: String) -> String:
	var result: String = base_name
	var n: int = 2
	while used.has(result):
		result = "%s_%d" % [base_name, n]
		n += 1
	used[result] = true
	return result


## "Child's closet" -> "ChildsCloset"
func _node_name(text: String) -> String:
	var result: String = ""
	for word: String in text.replace("'", "").replace("-", " ").split(" ", false):
		var clean: String = ""
		for character: String in word:
			if character.is_valid_identifier() or character.is_valid_int():
				clean += character
		result += clean.capitalize().replace(" ", "")
	return result


func _add(parent: Node, child: Node, root: Node) -> void:
	parent.add_child(child)
	if child != root:
		child.owner = root


func _save(root: Node, file: String) -> void:
	var packed := PackedScene.new()
	var error: Error = packed.pack(root)
	if error == OK:
		error = ResourceSaver.save(packed, OUT_DIR + file)
	if error != OK:
		push_error("Could not save %s: %s" % [file, error_string(error)])
	root.free()
