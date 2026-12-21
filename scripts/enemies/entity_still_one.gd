class_name EntityStillOne
extends EntityForm
## The Still One: it only moves while the player does not see it, without a sound. Light
## does nothing to it except show it, so in the dark it moves. Looking at it costs
## sanity, and after a while the light on it cuts out for a moment, in which it comes
## closer. It never catches the player while it is seen, nor in that moment.

@export_group("Being watched")
## Sanity lost each second while the player sees it.
@export var sanity_lost_watching: float = 0.02
## It stays frozen this long after it is out of view, so it never moves at the edge of the screen.
@export var thaw_seconds: float = 0.15

@export_group("When watched too long")
## Off: it stays frozen for as long as the player keeps looking.
@export var cuts_the_light: bool = true
## Seconds of watching, all looks added up, before the light cuts out.
@export var watch_seconds: float = 8.0
@export var dark_seconds: float = 0.5
## How much closer it comes in that time, in metres.
@export var dark_step: float = 1.5
## It never comes nearer than this in that time, in metres.
@export var dark_nearest: float = 1.2

## It waits this long after the light is back before it can move or catch again.
const SETTLE_SECONDS: float = 0.25

## The player sees it right now.
var is_watched: bool = false
var watched: float = 0.0

var _is_frozen: bool = false
var _thaw_left: float = 0.0
var _dark_left: float = 0.0
var _settle_left: float = 0.0
var _distance: float = INF


func begin(entity: Entity) -> void:
	stop(entity)
	watched = 0.0


func stop(_entity: Entity) -> void:
	is_watched = false
	_is_frozen = false
	_thaw_left = 0.0
	_dark_left = 0.0
	_settle_left = 0.0


func update(delta: float, entity: Entity) -> void:
	_distance = entity.distance_to_player()
	_settle_left -= delta
	if _dark_left > 0.0:
		_dark_left -= delta
		if _dark_left > 0.0:
			return
		_settle_left = SETTLE_SECONDS
	is_watched = entity.is_seen_by_player(_still_body().sight_points())
	if not is_watched:
		_thaw_left -= delta
		if _thaw_left <= 0.0:
			_is_frozen = false
		return
	if not _is_frozen:
		# Seen again: it stands there in another pose, its face to the player.
		_still_body().strike_pose(entity.player_eyes())
	_is_frozen = true
	_thaw_left = thaw_seconds
	entity.lose_sanity(sanity_lost_watching * delta)
	watched += delta
	if cuts_the_light and watched >= watch_seconds:
		watched = 0.0
		is_watched = false
		_is_frozen = false
		_dark_left = dark_seconds
		entity.cut_light_on(_still_body().sight_points(), dark_seconds)


func is_frozen() -> bool:
	return _is_frozen or _settle_left > 0.0


func can_catch() -> bool:
	return not is_frozen() and _dark_left <= 0.0


func can_change() -> bool:
	return not is_frozen() and _dark_left <= 0.0


func chase_speed_now() -> float:
	if _dark_left <= 0.0:
		return chase_speed
	return dark_step / maxf(dark_seconds, 0.1) if _distance > dark_nearest else 0.0


func describe() -> String:
	if _dark_left > 0.0:
		return "in the blink"
	return "watched for %.1f s" % watched if is_watched else ("frozen" if _is_frozen else "")


func _still_body() -> EntityStillBody:
	return body as EntityStillBody
