extends SceneTree
## One-off tool: writes the farmhouse gray-box as normal, editable scenes from the
## floor plan in the build doc ("The big farmhouse").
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
## Plan coordinates, in metres: plan x -> Godot X (owner's wing at 0, kitchen
## side at 36), plan y -> Godot Z (0 = back of the kitchen ell, 30 = front
## wall, porch beyond), height -> Godot Y (0 = ground floor level).

const OUT_DIR: String = "res://scenes/levels/house/"
const MATERIAL_DIR: String = "res://resources/materials/"
const DOOR_SCENE: String = "res://scenes/props/door.tscn"
const STAIR_SCRIPT: String = "res://scripts/props/stair.gd"
const SPIRAL_SCRIPT: String = "res://scripts/props/spiral_stair.gd"

const WALL_T: float = 0.15

## Per floor and part of the house: [floor level, wall height].
## Ground floor: 3.8 m ceilings, 0.3 m floor, so the upper floor is at 4.1 m.
const LEVELS: Dictionary = {
	"cellar": {"main": [-2.7, 2.4], "ell": [-2.7, 2.4], "wing": [-1.74, 0.9], "tunnel": [-2.7, 1.0]},
	"ground": {"main": [0.0, 3.8], "ell": [0.0, 3.8], "wing": [-0.54, 3.8], "sun": [0.0, 3.4]},
	"upper": {"main": [4.1, 3.3], "ell": [4.1, 2.9], "wing": [3.56, 3.3]},
}

const LOCKED_MESSAGES: Dictionary = {
	"cellar": "Locked. The deadbolt needs the owner's key",
	"front": "It will not open",
	"owner": "Owner's wing: no guests",
}

## [name, part, x, y, width, depth]
const CELLAR_ROOMS: Array = [
	["Root cellar", "ell", 24.0, 0.0, 6.0, 12.0],
	["Coal bin", "ell", 30.0, 0.0, 3.0, 4.0],
	["Servant stair", "ell", 33.0, 0.0, 3.0, 4.0],
	["Boiler room", "ell", 30.0, 4.0, 6.0, 8.0],
	["Cellar stair", "ell", 24.0, 5.8, 1.2, 5.2],
	["Main cellar", "main", 10.0, 12.0, 26.0, 18.0],
	["Bricked-up room", "main", 30.0, 24.0, 6.0, 6.0],
	["Crawl space", "wing", 0.0, 12.0, 10.0, 8.0],
	["Tunnel to the garage", "tunnel", 36.0, 14.6, 12.0, 0.8],
]

## [x, y, axis, width, part, height, kind]. Axis "v": the wall runs along plan y;
## "h": along plan x. Kinds: door, double, hatch, open, or a LOCKED_MESSAGES key.
const CELLAR_DOORS: Array = [
	[24.6, 11.0, "h", 1.2, "ell", 2.4, "open"],    # foot of the cellar stair
	[30.0, 2.0, "v", 0.8, "ell", 2.0, "door"],     # root cellar - coal bin
	[34.5, 4.0, "h", 0.8, "ell", 2.0, "door"],     # servant stair - boiler room
	[30.0, 8.0, "v", 0.8, "ell", 2.0, "door"],     # root cellar - boiler room
	[27.0, 12.0, "h", 2.0, "main", 2.4, "open"],   # root cellar - main cellar
	[33.0, 12.0, "h", 1.0, "main", 2.0, "door"],   # boiler room - main cellar
	[10.0, 16.0, "v", 0.8, "wing", 0.9, "open"],   # main cellar - crawl space
	[36.0, 15.0, "v", 0.8, "tunnel", 1.0, "open"], # main cellar - tunnel
]

const GROUND_ROOMS: Array = [
	["Mudroom", "ell", 24.0, 0.0, 6.0, 4.0],
	["Laundry", "ell", 30.0, 0.0, 3.0, 4.0],
	["Servant stair", "ell", 33.0, 0.0, 3.0, 4.0],
	["Kitchen", "ell", 24.0, 4.0, 12.0, 8.0],
	["Cellar stair", "ell", 24.0, 5.0, 1.2, 6.0],
	["Library", "main", 10.0, 12.0, 9.0, 7.0],
	["Living room", "main", 10.0, 19.0, 9.0, 11.0],
	["Den", "main", 19.0, 12.0, 3.5, 8.0],
	["Rear hall", "main", 22.5, 12.0, 3.0, 8.0],
	["Coat closet", "main", 25.5, 12.0, 3.5, 4.0],
	["Powder room", "main", 25.5, 16.0, 3.5, 4.0],
	["Breakfast area", "main", 29.0, 12.0, 7.0, 8.0],
	["Entry hall", "main", 19.0, 20.0, 8.0, 10.0],
	["Dining room", "main", 27.0, 20.0, 9.0, 10.0],
	["Wing hall", "wing", 8.0, 12.0, 2.0, 8.0],
	["Owner's room", "wing", 0.0, 12.0, 8.0, 5.0],
	["Owner's storage", "wing", 0.0, 17.0, 8.0, 3.0],
	["Sunroom", "sun", 2.0, 21.0, 8.0, 8.0],
]

const GROUND_DOORS: Array = [
	[23.0, 30.0, "h", 1.6, "main", 2.6, "front"],   # front door
	[19.0, 28.2, "v", 2.4, "main", 2.8, "open"],    # entry hall - living room
	[27.0, 25.0, "v", 7.0, "main", 3.8, "open"],    # entry hall - dining room, open almost its whole depth
	[14.5, 19.0, "h", 2.0, "main", 2.6, "double"],  # living room - library
	[19.0, 15.5, "v", 1.0, "main", 2.4, "door"],    # library - den
	[22.5, 16.0, "v", 0.9, "main", 2.4, "door"],    # den - rear hall
	[24.0, 20.0, "h", 1.0, "main", 2.4, "door"],    # rear hall - entry hall, under the stair
	[25.0, 12.0, "h", 1.0, "main", 2.4, "open"],    # rear hall - kitchen
	[25.5, 18.0, "v", 0.8, "main", 2.2, "door"],    # rear hall - powder room
	[25.5, 14.0, "v", 0.8, "main", 2.2, "door"],    # rear hall - coat closet
	[32.5, 20.0, "h", 6.0, "main", 3.8, "open"],    # dining room - breakfast area, open plan
	[32.5, 12.0, "h", 6.6, "main", 3.8, "open"],    # breakfast area - kitchen, open plan
	[27.0, 4.0, "h", 1.0, "ell", 2.2, "door"],      # kitchen - mudroom
	[27.0, 0.0, "h", 1.0, "ell", 2.2, "door"],      # back door
	[31.5, 4.0, "h", 0.8, "ell", 2.2, "door"],      # kitchen - laundry
	[34.5, 4.0, "h", 0.8, "ell", 2.2, "door"],      # kitchen - servant stair
	[24.6, 5.0, "h", 0.8, "ell", 2.0, "cellar"],    # THE cellar door, in the kitchen
	[10.0, 16.0, "v", 0.9, "wing", 3.04, "owner"],  # library - wing hall, 3 steps down
	[8.0, 14.5, "v", 0.9, "wing", 2.2, "owner"],    # wing hall - owner's room
	[8.0, 18.5, "v", 0.9, "wing", 2.2, "owner"],    # wing hall - owner's storage
	[10.0, 25.0, "v", 1.6, "main", 2.6, "double"],  # living room - sunroom
]

const UPPER_ROOMS: Array = [
	["Crawl space", "ell", 24.0, 0.0, 1.0, 12.0],
	["Hired hand's room", "ell", 25.0, 0.0, 8.0, 4.0],
	["Servant stair", "ell", 33.0, 0.0, 3.0, 4.0],
	["Box room", "ell", 25.0, 4.0, 9.4, 8.0],
	["Long back hall", "ell", 34.4, 4.0, 1.6, 8.0],
	["Long back hall end", "main", 34.4, 12.0, 1.6, 8.0],
	["Storage", "main", 10.0, 12.0, 9.0, 3.0],
	["Master bath", "main", 10.0, 15.0, 5.0, 6.0],
	["Walk-in closet", "main", 15.0, 15.0, 4.0, 6.0],
	["Master bedroom", "main", 10.0, 21.0, 9.0, 9.0],
	["Hall bath", "main", 19.0, 12.0, 3.5, 8.0],
	["Upper hall", "main", 22.5, 12.0, 3.0, 8.0],
	["Sewing room", "main", 25.5, 12.0, 8.9, 8.0],
	["Gallery", "main", 19.0, 20.0, 8.0, 10.0],
	["Side hall", "main", 27.0, 20.0, 9.0, 1.5],
	["Bedroom 2", "main", 27.0, 21.5, 4.5, 8.5],
	["Bedroom 3", "main", 31.5, 21.5, 4.5, 8.5],
	["Your closet", "main", 29.5, 21.5, 2.0, 2.5],
	["Child's closet", "main", 31.5, 21.5, 2.0, 2.5],
	["Sealed room", "wing", 0.0, 12.0, 10.0, 8.0],
]

const UPPER_DOORS: Array = [
	[29.0, 4.0, "h", 0.9, "ell", 2.1, "door"],      # hired hand's room - box room
	[35.2, 4.0, "h", 0.8, "ell", 2.1, "door"],      # servant stair - long back hall
	[34.4, 8.0, "v", 0.9, "ell", 2.1, "door"],      # long back hall - box room
	[35.2, 12.0, "h", 1.6, "main", 2.4, "open"],    # long back hall continues
	[35.2, 20.0, "h", 1.6, "main", 2.4, "open"],    # long back hall - side hall
	[34.4, 16.0, "v", 0.9, "main", 2.1, "door"],    # long back hall - sewing room
	[19.0, 29.3, "v", 1.0, "main", 2.4, "door"],    # gallery - master bedroom
	[12.5, 21.0, "h", 0.8, "main", 2.2, "door"],    # master bedroom - master bath
	[17.0, 21.0, "h", 0.9, "main", 2.2, "door"],    # master bedroom - walk-in closet
	[17.0, 15.0, "h", 0.8, "main", 2.1, "door"],    # walk-in closet - storage
	[25.0, 20.0, "h", 1.0, "main", 2.4, "door"],    # gallery - upper hall
	[22.5, 16.0, "v", 0.9, "main", 2.2, "door"],    # upper hall - hall bath
	[25.5, 16.0, "v", 0.9, "main", 2.2, "door"],    # upper hall - sewing room
	[27.0, 20.75, "v", 1.2, "main", 2.4, "open"],   # gallery - side hall
	[28.2, 21.5, "h", 0.9, "main", 2.2, "door"],    # side hall - bedroom 2
	[34.5, 21.5, "h", 0.9, "main", 2.2, "door"],    # side hall - bedroom 3
	[30.5, 24.0, "h", 0.8, "main", 2.1, "door"],    # bedroom 2 - your closet
	[32.5, 24.0, "h", 0.7, "main", 1.2, "door"],    # bedroom 3 - child's closet, child height
	[31.5, 22.75, "v", 0.6, "main", 0.5, "open"],   # the hole smashed between the closets
	[25.0, 2.0, "v", 0.6, "ell", 0.7, "hatch"],     # hatch: hired hand's room - crawl space
	[25.0, 8.0, "v", 0.6, "ell", 0.7, "hatch"],     # hatch: box room - crawl space
	[24.5, 12.0, "h", 0.6, "main", 0.7, "hatch"],   # hatch: crawl space - upper hall
	# No opening between the master bath and the sealed room: that door is bricked up.
]

## Walls that are not room edges: [name, ax, ay, bx, by, bottom, top]
const UPPER_EXTRA_WALLS: Array = [
	["Railing_Gallery_Right", 25.6, 21.4, 25.6, 28.6, 4.1, 5.1],
	["Railing_Gallery_Front", 19.0, 28.6, 25.6, 28.6, 4.1, 5.1],
	["Railing_Gallery_TopLanding", 24.3, 21.4, 25.6, 21.4, 4.1, 5.1],
]

## Slabs: [name, x, y, width, depth, top, thickness]
const CELLAR_SLABS: Array = [
	["Slab_CellarEll", 24.0, 0.0, 12.0, 12.0, -2.7, 0.3],
	["Slab_CellarMain", 10.0, 12.0, 26.0, 18.0, -2.7, 0.3],
	["Slab_CrawlSpace", 0.0, 12.0, 10.0, 8.0, -1.74, 0.3],
	["Slab_Tunnel", 36.0, 14.6, 12.0, 0.8, -2.7, 0.3],
	["Ceiling_Tunnel", 36.0, 14.6, 12.0, 0.8, -1.55, 0.15],
]
const GROUND_SLABS: Array = [
	["Slab_Ell", 24.0, 0.0, 12.0, 12.0, 0.0, 0.3],
	["Slab_Main", 10.0, 12.0, 26.0, 18.0, 0.0, 0.3],
	["Slab_Wing", 0.0, 12.0, 10.0, 8.0, -0.54, 0.3],
	["Slab_Sunroom", 2.0, 21.0, 8.0, 8.0, 0.0, 0.3],
	["Slab_Porch", 17.0, 30.0, 12.0, 3.0, 0.0, 0.3],
	["Slab_EntryStairLanding", 19.0, 20.0, 2.4, 3.4, 2.05, 0.2],
	["Ceiling_Sunroom", 2.0, 21.0, 8.0, 8.0, 3.55, 0.15],
]
const UPPER_SLABS: Array = [
	["Slab_Ell", 24.0, 0.0, 12.0, 12.0, 4.1, 0.3],
	["Slab_Main", 10.0, 12.0, 26.0, 18.0, 4.1, 0.3],
	["Slab_Wing", 0.0, 12.0, 10.0, 8.0, 3.56, 0.3],
	["Ceiling_Main", 10.0, 12.0, 26.0, 18.0, 7.55, 0.15],
	["Ceiling_Ell", 24.0, 0.0, 12.0, 12.0, 7.15, 0.15],
	["Ceiling_Wing", 0.0, 12.0, 10.0, 8.0, 7.01, 0.15],
	["Ceiling_CrawlSpace", 24.0, 0.0, 1.0, 12.0, 5.15, 0.15],
]

## Holes cut through slabs: [name, x, y, width, depth, bottom, top]
const GROUND_HOLES: Array = [
	["Hole_CellarStair", 24.0, 5.8, 1.2, 5.2, -0.5, 0.1],
	["Hole_ServantStair", 33.1, 0.6, 2.8, 2.8, -0.5, 0.1],
]
const UPPER_HOLES: Array = [
	["Hole_EntryHall_Back", 19.0, 20.0, 5.3, 1.4, 3.7, 4.2],
	["Hole_EntryHall", 19.0, 21.4, 6.6, 7.2, 3.7, 4.2],
	["Hole_ServantStair", 33.1, 0.6, 2.8, 2.8, 3.7, 4.2],
]

## Straight stairs: [name, x0, x1, y0, y1, low, high, rises toward, steps, solid]
const CELLAR_STAIRS: Array = [
	["Stair_UpIntoCrawlSpace", 10.0, 11.6, 15.55, 16.45, -2.7, -1.74, "-x", 5, true],
]
const GROUND_STAIRS: Array = [
	["Stair_EntryFirstFlight", 19.0, 20.4, 23.4, 26.3, 0.0, 2.05, "-z", 12, true],
	["Stair_EntrySecondFlight", 21.4, 24.3, 20.0, 21.4, 2.05, 4.1, "+x", 12, false],
	["Stair_Cellar", 24.0, 25.2, 5.8, 11.0, -2.7, 0.0, "-z", 15, true],
	["Stair_DownIntoWing", 9.16, 10.0, 15.55, 16.45, -0.54, 0.0, "+x", 3, true],
]

## The house's footprint, cut out of the outside ground: [name, x, y, width, depth]
const FOOTPRINT: Array = [
	["Cut_KitchenEll", 24.0, 0.0, 12.0, 12.0],
	["Cut_MainBlock", 10.0, 12.0, 26.0, 18.0],
	["Cut_OwnersWing", 0.0, 12.0, 10.0, 8.0],
	["Cut_Sunroom", 2.0, 21.0, 8.0, 8.0],
	["Cut_Porch", 17.0, 30.0, 12.0, 3.0],
]

## Spiral stairs: [name, centre x, centre y, base, rise, turns, steps, start angle]
const CELLAR_SPIRALS: Array = [
	["SpiralStair_CellarToGround", 34.5, 2.0, -2.7, 2.7, 1.0, 20, 90.0],
]
const GROUND_SPIRALS: Array = [
	["SpiralStair_GroundToUpper", 34.5, 2.0, 0.0, 4.1, 1.0, 24, 90.0],
]

var _materials: Dictionary = {}
var _door_scene: PackedScene
var _stair_script: GDScript
var _spiral_script: GDScript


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
	_spiral_script = load(SPIRAL_SCRIPT)

	# The plan's numbers are scaled on the way in: rooms 1.5x, halls 2x (see _mx/_my).
	_save(_build_floor("Cellar", "cellar", _map_rooms(CELLAR_ROOMS), _map_doors(CELLAR_DOORS), [], _map_rects(CELLAR_SLABS), [], _map_stairs(CELLAR_STAIRS), _map_spirals(CELLAR_SPIRALS)), "cellar.tscn")
	_save(_build_floor("GroundFloor", "ground", _map_rooms(GROUND_ROOMS), _map_doors(GROUND_DOORS), [], _map_rects(GROUND_SLABS), _map_rects(GROUND_HOLES), _map_stairs(GROUND_STAIRS), _map_spirals(GROUND_SPIRALS)), "ground_floor.tscn")
	_save(_build_floor("UpperFloor", "upper", _map_rooms(UPPER_ROOMS), _map_doors(UPPER_DOORS), _map_walls(UPPER_EXTRA_WALLS), _map_rects(UPPER_SLABS), _map_rects(UPPER_HOLES), [], []), "upper_floor.tscn")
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
	# The yard around the house, with the house's footprint cut out so nothing
	# outside reaches into the cellar or the stairwells.
	var ground := CSGCombiner3D.new()
	ground.name = "OutsideGround"
	ground.use_collision = true
	_add(root, ground, root)
	var yard := CSGBox3D.new()
	yard.name = "Yard"
	yard.size = Vector3(160.0, 0.2, 160.0)
	yard.position = Vector3(18.0, -0.12, 15.0)
	yard.material = _materials["ground"]
	_add(ground, yard, root)
	for cut: Array in _map_rects(FOOTPRINT):
		var box := _box(cut[0], cut[1], cut[2], cut[3], cut[4], -0.5, 0.2, "ground")
		box.operation = CSGShape3D.OPERATION_SUBTRACTION
		_add(ground, box, root)
	return root


func _build_floor(root_name: String, floor_name: String, rooms: Array, doors: Array, extra_walls: Array, slabs: Array, holes: Array, stairs: Array, spirals: Array) -> Node3D:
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
		var wall_height: float = levels[door[4]][1]
		# Never taller than the wall it is in (cellar doors, low upstairs rooms).
		if door[6] == "open":
			door[5] = minf(door[5], wall_height)
		else:
			door[5] = minf(door[5], wall_height - 0.1)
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
		_place_door(door_parent, root, rooms, door, base, link)

	if not stairs.is_empty() or not spirals.is_empty():
		var stair_parent := Node3D.new()
		stair_parent.name = "Stairs"
		_add(root, stair_parent, root)
		for stair: Array in stairs:
			_place_stair(stair_parent, root, stair)
		for spiral: Array in spirals:
			var node: Node3D = _spiral_script.new()
			node.name = spiral[0]
			node.position = Vector3(spiral[1], spiral[3], spiral[2])
			node.set("rise", spiral[4])
			node.set("turns", spiral[5])
			node.set("steps", spiral[6])
			node.set("start_angle", spiral[7])
			node.set("outer_radius", 2.0)
			_add(stair_parent, node, root)
			node.call("rebuild", root)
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


func _place_door(parent: Node, root: Node, rooms: Array, door: Array, base: float, link: String) -> void:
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
	# Doors open into the bigger of the two spaces (a room, not the hall). On "h"
	# walls a positive swing goes toward smaller y; on "v" walls toward bigger x.
	var low_side: Vector2 = Vector2(x - 0.3, y) if vertical else Vector2(x, y - 0.3)
	var high_side: Vector2 = Vector2(x + 0.3, y) if vertical else Vector2(x, y + 0.3)
	var into_high: bool = _area_at(rooms, high_side) >= _area_at(rooms, low_side)
	var swing: int
	if vertical:
		swing = 1 if into_high else -1
	else:
		swing = -1 if into_high else 1
	if kind == "double":
		var end := Vector3(x, base, y + width * 0.5) if vertical else Vector3(x + width * 0.5, base, y)
		_spawn_door(parent, root, "Door_%s_LeftLeaf" % link, start, yaw, width * 0.5, height, kind, swing)
		_spawn_door(parent, root, "Door_%s_RightLeaf" % link, end, yaw + 180.0, width * 0.5, height, kind, -swing)
	else:
		_spawn_door(parent, root, "Door_" + link, start, yaw, width, height, kind, swing)


## Floor area of the room at a point; outside counts as 0, so outside doors open inward.
func _area_at(rooms: Array, point: Vector2) -> float:
	var best: float = 0.0
	var best_found: bool = false
	for room: Array in rooms:
		var rect := Rect2(room[2], room[3], room[4], room[5])
		if rect.has_point(point) and (not best_found or rect.get_area() < best):
			best = rect.get_area()
			best_found = true
	return best


func _spawn_door(parent: Node, root: Node, door_name: String, at: Vector3, yaw_degrees: float, width: float, height: float, kind: String, swing: int) -> void:
	var door: Node3D = _door_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	door.name = door_name
	door.set("width", width)
	door.set("height", height)
	door.set("swing_direction", swing)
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


# --- Scaling the plan -------------------------------------------------------
# The plan in the build doc is drawn compact. Built, every room is 1.5x bigger
# and every hall (and the open stair and gallery) twice as wide. Plan x and y
# are mapped piece by piece: spans inside a hall band grow 2x, all others 1.5x,
# so rooms and halls stay joined exactly where the plan joins them.

const ROOM_SCALE: float = 1.5
const HALL_SCALE: float = 2.0
## Plan x bands that are halls: wing hall, open stair, rear/upper hall, gallery, long back hall.
const X_HALLS: Array = [[8.0, 10.0], [19.0, 20.4], [22.5, 25.5], [25.6, 27.0], [34.4, 36.0]]
## Plan y bands that are halls: side hall and second flight, front gallery.
const Y_HALLS: Array = [[20.0, 21.5], [28.6, 30.0]]
## Doors grow too: a 0.9 m plan door is built about 1.2 m wide and 2.5 m tall.
const DOOR_WIDTH_SCALE: float = 1.35
const DOOR_HEIGHT: float = 2.5
const OPENING_HEIGHT: float = 3.2


func _map(value: float, halls: Array) -> float:
	var result: float = 0.0
	var previous: float = 0.0
	for band: Array in halls:
		var start: float = band[0]
		var end: float = band[1]
		if value <= start:
			return result + (value - previous) * ROOM_SCALE
		result += (start - previous) * ROOM_SCALE
		if value <= end:
			return result + (value - start) * HALL_SCALE
		result += (end - start) * HALL_SCALE
		previous = end
	return result + (value - previous) * ROOM_SCALE


func _mx(x: float) -> float:
	return _map(x, X_HALLS)


func _my(y: float) -> float:
	return _map(y, Y_HALLS)


## [name, part, x, y, width, depth]
func _map_rooms(rooms: Array) -> Array:
	var out: Array = []
	for r: Array in rooms:
		var x: float = _mx(r[2])
		var y: float = _my(r[3])
		out.append([r[0], r[1], x, y, _mx(r[2] + r[4]) - x, _my(r[3] + r[5]) - y])
	return out


## [name, x, y, width, depth, ...] for slabs, holes and the footprint.
func _map_rects(rects: Array) -> Array:
	var out: Array = []
	for r: Array in rects:
		var x: float = _mx(r[1])
		var y: float = _my(r[2])
		var mapped: Array = [r[0], x, y, _mx(r[1] + r[3]) - x, _my(r[2] + r[4]) - y]
		mapped.append_array(r.slice(5))
		out.append(mapped)
	return out


## [name, ax, ay, bx, by, bottom, top]
func _map_walls(walls: Array) -> Array:
	var out: Array = []
	for w: Array in walls:
		out.append([w[0], _mx(w[1]), _my(w[2]), _mx(w[3]), _my(w[4]), w[5], w[6]])
	return out


## [x, y, axis, width, part, height, kind]. Wide openings scale with the walls;
## doors get wider and taller; hatches and the closet hole keep their size.
func _map_doors(doors: Array) -> Array:
	var out: Array = []
	for d: Array in doors:
		var x: float = d[0]
		var y: float = d[1]
		var vertical: bool = d[2] == "v"
		var width: float = d[3]
		var height: float = d[5]
		var kind: String = d[6]
		if kind == "hatch" or height <= 0.7:
			pass
		elif kind == "open" and width >= 2.0:
			if vertical:
				width = _my(y + width * 0.5) - _my(y - width * 0.5)
			else:
				width = _mx(x + width * 0.5) - _mx(x - width * 0.5)
			height = maxf(height, OPENING_HEIGHT)
		elif height < 2.9:
			width *= DOOR_WIDTH_SCALE
			height = DOOR_HEIGHT if height >= 2.0 else height * 1.1
		out.append([_mx(x), _my(y), d[2], width, d[4], height, kind])
	return out


## [name, x0, x1, y0, y1, low, high, toward, steps, solid]
func _map_stairs(stairs: Array) -> Array:
	var out: Array = []
	for s: Array in stairs:
		out.append([s[0], _mx(s[1]), _mx(s[2]), _my(s[3]), _my(s[4]), s[5], s[6], s[7], s[8], s[9]])
	return out


## [name, centre x, centre y, base, rise, turns, steps, start angle]
func _map_spirals(spirals: Array) -> Array:
	var out: Array = []
	for s: Array in spirals:
		out.append([s[0], _mx(s[1]), _my(s[2]), s[3], s[4], s[5], s[6], s[7]])
	return out
