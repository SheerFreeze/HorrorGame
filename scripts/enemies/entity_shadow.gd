class_name EntityShadow
extends Node3D
## The dark smoke of its hunting body: the effects session's swirl around it and wisps
## behind it (scenes/effects/shadow_swirl.tscn and shadow_wisps.tscn, changed only
## there). One of each for all forms: they take the size of the form it has, gather with
## its body and come apart with it. Sizes and switches are on each form (Shadow smoke),
## the switch for all of it on the entity's root (Uses Shadow).

var _entity: Entity
var _form: EntityForm
var _is_there: bool = false

@onready var swirl: ShadowSwirl = $Swirl
@onready var wisps: ShadowWisps = $Wisps


func setup(entity: Entity) -> void:
	_entity = entity
	wisps.stop_trailing()


func _process(_delta: float) -> void:
	if _entity == null or _entity.form == null:
		return
	var form: EntityForm = _entity.form
	var body: EntityBody = form.body
	var wanted: bool = _entity.uses_shadow and form.shadow and body != null and body.is_wanted()
	if body != null:
		# The body rests on the floor itself, a little under the entity's own place.
		# Hanging from the ceiling, the smoke hangs with it.
		position.y = body.position.y - form.shadow_height * body.hang
	if wanted and form != _form:
		_fit(form)
	if wanted and body is EntityTallBody:
		# Folded up under a low ceiling its smoke is no taller than it is.
		var tall: float = minf(form.shadow_height, (body as EntityTallBody).height_now())
		if absf(tall - swirl.height) > 0.05:
			swirl.height = tall
			wisps.height = minf(form.wisps_height, tall)
	if wanted == _is_there:
		return
	_is_there = wanted
	var seconds: float = body.change_seconds if body != null else -1.0
	if wanted:
		swirl.gather(seconds)
		if form.shadow_wisps:
			wisps.start_trailing()
	else:
		swirl.come_apart(seconds)
		wisps.stop_trailing()


## True while the smoke is there or coming.
func is_there() -> bool:
	return _is_there


func _fit(form: EntityForm) -> void:
	_form = form
	swirl.radius = form.shadow_radius
	swirl.height = form.shadow_height
	wisps.width = form.wisps_width
	wisps.height = form.wisps_height
	wisps.full_speed = maxf(form.chase_speed, 0.5)
	if _is_there:
		if form.shadow_wisps:
			wisps.start_trailing()
		else:
			wisps.stop_trailing()
