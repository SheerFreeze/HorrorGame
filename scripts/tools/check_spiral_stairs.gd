extends SceneTree
## Checks every spiral stair in the house: walks its path in 15 degree steps,
## measures the walking surface with a ray straight down, and the headroom with
## a ray straight up, and reports anything a player could not walk.
## Run from the project folder:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://scripts/tools/check_spiral_stairs.gd

const HOUSE_SCENE: String = "res://scenes/levels/house/house.tscn"
const WALK_RADIUS_SHARE: float = 0.6
const MIN_HEADROOM: float = 1.9
const MAX_ERROR: float = 0.12


func _initialize() -> void:
	var house: Node3D = load(HOUSE_SCENE).instantiate()
	root.add_child(house)
	await physics_frame
	await physics_frame
	await physics_frame
	var space: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
	var problems: int = 0
	for stair: Node in house.find_children("SpiralStair_*", "Node3D", true, false) + house.find_children("CurvedStair_*", "Node3D", true, false):
		var spiral: Node3D = stair
		var inner: float = spiral.get("inner_radius")
		var outer: float = spiral.get("outer_radius")
		var rise: float = spiral.get("rise")
		var turns: float = spiral.get("turns")
		var start: float = spiral.get("start_angle")
		var direction: float = -1.0 if spiral.get("clockwise") else 1.0
		var radius: float = inner + (outer - inner) * WALK_RADIUS_SHARE
		var sweep: float = 360.0 * turns
		var samples: int = maxi(int(sweep / 15.0), 2)
		print("%s: rise %.2f m over %.0f degrees" % [spiral.name, rise, sweep])
		for i: int in range(1, samples):
			var degrees: float = start + direction * 15.0 * i
			var expected: float = rise * (15.0 * i) / sweep
			var angle: float = deg_to_rad(degrees)
			var point: Vector3 = spiral.global_position + Vector3(cos(angle) * radius, expected, sin(angle) * radius)
			var down := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.5, point + Vector3.DOWN * 1.0)
			var hit: Dictionary = space.intersect_ray(down)
			var up := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.05, point + Vector3.UP * 3.0)
			var above: Dictionary = space.intersect_ray(up)
			var surface: float = (hit["position"] as Vector3).y if not hit.is_empty() else -INF
			var headroom: float = (above["position"] as Vector3).y - point.y if not above.is_empty() else INF
			var error: float = absf(surface - point.y)
			var ok: bool = error <= MAX_ERROR and headroom >= MIN_HEADROOM
			if not ok:
				problems += 1
			print("  %5.0f deg  expected %5.2f  surface %6.2f  headroom %5.2f  %s" % [degrees, point.y, surface, headroom, "ok" if ok else "PROBLEM"])
	# Straight flights: walk up the middle of each, from foot to top.
	for stair: Node in house.find_children("Stair_*", "Node3D", true, false):
		var flight: Node3D = stair
		var width: float = flight.get("width")
		var run: float = flight.get("run_length")
		var rise: float = flight.get("rise")
		print("%s: rise %.2f m over %.2f m" % [flight.name, rise, run])
		for i: int in range(1, 10):
			var t: float = i / 10.0
			var point: Vector3 = flight.global_transform * Vector3(width * 0.5, rise * t, -run * t)
			var down := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.5, point + Vector3.DOWN * 1.0)
			var hit: Dictionary = space.intersect_ray(down)
			var up := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.05, point + Vector3.UP * 3.0)
			var above: Dictionary = space.intersect_ray(up)
			var surface: float = (hit["position"] as Vector3).y if not hit.is_empty() else -INF
			var headroom: float = (above["position"] as Vector3).y - point.y if not above.is_empty() else INF
			var ok: bool = absf(surface - point.y) <= MAX_ERROR and headroom >= MIN_HEADROOM
			if not ok:
				problems += 1
			print("  %3.0f%%  expected %5.2f  surface %6.2f  headroom %5.2f  %s" % [t * 100.0, point.y, surface, headroom, "ok" if ok else "PROBLEM"])
	print("Stair check: %d problem(s)" % problems)
	quit(1 if problems > 0 else 0)
