extends SceneTree
## One-off tool: writes the farmhouse gray-box as normal, editable scenes from the
## floor plan in the build doc ("The farmhouse, from the concept board").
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
## The plan is written in FEET, like the concept board, and built at game scale:
## every foot becomes FOOT metres (0.3048 x 1.5, so rooms feel 1.5x real size).
## Plan x -> Godot X (great room side at 0, service side at 78), plan y -> Godot Z
## (0 = back of the house, 44 = front wall, porch beyond), height -> Godot Y in
## metres (0 = ground floor level). Door widths are in feet except hatches and the
## closet hole, which are given in metres.

const OUT_DIR: String = "res://scenes/levels/house/"
const MATERIAL_DIR: String = "res://resources/materials/"
const DOOR_SCENE: String = "res://scenes/props/door.tscn"
const STAIR_SCRIPT: String = "res://scripts/props/stair.gd"
const SPIRAL_SCRIPT: String = "res://scripts/props/spiral_stair.gd"
const WINDOW_SCENE: String = "res://scenes/props/window.tscn"

## Metres per plan foot: real feet scaled 1.5x for first-person.
const FOOT: float = 0.3048 * 1.5
const WALL_T: float = 0.15

## Per floor and part of the house: [floor level, wall height], in metres.
## Ground floor: 4.5 m ceilings, 0.3 m floor, so the upper floor is at 4.8 m.
const LEVELS: Dictionary = {
	"cellar": {"main": [-2.7, 2.4], "tunnel": [-2.7, 1.0]},
	"ground": {"main": [0.0, 4.5]},
	"upper": {"main": [4.8, 3.6]},
}

const LOCKED_MESSAGES: Dictionary = {
	"cellar": "Locked. The deadbolt needs the owner's key",
	"front": "It will not open",
	"owner": "The owner's study: private",
}

## Rooms: [name, part, x, y, width, depth] in feet.
const CELLAR_ROOMS: Array = [
	["Cellar", "main", 0.0, 0.0, 78.0, 44.0],
	["Storage", "main", 0.0, 0.0, 17.0, 14.0],
	["Workshop", "main", 0.0, 28.0, 18.0, 16.0],
	["Root cellar", "main", 18.0, 10.0, 32.0, 24.0],
	["Mechanical room", "main", 58.0, 0.0, 14.0, 12.0],
	["Bricked-up room", "main", 66.0, 16.0, 12.0, 12.0],
	["Cellar stair", "main", 59.0, 21.0, 3.0, 15.0],
	["Hidden passage", "tunnel", 78.0, 29.0, 32.0, 3.0],
]

## Doors: [x, y, axis, width, part, height (m), kind]. Axis "v": the wall runs along
## plan y; "h": along plan x. Kinds: door, double, hatch, open, or a LOCKED_MESSAGES key.
const CELLAR_DOORS: Array = [
	[17.0, 7.0, "v", 3.0, "main", 2.3, "door"],       # cellar - storage
	[18.0, 36.0, "v", 3.0, "main", 2.3, "door"],      # cellar - workshop
	[34.0, 10.0, "h", 8.0, "main", 2.4, "open"],      # root cellar, back
	[34.0, 34.0, "h", 8.0, "main", 2.4, "open"],      # root cellar, front
	[18.0, 20.0, "v", 6.0, "main", 2.4, "open"],      # root cellar, left
	[65.0, 12.0, "h", 3.0, "main", 2.3, "door"],      # cellar - mechanical room
	[60.5, 36.0, "h", 3.0, "main", 2.4, "open"],      # foot of the cellar stair
	[78.0, 30.5, "v", 3.0, "tunnel", 1.0, "open"],    # the hidden passage
	# The root cellar is closed on its east side.
	# Between the storage room and the root cellar a squeeze space 0.58 m wide between the walls
	# is left on purpose: storage x 0-17 ft (grown 1.6x), root cellar from x 18 ft.
	# The bricked-up room has no way in yet.
]

const GROUND_ROOMS: Array = [
	["Study", "main", 0.0, 0.0, 14.0, 16.0],
	["Powder room", "main", 14.0, 0.0, 8.0, 8.0],
	["Coat closet", "main", 14.0, 8.0, 8.0, 8.0],
	["Back hall", "main", 22.0, 0.0, 10.0, 16.0],
	["Dining room", "main", 32.0, 0.0, 20.0, 16.0],
	["Kitchen", "main", 52.0, 0.0, 26.0, 16.0],
	["Great room", "main", 0.0, 16.0, 30.0, 28.0],
	["Entrance hall", "main", 30.0, 16.0, 24.0, 28.0],
	["Rear hall", "main", 54.0, 16.0, 8.0, 28.0],
	["Cellar stair", "main", 59.0, 20.0, 3.0, 16.0],
	["Pantry", "main", 62.0, 16.0, 10.0, 8.0],
	["Broom closet", "main", 72.0, 16.0, 6.0, 8.0],
	["Laundry", "main", 62.0, 24.0, 16.0, 8.0],
	["Mudroom", "main", 62.0, 32.0, 16.0, 12.0],
]

const GROUND_DOORS: Array = [
	[42.0, 44.0, "h", 6.0, "main", 3.0, "front"],     # front door, onto the porch (never opens)
	[30.0, 37.0, "v", 13.0, "main", 4.2, "open"],     # entrance hall - great room, open almost the whole wall
	[42.0, 16.0, "h", 15.0, "main", 4.2, "open"],     # entrance hall - dining room, the whole width between the stairs
	[52.0, 8.0, "v", 14.0, "main", 4.2, "open"],      # dining room - kitchen, open plan
	[32.0, 8.0, "v", 14.0, "main", 4.2, "open"],      # back hall - dining room, open
	[27.0, 0.0, "h", 3.0, "main", 2.5, "door"],       # back door
	[27.0, 16.0, "h", 8.0, "main", 3.2, "open"],      # back hall - great room, open
	[22.0, 4.0, "v", 3.0, "main", 2.5, "door"],       # back hall - powder room
	[22.0, 12.0, "v", 3.0, "main", 2.5, "door"],      # back hall - coat closet
	[7.0, 16.0, "h", 3.0, "main", 2.5, "owner"],      # great room - study
	[56.75, 16.0, "h", 4.5, "main", 3.2, "open"],     # kitchen - rear hall
	[67.0, 16.0, "h", 3.0, "main", 2.5, "door"],      # kitchen - pantry
	[75.0, 16.0, "h", 2.5, "main", 2.5, "door"],      # kitchen - broom closet
	[54.0, 37.0, "v", 12.0, "main", 4.2, "open"],     # rear hall - entrance hall, open
	[60.5, 20.0, "h", 3.0, "main", 2.3, "cellar"],    # THE cellar door, in the rear hall
	[62.0, 40.0, "v", 3.0, "main", 2.5, "door"],      # rear hall - mudroom
	[70.0, 32.0, "h", 3.0, "main", 2.5, "door"],      # mudroom - laundry
	[78.0, 38.0, "v", 3.0, "main", 2.5, "door"],      # mudroom - side porch
]

## Windows: [x, y, axis, width (feet), sill (m), height (m)] on outside walls.
const GROUND_WINDOWS: Array = [
	[7.0, 0.0, "h", 3.5, 0.9, 2.6],    # study
	[0.0, 8.0, "v", 3.5, 0.9, 2.6],    # study
	[38.0, 0.0, "h", 3.5, 0.9, 2.6],   # dining room
	[46.0, 0.0, "h", 3.5, 0.9, 2.6],   # dining room
	[58.0, 0.0, "h", 3.5, 0.9, 2.6],   # kitchen
	[70.0, 0.0, "h", 3.5, 0.9, 2.6],   # kitchen
	[78.0, 8.0, "v", 3.5, 0.9, 2.6],   # kitchen
	[0.0, 24.0, "v", 3.5, 0.9, 2.6],   # great room
	[0.0, 36.0, "v", 3.5, 0.9, 2.6],   # great room
	[8.0, 44.0, "h", 3.5, 0.9, 2.6],   # great room
	[22.0, 44.0, "h", 3.5, 0.9, 2.6],  # great room
	[35.5, 44.0, "h", 3.0, 0.9, 2.6],  # entrance hall, beside the front door
	[48.5, 44.0, "h", 3.0, 0.9, 2.6],  # entrance hall, beside the front door
	[78.0, 28.0, "v", 3.0, 0.9, 2.6],  # laundry
	[70.0, 44.0, "h", 3.5, 0.9, 2.6],  # mudroom
]

const UPPER_ROOMS: Array = [
	["Child's room", "main", 0.0, 0.0, 10.0, 14.0],
	["Bedroom 2", "main", 10.0, 0.0, 14.0, 14.0],
	["Child's closet", "main", 6.0, 0.0, 4.0, 5.0],
	["Your closet", "main", 10.0, 0.0, 4.0, 5.0],
	["Hall bath", "main", 24.0, 0.0, 8.0, 8.0],
	["Linen closet", "main", 52.0, 0.0, 8.0, 6.0],
	["Left hall", "main", 0.0, 14.0, 24.0, 8.0],
	["Bedroom 1", "main", 0.0, 22.0, 24.0, 22.0],
	["Bedroom 1 closet", "main", 0.0, 22.0, 8.0, 5.0],
	["Bath 1", "main", 16.0, 22.0, 8.0, 10.0],
	["Bedroom 3", "main", 60.0, 0.0, 18.0, 14.0],
	["Bedroom 3 closet", "main", 70.0, 0.0, 8.0, 5.0],
	["Right hall", "main", 60.0, 14.0, 18.0, 8.0],
	["Bedroom 4", "main", 60.0, 22.0, 18.0, 22.0],
	["Bedroom 4 closet", "main", 70.0, 22.0, 8.0, 5.0],
	["Bath 4", "main", 60.0, 22.0, 8.0, 10.0],
]

const UPPER_DOORS: Array = [
	[24.0, 11.5, "v", 3.0, "main", 2.5, "door"],      # landing - bedroom 2 (your room)
	[28.0, 8.0, "h", 3.0, "main", 2.5, "door"],       # landing - hall bath
	[56.0, 6.0, "h", 3.0, "main", 2.5, "door"],       # landing - linen closet
	[5.0, 14.0, "h", 3.0, "main", 2.5, "door"],       # left hall - child's room
	[24.0, 18.0, "v", 6.0, "main", 3.0, "open"],      # left gallery - left hall
	[12.0, 22.0, "h", 3.0, "main", 2.5, "door"],      # left hall - bedroom 1
	[16.0, 27.0, "v", 3.0, "main", 2.5, "door"],      # bedroom 1 - bath 1
	[4.0, 27.0, "h", 3.0, "main", 2.5, "door"],       # bedroom 1 - closet
	[60.0, 10.0, "v", 3.0, "main", 2.5, "door"],      # landing - bedroom 3
	[74.0, 5.0, "h", 3.0, "main", 2.5, "door"],       # bedroom 3 - closet
	[60.0, 18.0, "v", 6.0, "main", 3.0, "open"],      # right gallery - right hall
	[69.0, 22.0, "h", 3.0, "main", 2.5, "door"],      # right hall - bedroom 4
	[68.0, 27.0, "v", 3.0, "main", 2.5, "door"],      # bedroom 4 - bath 4
	[74.0, 27.0, "h", 3.0, "main", 2.5, "door"],      # bedroom 4 - closet
	[12.0, 5.0, "h", 2.5, "main", 2.3, "door"],       # your room - your closet
	[8.0, 5.0, "h", 2.5, "main", 1.3, "door"],        # child's room - child's closet, child height
	[10.0, 2.5, "v", 0.6, "main", 0.5, "open"],       # the hole smashed between the closets (metres)
]

const UPPER_WINDOWS: Array = [
	[3.0, 0.0, "h", 3.0, 0.9, 2.0],    # child's room
	[0.0, 9.0, "v", 3.0, 0.9, 2.0],    # child's room
	[19.0, 0.0, "h", 3.5, 0.9, 2.0],   # your room
	[28.0, 0.0, "h", 2.5, 1.2, 1.4],   # hall bath
	[38.0, 0.0, "h", 3.5, 0.9, 2.0],   # landing
	[46.0, 0.0, "h", 3.5, 0.9, 2.0],   # landing
	[65.0, 0.0, "h", 3.5, 0.9, 2.0],   # bedroom 3
	[78.0, 9.0, "v", 3.5, 0.9, 2.0],   # bedroom 3
	[0.0, 34.0, "v", 3.5, 0.9, 2.0],   # bedroom 1
	[0.0, 40.0, "v", 3.5, 0.9, 2.0],   # bedroom 1
	[6.0, 44.0, "h", 3.5, 0.9, 2.0],   # bedroom 1
	[18.0, 44.0, "h", 3.5, 0.9, 2.0],  # bedroom 1
	[36.0, 44.0, "h", 3.5, 0.9, 2.0],  # over the front door
	[48.0, 44.0, "h", 3.5, 0.9, 2.0],  # over the front door
	[66.0, 44.0, "h", 3.5, 0.9, 2.0],  # bedroom 4
	[74.0, 44.0, "h", 3.5, 0.9, 2.0],  # bedroom 4
	[78.0, 36.0, "v", 3.5, 0.9, 2.0],  # bedroom 4
]

## Walls that are not room edges: [name, ax, ay, bx, by, bottom, top] (feet, metres).
const UPPER_EXTRA_WALLS: Array = [
	["Wall_Landing_Back", 24.0, 0.0, 60.0, 0.0, 4.8, 8.4],
	["Wall_OverFrontDoor", 24.0, 44.0, 60.0, 44.0, 4.8, 8.4],
	["Railing_Landing", 34.0, 16.0, 50.0, 16.0, 4.8, 5.8],
	["Railing_LeftGallery", 30.0, 16.0, 30.0, 44.0, 4.8, 5.8],
	["Railing_RightGallery", 54.0, 16.0, 54.0, 44.0, 4.8, 5.8],
]

## Slabs: [name, x, y, width, depth, top (m), thickness (m)]
const CELLAR_SLABS: Array = [
	["Slab_Cellar", 0.0, 0.0, 78.0, 44.0, -2.7, 0.3],
	["Slab_HiddenPassage", 78.0, 29.0, 32.0, 3.0, -2.7, 0.3],
	["Ceiling_HiddenPassage", 78.0, 29.0, 32.0, 3.0, -1.55, 0.15],
]
const GROUND_SLABS: Array = [
	["Slab_House", 0.0, 0.0, 78.0, 44.0, 0.0, 0.3],
	["Slab_FrontPorch", -10.0, 44.0, 98.0, 10.0, 0.0, 0.3],
	["Slab_LeftPorch", -10.0, 10.0, 10.0, 34.0, 0.0, 0.3],
	["Slab_RightPorch", 78.0, 10.0, 10.0, 34.0, 0.0, 0.3],
]
const UPPER_SLABS: Array = [
	["Slab_Upper", 0.0, 0.0, 78.0, 44.0, 4.8, 0.3],
	["Ceiling_Upper", 0.0, 0.0, 78.0, 44.0, 8.55, 0.15],
]

## Holes cut through slabs: [name, x, y, width, depth, bottom (m), top (m)]
const GROUND_HOLES: Array = [
	["Hole_CellarStair", 59.0, 21.0, 3.0, 15.0, -0.5, 0.1],
]
const UPPER_HOLES: Array = [
	["Hole_OpenToEntranceHall", 30.0, 16.0, 24.0, 28.0, 4.4, 4.9],
]

## The house's footprint with the porch, cut out of the outside ground.
const FOOTPRINT: Array = [
	["Cut_House", 0.0, 0.0, 78.0, 44.0],
	["Cut_FrontPorch", -10.0, 44.0, 98.0, 10.0],
	["Cut_LeftPorch", -10.0, 10.0, 10.0, 34.0],
	["Cut_RightPorch", 78.0, 10.0, 10.0, 34.0],
]

## Straight stairs: [name, x0, x1, y0, y1 (feet), low, high (m), rises toward, steps, solid]
const CELLAR_STAIRS: Array = []
const GROUND_STAIRS: Array = [
	["Stair_EntryLeft", 30.0, 34.0, 16.0, 30.0, 0.0, 4.8, "-z", 28, true],
	["Stair_EntryRight", 50.0, 54.0, 16.0, 30.0, 0.0, 4.8, "-z", 28, true],
	["Stair_Cellar", 59.0, 62.0, 21.0, 36.0, -2.7, 0.0, "-z", 15, true],
]

## Curved and spiral stairs: [name, centre x, centre y (feet), inner, outer radius
## (feet), base, rise (m), turns, steps, start angle, clockwise, centre post]
const CELLAR_SPIRALS: Array = []
const GROUND_SPIRALS: Array = []


var _materials: Dictionary = {}
var _door_scene: PackedScene
var _stair_script: GDScript
var _spiral_script: GDScript
var _window_scene: PackedScene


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
	_window_scene = load(WINDOW_SCENE)

	# The plan's numbers are scaled on the way in: rooms 1.5x, halls 2x (see _mx/_my).
	_save(_build_floor("Cellar", "cellar", _map_rooms(CELLAR_ROOMS), _map_doors(CELLAR_DOORS), [], _map_rects(CELLAR_SLABS), [], _map_stairs(CELLAR_STAIRS), _map_spirals(CELLAR_SPIRALS), []), "cellar.tscn")
	_save(_build_floor("GroundFloor", "ground", _map_rooms(GROUND_ROOMS), _map_doors(GROUND_DOORS), [], _map_rects(GROUND_SLABS), _map_rects(GROUND_HOLES), _map_stairs(GROUND_STAIRS), _map_spirals(GROUND_SPIRALS), _map_windows(GROUND_WINDOWS)), "ground_floor.tscn")
	_save(_build_floor("UpperFloor", "upper", _map_rooms(UPPER_ROOMS), _map_doors(UPPER_DOORS), _map_walls(UPPER_EXTRA_WALLS), _map_rects(UPPER_SLABS), _map_rects(UPPER_HOLES), [], [], _map_windows(UPPER_WINDOWS)), "upper_floor.tscn")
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


func _build_floor(root_name: String, floor_name: String, rooms: Array, doors: Array, extra_walls: Array, slabs: Array, holes: Array, stairs: Array, spirals: Array, windows: Array) -> Node3D:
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

	if not windows.is_empty():
		var window_parent := Node3D.new()
		window_parent.name = "Windows"
		_add(root, window_parent, root)
		var window_names: Dictionary = {}
		for window: Array in windows:
			var x: float = window[0]
			var y: float = window[1]
			var vertical: bool = window[2] == "v"
			var width: float = window[3]
			var base: float = levels["main"][0] + window[4]
			var height: float = window[5]
			var inside: Vector2 = Vector2(x + (0.3 if x < 1.0 else -0.3), y) if vertical else Vector2(x, y + (0.3 if y < 1.0 else -0.3))
			var label: String = _unique(window_names, _room_at(rooms, inside))
			var cut := CSGBox3D.new()
			cut.name = "WindowOpening_" + label
			cut.operation = CSGShape3D.OPERATION_SUBTRACTION
			cut.size = Vector3(WALL_T * 3.0, height, width) if vertical else Vector3(width, height, WALL_T * 3.0)
			cut.position = Vector3(x, base + height * 0.5, y)
			_add(walls, cut, root)
			var pane: Node3D = _window_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
			pane.name = "Window_" + label
			pane.set("width", width)
			pane.set("height", height)
			pane.position = Vector3(x, base, y)
			if vertical:
				pane.rotation.y = deg_to_rad(90.0)
			_add(window_parent, pane, root)

	if not stairs.is_empty() or not spirals.is_empty():
		var stair_parent := Node3D.new()
		stair_parent.name = "Stairs"
		_add(root, stair_parent, root)
		for stair: Array in stairs:
			_place_stair(stair_parent, root, stair)
		for spiral: Array in spirals:
			var node: Node3D = _spiral_script.new()
			node.name = spiral[0]
			node.position = Vector3(spiral[1], spiral[5], spiral[2])
			node.set("inner_radius", spiral[3])
			node.set("outer_radius", spiral[4])
			node.set("rise", spiral[6])
			node.set("turns", spiral[7])
			node.set("steps", spiral[8])
			node.set("start_angle", spiral[9])
			node.set("clockwise", spiral[10])
			node.set("has_post", spiral[11])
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
	# Nobody gets out through the front door, ever.
	if kind == "front":
		door.set("locked", true)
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


# --- From plan feet to built metres -----------------------------------------
# Lengths on the plan are feet. The layout is grown by GROW (a bigger, more open
# house than the concept board) and built at FOOT metres per foot, so a plan
# length L becomes L x GROW x FOOT metres. Doors and windows are not grown: they
# keep real sizes (DOOR_FOOT metres per foot of width). Wide openings grow with
# the walls. Heights are already metres. Hatches and the closet hole keep their
# metre sizes.

const GROW: float = 1.6
const PLAN: float = GROW * FOOT
const DOOR_FOOT: float = 0.3048 * 1.5
const DOOR_HEIGHT: float = 2.5


func _mx(x: float) -> float:
	return x * PLAN


func _my(y: float) -> float:
	return y * PLAN


## [name, part, x, y, width, depth]
func _map_rooms(rooms: Array) -> Array:
	var out: Array = []
	for r: Array in rooms:
		out.append([r[0], r[1], _mx(r[2]), _my(r[3]), r[4] * PLAN, r[5] * PLAN])
	return out


## [name, x, y, width, depth, ...] for slabs, holes and the footprint.
func _map_rects(rects: Array) -> Array:
	var out: Array = []
	for r: Array in rects:
		var mapped: Array = [r[0], _mx(r[1]), _my(r[2]), r[3] * PLAN, r[4] * PLAN]
		mapped.append_array(r.slice(5))
		out.append(mapped)
	return out


## [name, ax, ay, bx, by, bottom, top]
func _map_walls(walls: Array) -> Array:
	var out: Array = []
	for w: Array in walls:
		out.append([w[0], _mx(w[1]), _my(w[2]), _mx(w[3]), _my(w[4]), w[5], w[6]])
	return out


## [x, y, axis, width, part, height, kind]
func _map_doors(doors: Array) -> Array:
	var out: Array = []
	for d: Array in doors:
		var width: float = d[3]
		var height: float = d[5]
		if d[6] == "hatch" or height <= 0.7:
			pass
		elif d[6] == "open":
			width *= PLAN
		else:
			width *= DOOR_FOOT
		out.append([_mx(d[0]), _my(d[1]), d[2], width, d[4], height, d[6]])
	return out


## Windows: [x, y, axis, width (feet), sill (m), height (m)]
func _map_windows(windows: Array) -> Array:
	var out: Array = []
	for w: Array in windows:
		out.append([_mx(w[0]), _my(w[1]), w[2], w[3] * DOOR_FOOT, w[4], w[5]])
	return out


## [name, x0, x1, y0, y1, low, high, toward, steps, solid]
func _map_stairs(stairs: Array) -> Array:
	var out: Array = []
	for s: Array in stairs:
		out.append([s[0], _mx(s[1]), _mx(s[2]), _my(s[3]), _my(s[4]), s[5], s[6], s[7], s[8], s[9]])
	return out


## [name, cx, cy, inner, outer, base, rise, turns, steps, start, clockwise, post]
func _map_spirals(spirals: Array) -> Array:
	var out: Array = []
	for s: Array in spirals:
		var mapped: Array = s.duplicate()
		mapped[1] = _mx(s[1])
		mapped[2] = _my(s[2])
		mapped[3] = s[3] * PLAN
		mapped[4] = s[4] * PLAN
		out.append(mapped)
	return out
