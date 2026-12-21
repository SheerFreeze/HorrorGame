class_name EntitySenses
extends Node
## What the entity can see and hear of the player, and whether the player's
## flashlight is on it. Numbers come from entity.gd.

## Walls, floors, doors and furniture.
const WORLD_LAYER: int = 1
const FURNITURE_FOLDER: String = "/props/furniture/"
const LIGHTS_FOLDER: String = "/props/lights/"

var _body: Node3D
var _player: PlayerController
var _head: Node3D


func setup(body: Node3D, player: PlayerController) -> void:
	_body = body
	_player = player
	_head = player.get_node("Head")


func eyes() -> Vector3:
	return _body.global_position + Vector3.UP * 1.1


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
	return _clear(eyes(), _head.global_position) \
			or _clear(eyes(), _player.global_position + Vector3.UP * height * 0.5)


## Lying under a bed or another piece of furniture.
func is_under_furniture() -> bool:
	if player_height() > 0.7:
		return false
	var hit: Dictionary = _ray(_head.global_position, _head.global_position + Vector3.UP * 0.8, [])
	return not hit.is_empty() and _is_furniture(hit["collider"] as Node)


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
		if not _is_furniture(hit["collider"] as Node):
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
	for up: float in [0.3, 0.9, 1.3]:
		if is_light_on(_body.global_position + Vector3.UP * up, reach, beam_angle, weakest_charge):
			return true
	return false


## Is the flashlight beam on this point?
func is_light_on(point: Vector3, reach: float, beam_angle: float, weakest_charge: float) -> bool:
	var light: Flashlight = _player.flashlight
	if not light.is_on or light.charge <= weakest_charge:
		return false
	var toward: Vector3 = point - light.global_position
	return toward.length() <= reach \
			and rad_to_deg((-light.global_basis.z).angle_to(toward)) <= beam_angle \
			and _clear(light.global_position, point)


func player_eyes() -> Vector3:
	return _head.global_position


func player_floor() -> Vector3:
	return _player.global_position


func is_clear_to_eyes(point: Vector3) -> bool:
	return _clear(_head.global_position, point)


## Does the player have light: the flashlight, or a lit lamp close by?
func player_has_light(weakest_charge: float) -> bool:
	if _player.flashlight.is_on and _player.flashlight.charge > weakest_charge:
		return true
	for node: Node in _player.get_tree().get_nodes_in_group(LightFixture.GROUP):
		var lamp: LightFixture = node as LightFixture
		if lamp != null and lamp.is_lit() and lamp.light != null \
				and lamp.light.global_position.distance_to(_head.global_position) < lamp.reach \
				and _clear(_head.global_position, lamp.light.global_position):
			return true
	return false


## Does the light of a lamp fall on this spot? Tables and the lamp itself do not count as in the way.
func lamp_reaches(lamp_at: Vector3, spot: Vector3) -> bool:
	var skipped: Array[RID] = []
	for _try: int in 6:
		var hit: Dictionary = _ray(lamp_at, spot + Vector3.UP * 0.9, skipped)
		if hit.is_empty():
			return true
		if not _is_furniture(hit["collider"] as Node):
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


## How far the real floor is above (or below) its place on the path.
func floor_offset() -> float:
	var place: Vector3 = _body.global_position
	var hit: Dictionary = _ray(place + Vector3.UP * 0.5, place + Vector3.DOWN * 0.6, [])
	return 0.0 if hit.is_empty() else (hit["position"] as Vector3).y - place.y


## Nothing solid in between. Lamps are thin, so they never count as in the way.
func _clear(from: Vector3, to: Vector3) -> bool:
	var skipped: Array[RID] = []
	for _try: int in 4:
		var hit: Dictionary = _ray(from, to, skipped)
		if hit.is_empty():
			return true
		if not hit["collider"] is LightFixture:
			return false
		skipped.append(hit["rid"] as RID)
	return false


func _ray(from: Vector3, to: Vector3, skipped: Array[RID]) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, WORLD_LAYER)
	query.exclude = skipped + [_player.get_rid()]
	return _body.get_world_3d().direct_space_state.intersect_ray(query)


static func _is_furniture(node: Node) -> bool:
	while node != null:
		if node.scene_file_path.contains(FURNITURE_FOLDER) or node.scene_file_path.contains(LIGHTS_FOLDER):
			return true
		node = node.get_parent()
	return false
