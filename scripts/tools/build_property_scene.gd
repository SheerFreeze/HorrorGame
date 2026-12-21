extends SceneTree
## Builds the grounds around the farmhouse as an editable scene, from the site
## plan in the build doc (Sheet A-02, drawn by scripts/tools/site_svg.ps1 from
## the same numbers):
##   scenes/levels/property/property.tscn
## Ground (with the house's footprint cut out), gravel roads (Path3D curves you
## can reshape), the garage, barn, silo, windmill, well, your car, the gate,
## the woods, the orchard, the tall grass and the boundary.
##
## All numbers are metres. X runs east, Z runs south (north is -Z). The house
## sits from (0, 0) to (57, 32) with its front door facing south.
##
## Run once:
##   godot --headless --path . --script res://scripts/tools/build_property_scene.gd
## Running again with -- --force OVERWRITES property.tscn and loses hand edits.

const HouseTool := preload("res://scripts/tools/build_house_scenes.gd")
const OUT_FILE: String = "res://scenes/levels/property/property.tscn"
const MATERIAL_DIR: String = HouseTool.MATERIAL_DIR
const DOOR_SCENE: String = HouseTool.DOOR_SCENE
const GRASS_SCRIPT: String = "res://scripts/props/grass_field.gd"
const TREES_SCRIPT: String = "res://scripts/props/tree_scatter.gd"

## The land, the clearing (no woods) and the boundary the player cannot pass.
const LAND: Rect2 = Rect2(-300, -320, 680, 680)
const CLEARING: Rect2 = Rect2(-170, -140, 420, 370)
const BOUNDARY: Rect2 = Rect2(-290, -310, 660, 660)

## Roads: [name, width, points (x, z)]
const ROADS: Array = [
	["Road_Driveway", 6.0, [Vector2(28.5, 72), Vector2(28.5, 226), Vector2(28.5, 360)]],
	["Road_Service", 4.5, [Vector2(40, 63), Vector2(72, 55), Vector2(74, 10), Vector2(80, -30), Vector2(104, -55)]],
	["Road_GarageSpur", 4.5, [Vector2(17, 63), Vector2(-5, 67), Vector2(-34, 67), Vector2(-34, 59)]],
]
const TURNAROUND: Array = [28.5, 60.0, 13.0]  # x, z, radius

const TALL_GRASS: Rect2 = Rect2(88, 20, 147, 195)
const ORCHARD: Rect2 = Rect2(-150, 80, 90, 125)

var _materials: Dictionary = {}


func _init() -> void:
	var force: bool = "--force" in OS.get_cmdline_user_args()
	if FileAccess.file_exists(OUT_FILE) and not force:
		push_error("property.tscn already exists. Edit it in the editor, or pass -- --force to overwrite it.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(OUT_FILE.get_base_dir())
	_make_materials()
	var root := Node3D.new()
	root.name = "Property"
	_build_ground(root)
	_build_roads(root)
	_build_buildings(root)
	_build_nature(root)
	_build_boundary(root)
	var packed := PackedScene.new()
	var error: Error = packed.pack(root)
	if error == OK:
		error = ResourceSaver.save(packed, OUT_FILE)
	if error != OK:
		push_error("Could not save property.tscn: %s" % error_string(error))
	else:
		print("Property written to ", OUT_FILE)
	root.free()
	quit()


func _make_materials() -> void:
	var colors: Dictionary = {
		"ground": Color(0.22, 0.26, 0.18),
		"gravel": Color(0.42, 0.40, 0.36),
		"siding": Color(0.55, 0.50, 0.44),
		"barn": Color(0.38, 0.17, 0.13),
		"roof": Color(0.24, 0.24, 0.26),
		"metal": Color(0.50, 0.52, 0.54),
		"stone": Color(0.45, 0.44, 0.41),
		"wood": Color(0.33, 0.26, 0.19),
		"car": Color(0.20, 0.27, 0.33),
	}
	for key: String in colors:
		var path: String = MATERIAL_DIR + "graybox_%s.tres" % key
		if not FileAccess.file_exists(path):
			var material := StandardMaterial3D.new()
			material.albedo_color = colors[key]
			material.roughness = 0.9
			ResourceSaver.save(material, path)
		_materials[key] = load(path)


# --- Ground ------------------------------------------------------------------

func _build_ground(root: Node3D) -> void:
	var ground := CSGCombiner3D.new()
	ground.name = "Ground"
	ground.use_collision = true
	_add(root, ground, root)
	var land := CSGBox3D.new()
	land.name = "Land"
	land.size = Vector3(LAND.size.x, 0.2, LAND.size.y)
	land.position = Vector3(LAND.get_center().x, -0.12, LAND.get_center().y)
	land.material = _materials["ground"]
	_add(ground, land, root)
	# The house's footprint and porches, so nothing outside reaches into the cellar.
	for cut: Array in HouseTool.FOOTPRINT:
		var box := CSGBox3D.new()
		box.name = cut[0]
		box.operation = CSGShape3D.OPERATION_SUBTRACTION
		var w: float = cut[3] * HouseTool.PLAN
		var d: float = cut[4] * HouseTool.PLAN
		box.size = Vector3(w, 0.7, d)
		box.position = Vector3(cut[1] * HouseTool.PLAN + w * 0.5, -0.15, cut[2] * HouseTool.PLAN + d * 0.5)
		_add(ground, box, root)


# --- Roads -------------------------------------------------------------------

func _build_roads(root: Node3D) -> void:
	var roads := Node3D.new()
	roads.name = "Roads"
	_add(root, roads, root)
	for road: Array in ROADS:
		var path := Path3D.new()
		path.name = road[0]
		var curve := Curve3D.new()
		for p: Vector2 in road[2]:
			curve.add_point(Vector3(p.x, 0.0, p.y))
		path.curve = curve
		_add(roads, path, root)
		var surface := CSGPolygon3D.new()
		surface.name = "Surface"
		surface.mode = CSGPolygon3D.MODE_PATH
		surface.path_node = NodePath("..")
		surface.path_local = true
		surface.path_interval_type = CSGPolygon3D.PATH_INTERVAL_DISTANCE
		surface.path_interval = 1.0
		surface.path_rotation = CSGPolygon3D.PATH_ROTATION_PATH_FOLLOW
		surface.polygon = _road_profile(road[1])
		surface.use_collision = true
		surface.material = _materials["gravel"]
		_add(path, surface, root)
	# The turnaround in front of the house: the same profile spun in a circle.
	var turn := CSGPolygon3D.new()
	turn.name = "Turnaround"
	turn.mode = CSGPolygon3D.MODE_SPIN
	turn.spin_degrees = 360.0
	turn.spin_sides = 32
	var r: float = TURNAROUND[2]
	turn.polygon = PackedVector2Array([Vector2(0, -0.1), Vector2(r + 0.4, -0.1), Vector2(r + 0.4, -0.03), Vector2(r, 0.05), Vector2(0, 0.05)])
	turn.position = Vector3(TURNAROUND[0], 0.0, TURNAROUND[1])
	turn.use_collision = true
	turn.material = _materials["gravel"]
	_add(roads, turn, root)


## A road's cross-section: flat on top, sloped edges so there is no step.
func _road_profile(width: float) -> PackedVector2Array:
	var h: float = width * 0.5
	return PackedVector2Array([Vector2(-h - 0.4, -0.1), Vector2(-h - 0.4, -0.03), Vector2(-h, 0.05), Vector2(h, 0.05), Vector2(h + 0.4, -0.03), Vector2(h + 0.4, -0.1)])


# --- Buildings ---------------------------------------------------------------

func _build_buildings(root: Node3D) -> void:
	var buildings := Node3D.new()
	buildings.name = "Buildings"
	_add(root, buildings, root)

	# Detached garage: two cars, the big door shut, a side door you can use.
	var garage := _shed(buildings, root, "Garage", Rect2(-42, 45.5, 16, 13), 5.0, 2.8, "siding")
	_add(garage, _cut("Opening_GarageDoor", Vector3(-34, 2.0, 58.5), Vector3(11, 4.0, 1.0)), root)
	_add(garage, _cut("Opening_SideDoor", Vector3(-26, 1.15, 50), Vector3(1.0, 2.3, 1.1)), root)
	var panel := _solid("GarageDoor", Vector3(-34, 2.0, 58.35), Vector3(11, 4.0, 0.1), "metal")
	_add(buildings.get_node("Garage"), panel, root)
	var side_door: Node3D = load(DOOR_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	side_door.name = "Door_GarageSide"
	side_door.position = Vector3(-26, 0.0, 49.5)
	side_door.rotation.y = deg_to_rad(-90.0)
	side_door.set("width", 1.0)
	side_door.set("height", 2.2)
	_add(buildings, side_door, root)

	# Barn: big, open on the west side to the service road.
	var barn := _shed(buildings, root, "Barn", Rect2(106, -65, 32, 20), 8.0, 6.0, "barn")
	_add(barn, _cut("Opening_BarnDoor", Vector3(106, 3.0, -55), Vector3(1.0, 6.0, 6.0)), root)
	_add(barn, _cut("Opening_HayDoor", Vector3(106, 9.0, -55), Vector3(1.0, 2.4, 2.4)), root)

	# Silo.
	var silo := CSGCombiner3D.new()
	silo.name = "Silo"
	silo.use_collision = true
	_add(buildings, silo, root)
	var tube := CSGCylinder3D.new()
	tube.name = "Tube"
	tube.radius = 4.5
	tube.height = 22.0
	tube.sides = 24
	tube.position = Vector3(148, 11.0, -42)
	tube.material = _materials["metal"]
	_add(silo, tube, root)
	var dome := CSGSphere3D.new()
	dome.name = "Dome"
	dome.radius = 4.5
	dome.radial_segments = 24
	dome.rings = 8
	dome.position = Vector3(148, 22.0, -42)
	dome.material = _materials["metal"]
	_add(silo, dome, root)

	# Windmill: a square tower, the wheel facing south.
	var windmill := Node3D.new()
	windmill.name = "Windmill"
	windmill.position = Vector3(70, 0, -100)
	_add(buildings, windmill, root)
	var tower := CSGPolygon3D.new()
	tower.name = "Tower"
	tower.mode = CSGPolygon3D.MODE_SPIN
	tower.spin_sides = 4
	tower.polygon = PackedVector2Array([Vector2(0, 0), Vector2(3.5, 0), Vector2(0.8, 16), Vector2(0, 16)])
	tower.rotation.y = deg_to_rad(45.0)
	tower.use_collision = true
	tower.material = _materials["metal"]
	_add(windmill, tower, root)
	var rotor := Node3D.new()
	rotor.name = "Rotor"
	rotor.position = Vector3(0, 16.5, 1.2)
	_add(windmill, rotor, root)
	for i: int in 12:
		var blade := CSGBox3D.new()
		blade.name = "Blade%02d" % i
		blade.size = Vector3(0.5, 4.0, 0.05)
		blade.position = Vector3(0, 2.4, 0).rotated(Vector3.BACK, i * TAU / 12.0)
		blade.rotation.z = i * TAU / 12.0
		blade.material = _materials["metal"]
		_add(rotor, blade, root)
	var tail := CSGBox3D.new()
	tail.name = "Tail"
	tail.size = Vector3(0.05, 1.8, 3.5)
	tail.position = Vector3(0, 16.5, -2.2)
	tail.material = _materials["metal"]
	_add(windmill, tail, root)

	# Well behind the house.
	var well := CSGCombiner3D.new()
	well.name = "Well"
	well.use_collision = true
	well.position = Vector3(22, 0, -20)
	_add(buildings, well, root)
	var ring := CSGCylinder3D.new()
	ring.name = "Ring"
	ring.radius = 1.2
	ring.height = 0.85
	ring.sides = 16
	ring.position = Vector3(0, 0.42, 0)
	ring.material = _materials["stone"]
	_add(well, ring, root)
	var shaft := CSGCylinder3D.new()
	shaft.name = "Shaft"
	shaft.operation = CSGShape3D.OPERATION_SUBTRACTION
	shaft.radius = 0.85
	shaft.height = 3.0
	shaft.sides = 16
	shaft.position = Vector3(0, -0.6, 0)
	_add(well, shaft, root)
	for side: float in [-1.0, 1.0]:
		var post := CSGBox3D.new()
		post.name = "Post" + ("West" if side < 0.0 else "East")
		post.size = Vector3(0.15, 2.2, 0.15)
		post.position = Vector3(side * 1.05, 1.1, 0)
		post.material = _materials["wood"]
		_add(well, post, root)
	var beam := CSGBox3D.new()
	beam.name = "Beam"
	beam.size = Vector3(2.4, 0.15, 0.15)
	beam.position = Vector3(0, 2.1, 0)
	beam.material = _materials["wood"]
	_add(well, beam, root)

	# Your car, parked on the turnaround.
	var car := CSGCombiner3D.new()
	car.name = "YourCar"
	car.use_collision = true
	car.position = Vector3(33.95, 0.05, 66)
	_add(buildings, car, root)
	_add(car, _solid("Body", Vector3(0, 0.6, 0), Vector3(1.9, 0.8, 4.6), "car"), root)
	_add(car, _solid("Cabin", Vector3(0, 1.3, 0.2), Vector3(1.7, 0.6, 2.4), "car"), root)

	# The gate across the driveway at the tree line. It does not open.
	var gate := CSGCombiner3D.new()
	gate.name = "Gate"
	gate.use_collision = true
	_add(buildings, gate, root)
	for x: float in [25.0, 32.0]:
		_add(gate, _solid("Post_%d" % int(x), Vector3(x, 0.75, 226), Vector3(0.25, 1.6, 0.25), "wood"), root)
	for i: int in 5:
		_add(gate, _solid("Rail%d" % i, Vector3(28.5, 0.3 + i * 0.27, 226), Vector3(6.8, 0.08, 0.06), "metal"), root)


## A building shell: walls 0.3 m thick, a floor, and a gable roof running along
## the longer side. Returns the walls combiner so openings can be cut into it.
func _shed(parent: Node3D, root: Node3D, shed_name: String, rect: Rect2, wall_height: float, roof_rise: float, material: String) -> CSGCombiner3D:
	var group := Node3D.new()
	group.name = shed_name
	_add(parent, group, root)
	var walls := CSGCombiner3D.new()
	walls.name = "Walls"
	walls.use_collision = true
	_add(group, walls, root)
	var c: Vector2 = rect.get_center()
	# The shell sinks 0.3 m into the ground; the inside floor is level with the yard (no step).
	_add(walls, _solid("Shell", Vector3(c.x, (wall_height - 0.3) * 0.5, c.y), Vector3(rect.size.x, wall_height + 0.3, rect.size.y), material), root)
	_add(walls, _cut("Inside", Vector3(c.x, (wall_height + 0.48) * 0.5, c.y), Vector3(rect.size.x - 0.6, wall_height + 0.52, rect.size.y - 0.6)), root)
	var roof := CSGPolygon3D.new()
	roof.name = "Roof"
	roof.use_collision = true
	roof.material = _materials["roof"]
	var along_x: bool = rect.size.x >= rect.size.y
	var span: float = (rect.size.y if along_x else rect.size.x) * 0.5 + 0.5
	var length: float = (rect.size.x if along_x else rect.size.y) + 1.0
	roof.polygon = PackedVector2Array([Vector2(-span, 0), Vector2(span, 0), Vector2(0, roof_rise)])
	roof.depth = length
	# The polygon is drawn in local X/Y and pushed along local -Z.
	if along_x:
		roof.rotation.y = deg_to_rad(90.0)
		roof.position = Vector3(c.x + length * 0.5, wall_height, c.y)
	else:
		roof.position = Vector3(c.x, wall_height, c.y + length * 0.5)
	_add(group, roof, root)
	return walls


func _solid(node_name: String, centre: Vector3, size: Vector3, material: String) -> CSGBox3D:
	var box := CSGBox3D.new()
	box.name = node_name
	box.size = size
	box.position = centre
	box.material = _materials[material]
	return box


func _cut(node_name: String, centre: Vector3, size: Vector3) -> CSGBox3D:
	var box := CSGBox3D.new()
	box.name = node_name
	box.operation = CSGShape3D.OPERATION_SUBTRACTION
	box.size = size
	box.position = centre
	return box


# --- Woods, orchard, tall grass ------------------------------------------------

func _build_nature(root: Node3D) -> void:
	var nature := Node3D.new()
	nature.name = "Nature"
	_add(root, nature, root)

	var woods := Node3D.new()
	woods.name = "Woods"
	woods.set_script(load(TREES_SCRIPT))
	woods.set("layout", 0)
	woods.set("area", LAND)
	woods.set("clearing", CLEARING)
	woods.set("edge_depth", 25.0)
	woods.set("spacing", 7.0)
	woods.set("canopy", 0)
	_add(nature, woods, root)

	var orchard := Node3D.new()
	orchard.name = "Orchard"
	orchard.set_script(load(TREES_SCRIPT))
	orchard.set("layout", 1)
	orchard.set("area", ORCHARD)
	orchard.set("spacing", 9.0)
	orchard.set("canopy", 1)
	orchard.set("min_height", 4.0)
	orchard.set("max_height", 6.0)
	orchard.set("trunk_radius", 0.16)
	orchard.set("trunk_color", Color(0.24, 0.2, 0.16))
	orchard.set("leaf_color", Color(0.17, 0.22, 0.12))
	orchard.set("random_seed", 23)
	_add(nature, orchard, root)

	var grass := Node3D.new()
	grass.name = "TallGrass"
	grass.set_script(load(GRASS_SCRIPT))
	grass.position = Vector3(TALL_GRASS.position.x, 0.0, TALL_GRASS.position.y)
	grass.set("size", TALL_GRASS.size)
	_add(nature, grass, root)


# --- Boundary ------------------------------------------------------------------

## Invisible walls deep in the woods: the player cannot leave.
func _build_boundary(root: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "Boundary"
	_add(root, body, root)
	var b: Rect2 = BOUNDARY
	var walls: Array = [
		["North", Vector3(b.get_center().x, 15, b.position.y), Vector3(b.size.x + 2, 30, 1)],
		["South", Vector3(b.get_center().x, 15, b.end.y), Vector3(b.size.x + 2, 30, 1)],
		["West", Vector3(b.position.x, 15, b.get_center().y), Vector3(1, 30, b.size.y + 2)],
		["East", Vector3(b.end.x, 15, b.get_center().y), Vector3(1, 30, b.size.y + 2)],
	]
	for w: Array in walls:
		var shape := BoxShape3D.new()
		shape.size = w[2]
		var collision := CollisionShape3D.new()
		collision.name = "Wall" + w[0]
		collision.shape = shape
		collision.position = w[1]
		_add(body, collision, root)


func _add(parent: Node, child: Node, root: Node) -> void:
	parent.add_child(child)
	if child != root:
		child.owner = root
