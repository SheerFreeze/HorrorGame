class_name EntityTv
extends Node
## The entity in a TV. Out of the player's sight it switches one on, and its static
## wears the player down until they come to turn it off. Now and then the static calms,
## a frightening image lurches at them for a moment, and the TV goes dead. Whether it
## will is decided once, when the TV comes on. Scene: scenes/enemies/entity_tv.tscn; the
## images are the TvImage nodes in it. A TV the player switched on is never touched.
## Numbers come from entity.gd.

signal came_on(tv: Television)
## The static settles: the scare comes right after this.
signal calming(tv: Television)
## The image is on the screen. `image` is the name of its node.
signal scared(tv: Television, image: StringName)
## It went off by the entity's doing: after a scare, or because nobody came.
signal died(tv: Television)

enum Phase { OFF, STATIC, CALM, IMAGE }

## Degrees from the middle of the view that count as seen when it goes on or off.
const VIEW_ANGLE: float = 63.0
## The player faces the TV when they look within this many degrees of its screen.
const FACING_ANGLE: float = 40.0
## Its light is a cone of this many degrees to each side.
const LIGHT_ANGLE: float = 80.0

var phase: Phase = Phase.OFF
## The TV that is on by the entity's doing, or null.
var tv: Television
var will_scare: bool = false
## The chance of a scare the next time a TV comes on.
var chance: float = 0.1
## Seconds before the next one may come on.
var wait_left: float = 0.0
## The image shown last.
var last_image: StringName = &""

var _entity: Entity
var _senses: EntitySenses
var _images: Array[TvImage] = []
var _image: TvImage
var _time: float = 0.0
var _look_left: float = 0.0
var _was_answered: bool = false
var _must_scare: bool = false


func _ready() -> void:
	for child: Node in get_children():
		if child is TvImage:
			_images.append(child as TvImage)


func _exit_tree() -> void:
	# Never leaves a TV with the image on it.
	turn_off()


func setup(entity: Entity, senses: EntitySenses) -> void:
	_entity = entity
	_senses = senses
	chance = _entity.tv_scare_chance
	start_afresh()


## The wait begins again, never shorter than what was left of it.
func start_afresh() -> void:
	wait_left = maxf(wait_left, randf_range(10.0, 60.0))


## Off this instant, and nothing asked for is still to come.
func vanish() -> void:
	_must_scare = false
	turn_off()


## Called while the entity has no body.
func update(delta: float) -> void:
	wait_left = maxf(wait_left - delta, 0.0)
	if phase != Phase.OFF and not _is_still_on():
		_forget()
	_time += delta
	match phase:
		Phase.OFF:
			_look_left -= delta
			if _look_left <= 0.0:
				_look_left = 0.5
				_try_to_come_on()
		Phase.STATIC:
			_update_static()
		Phase.CALM:
			tv.calm = clampf(_time / maxf(_entity.tv_calm_seconds, 0.01) * 1.5, 0.0, 1.0)
			if _time >= _entity.tv_calm_seconds:
				_show_image()
		Phase.IMAGE:
			var done: float = clampf(_time / maxf(_entity.tv_image_seconds, 0.01), 0.0, 1.0)
			_image.animate(1.0 - pow(1.0 - done, 3.0))
			if done >= 1.0:
				_die()


## A TV comes on as soon as the player is not looking at it, with the scare certain.
func scare_soon() -> void:
	_must_scare = true
	_look_left = 0.0
	if phase == Phase.STATIC:
		_arm(true)
		_must_scare = false


## From the static calming until the TV is dead. A hunt waits for it.
func is_scaring() -> bool:
	return phase == Phase.CALM or phase == Phase.IMAGE


## The light of the TV it switched on falls on the player.
func shines_on_player() -> bool:
	if phase == Phase.OFF or not _is_still_on():
		return false
	var from: Vector3 = tv.light.global_position
	var toward: Vector3 = _senses.player_eyes() - from
	return toward.length() < tv.reach and _senses.is_clear_to_eyes(from) \
			and rad_to_deg((-tv.light.global_basis.z).angle_to(toward)) < LIGHT_ANGLE


## Switches it off at once, for example when a hunt starts.
func turn_off() -> void:
	if phase == Phase.OFF:
		return
	if _is_still_on():
		_die()
	else:
		_forget()


func describe() -> String:
	var next: String = "TV: chance %d%%" % roundi(chance * 100.0)
	match phase:
		Phase.OFF:
			return next + (", one is coming" if _must_scare else ", free in %d s" % ceili(wait_left))
		Phase.STATIC:
			return "TV: on for %d s, %s" % [roundi(_time), "will scare" if will_scare else "no scare"]
	return "TV: " + ("calming" if phase == Phase.CALM else "showing " + String(last_image))


func _is_still_on() -> bool:
	return is_instance_valid(tv) and tv.is_inside_tree() and tv.is_lit()


func _try_to_come_on() -> void:
	if not _must_scare and (not _entity.uses_tv or wait_left > 0.0 or _entity.get_sanity() >= _entity.tv_sanity_below):
		return
	var choices: Array[Television] = []
	for node: Node in get_tree().get_nodes_in_group(LightFixture.GROUP):
		var choice: Television = node as Television
		if choice != null and choice.is_visible_in_tree() and choice.screen != null and choice.light != null \
				and not choice.is_on and not choice.is_out and not choice.is_broken \
				and (_must_scare or _is_near_enough(choice)) and not _is_in_view(choice):
			choices.append(choice)
	if choices.is_empty():
		return
	choices.sort_custom(func(a: Television, b: Television) -> bool:
		return _distance(a) < _distance(b))
	_come_on(choices[0])


func _come_on(choice: Television) -> void:
	tv = choice
	phase = Phase.STATIC
	_time = 0.0
	_was_answered = false
	wait_left = randf_range(_entity.tv_shortest, maxf(_entity.tv_longest, _entity.tv_shortest))
	# Decided here and never again, so walking back and forth changes nothing.
	tv.switch_used.connect(_on_switch_used)
	_arm(_must_scare or randf() < chance)
	_must_scare = false
	tv.set_on(true)
	came_on.emit(tv)


func _arm(scare: bool) -> void:
	will_scare = scare and not _images.is_empty()
	# The switch may not turn it off before the scare.
	tv.holds_switch = will_scare


func _update_static() -> void:
	if _is_player_at_it():
		_was_answered = true
		if will_scare and not _entity.is_player_grabbed():
			_calm_down()
			return
	if _time > _entity.tv_stay_seconds and not _is_in_view(tv):
		# Nobody came.
		_die()


func _on_switch_used() -> void:
	if phase != Phase.STATIC:
		return
	_was_answered = true
	if will_scare:
		_calm_down()


func _calm_down() -> void:
	phase = Phase.CALM
	_time = 0.0
	calming.emit(tv)


func _show_image() -> void:
	var choices: Array[TvImage] = _images.filter(func(image: TvImage) -> bool:
		return image.name != last_image or _images.size() == 1)
	_image = choices.pick_random()
	last_image = _image.name
	phase = Phase.IMAGE
	_time = 0.0
	chance = _entity.tv_scare_chance
	tv.calm = 1.0
	_image.begin(tv, _entity)
	_image.animate(0.0)
	tv.show_picture(_image.get_texture())
	scared.emit(tv, last_image)
	_entity.lose_sanity(_entity.sanity_lost_by_tv_scare)


func _die() -> void:
	var dead: Television = tv
	_forget()
	dead.set_on(false)
	died.emit(dead)


## It lets go of the TV, whoever switched it off.
func _forget() -> void:
	if phase == Phase.STATIC and _was_answered and not will_scare:
		chance = minf(chance + _entity.tv_chance_step, 1.0)
	if _image != null:
		_image.end()
		_image = null
	if is_instance_valid(tv):
		tv.hide_picture()
		tv.calm = 0.0
		tv.holds_switch = false
		if tv.switch_used.is_connected(_on_switch_used):
			tv.switch_used.disconnect(_on_switch_used)
	tv = null
	will_scare = false
	phase = Phase.OFF


## On the player's floor, or close enough to hear through walls and floors.
func _is_near_enough(choice: Television) -> bool:
	var distance: float = _distance(choice)
	return distance < _entity.tv_hear_distance or (distance < _entity.tv_farthest \
			and _senses.is_on_floor_with(choice.light.global_position, _senses.player_floor().y))


func _distance(choice: Television) -> float:
	return choice.screen.global_position.distance_to(_senses.player_eyes())


## The player stands right in front of the screen and looks at it.
func _is_player_at_it() -> bool:
	var eyes: Vector3 = _senses.player_eyes()
	var at: Vector3 = tv.screen.to_local(eyes)
	if at.z <= 0.0:
		return false
	var half: Vector2 = tv.screen.get_aabb().size.x * Vector2(0.5, 0.0) + tv.screen.get_aabb().size.y * Vector2(0.0, 0.5)
	var nearest: Vector3 = tv.screen.to_global(Vector3(clampf(at.x, -half.x, half.x), clampf(at.y, -half.y, half.y), 0.0))
	var gap: Vector3 = nearest - eyes
	return absf(gap.y) < 1.2 and Vector2(gap.x, gap.z).length() <= _entity.tv_scare_distance \
			and _angle_from_view(nearest) < FACING_ANGLE and _senses.is_clear_to_eyes(nearest)


## Any part of the screen could be on the player's screen, with a margin.
func _is_in_view(choice: Television) -> bool:
	var box: AABB = choice.screen.get_aabb().grow(-0.03)
	for point: Vector3 in [box.get_center(), box.position, box.end,
			Vector3(box.position.x, box.end.y, 0.0), Vector3(box.end.x, box.position.y, 0.0)]:
		var place: Vector3 = choice.screen.to_global(Vector3(point.x, point.y, 0.01))
		if _angle_from_view(place) < VIEW_ANGLE and _senses.is_clear_to_eyes(place):
			return true
	return false


func _angle_from_view(point: Vector3) -> float:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return 0.0
	return rad_to_deg((-camera.global_basis.z).angle_to(point - camera.global_position))
