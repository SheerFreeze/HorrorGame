class_name EntityTallOne
extends EntityForm
## The Tall One: far too long and thin, bent under doorways. It never runs and never
## hurries, but it sees far, reaches far, searches room by room and is not driven back
## by light. It walks past someone lying still under a bed. Only when they move or have
## their flashlight on while it is close does it bend down and look, and only when they
## do so again while it looks does it find them.

enum Look { NONE, BENDING, LOOKING, RISING }

@export_group("Looking under beds")
## It notices someone moving under a bed, or their flashlight, this close by, in metres.
@export var bed_notice_distance: float = 3.0
@export var bend_seconds: float = 1.2
## Seconds it looks. Moving, or having the flashlight on, now gives the player away.
@export var look_seconds: float = 3.5
@export var rise_seconds: float = 1.0

@export_group("Searching room by room")
## It goes to places it has not looked at yet, this far away at most.
@export var next_room_distance: float = 14.0

@export_group("Walking")
## Metres between two steps. Every step creaks.
@export var step_length: float = 1.0

var look: Look = Look.NONE

var _look_left: float = 0.0
var _walked: float = 0.0
var _last_position: Vector3 = Vector3.INF
## Where it has already looked around in this search.
var _searched: PackedVector3Array = []


func begin(entity: Entity) -> void:
	stop(entity)
	_searched.clear()


func stop(_entity: Entity) -> void:
	look = Look.NONE
	_last_position = Vector3.INF
	_tall_body().bow = 0.0
	_tall_body().is_reaching = false


func update(delta: float, entity: Entity) -> void:
	if entity.state != Entity.State.SEARCH and look == Look.NONE:
		_searched.clear()
	if look != Look.NONE:
		_update_look(delta, entity)
	elif entity.can_notice_hidden_player(bed_notice_distance) and entity.player_gives_away():
		notice_hidden_player(entity)
	_walk(entity)
	var tall: EntityTallBody = _tall_body()
	tall.room_above = entity.lowest_ceiling_near(1.8)
	tall.bow = move_toward(tall.bow, 1.0 if look == Look.BENDING or look == Look.LOOKING or entity.is_checking_low() else 0.0, delta / maxf(bend_seconds, 0.1))
	tall.is_reaching = entity.state == Entity.State.CHASE and entity.distance_to_player() < catch_distance + 1.2
	tall.reach_at = entity.player_position() + Vector3.UP * 1.1


func is_busy() -> bool:
	return look != Look.NONE


## It heard or saw something under a bed close by: it stops and bends down.
func notice_hidden_player(entity: Entity) -> void:
	if look != Look.NONE or not entity.can_notice_hidden_player(bed_notice_distance):
		return
	look = Look.BENDING
	_look_left = bend_seconds
	entity.bent_down.emit()


func next_search_spot(entity: Entity) -> Vector3:
	_searched.append(entity.global_position)
	return entity.find_unsearched_spot(_searched, next_room_distance)


func describe() -> String:
	return ["", "bending down", "looking under", "straightening up"][look]


func _update_look(delta: float, entity: Entity) -> void:
	_look_left -= delta
	match look:
		Look.BENDING:
			# Still time to lie still and switch the light off.
			if _look_left <= 0.0:
				look = Look.LOOKING
				_look_left = look_seconds
		Look.LOOKING:
			if entity.player_gives_away() or not entity.is_player_hidden():
				look = Look.NONE
				entity.find_player()
			elif _look_left <= 0.0:
				look = Look.RISING
				_look_left = rise_seconds
				entity.stood_up.emit()
		Look.RISING:
			if _look_left <= 0.0:
				look = Look.NONE


func _walk(entity: Entity) -> void:
	var here: Vector3 = entity.global_position
	if _last_position != Vector3.INF:
		_walked += minf(here.distance_to(_last_position), 0.5)
	_last_position = here
	if _walked >= step_length:
		_walked = 0.0
		_tall_body().take_step()
		entity.creaked.emit(here)


func _tall_body() -> EntityTallBody:
	return body as EntityTallBody
