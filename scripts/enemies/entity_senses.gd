class_name EntitySenses
extends Node
## What the entity can see and hear of the player, and whether the player's
## flashlight is on it. Numbers come from entity.gd.

## Walls, floors, doors and furniture.
const WORLD_LAYER: int = 1
## It looks at the middle of the player and this far to both sides, in metres.
const SEEN_HALF_WIDTH: float = 0.12
const FURNITURE_FOLDER: String = "/props/furniture/"
const LIGHTS_FOLDER: String = "/props/lights/"

## How high its eyes are above its feet. Set by the entity.
var eye_height: float = 1.1

var _body: Node3D
var _player: PlayerController
var _head: Node3D


func setup(body: Node3D, player: PlayerController) -> void:
	_body = body
	_player = player
	_head = player.get_node("Head")


func eyes() -> Vector3:
	return _body.global_position + Vector3.UP * eye_height


func player_height() -> float:
	return _head.global_position.y - _player.global_position.y


func distance_to_player() -> float:
	return _body.global_position.distance_to(_player.global_position)


## Can it see the player right now? `reach` is how far it sees a standing player.
func sees_player(reach: float, view_angle: float, close_sense: float) -> bool:
	var distance: float = distance_to_player()
	var height: float = player_height()
	var far: float = reach
	if height < 0.4:
		far *= 0.4
	elif height < 1.2:
		far *= 0.65
	if is_under_furniture():
		far = minf(far, 1.3)
	if distance > far:
		return false
	if distance > close_sense:
		var forward: Vector3 = -_body.global_basis.z
		var toward: Vector3 = _player.global_position - _body.global_position
		toward.y = 0.0
		if rad_to_deg(forward.angle_to(toward)) > view_angle * 0.5:
			return false
	return _sees_enough_at(_head.global_position) \
			or _sees_enough_at(_player.global_position + Vector3.UP * height * 0.5)


## More than a sliver of the player: the gap between two wardrobe doors is not enough.
func _sees_enough_at(point: Vector3) -> bool:
	var toward: Vector3 = point - eyes()
	var sideways: Vector3 = Vector3(-toward.z, 0.0, toward.x).normalized() * SEEN_HALF_WIDTH
	var clear: int = 0
	for side: float in [-1.0, 0.0, 1.0]:
		if _clear(eyes(), point + sideways * side):
			clear += 1
	return clear >= 2


## Lying under a bed or another piece of furniture.
func is_under_furniture() -> bool:
	if player_height() > 0.7:
		return false
	var hit: Dictionary = _ray(_head.global_position, _head.global_position + Vector3.UP * 0.8, [])
	return not hit.is_empty() and is_furniture(hit["collider"] as Node)


## Whether it could reach in and take the player: furniture does not stop it, walls do.
func can_grab(reach: float) -> bool:
	var gap: Vector3 = _player.global_position - _body.global_position
	if absf(gap.y) > 1.2 or Vector2(gap.x, gap.z).length() > reach:
		return false
	var skipped: Array[RID] = []
	for _try: int in 6:
		var hit: Dictionary = _ray(eyes(), _player.global_position + Vector3.UP * player_height() * 0.5, skipped)
		if hit.is_empty():
			return true
		if not is_furniture(hit["collider"] as Node):
			return false
		skipped.append(hit["rid"] as RID)
	return false


## Sounds carry further through open air than through walls, and badly between floors.
func hears(point: Vector3, carries: float) -> bool:
	var gap: Vector3 = point - eyes()
	var distance: float = Vector3(gap.x, gap.y * 2.0, gap.z).length()
	if distance > carries:
		return false
	return distance * 1.5 <= carries or _clear(eyes(), point + Vector3.UP * 0.8)


## Is the flashlight beam on it? A dying flashlight does not count.
func is_lit(reach: float, beam_angle: float, weakest_charge: float) -> bool:
	for up: float in [0.3, 0.9, maxf(1.3, eye_height)]:
		if is_light_on(_body.global_position + Vector3.UP * up, reach, beam_angle, weakest_charge):
			return true
	return false


## Is the flashlight beam on this point? `through_glass`: also when a window is in between.
func is_light_on(point: Vector3, reach: float, beam_angle: float, weakest_charge: float, through_glass: bool = false) -> bool:
	var light: Flashlight = _player.flashlight
	if not light.is_on or light.is_blacked_out() or light.charge <= weakest_charge:
		return false
	var toward: Vector3 = point - light.global_position
	return toward.length() <= reach \
			and rad_to_deg((-light.global_basis.z).angle_to(toward)) <= beam_angle \
			and _clear(light.global_position, point, through_glass)


## The same, but also when the beam points at the point as the player sees it: the flashlight
## sits in the hand, so far off a door frame may stand between it and a point that the
## player sees lit past the frame.
func is_light_on_as_seen(point: Vector3, reach: float, beam_angle: float, weakest_charge: float, through_glass: bool = false) -> bool:
	if is_light_on(point, reach, beam_angle, weakest_charge, through_glass):
		return true
	var light: Flashlight = _player.flashlight
	if not light.is_on or light.is_blacked_out() or light.charge <= weakest_charge:
		return false
	var toward: Vector3 = point - _head.global_position
	return toward.length() <= reach \
			and rad_to_deg((-light.global_basis.z).angle_to(toward)) <= beam_angle \
			and _clear(_head.global_position, point, through_glass)


func is_flashlight_on() -> bool:
	return _player.flashlight.is_on and not _player.flashlight.is_blacked_out()


func player_eyes() -> Vector3:
	return _head.global_position


func player_floor() -> Vector3:
	return _player.global_position


func is_clear_to_eyes(point: Vector3) -> bool:
	return _clear(_head.global_position, point)


## Nothing between two points but perhaps a window.
func is_clear_through_glass(from: Vector3, to: Vector3) -> bool:
	return _clear(from, to, true)


## Does the player have light: the flashlight, or a lit lamp close by?
func player_has_light(weakest_charge: float) -> bool:
	if _player.flashlight.is_on and _player.flashlight.charge > weakest_charge:
		return true
	return player_is_in_house_light()


## Does the player stand in the light of a house light that is lit: any light fixture
## (lamps, ceiling lights and fans, a TV, an open fridge), its light within its Reach of
## the player's head and nothing in between?
func player_is_in_house_light() -> bool:
	for node: Node in _player.get_tree().get_nodes_in_group(LightFixture.GROUP):
		var lamp: LightFixture = node as LightFixture
		if lamp != null and lamp.is_lit() and lamp.light != null \
				and lamp.light.global_position.distance_to(_head.global_position) < lamp.reach \
				and _clear(_head.global_position, lamp.light.global_position):
			return true
	return false


## Does the player stand where this one house light reaches them: its light within its
## Reach of their head and nothing in between? Lit or flickering makes no difference.
func player_is_in_reach_of(lamp: LightFixture) -> bool:
	return lamp != null and lamp.light != null \
			and lamp.light.global_position.distance_to(_head.global_position) < lamp.reach \
			and _clear(_head.global_position, lamp.light.global_position)


## Does the player really see one of these points: on screen, nothing in the way, and
## the flashlight or a house light on it?
func player_sees(points: PackedVector3Array, reach: float, beam_angle: float, weakest_charge: float) -> bool:
	var camera: Camera3D = _player.get_viewport().get_camera_3d()
	if camera == null:
		return false
	for point: Vector3 in points:
		if not camera.is_position_in_frustum(point) or not is_clear_to_eyes(point):
			continue
		if is_light_on(point, reach, beam_angle, weakest_charge) or not lamps_on(point).is_empty():
			return true
	return false


## The lit house lights that shine on this point.
func lamps_on(point: Vector3) -> Array[LightFixture]:
	var lamps: Array[LightFixture] = []
	for node: Node in _player.get_tree().get_nodes_in_group(LightFixture.GROUP):
		var lamp: LightFixture = node as LightFixture
		if lamp != null and lamp.is_lit() and lamp.light != null \
				and lamp.light.global_position.distance_to(point) < lamp.reach * 0.85 \
				and lamp_reaches(lamp.light.global_position, point + Vector3.DOWN * 0.9):
			lamps.append(lamp)
	return lamps


## Does the light of a lamp fall on this spot? Tables and the lamp itself do not count as in the way.
func lamp_reaches(lamp_at: Vector3, spot: Vector3) -> bool:
	var skipped: Array[RID] = []
	for _try: int in 6:
		var hit: Dictionary = _ray(lamp_at, spot + Vector3.UP * 0.9, skipped)
		if hit.is_empty():
			return true
		if not is_furniture(hit["collider"] as Node):
			return false
		skipped.append(hit["rid"] as RID)
	return false


## Is this light in a room on the same floor as someone whose feet are at `feet_height`?
## It looks straight down (or up) from the light for a floor in between.
func is_on_floor_with(light_at: Vector3, feet_height: float) -> bool:
	if light_at.y < feet_height - 0.3:
		return false
	var low := Vector3(light_at.x, feet_height + 0.2, light_at.z)
	if light_at.y <= low.y:
		return true
	var skipped: Array[RID] = []
	for _try: int in 6:
		var hit: Dictionary = _ray(light_at, low, skipped)
		if hit.is_empty():
			return true
		if not is_furniture(hit["collider"] as Node):
			return false
		skipped.append(hit["rid"] as RID)
	return false


## Whether the player could see this spot on the floor by turning toward it.
func player_could_see(spot: Vector3) -> bool:
	return _clear(_head.global_position, spot + Vector3.UP * 0.4) \
			or _clear(_head.global_position, spot + Vector3.UP * 1.2)


## Degrees between where the player looks and a point.
func angle_from_view(point: Vector3) -> float:
	var toward: Vector3 = point + Vector3.UP * 0.8 - _head.global_position
	return rad_to_deg((-_head.global_basis.z).angle_to(toward))


## Metres from its feet to the lowest ceiling or lintel it is under or about to walk under.
func lowest_ceiling_near(ahead: float) -> float:
	var feet: Vector3 = _body.global_position
	var forward: Vector3 = -_body.global_basis.z
	var lowest: float = 10.0
	for i: int in range(-4, 11):
		var ceiling: float = ceiling_at(feet + forward * (ahead * i / 10.0))
		if ceiling < INF:
			lowest = minf(lowest, ceiling - feet.y)
	return lowest


## The height of the ceiling over a point near its feet, or INF. Stairs may rise or drop there.
func ceiling_at(point: Vector3) -> float:
	var low: Vector3 = point + Vector3.UP * 0.4
	var floor_hit: Dictionary = _ray(point + Vector3.UP * 1.7, point + Vector3.DOWN * 1.5, [])
	if not floor_hit.is_empty():
		low = (floor_hit["position"] as Vector3) + Vector3.UP * 0.2
	var hit: Dictionary = _ray(low, low + Vector3.UP * 6.0, [])
	if hit.is_empty() or is_furniture(hit["collider"] as Node):
		return INF
	return (hit["position"] as Vector3).y


## Standing at one place, can it see the other? Furniture counts as see-through.
func is_open_between(place: Vector3, spot: Vector3) -> bool:
	return lamp_reaches(place + Vector3.UP * 1.4, spot)


## How far the real floor is above (or below) its place on the path.
func floor_offset() -> float:
	var place: Vector3 = _body.global_position
	var hit: Dictionary = _ray(place + Vector3.UP * 0.5, place + Vector3.DOWN * 0.6, [])
	return 0.0 if hit.is_empty() else (hit["position"] as Vector3).y - place.y


## The first solid thing between two points: walls, floors, doors and furniture.
func first_hit(from: Vector3, to: Vector3, skipped: Array[RID]) -> Dictionary:
	return _ray(from, to, skipped)


## To look from the player's eyes at many points: set `to` and use it again and again.
func sight_query(skipped: Array[RID]) -> PhysicsRayQueryParameters3D:
	var query := PhysicsRayQueryParameters3D.create(player_eyes(), player_eyes(), WORLD_LAYER)
	query.exclude = skipped + [_player.get_rid()]
	return query


## Nothing solid in between. Lamps are thin, so they never count as in the way.
func _clear(from: Vector3, to: Vector3, through_glass: bool = false) -> bool:
	var skipped: Array[RID] = []
	for _try: int in 4:
		var hit: Dictionary = _ray(from, to, skipped)
		if hit.is_empty():
			return true
		if not hit["collider"] is LightFixture and not (through_glass and is_window(hit["collider"] as Node)):
			return false
		skipped.append(hit["rid"] as RID)
	return false


func _ray(from: Vector3, to: Vector3, skipped: Array[RID]) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, WORLD_LAYER)
	query.exclude = skipped + [_player.get_rid()]
	return _body.get_world_3d().direct_space_state.intersect_ray(query)


## A window pane: a body with its Glass under it.
static func is_window(node: Node) -> bool:
	return node is StaticBody3D and node.has_node("Glass")


static func is_furniture(node: Node) -> bool:
	while node != null:
		if node.scene_file_path.contains(FURNITURE_FOLDER) or node.scene_file_path.contains(LIGHTS_FOLDER):
			return true
		node = node.get_parent()
	return false


## The name of the scene a piece was made from. A piece that comes in numbered versions
## (house_plant_02) counts as the first: house_plant.
static func scene_name(piece: Node) -> String:
	var scene: String = piece.scene_file_path.get_file().get_basename()
	var end: String = scene.right(3)
	if end.begins_with("_") and end.substr(1).is_valid_int():
		return scene.left(-3)
	return scene
