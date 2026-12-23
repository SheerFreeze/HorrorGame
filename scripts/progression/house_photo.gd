class_name HousePhoto
extends Control
## A photo of one side of the house at night, drawn: every window of that side, lit or
## dark. Which are lit comes from the safe whose switches they stand for (the first node
## in the group `switch_safe`). The windows are the real ones of the level, found by their
## names (Window_<room>). A stand-in look.

enum Face { FRONT, RIGHT, BACK, LEFT }

@export var side: Face = Face.FRONT:
	set(value):
		side = value
		queue_redraw()
@export var paper_color: Color = Color(0.9, 0.88, 0.82)
@export var sky_color: Color = Color(0.03, 0.04, 0.07)
@export var house_color: Color = Color(0.09, 0.09, 0.1)
@export var lit_color: Color = Color(1.0, 0.82, 0.45)
@export var dark_color: Color = Color(0.02, 0.025, 0.04)
## How far a window may stand from the outer wall and still count as on that side.
@export_range(0.1, 5.0, 0.1, "suffix:m") var wall_reach: float = 1.0
@export var window_size: Vector2 = Vector2(2.2, 1.7)


## The windows of that side: each has "room", "lit", "along" (metres from the left edge of
## the photo's house) and "height" (metres up to the sill).
func windows_of(which: Face) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var level: Node = Progress.level_of(self)
	var safe: SwitchSafe = get_tree().get_first_node_in_group(&"switch_safe") as SwitchSafe
	var panes: Array[Node] = level.find_children("Window_*", "StaticBody3D", true, false)
	var box: AABB = _house_box(panes)
	for node: Node in panes:
		var place: Vector3 = (node as Node3D).global_position
		var on_side: Face = Face.FRONT
		if absf(place.z - box.end.z) < wall_reach:
			on_side = Face.FRONT
		elif absf(place.z - box.position.z) < wall_reach:
			on_side = Face.BACK
		elif absf(place.x - box.position.x) < wall_reach:
			on_side = Face.LEFT
		elif absf(place.x - box.end.x) < wall_reach:
			on_side = Face.RIGHT
		else:
			continue
		if on_side != which:
			continue
		# Seen from outside: left to right on the photo.
		var along: float = place.x - box.position.x
		match which:
			Face.BACK: along = box.end.x - place.x
			Face.LEFT: along = place.z - box.position.z
			Face.RIGHT: along = box.end.z - place.z
		var room: StringName = room_of(node.name)
		list.append({"room": room, "lit": safe != null and safe.wants_on(room), "along": along, "height": place.y})
	return list


## Window_Bedroom1_3 belongs to Bedroom1.
static func room_of(window_name: String) -> StringName:
	var parts: PackedStringArray = window_name.trim_prefix("Window_").split("_")
	if parts.size() > 1 and parts[-1].is_valid_int():
		parts.remove_at(parts.size() - 1)
	return StringName("_".join(parts))


func _house_box(panes: Array[Node]) -> AABB:
	if panes.is_empty():
		return AABB()
	var box: AABB = AABB((panes[0] as Node3D).global_position, Vector3.ZERO)
	for node: Node in panes:
		box = box.expand((node as Node3D).global_position)
	return box


func _draw() -> void:
	var level: Node = Progress.level_of(self)
	var box: AABB = _house_box(level.find_children("Window_*", "StaticBody3D", true, false))
	var wide: float = box.size.x if side == Face.FRONT or side == Face.BACK else box.size.z
	var tall: float = 9.0
	# The paper, then the picture on it.
	draw_rect(Rect2(Vector2.ZERO, size), paper_color)
	var edge: float = size.x * 0.035
	var picture: Rect2 = Rect2(edge, edge, size.x - edge * 2.0, size.y - edge * 4.5)
	draw_rect(picture, sky_color)
	var metre: float = picture.size.x * 0.86 / maxf(wide, 1.0)
	var ground: float = picture.end.y - picture.size.y * 0.12
	var left: float = picture.position.x + (picture.size.x - wide * metre) * 0.5
	draw_rect(Rect2(picture.position.x, ground, picture.size.x, picture.end.y - ground), Color(0.02, 0.025, 0.02))
	draw_rect(Rect2(left, ground - tall * metre, wide * metre, tall * metre), house_color)
	# The roof: a gable along the house, seen as a slope from front and back, an end from the sides.
	var eaves: float = ground - tall * metre
	var ridge: float = eaves - 5.5 * metre
	if side == Face.FRONT or side == Face.BACK:
		draw_colored_polygon([Vector2(left - metre, eaves), Vector2(left + wide * metre + metre, eaves),
				Vector2(left + wide * metre - 2.0 * metre, ridge), Vector2(left + 2.0 * metre, ridge)], house_color.darkened(0.3))
	else:
		draw_colored_polygon([Vector2(left - metre, eaves), Vector2(left + wide * metre + metre, eaves),
				Vector2(left + wide * metre * 0.5, ridge)], house_color.darkened(0.3))
	for window: Dictionary in windows_of(side):
		var middle: float = left + float(window["along"]) * metre
		var sill: float = ground - float(window["height"]) * metre
		var pane: Rect2 = Rect2(middle - window_size.x * metre * 0.5, sill - window_size.y * metre, window_size.x * metre, window_size.y * metre)
		if window["lit"]:
			draw_rect(pane.grow(metre * 0.6), Color(lit_color, 0.12))
			draw_rect(pane.grow(metre * 0.25), Color(lit_color, 0.2))
		draw_rect(pane, lit_color if window["lit"] else dark_color)
		draw_line(Vector2(middle, pane.position.y), Vector2(middle, pane.end.y), house_color, maxf(metre * 0.08, 1.0))
		draw_line(Vector2(pane.position.x, pane.get_center().y), Vector2(pane.end.x, pane.get_center().y), house_color, maxf(metre * 0.08, 1.0))
