class_name Entity
extends Node3D
## The entity. Scene: scenes/enemies/entity.tscn. Drop it anywhere in a level that
## has a Player: it finds the player and its own way around. At first it has no body:
## it jumps from place to place, hides in lamps and in the dark, and looking at it
## costs sanity. When that is gone it takes form out of sight and hunts. Light keeps
## it away, closed doors hold it for a while, and hiding makes it lose you.
## Each hunt it picks one of its forms, the nodes under Forms. What differs per form
## is set there; everything else is up here.

signal took_form
## After losing the player it turned into another form, out of sight.
signal changed_form(from: StringName, to: StringName)
## Without a body it turned up somewhere else, in a lamp or as eyes in the dark.
signal jumped(place: Vector3, in_lamp: bool)
## The player is looking at it while it has no body.
signal seen(place: Vector3)
## The eyes in the dark darted off.
signal shuffled(place: Vector3)
## Light fell on the eyes in the dark and they were gone at once. No sound of its own is meant.
signal eyes_lit(place: Vector3)
## The player's sanity ran out.
signal mind_slipped
## It stands somewhere as a copy of a piece of furniture.
signal copy_appeared(place: Vector3)
## At the edge of the player's view the copy has turned to face them.
signal copy_turned(place: Vector3)
## A hand shoots out from under the copy, takes hold of the player, and lets go.
signal hand_reached(place: Vector3)
signal hand_grabbed
signal hand_let_go
signal roaches_started(place: Vector3)
signal copy_gone(place: Vector3)
## It switched on a TV, out of the player's sight.
signal tv_came_on(tv: Television)
## The static settles, about 0.33 s before the scare.
signal tv_calming(tv: Television)
## The image is on the screen: Face, Hand, Room or Roaches.
signal tv_scared(tv: Television, image: StringName)
## The TV went dead: after a scare, when nobody came, or because a hunt starts.
signal tv_died(tv: Television)
## The figure stands somewhere, unseen so far.
signal figure_appeared(place: Vector3)
## The player sees the figure for the first time.
signal figure_seen(place: Vector3)
## The player looked away from it, and now it is nearer.
signal figure_moved_closer(place: Vector3)
## The flashlight is on it and it does not go; about 1 s later the flashlight fails.
signal figure_stayed(place: Vector3)
## It goes. `why` is Light, Stayed (the flashlight failed), SteppedAside, Unseen, Hunt or Sent.
signal figure_gone(place: Vector3, why: StringName)
## One footstep behind the player that is not theirs. `loudness` is 0 to 1; `surface` is the
## ground there (its steps are the sounds), or null if not known.
signal follower_stepped(place: Vector3, loudness: float, surface: FootstepSurface)
## The player crouches or crawls, and a board creaks once where it stands.
signal follower_creaked(place: Vector3)
## Nobody follows any more. Never make it heard: the player must not learn that it is over.
signal follower_gone(place: Vector3)
## It is in the player's face. `caught` comes when they are dead, about 0.6 s later.
signal follower_struck(place: Vector3)
## Outside. It shows itself from cover: `cover` is Trees, Grass, Corner, Open or Decoy
## (a decoy is only a post, and nothing else follows from it).
signal stalker_appeared(place: Vector3, cover: StringName)
## Unseen, it has come nearer, to the next cover.
signal stalker_moved(place: Vector3, cover: StringName)
## The player has looked at it; it stays about 1 s.
signal stalker_spotted(place: Vector3)
## It is back out of sight after being looked at.
signal stalker_slipped_back(place: Vector3)
## It moves through the tall grass, about every 1.5 m.
signal stalker_grass_parted(place: Vector3)
## It reached the player in the open. `caught` comes when they are dead, about 0.6 s later.
signal stalker_struck(place: Vector3)
## It is not out there any more.
signal stalker_gone(place: Vector3)
## It saw or heard something and is on its way.
## The house joins in. A closed door opens slowly by itself.
signal house_door_opened(door: Door)
## A door the player shut stands open again; nobody saw it and it made no sound.
signal house_door_found_open(door: Door)
## An open door shuts somewhere out of the player's sight.
signal house_door_shut(door: Door)
## A fan stops over the player, then turns the other way.
signal house_fan_stopped(fan: CeilingFan)
signal house_fan_turned_back(fan: CeilingFan)
signal house_bulb_swung(bulb: HangingBulb)
signal house_fridge_opened(fridge: Fridge)
signal house_clock_struck_thirteen(clock: GrandfatherClock)
## One of the lamps that go out one by one, and all of them working again (switched off).
signal house_lamp_went_out(lamp: LightFixture)
signal house_lamps_came_back
## It switched a light off by itself. `near`: the player stood in its light.
signal light_switched_off(lamp: LightFixture, near: bool)
## The player saw one of these happen. `kind` is DoorOpens, DoorFoundOpen, DoorShuts, Fan, Bulb, Fridge, Clock or Lamps.
signal house_seen(kind: StringName, place: Vector3)
## A bulb burst somewhere by itself. `seen`: the player stood in its light or had it on screen.
signal bulb_burst(lamp: LightFixture, seen: bool)
## A bullet hit its hunting body. `hits_so_far` counts toward the stagger; 0 means this
## one did not count (it is staggered already, or just got up).
signal entity_shot(point: Vector3, hits_so_far: int)
## Enough hits: it stops where it is for Shot Stagger Seconds.
signal staggered(point: Vector3)
## It comes on again.
signal recovered
## The chase from the well has been asked for: it is about to climb out.
signal well_chase_started(well_place: Vector3)
## It is over the rim and on the grass, and comes for the player.
signal came_out_of_well(place: Vector3)
## A door is being shut in its face, and it goes for that door.
signal well_chase_reached_door(door: Door)
## It hits the shut door, once and hard.
signal door_hit(door: Door)
## Each bang on the door after that. `strength` is 0 to 1.
signal door_banged(door: Door, strength: float)
## It has gone from the door, or the chase was called off. Not sent when it catches the player.
signal well_chase_over
## A hunt has caught the player, but this catch is not a death: they will wake up
## somewhere else. Comes together with `caught`, which looks the same as ever.
signal false_catch_began(place: Vector3)
## They are standing where they wake, still in the dark.
signal woke_elsewhere(place: Vector3)
## It has come to a hiding place it remembers. `step` says how hard it searches there: 2 it
## searches round it, 3 it stops and checks (moving or a light gives the player away), 4 it
## came straight there and opens it (a wardrobe) or stays and watches it (a bed).
signal hiding_place_searched(place: Node3D, step: int)
## The player opened a wardrobe and it stands inside. About 0.6 s later the doors slam.
signal waited_inside(place: Node3D)
## The doors of that wardrobe slam shut. Opened again, it is empty.
signal hiding_door_slammed(place: Node3D)
## Something crashed in a room the player cannot see: in a few seconds what stands in it
## will stand differently. `place` is the middle of that room. For a sound far off.
signal room_crashed(room: Node3D, place: Vector3)
## The room has changed: 1 one thing is off, 2 it is arranged, 3 it is arranged for them.
signal room_changed(room: Node3D, stage: int)
## The player has come into a room that has changed.
signal room_entered_changed(room: Node3D, stage: int)
## The slow one has started toward the player, out of sight, from `place`.
signal slow_one_came(place: Vector3)
## One of its footsteps.
signal slow_one_stepped(place: Vector3)
## A bullet or a blow hit it: it stops for a moment. `health_left` 0 or less means that
## one killed it.
signal slow_one_hit(place: Vector3, health_left: float)
signal slow_one_died(place: Vector3)
## It reached the player: they die.
signal slow_one_caught
signal noticed
signal chasing
## It gave up after a chase.
signal lost
signal faded
signal caught
## The flashlight just drove it back.
signal driven_back
## It reached a closed door and is working on it.
signal door_reached(door: Door)
signal door_opened(door: Door)
## A shut attic hatch is in its way. It pulls it down after as long as a door holds it
## (the hatch's own signals are the sound of that).
signal hatch_reached(hatch: AtticHatch)
## One scratch at a closed door that holds it.
signal door_scratched(door: Door)
## It freezes and shakes: the warning before a lunge.
signal about_to_lunge
## The rush itself.
signal lunged
## The flashlight's beam shows something that is not there: `kind` is Corner (a figure),
## Door, Furniture or Wall.
signal flashlight_lied(kind: StringName, place: Vector3)
## The beam comes back and it is gone.
signal flashlight_lie_missed(kind: StringName, place: Vector3)
## The Crawler goes up a wall here, out of sight, to search from the ceiling.
signal climbed_ceiling(place: Vector3)
## Its nails on the ceiling at `place`, now and then as it moves up there.
signal ceiling_scratched(place: Vector3)
## It let go of the ceiling and landed here, behind the player.
signal dropped_from_ceiling(place: Vector3)
## A slow step of the Tall One on the floorboards.
signal creaked(place: Vector3)
## The Tall One bends down to look under something, and straightens up again.
signal bent_down
signal stood_up
## A lit lamp stops it for a moment while it hunts.
signal held_by_lamp(lamp: LightFixture)
## It blew the bulb of a lamp.
signal lamp_blown(lamp: LightFixture)
## The player stands in the light of this lamp and it draws back into the dark to wait.
signal lamp_standoff_began(lamp: LightFixture)
## That lamp's bulb went: it comes on again. (`lamp_blown` comes with it.)
signal lamp_standoff_broke(lamp: LightFixture)
## The player's mind came back far enough at the lamps: it backs away from here and is
## gone a few seconds later (`lost` and `faded` follow then).
signal backed_away(place: Vector3)

enum State { WAITING, GONE, WANDER, INVESTIGATE, CHASE, SEARCH, CAUGHT }

@export_group("Hiding without a body")
## Shortest and longest time it is nowhere between two places, in seconds.
@export var jump_shortest: float = 4.0
@export var jump_longest: float = 12.0
## It hides at most this far from the player.
@export var haunt_distance: float = 18.0
## Shortest and longest time from one lamp that turns red to the next, in seconds. The player
## has to switch it off (and on again), or its bulb blows.
@export var red_lamp_shortest: float = 120.0
@export var red_lamp_longest: float = 180.0
## Only a lit lamp this close to the player turns red, in metres.
@export var red_lamp_distance: float = 10.0
## Seconds until its bulb blows when the player neither looks at it nor stands in its light.
@export var red_lamp_seconds: float = 30.0
## Seconds of looking straight at a lamp it hides in before the bulb blows.
@export var lamp_look_seconds: float = 9.0
## Standing in that lamp's light without looking, as a part of looking straight at it: 0.5
## takes sanity half as fast and the bulb lasts twice as long. Doing both adds up.
@export_range(0.0, 1.0) var lamp_stand_share: float = 0.5
## The colour a lamp's light turns while it hides in it.
@export var lamp_tint: Color = Color(1.0, 0.08, 0.05)
## How far the light goes toward that colour: 0 not at all, 1 all the way.
@export_range(0.0, 1.0) var lamp_tint_amount: float = 0.85
## Seconds the colour takes to come.
@export var lamp_tint_seconds: float = 1.5
## Seconds of looking at the eyes before they dart off.
@export var eyes_look_seconds: float = 2.5
@export var eyes_stay_seconds: float = 14.0
## The eyes show no nearer to the player than this, in metres, and no further than
## Eyes Most Distance: down a hall, across a big room, through a doorway, outside a window.
## Where there is no dark place that far off in the open, they do not show at all.
@export var eyes_least_distance: float = 16.0
@export var eyes_most_distance: float = 40.0
## The flashlight's beam on them sends them away at once from up to this far, in metres.
## (The beam itself shines 45 m.) A lit house light does the same within its own Reach.
@export var eyes_beam_reach: float = 45.0

@export_group("Copying furniture")
@export var copies_furniture: bool = true
## The scenes it can copy, by file name. A piece has to stand near the player already.
@export var copied_pieces: PackedStringArray = ["dining_chair", "nightstand", "side_table", "floor_lamp", "coat_rack", "cardboard_box", "crate"]
## Shortest and longest time between two copies, in seconds.
@export var copy_shortest: float = 180.0
@export var copy_longest: float = 300.0
## Only while the player has less sanity than this.
@export_range(0.0, 1.0) var copy_sanity_below: float = 0.8
## It goes when the player has left it, or after this many seconds, always unseen.
@export var copy_stay_seconds: float = 150.0
## This far from the middle of the view it has turned to the player, in degrees.
@export var copy_turn_angle: float = 24.0
## Chance that a copy has a hand underneath.
@export_range(0.0, 1.0) var hand_chance: float = 0.75
## The hand comes out when the player is this close, in metres.
@export var hand_distance: float = 1.2
## Seconds it holds the player in place.
@export var hand_hold_seconds: float = 1.0
@export_range(0.0, 1.0) var sanity_lost_when_grabbed: float = 0.15
## Chance that a copy has roaches inside.
@export_range(0.0, 1.0) var roach_chance: float = 0.75
## Seconds on the player's screen before they come out.
@export var roach_look_seconds: float = 6.0
## The most that are out at once.
@export var roach_most: int = 70

@export_group("TV")
@export var uses_tv: bool = true
## Only while the player has less sanity than this.
@export_range(0.0, 1.0) var tv_sanity_below: float = 0.6
## Shortest and longest time from one TV coming on to the next, in seconds.
@export var tv_shortest: float = 600.0
@export var tv_longest: float = 720.0
## A TV on the player's floor is used up to this far away, in metres.
@export var tv_farthest: float = 35.0
## On another floor only when it is this close, so the player can hear it.
@export var tv_hear_distance: float = 9.0
## Chance that the TV scares. Decided once, when it comes on.
@export_range(0.0, 1.0) var tv_scare_chance: float = 0.1
## Added each time the player came to the TV and nothing happened. A scare sets it
## back. 0 keeps the chance the same.
@export_range(0.0, 1.0) var tv_chance_step: float = 0.1
## The scare comes when the player is this close to the screen and faces it, in metres,
## or when they press the switch.
@export var tv_scare_distance: float = 1.0
## The static calms for this long, then the image shows for this long, in seconds.
@export var tv_calm_seconds: float = 0.33
@export var tv_image_seconds: float = 0.5
## It goes off by itself after this many seconds, once the player does not see it.
@export var tv_stay_seconds: float = 90.0
## Lost each second in the light of a TV it switched on.
@export var sanity_lost_by_tv: float = 0.005
@export_range(0.0, 1.0) var sanity_lost_by_tv_scare: float = 0.15

@export_group("Figure")
## Someone who stands at the end of a hall, in a doorway, up the stairs or outside a window.
@export var uses_figure: bool = true
## Only while the player has less sanity than this.
@export_range(0.0, 1.0) var figure_sanity_below: float = 0.7
## Shortest and longest time from one figure to the next, in seconds.
@export var figure_shortest: float = 240.0
@export var figure_longest: float = 480.0
## How far from the player it stands, in metres.
@export var figure_nearest: float = 8.0
@export var figure_farthest: float = 20.0
## It leaves after this many seconds without being looked at.
@export var figure_wait_seconds: float = 20.0
## Seconds it takes to come apart in the light.
@export var figure_dissolve_seconds: float = 0.25
## The flashlight reaches it up to this far away, in metres.
@export var figure_light_reach: float = 25.0
## Chance that it does not go when the flashlight is on it. Decided when it appears.
@export_range(0.0, 1.0) var figure_stay_chance: float = 0.125
## It stays in the light this long, then the flashlight fails for this long, in seconds.
@export var figure_lit_seconds: float = 1.0
@export var figure_black_seconds: float = 0.6
## When the player comes this close in the dark it steps out of sight, in metres.
@export var figure_step_distance: float = 6.0
## Metres per second.
@export var figure_step_speed: float = 3.0
## How much closer it stands, once, after the player looked away, in metres.
@export var figure_closer_metres: float = 2.0
## Chance that, seen outside a window, it soon stands outside the next one too, and how
## many seconds it has for that.
@export_range(0.0, 1.0) var figure_next_window_chance: float = 0.5
@export var figure_next_window_seconds: float = 60.0
## Lost at once when the player first sees it. Looking at it costs the usual on top.
@export_range(0.0, 1.0) var sanity_lost_by_figure: float = 0.05

@export_group("Follower")
## Footsteps behind the player indoors that stop a step after theirs. Stopping is always
## safe; turning round to look may kill. The game never says so.
@export var uses_follower: bool = true
## Only while the player has less sanity than this, and more than the other: with less a
## hunt is too near.
@export_range(0.0, 1.0) var follow_sanity_below: float = 0.75
@export_range(0.0, 1.0) var follow_sanity_above: float = 0.1
## Shortest and longest time from one time to the next, in seconds.
@export var follow_shortest: float = 300.0
@export var follow_longest: float = 600.0
## How long it follows, in seconds.
@export var follow_stay_shortest: float = 20.0
@export var follow_stay_longest: float = 40.0
## How far behind it walks the first time, in metres; how much nearer each time after
## that; and never nearer than this.
@export var follow_distance: float = 5.0
@export var follow_closer_metres: float = 0.5
@export var follow_nearest: float = 2.0
## Seconds its step comes after the player's own.
@export var follow_step_delay: float = 0.12
## When the player runs, its steps are up to this much later still, never the same.
@export var follow_run_unevenness: float = 0.15
## Loudness of its steps when it is at its nearest, 0 to 1.
@export_range(0.0, 1.0) var follow_walk_loudness: float = 0.6
@export_range(0.0, 1.0) var follow_run_loudness: float = 1.0
## From this time on it makes two steps after the player has stopped, not one.
@export var follow_two_steps_from: int = 3
## Seconds after the player crouches or crawls before the board creaks.
@export var follow_creak_seconds: float = 1.2
## It is gone when the player has stood still this long, in seconds.
@export var follow_still_seconds: float = 4.0
## This far round from the direction they walked counts as turning round, in degrees.
@export var follow_turn_angle: float = 120.0
## Chance that turning round kills. Rolled once each time it follows.
@export_range(0.0, 1.0) var follow_kill_chance: float = 0.125
## Seconds it is in the player's face before they are dead.
@export var follow_strike_seconds: float = 0.6
## Lost for each step heard after the player has stopped.
@export_range(0.0, 1.0) var sanity_lost_by_follow_step: float = 0.02
## Lost by turning round when nobody is there.
@export_range(0.0, 1.0) var sanity_lost_by_turning: float = 0.05

@export_group("The house")
## Things in the house act by themselves: doors, a fan, the cellar bulb, the fridge, the
## clock and the lamps. Only what is placed in the level, never during a hunt, never a
## locked door or a door of the story, and never a door near the player.
@export var uses_house: bool = true
## Only while the player has less sanity than this.
@export_range(0.0, 1.0) var house_sanity_below: float = 0.85
## Shortest and longest time from one thing to the next, in seconds.
@export var house_shortest: float = 120.0
@export var house_longest: float = 300.0
## With no sanity left the waits are this much of their length; in between, in between.
@export_range(0.05, 1.0) var house_fastest: float = 0.4
## The clock that strikes thirteen and the lamps that go out come only below this.
@export_range(0.0, 1.0) var house_big_sanity_below: float = 0.5
## Lost when the player sees one of these happen. Finding it afterwards costs nothing.
@export_range(0.0, 1.0) var sanity_lost_by_house: float = 0.02
## Names of doors, lamps, fans, fridges and clocks it never touches. The group
## house_leaves_alone does the same.
@export var house_leaves_alone: PackedStringArray = []
## A door it moves is at least this far from the player, in metres (never under 3), and
## one that opens by itself at most this far.
@export var house_door_nearest: float = 6.0
@export var house_door_farthest: float = 22.0
## How far a door opens by itself, in degrees, and how fast, in degrees a second.
@export var house_door_ajar_degrees: float = 35.0
@export var house_door_slow_speed: float = 12.0
## How far a door the player shut stands open when they come back, in degrees.
@export var house_found_open_degrees: float = 75.0
## A door that shuts by itself is at most this far away, and this fast, in degrees a second.
@export var house_shut_farthest: float = 28.0
@export var house_shut_speed: float = 240.0
## Seconds a fan turns the other way after it has stopped.
@export var house_fan_back_seconds: float = 20.0
## How far the cellar bulb swings out, in degrees, and how near the player must be, in metres.
@export var house_bulb_push: float = 25.0
@export var house_bulb_distance: float = 12.0
## The fridge that opens is at most this far away, in metres, and out of sight.
@export var house_fridge_farthest: float = 30.0
## The clock that strikes thirteen is at most this far away, in metres.
@export var house_clock_distance: float = 30.0
## Lamps that go out: how many at most, how far away at most, the seconds from one to
## the next, and the seconds they stay dark.
@export var house_lamps_most: int = 5
@export var house_lamps_farthest: float = 25.0
@export var house_lamp_seconds: float = 0.9
@export var house_lamps_dark_seconds: float = 12.0

@export_group("Bulbs burst")
## Every now and then a working bulb bursts somewhere in the house by itself, whatever
## the player does and whatever their sanity. It is blown for good, until the player puts
## a new bulb in (the light's own doing). Never in a hunt, never the lamp it hides in, never a
## TV or a fridge, never what the house leaves alone, and never the last working bulb on
## a floor. Off with Can Haunt, like everything without a body.
@export var uses_bulb_bursts: bool = true
## Shortest and longest time from one bulb to the next, in seconds. The time does not
## go by during a hunt.
@export var bulb_burst_least_seconds: float = 360.0
@export var bulb_burst_most_seconds: float = 600.0
## How often it is a bulb whose light the player stands in, when there is one. The others
## burst where the player cannot see them.
@export_range(0.0, 1.0, 0.05) var bulb_burst_near_chance: float = 0.25
## Heights that part the floors of the house, in metres, lowest first: a light below the
## first is on the lowest floor (the cellar), and so on up. Each floor keeps one bulb.
@export var bulb_floor_tops: PackedFloat32Array = [-0.05, 4.65]

@export_group("Putting lights out")
## It wants the player in the dark: it switches lights off by itself, or bursts one. Sooner
## with more rooms lit, the longer the player stays in the light of one room, and with less
## sanity. Off with Can Haunt, and never in a hunt.
@export var uses_lights_out: bool = true
## Seconds from one to the next with one room lit, just passing through, at full sanity.
@export var lights_out_seconds: float = 180.0
## Never sooner after the last than this, in seconds.
@export var lights_out_fastest: float = 30.0
## How much faster it goes for each further lit room: 0.35 is 35% each.
@export_range(0.0, 2.0) var lights_out_per_room: float = 0.35
## Staying this long in the light of one room makes it twice as fast, in seconds.
@export var lights_out_stay_seconds: float = 120.0
## How many times as fast it goes when sanity is gone.
@export_range(1.0, 5.0) var lights_out_sanity_haste: float = 2.0
## How often it is a light the player stands in, once they have stayed that long.
@export_range(0.0, 1.0) var lights_out_near_chance: float = 0.6
## How often the bulb bursts instead of being switched off.
@export_range(0.0, 1.0) var lights_out_burst_chance: float = 0.2

@export_group("Changed rooms")
## Every few minutes something crashes in a room the player is not in and cannot see into,
## and a few seconds later, still unseen, what stands in that room stands differently:
## neat, nothing broken, but changed. A room is a child of the level's node Rooms. It stays
## changed, through a death too, and can only get worse. Never in a hunt; off with Can
## Haunt and with Uses House, like everything the house does.
@export var uses_changed_rooms: bool = true
## Shortest and longest time from one room to the next, in seconds. The time does not go
## by during a hunt.
@export var room_change_least_seconds: float = 240.0
@export var room_change_most_seconds: float = 420.0
## Seconds from the crash (the signal room_crashed) to the change.
@export_range(0.0, 30.0, 0.5, "suffix:s") var room_crash_seconds: float = 4.0
## Sanity at or below which a room changes at all: one thing is off (a picture hangs
## crooked, a drawer stands open or a chair is turned round).
@export_range(0.0, 1.0, 0.05) var room_first_sanity: float = 0.85
## At or below this the room is arranged: every drawer and small door open, the chairs in
## a row against a wall, every picture crooked the same way.
@export_range(0.0, 1.0, 0.05) var room_second_sanity: float = 0.6
## At or below this it is arranged for the player: everything that can be moved stands
## along the walls, and the chairs face the way they come in, and turn to them unseen.
@export_range(0.0, 1.0, 0.05) var room_third_sanity: float = 0.35
## The scenes that count as chairs, by file name.
@export var room_chairs: PackedStringArray = ["dining_chair", "armchair", "kids_chair", "office_chair", "bar_stool", "piano_stool", "covered_chair"]
## The other scenes that may be moved to a wall. Never one with something standing on it.
@export var room_movables: PackedStringArray = ["side_table", "coffee_table", "round_table", "kids_table", "house_plant", "trash_can", "laundry_basket", "hall_bench", "bed_bench", "toy_chest", "cardboard_box", "crate"]
## The scenes that hang on a wall and can hang crooked.
@export var room_pictures: PackedStringArray = ["picture_landscape", "picture_portrait", "wall_mirror"]
## How crooked a picture hangs.
@export_range(1.0, 30.0, 0.5, "degrees") var room_picture_tilt: float = 6.0
## Space between two pieces put side by side against a wall.
@export_range(0.0, 1.0, 0.01, "suffix:m") var room_chair_gap: float = 0.12
## Nothing is put nearer than this to the middle of a door.
@export_range(0.5, 4.0, 0.1, "suffix:m") var room_door_clearance: float = 1.4
## The player has to be this far outside the room's walls for it to change.
@export_range(0.0, 10.0, 0.1, "suffix:m") var room_keep_away: float = 1.5
## In a room arranged for them, a chair turns to the player once it is this far from the
## middle of their view (off the screen), and no oftener than every so many seconds.
@export_range(40.0, 180.0, 1.0, "degrees") var room_chair_turn_angle: float = 80.0
@export_range(0.1, 10.0, 0.1, "suffix:s") var room_chair_turn_seconds: float = 0.8
## How far into a changed room the player has to come for the slow one to be rolled for:
## this far past where they came in, or to the middle of a smaller room.
@export_range(0.5, 10.0, 0.1, "suffix:m") var room_deep_distance: float = 3.0

@export_group("The flashlight lies")
## Below a certain sanity the beam now and then shows on one pass something that is not
## there on the next: a figure in a corner, a door that looks shut when it is open (or open
## when it is shut), a piece of furniture, a blank wall across a hall. Only a look: nothing
## solid, no real door moves, never before something real. It comes and goes outside the
## beam; a beam held still on it fails for a moment and it is gone. Never in a hunt or
## with another trick on. Off with Can Haunt.
@export var uses_flashlight_lies: bool = true
@export_range(0.0, 1.0, 0.05) var lie_sanity_below: float = 0.6
## Seconds from one to the next: the longest just below that sanity, the shortest with none left.
@export var lie_shortest: float = 180.0
@export var lie_longest: float = 300.0
## Never nearer to the player than this; it goes when they come this near.
@export_range(1.0, 15.0, 0.1, "suffix:m") var lie_nearest: float = 3.0
## Lost once, when the player looks back and it is gone.
@export_range(0.0, 1.0) var sanity_lost_by_lie: float = 0.05
## The furniture it shows, by file name. The level must have one of them somewhere.
@export var lie_pieces: PackedStringArray = ["dining_chair", "armchair", "side_table", "coat_rack", "kids_chair", "covered_chair"]

@export_group("The slow one")
## Now and then, when the player has come well into a changed room, something starts
## toward them from outside that room, out of sight, and walks. It opens doors, no light
## holds it, it never gives up, and reaching the player it kills them (always a real
## death). It takes a dozen bullets. While it is about nothing else of the entity happens, and
## the dark costs no sanity. Off with Can Hunt: it is a body.
@export var uses_slow_one: bool = true
## How often it comes, by how far the room has changed: 1 in 25, 1 in 10, 1 in 6.
@export_range(0.0, 1.0, 0.001) var slow_one_chance_first: float = 0.04
@export_range(0.0, 1.0, 0.001) var slow_one_chance_second: float = 0.1
@export_range(0.0, 1.0, 0.001) var slow_one_chance_third: float = 0.167
## Never in the first so many seconds of the game (time played, over every death).
@export var slow_one_first_seconds: float = 600.0
## Never again within so many seconds of play after one has come.
@export var slow_one_wait_seconds: float = 1200.0
## It starts this far off, by the way it has to walk.
@export_range(1.0, 60.0, 0.5, "suffix:m") var slow_one_nearest: float = 8.0
@export_range(1.0, 60.0, 0.5, "suffix:m") var slow_one_farthest: float = 15.0
@export_range(0.2, 10.0, 0.05, "suffix:m/s") var slow_one_speed: float = 0.6
## Seconds a closed door holds it before it opens it.
@export_range(0.0, 20.0, 0.1, "suffix:s") var slow_one_door_seconds: float = 3.0
## What it takes to bring it down: a bullet takes 1 (a blow from a weapon in the hand what
## that weapon says), and how long each bullet stops it where it is. It never staggers.
@export_range(1.0, 100.0, 0.5) var slow_one_health: float = 12.0
@export_range(0.0, 3.0, 0.05, "suffix:s") var slow_one_hit_stops_seconds: float = 0.3
## How long a blow holds it where it stands. The bat swings once in 2 s at best: held for
## less than that, it comes nearer with every swing and reaches a player who stands still.
@export_range(0.0, 5.0, 0.05, "suffix:s") var slow_one_blow_stops_seconds: float = 2.0
@export_range(0.3, 2.0, 0.05, "suffix:m") var slow_one_catch_distance: float = 0.85

@export_group("Sanity (1 is steady, 0 is gone)")
## Lost each second while looking straight at it.
@export var sanity_lost_looking: float = 0.045
@export var sanity_lost_when_lamp_blows: float = 0.12
## Lost each second without any light. The flashlight stops this, but gives nothing back.
@export var sanity_lost_in_dark: float = 0.003
## Regained each second in the light of a lit lamp, while not looking at it.
@export var sanity_regained_in_light: float = 0.004
## What the player has left after getting away from a hunt.
@export_range(0.05, 1.0) var sanity_after_hunt: float = 0.6

@export_group("Outside")
## While the player is outside it watches them from cover: tree trunks, the tall grass, the
## corners of buildings. It comes nearer only where they cannot see it, and reaching a
## player in the open it kills them. Off: nothing of it outside (Stalk Now still works).
@export var uses_stalker: bool = true
## Shortest and longest time the player is outside before it comes, and from one time to
## the next, in seconds.
@export var stalk_shortest: float = 20.0
@export var stalk_longest: float = 50.0
## It starts this far from the player, in cover that hides it.
@export var stalk_start_nearest: float = 40.0
@export var stalk_start_farthest: float = 60.0
## Metres per second from cover to cover. It only moves while the player cannot see it.
@export var stalk_speed: float = 3.0
## The longest way from one cover to the next, in metres (twice that where there is nothing
## nearer), and how much nearer to the player the next one has to be at least.
@export var stalk_hop_farthest: float = 30.0
@export var stalk_step_least: float = 3.0
## Shortest and longest time it stays in one cover, in seconds.
@export var stalk_pause_shortest: float = 2.0
@export var stalk_pause_longest: float = 6.0
## Chance in each cover that it lets itself be seen: leans out, stands by the trunk, or
## raises its head over the grass. And for how long, in seconds.
@export_range(0.0, 1.0) var stalk_show_chance: float = 0.4
@export var stalk_show_seconds: float = 6.0
## Further away than this the player cannot make it out in the dark.
@export var stalk_sight_distance: float = 55.0
## Degrees past the edge of the screen that still count as seen, when it wants to move.
@export var stalk_view_margin: float = 12.0
## Spotted: the player has it within this many degrees of the middle of the screen for
## this long.
@export var stalk_spot_angle: float = 35.0
@export var stalk_spot_seconds: float = 0.4
## Seconds it stays after being spotted, before it slips back.
@export var stalk_stay_seconds: float = 1.0
## Metres per second back into cover, and how far away that cover may be. With nothing
## there, it sinks into the ground in this many seconds.
@export var stalk_slip_speed: float = 4.0
@export var stalk_slip_farthest: float = 8.0
@export var stalk_sink_seconds: float = 0.5
## Shortest and longest time after slipping back before it starts again, further off and
## from another side.
@export var stalk_back_shortest: float = 8.0
@export var stalk_back_longest: float = 20.0
## The first time it comes this near and goes again. Each time it is not spotted it comes
## this much nearer; spotted, it keeps one step further off again.
@export var stalk_first_reach: float = 22.0
@export var stalk_closer_metres: float = 7.0
## Allowed this near to a player in the open, beside or behind them, it kills.
@export var stalk_strike_distance: float = 2.0
## Seconds before it gives up a time that leads nowhere, and seconds it waits in cover
## while the player keeps looking at where it wants to go next. Then it goes, and the next
## time it starts somewhere else.
@export var stalk_give_up_seconds: float = 150.0
@export var stalk_stuck_seconds: float = 12.0
## In the tall grass, or this near to a building, the player is not in the open: there it
## does not kill by reaching them. It begins a hunt from cover this near instead.
@export var stalk_hunts_from_cover: bool = true
@export var stalk_close_cover: float = 10.0
@export var stalk_hunt_distance: float = 14.0
## Chance that what comes is only a decoy: a post where no post was. It does nothing and
## goes when the player has looked at it and away again, or after so many seconds.
@export_range(0.0, 1.0) var stalk_decoy_chance: float = 0.2
@export var stalk_decoy_nearest: float = 18.0
@export var stalk_decoy_farthest: float = 40.0
@export var stalk_decoy_seconds: float = 60.0
## Sanity lost per second while it is somewhere the player could see it, and while they
## look at it.
@export_range(0.0, 1.0) var sanity_lost_by_stalker: float = 0.004
@export_range(0.0, 1.0) var sanity_lost_by_seeing_stalker: float = 0.03

@export_group("Coming and going")
## Off: presence only. It still haunts and wears down sanity, but never hunts by
## itself, even when sanity is gone. Turning it off ends a hunt. take_form() still works.
@export var can_hunt: bool = true:
	set(value):
		can_hunt = value
		if not can_hunt and is_node_ready():
			fade_away()
## Off: nothing of it while it has no body. No lamps, eyes, copied furniture, TV,
## figure, follower, house joining in or watcher outside, and no sanity lost to them or to the dark. Whatever shows goes at once. A hunt is not touched:
## that is Can Hunt. Turning it on again starts all the waits from the beginning.
@export var can_haunt: bool = true:
	set(value):
		if value == can_haunt:
			return
		can_haunt = value
		if _player == null:
			# Not started yet: _haunt() looks at it from the first moment.
			return
		if can_haunt:
			_presence.start_afresh()
			_tv.start_afresh()
			_figure.start_afresh()
			_follower.start_afresh()
			_house.start_afresh()
			_stalker.start_afresh()
		else:
			_presence.vanish()
			_tv.vanish()
			_figure.vanish()
			_follower.vanish()
			_house.vanish()
			_stalker.vanish()
			_bulbs.forget()
			_lights_out.forget()
			_changed_rooms.forget()
			_hiding.vanish()
			_lies.vanish()
## Seconds after the level starts before it can take form, even if sanity is gone.
@export var first_form_seconds: float = 15.0
## Seconds before it can take form again after it loses the player.
@export var gone_seconds: float = 30.0
## It takes form at least this far from the player, always out of sight.
@export var form_nearest: float = 9.0
@export var form_farthest: float = 26.0
## Seconds it wanders without noticing anything before it fades again.
@export var wander_seconds: float = 120.0

@export_group("Changing form in a hunt")
## While it searches or wanders, never in a chase, and only where the player cannot
## see it, it may turn into another form that is on. Not while Only Form is set.
@export var changes_form: bool = true
## Shortest and longest time without chasing before it changes, in seconds.
@export var change_shortest: float = 6.0
@export var change_longest: float = 14.0

@export_group("Sight")
## How wide it sees, in degrees.
@export var sight_angle: float = 150.0
## This close it senses the player on any side, if nothing is in between.
@export var close_sense: float = 2.0
## Seconds in plain view before it is sure and gives chase.
@export var notice_seconds: float = 0.8

@export_group("Light")
## How near the middle of the beam it has to be, in degrees.
@export var light_angle: float = 20.0
## It tries to come round to the unlit side, keeping about this far away.
@export var light_circle_distance: float = 6.0
## Seconds out of the light before it dares to come again.
@export var light_fear_seconds: float = 1.5
## Below this charge the light is too weak to stop it.
@export_range(0.0, 1.0) var light_weakest_charge: float = 0.08

@export_group("House lamps")
## Lit lamps this close to it flicker, in metres.
@export var lamp_flicker_distance: float = 9.0
## Lamps this close go out while it passes, and stay off until the player
## switches them on, which works again when it has left.
@export var lamp_out_distance: float = 3.5
## While it hunts, the light of a lamp stops it this far from the lamp.
@export var lamp_hold_distance: float = 4.0
## Seconds a lamp can hold it before the bulb blows for good. 0 never holds it.
@export var lamp_hold_seconds: float = 4.0
## Chance that a lamp it comes near in a hunt blows even without holding it.
@export_range(0.0, 1.0) var lamp_pop_chance: float = 0.3

@export_group("Hiding and catching")
## It still knows where the player went this long after losing sight,
## so hiding in front of it does not help.
@export var memory_seconds: float = 1.5
## How far from the place it lost the player it searches, in metres.
@export var search_distance: float = 7.0
## Fade to black and start the level again when caught. Turn this off once there
## is a real death screen on the `caught` signal.
@export var restart_when_caught: bool = true

@export_group("Hiding memory")
## It remembers where the player hid in a hunt (in a wardrobe, under a bed) and searches a
## place harder each time it is used. Off: it searches as if it remembered nothing, nothing
## new is remembered, and it never waits inside a wardrobe.
@export var uses_hiding_memory: bool = true
## Hiding counts when it looks for the player, or is this near, in metres. Once per hunt.
@export var hiding_counts_within: float = 10.0
## It goes to a place it remembers when that is at most this far to walk, in metres.
@export var hiding_reach: float = 16.0
## A place used this often is used too often: it goes straight there and opens it, there are
## scratch marks inside the wardrobe, and without a hunt it may wait inside. 3 means from the 4th time.
@export_range(1, 10) var hiding_often_times: int = 3
## It never counts more times than this, so a place can always be forgotten again.
@export_range(1, 20) var hiding_most_times: int = 5
## Seconds it stops at a place to check it (the 3rd time). Moving, or a light, gives the player away.
@export var hiding_check_seconds: float = 3.0
## Seconds it stays at a bed used too often. Lying still without a light still saves the player.
@export var hiding_bed_stay_seconds: float = 10.0
## Seconds from opening a wardrobe to finding who is in it.
@export var hiding_open_seconds: float = 0.8
## Chance that it already waits inside a wardrobe used too often, rolled each time the
## player walks up to it while no hunt is on.
@export_range(0.0, 1.0, 0.01) var hiding_wait_chance: float = 0.2
## Walking up to it means coming this near, in metres.
@export var hiding_wait_near: float = 3.5
## Seconds it is seen inside before the doors slam, and how fast they slam, in degrees a second.
@export var hiding_wait_show_seconds: float = 0.6
@export var hiding_slam_speed: float = 700.0
## Seconds before it can wait inside again.
@export var hiding_wait_again_seconds: float = 300.0
## Lost when it was inside. It never kills.
@export_range(0.0, 1.0) var sanity_lost_by_waiting: float = 0.2

@export_group("Shadow smoke")
## Dark smoke swirls around its hunting body and trails behind it, and round the figure
## that stands in the house. No light comes from it: in the dark it is not seen, in the
## flashlight it is a darker, torn shape. Sizes are on each form. Off: none of it.
@export var uses_shadow: bool = true

@export_group("Lamp stand-off")
## A player who stands in the light of a lit house light while it hunts is safe for a
## moment: it draws back into the dark beyond the light and waits, the lamp flickers
## faster and faster, and the bulb blows. Meanwhile their sanity comes back, and with
## enough of it back it backs away and is gone. Off: a lamp only holds it for Lamp Hold
## Seconds when it comes within Lamp Hold Distance, as before, and gives nothing back.
@export var uses_lamp_standoff: bool = true
## Seconds a fresh bulb lasts while it waits. A bulb worn by an earlier hunt has less.
## With Standoff Regain this decides how many lamps it takes: a fresh lamp gives back
## seconds times regain (12 x 0.02 = 24%), and it takes Standoff Threshold (40%). So two
## fresh lamps as set; for three, 8 seconds here, or 0.014 a second there.
@export var standoff_lamp_seconds: float = 12.0
## Sanity that comes back each second while it waits, and only then. Looking at it
## while it waits takes sanity instead (Sanity Lost Looking).
@export_range(0.0, 0.2, 0.001) var standoff_regain: float = 0.02
## With this much sanity back it backs away. A hunt that began with sanity left (a story
## moment) still takes as much waiting as one that began with none.
@export_range(0.05, 1.0, 0.01) var standoff_threshold: float = 0.4
## Seconds it backs away into the dark before it is gone.
@export var standoff_leave_seconds: float = 4.0
## How far past the reach of the lamp's light it waits, in metres.
@export var standoff_distance: float = 1.5

@export_group("Shot")
## Off: bullets go through its hunting body as if it were not there.
@export var can_be_shot: bool = true
## Hits within Shot Window Seconds that stagger it. A form can ask for more or fewer
## (Hits Needed Times on the form). It is never hurt for good and a hunt never ends by it.
@export_range(1, 20) var shot_hits_needed: int = 3
## A hit older than this is forgotten.
@export var shot_window_seconds: float = 6.0
## Seconds it stays where it is once staggered. It cannot catch, lunge or open doors then.
@export var shot_stagger_seconds: float = 5.0
## Seconds after it comes on again in which hits do not count, so it cannot be held for ever.
@export var shot_immune_seconds: float = 8.0
## A hit that does not stagger it slows it for this long, so the hit shows.
@export var shot_flinch_seconds: float = 0.25
## Its speed in that time, times the normal speed.
@export_range(0.0, 1.0) var shot_flinch_slowdown: float = 0.3
## On: a hit on a form that has not found the player yet makes it come for them.
@export var shot_starts_chase: bool = true

@export_group("Well chase")
## The form that climbs out of the well: the name of a node under Forms.
@export var well_chase_form: StringName = &"Crawler"
## Seconds it takes to climb out. That is the player's head start.
@export var well_chase_climb_seconds: float = 2.5
## How far behind a running player it keeps at the start of the run, in metres.
@export var well_chase_gap_at_start: float = 7.0
## And how far behind as they reach the door: near enough to be seen when they turn round.
@export var well_chase_gap_at_door: float = 5.0
## It never comes slower than this (m/s), so someone who walks or stops is caught.
@export var well_chase_slowest: float = 2.7
## And never faster than this, however far ahead the player gets.
@export var well_chase_fastest: float = 4.6
## Seconds a player can stay outside before it closes in on them whatever they do. Long
## enough to run round the house to the farthest door.
@export var well_chase_longest_seconds: float = 45.0
## It also waits at least this many times a sprint from the well to the door, so a well
## far out in the field still leaves time to make it.
@export_range(0.0, 3.0, 0.05) var well_chase_longest_times: float = 1.4
## Seconds the player has to shut the door once they are through it. Then it is at the door.
@export var well_chase_door_seconds: float = 2.2
## How fast it covers the last bit to a door that is shutting (m/s).
@export var well_chase_rush_speed: float = 6.0
## Seconds it bangs on the shut door before it goes.
@export var well_chase_bang_seconds: float = 8.0
## Seconds between two bangs, give or take a third.
@export var well_chase_bang_gap: float = 0.9
## How hard the first and the last bang are, 0 to 1.
@export_range(0.0, 1.0) var well_chase_bang_first: float = 1.0
@export_range(0.0, 1.0) var well_chase_bang_last: float = 0.4
## Seconds after it has gone in which nothing of the entity shows at all.
@export var well_chase_quiet_seconds: float = 60.0
## The doors of the house that lead outside, by node name. Empty: the doors on the
## ground with Outside in their name.
@export var well_chase_doors: Array[StringName] = []

@export_group("False catch")
## Now and then a hunt that catches the player does not kill them: black as for a death,
## then they wake up alone somewhere else in the house. Off for a part of the story that
## must not have it; a node in the group no_false_catch_here does the same.
@export var uses_false_catch: bool = true
## The chance that a catch by a hunt is a false one.
@export_range(0.0, 1.0, 0.01) var false_catch_chance: float = 1.0 / 6.0
## Seconds at least between two of them.
@export var false_catch_least_seconds: float = 3600.0
## Seconds the black lasts longer than for a real death.
@export var false_catch_extra_seconds: float = 2.0
## Sanity they wake with, 0 to 1. Lower than that already stays as it is.
@export_range(0.0, 1.0, 0.01) var false_catch_sanity: float = 0.4
## How far they wake from where they were caught at least, in metres of walking.
@export var false_catch_least_metres: float = 12.0
## Doors this near to where they wake stand open, in metres. Never locked ones or the
## story's.
@export var false_catch_door_distance: float = 6.0
## Seconds after waking in which nothing of the entity shows at all.
@export var false_catch_quiet_seconds: float = 45.0

@export_group("Testing")
## Shows on screen what it is doing, where it hides and how much sanity is left.
@export var show_state: bool = false
## Always takes this form: the name of a node under Forms, such as Crawler. Empty
## picks one by chance.
@export var only_form: StringName = &""
## Tick it while the game runs (Scene dock, Remote) to make it take form at once.
@export var take_form_now: bool = false:
	set(value):
		if value:
			take_form()
## The lie Lie Now asks for: Corner, Door, Furniture or Wall; empty takes any.
@export var lie_kind_now: StringName = &""
## Tick it while the game runs: the flashlight lies as soon as there is a place for it and
## the beam is not on that.
@export var lie_now: bool = false:
	set(value):
		if value:
			lie(lie_kind_now)
## Tick it while the game runs and the Crawler wanders or searches: it goes up onto the
## ceiling as soon as it finds a wall out of the player's sight, whatever the chance.
@export var ceiling_now: bool = false:
	set(value):
		if value and is_searching():
			_ceiling.ask()
## Tick it while the game runs to make it copy a piece of furniture near the player, as
## soon as they look away.
@export var copy_furniture_now: bool = false:
	set(value):
		if value:
			copy_furniture()
## Tick it while the game runs to make a TV come on as soon as the player looks away from
## it, with the scare certain.
@export var tv_scare_now: bool = false:
	set(value):
		if value:
			scare_with_tv()
## Tick it while the game runs to make the figure appear as soon as there is a place for
## it that the player does not see.
@export var figure_now: bool = false:
	set(value):
		if value:
			show_figure()
## The same, but this one stays in the light until the flashlight fails.
@export var staying_figure_now: bool = false:
	set(value):
		if value:
			show_figure(true)
## Tick it while the game runs to be followed as soon as you walk indoors.
@export var follow_now: bool = false:
	set(value):
		if value:
			follow_player()
## The same, but this time turning round certainly kills.
@export var follow_and_kill_now: bool = false:
	set(value):
		if value:
			follow_player(true)
## Tick it while the game runs to make something in the house act as soon as it can.
## House Kind Now picks which: DoorOpens, DoorFoundOpen, DoorShuts, Fan, Bulb, Fridge,
## Clock or Lamps. Empty takes any.
@export var house_now: bool = false:
	set(value):
		if value:
			stir_house(house_kind_now)
@export var house_kind_now: StringName = &""
## Tick it while the game runs: the wardrobe or bed nearest to you (within 6 m) counts as
## used Remember Place Times times.
@export var remember_place_now: bool = false:
	set(value):
		if value and _player != null:
			remember_hiding_place(_hiding.nearest_place(6.0), remember_place_times)
@export_range(0, 10) var remember_place_times: int = 3
## Tick it while the game runs: it stands inside the next wardrobe you open.
@export var wait_inside_next: bool = false:
	set(value):
		if value and can_haunt:
			_hiding.wait_inside_next()
## Tick it while the game runs to make a bulb burst somewhere as soon as it may.
@export var burst_bulb_now: bool = false:
	set(value):
		if value:
			burst_bulb()
## Tick it while the game runs: a room you cannot see into changes as soon as one can.
## Change Room Stage Now says how far (1, 2 or 3); 0 takes what your sanity gives, at
## least 1.
@export var change_room_now: bool = false:
	set(value):
		if value:
			change_room(change_room_stage_now)
@export_range(0, 3) var change_room_stage_now: int = 0
## Tick it while the game runs: the slow one comes as soon as it can start out of sight,
## whatever the chance and the times.
@export var slow_one_now: bool = false:
	set(value):
		if value:
			send_slow_one()
## Tick it while the game runs to make its hunting body back away and go, as when you
## have won at the lamps.
@export var back_away_now: bool = false:
	set(value):
		if value:
			back_away()
## Tick it while the game runs to stagger its hunting body now, as enough hits would.
@export var stagger_now: bool = false:
	set(value):
		if value:
			stagger()
## Tick it to make the next catch by a hunt a false one, whatever the chance and the wait.
@export var false_catch_next: bool = false
## Tick it while the game runs to make it climb out of the well and chase you to the house.
@export var chase_from_well_now: bool = false:
	set(value):
		if value:
			chase_from_well()
## Tick it while the game runs to be watched as soon as you are outside.
@export var stalk_now: bool = false:
	set(value):
		if value:
			stalk_player()
## The same, but this time it comes all the way: in the open it kills unless you spot it.
@export var stalk_and_reach_now: bool = false:
	set(value):
		if value:
			stalk_player(true)

var state: State = State.WAITING
## The form it hunts in, or hunted in last.
var form: EntityForm
## True while it has a body and can catch the player.
var is_physical: bool = false
var is_lit: bool = false
var is_held_by_lamp: bool = false
## True while it waits in the dark at a lamp the player stands at, or is backing away.
var is_standing_off: bool = false

var _player: PlayerController
var _body: EntityBody
var _state_time: float = 0.0
var _must_form: bool = false
var _asked_form: StringName = &""
var _asked_spot: Vector3 = Vector3.INF
var _change_left: float = 0.0
var _awareness: float = 0.0
var _last_seen: Vector3 = Vector3.ZERO
var _unseen_time: float = 0.0
var _was_chasing: bool = false
var _saw_player_hide: bool = false
var _went_straight: bool = false
var _look_left: float = 0.0
var _fear_left: float = 0.0
var _retreat_left: float = 0.0
var _retreat_point: Vector3 = Vector3.ZERO
var _hit_ages: Array[float] = []
## What each of those hits counts for: a bullet 1, a blow what its weapon says.
var _hit_strengths: Array[float] = []
var _stagger_left: float = 0.0
var _catch_is_false: bool = false
var _immune_left: float = 0.0
var _flinch_left: float = 0.0
var _bow: float = 0.0

@onready var _navigation: EntityNavigation = $Navigation
@onready var _mover: EntityMover = $Mover
@onready var _senses: EntitySenses = $Senses
@onready var _lamps: EntityLamps = $Lamps
@onready var _mind: EntityMind = $Mind
@onready var _presence: EntityPresence = $Presence
@onready var _tv: EntityTv = $Tv
@onready var _figure: EntityFigure = $Figure
@onready var _follower: EntityFollower = $Follower
@onready var _house: EntityHouse = $House
@onready var _stalker: EntityStalker = $Stalker
@onready var _forms: Node = $Forms
@onready var _hit: EntityHit = $Hit
@onready var _well: EntityWellChase = $WellChase
@onready var _false: EntityFalseCatch = $FalseCatch
@onready var _hiding: EntityHiding = $Hiding
@onready var _standoff: EntityStandoff = $Standoff
@onready var _bulbs: EntityBulbs = $Bulbs
@onready var _lights_out: EntityLightsOut = $LightsOut
@onready var _changed_rooms: EntityRooms = $ChangedRooms
@onready var _slow: EntitySlow = $SlowOne
@onready var _ceiling: EntityCeiling = $Ceiling
@onready var _lies: EntityLies = $Lies
@onready var _shadow: EntityShadow = $Shadow
@onready var _state_label: Label = $Screen/State
@onready var _black: ColorRect = $Screen/Black


func _ready() -> void:
	_state_label.visible = show_state
	_black.color.a = 0.0
	_use_form(_forms.get_child(0) as EntityForm)
	_mover.setup(self, _navigation)
	_navigation.rebuilt.connect(_mover.look_again)
	_mover.door_reached.connect(func(door: Door) -> void:
		if not form.silent:
			door_reached.emit(door))
	_mover.door_opened.connect(func(door: Door) -> void:
		if not form.silent:
			door_opened.emit(door))
	_mover.hatch_reached.connect(hatch_reached.emit)
	_lamps.lamp_blown.connect(lamp_blown.emit)
	_presence.lamp_blown.connect(lamp_blown.emit)
	_presence.jumped.connect(jumped.emit)
	_presence.seen.connect(seen.emit)
	_presence.shuffled.connect(shuffled.emit)
	_presence.eyes_lit.connect(eyes_lit.emit)
	_mind.slipped.connect(mind_slipped.emit)
	_presence.mimic.appeared.connect(copy_appeared.emit)
	_presence.mimic.turned.connect(copy_turned.emit)
	_presence.mimic.hand_reached.connect(hand_reached.emit)
	_presence.mimic.hand_grabbed.connect(hand_grabbed.emit)
	_presence.mimic.hand_let_go.connect(hand_let_go.emit)
	_presence.mimic.roaches_started.connect(roaches_started.emit)
	_presence.mimic.gone.connect(copy_gone.emit)
	_tv.came_on.connect(tv_came_on.emit)
	_tv.calming.connect(tv_calming.emit)
	_tv.scared.connect(tv_scared.emit)
	_tv.died.connect(tv_died.emit)
	_figure.appeared.connect(figure_appeared.emit)
	_figure.seen.connect(figure_seen.emit)
	_figure.moved_closer.connect(figure_moved_closer.emit)
	_figure.stayed.connect(figure_stayed.emit)
	_figure.gone.connect(figure_gone.emit)
	_follower.stepped.connect(follower_stepped.emit)
	_follower.creaked.connect(follower_creaked.emit)
	_follower.gone.connect(follower_gone.emit)
	_follower.struck.connect(follower_struck.emit)
	_house.door_opened.connect(house_door_opened.emit)
	_house.door_found_open.connect(house_door_found_open.emit)
	_house.door_shut.connect(house_door_shut.emit)
	_house.fan_stopped.connect(house_fan_stopped.emit)
	_house.fan_turned_back.connect(house_fan_turned_back.emit)
	_house.bulb_swung.connect(house_bulb_swung.emit)
	_house.fridge_opened.connect(house_fridge_opened.emit)
	_house.clock_struck_thirteen.connect(house_clock_struck_thirteen.emit)
	_house.lamp_went_out.connect(house_lamp_went_out.emit)
	_house.lamps_came_back.connect(house_lamps_came_back.emit)
	_house.seen.connect(house_seen.emit)
	_bulbs.burst.connect(bulb_burst.emit)
	_lights_out.switched_off.connect(light_switched_off.emit)
	_stalker.appeared.connect(stalker_appeared.emit)
	_stalker.moved.connect(stalker_moved.emit)
	_stalker.spotted.connect(stalker_spotted.emit)
	_stalker.slipped_back.connect(stalker_slipped_back.emit)
	_stalker.grass_parted.connect(stalker_grass_parted.emit)
	_stalker.struck.connect(stalker_struck.emit)
	_stalker.gone.connect(stalker_gone.emit)
	_hit.shot.connect(take_shot)
	_hit.struck.connect(take_blow)
	_well.started.connect(well_chase_started.emit)
	_well.came_out.connect(came_out_of_well.emit)
	_well.reached_door.connect(well_chase_reached_door.emit)
	_well.door_hit.connect(door_hit.emit)
	_well.door_banged.connect(door_banged.emit)
	_well.over.connect(well_chase_over.emit)
	_false.began.connect(false_catch_began.emit)
	_standoff.began.connect(lamp_standoff_began.emit)
	_standoff.broke.connect(lamp_standoff_broke.emit)
	_standoff.backed_away.connect(backed_away.emit)
	_false.woke.connect(woke_elsewhere.emit)
	_hiding.searched.connect(hiding_place_searched.emit)
	_hiding.waited_inside.connect(waited_inside.emit)
	_hiding.door_slammed.connect(hiding_door_slammed.emit)
	_changed_rooms.crashed.connect(room_crashed.emit)
	_changed_rooms.changed.connect(room_changed.emit)
	_changed_rooms.entered_changed.connect(room_entered_changed.emit)
	_changed_rooms.went_deep.connect(_on_went_deep)
	_slow.came.connect(_on_slow_one_came)
	_slow.stepped.connect(slow_one_stepped.emit)
	_slow.was_hit.connect(slow_one_hit.emit)
	_slow.died.connect(slow_one_died.emit)
	_slow.caught_player.connect(slow_one_caught.emit)
	_lies.lied.connect(flashlight_lied.emit)
	_lies.missed.connect(flashlight_lie_missed.emit)
	_ceiling.dropped.connect(dropped_from_ceiling.emit)
	_ceiling.scratched.connect(ceiling_scratched.emit)
	_ceiling.climbed.connect(climbed_ceiling.emit)
	_navigation.ready_to_walk.connect(_on_ready_to_walk)


func _physics_process(delta: float) -> void:
	_update_hit(delta)
	_navigation.is_walker_up = (is_physical and _navigation.is_up(global_position)) or (_player != null and _slow.is_up())
	if _player == null or state == State.WAITING or state == State.CAUGHT:
		return
	_false.update(delta)
	_slow.count(delta)
	if _well.is_on():
		# The chase from the well is a story of its own: nothing else of it goes on.
		_well.update(delta)
		return
	if _slow.is_busy():
		# While the slow one is about it is all there is: no hunt, no haunting, no time
		# goes by for any of them, and the dark costs nothing.
		return
	_hiding.update(delta)
	_state_time += delta
	if state == State.GONE:
		_mover.doors_moved_by_others()
		if _false.is_quiet():
			# Just woken somewhere else: nothing of it shows for a while.
			return
		_haunt(delta)
		if state == State.GONE:
			_slow.update(delta)
			if _slow.is_busy():
				return
		if can_haunt and state == State.GONE:
			_hiding.haunt(delta)
			# A room changes only while nothing else of it is going on, and like the house
			# it leaves a story moment alone.
			_changed_rooms.update(delta, uses_house and not _house.is_busy() and not _presence.is_grabbing() \
					and not _tv.is_scaring() and not _follower.is_striking() and not _hiding.is_waiting_shown() \
					and _presence.place != EntityPresence.Place.FURNITURE and not _is_hunt_due() and not _must_form)
			# A story moment that turned the house off is not disturbed by a bulb either.
			var is_free: bool = uses_house and not _house.is_busy() and not _presence.is_grabbing() \
					and not _tv.is_scaring() and not _follower.is_striking() and not _hiding.is_waiting_shown()
			_bulbs.update(delta, is_free)
			_lights_out.update(delta, is_free)
		# A hunt waits until the hand under the furniture has let go, and until a scare
		# on a TV is over.
		if state == State.GONE and not _presence.is_grabbing() and not _tv.is_scaring() and not _follower.is_striking() and (_must_form or _is_hunt_due()):
			_try_to_form()
		return
	_listen()
	var sees: bool = _look(delta)
	if not _ceiling.is_up():
		# Up there the beam is another matter: the ceiling's own.
		_feel_light(delta)
	_disturb_lamps(delta)
	if _ceiling.is_on():
		_ceiling.update(delta, sees)
	if _stagger_left > 0.0:
		_stay_staggered(sees, delta)
		return
	if _ceiling.is_on():
		_state_time -= delta
		_body.frenzy = 1.0 if state == State.CHASE else 0.5
		return
	form.update(delta, self)
	if form.is_busy():
		_state_time -= delta
		_stand_still(delta)
		return
	if form.is_frozen():
		_state_time -= delta
		return
	_change_when_unseen(delta)
	if _try_to_catch(sees):
		return
	match state:
		State.WANDER:
			_wander()
		State.INVESTIGATE:
			_investigate()
		State.CHASE:
			_chase(sees, delta)
		State.SEARCH:
			_search(delta)
	_move(delta)


func _process(_delta: float) -> void:
	if not show_state:
		return
	var parts: PackedStringArray = [State.keys()[state]]
	if _false.describe() != "":
		parts.append(_false.describe())
	if _well.is_on():
		parts.append(_well.describe())
	elif is_physical:
		parts.append(String(form.name))
		if form.describe() != "":
			parts.append(form.describe())
		parts.append("%.1f m away" % _senses.distance_to_player())
		parts.append("sure %d%%" % roundi(_awareness * 100.0))
		if is_lit and (form.light_drives_back or form.light_slowdown < 1.0):
			parts.append("held by light" if form.light_drives_back else "slowed by light")
		if _ceiling.describe() != "":
			parts.append(_ceiling.describe())
		if is_held_by_lamp:
			parts.append("held by a lamp")
		if is_standing_off:
			parts.append(_standoff.describe())
		if _mover.is_at_door:
			parts.append("at a door")
		if _stagger_left > 0.0:
			parts.append("staggered for %.1f s more" % _stagger_left)
		elif _immune_left > 0.0:
			parts.append("hits do not count for %.1f s" % _immune_left)
		elif not _hit_ages.is_empty():
			parts.append("hit %.1f of %d" % [_hits_so_far(), _hits_needed()])
	else:
		parts = [["nowhere", "hiding in a lamp", "eyes in the dark", _presence.mimic.describe()][_presence.place]]
		if _presence.gaze > 0.0 and _presence.place != EntityPresence.Place.FURNITURE:
			parts.append("looked at for %.1f s" % _presence.looked)
		parts.append(_tv.describe())
		parts.append(_figure.describe())
		parts.append(_follower.describe())
		parts.append(_house.describe())
		parts.append(_bulbs.describe())
		parts.append(_lights_out.describe())
		parts.append(_changed_rooms.describe())
		parts.append(_slow.describe())
		parts.append(_lies.describe())
		parts.append(_stalker.describe())
	if uses_hiding_memory:
		parts.append(_hiding.describe())
	if not can_haunt:
		parts.append("Can Haunt is off, so the Testing ticks for furniture, TV, figure, follower, house and stalking do nothing")
	parts.append("sanity %d%%" % roundi(_mind.sanity * 100.0))
	_state_label.text = "Entity: " + ", ".join(parts)


## Tell it about a sound anywhere in the level, for example something thrown to
## distract it. `carries` is how far the sound can be heard, in metres.
func hear(point: Vector3, carries: float) -> void:
	if not is_physical or state == State.CAUGHT or form.is_busy() or not _senses.hears(point, carries):
		return
	if form.misses_hidden_player and point.distance_to(_player.global_position) < 1.5 and _senses.is_under_furniture() \
			and not _knows_hiding_place():
		# From under a bed: it does not know that it is the player.
		form.notice_hidden_player(self)
		return
	if state == State.CHASE:
		# While chasing, a sound only matters once it has lost sight of the player.
		if _unseen_time > memory_seconds:
			_last_seen = point
		return
	_last_seen = point
	if state != State.INVESTIGATE:
		var was_unaware: bool = state == State.WANDER
		_change_state(State.INVESTIGATE)
		if was_unaware:
			noticed.emit()


## A bullet hit its hunting body. The pistol reaches this through the node Hit; anything
## else that should count as a hit can call it too. Enough hits in a short time stagger
## it; nothing ever hurts it for good.
func take_shot(point: Vector3, _direction: Vector3 = Vector3.ZERO) -> void:
	if not is_physical or not can_be_shot or state == State.CAUGHT or _player == null:
		return
	_be_hit(point, 1.0)


## A blow from a weapon held in the hand. `strength` is what it counts for toward the
## stagger: 1 is a bullet's worth, 0.5 half of one.
func take_blow(point: Vector3, strength: float = 1.0) -> void:
	if not is_physical or not can_be_shot or state == State.CAUGHT or _player == null or strength <= 0.0:
		return
	_be_hit(point, strength)


func _be_hit(point: Vector3, strength: float) -> void:
	if _stagger_left > 0.0 or _immune_left > 0.0:
		entity_shot.emit(point, 0)
		return
	_hit_ages.append(0.0)
	_hit_strengths.append(strength)
	entity_shot.emit(point, maxi(floori(_hits_so_far() + 0.001), 1))
	if shot_starts_chase and state != State.CHASE:
		_start_chase()
	if _hits_so_far() >= _hits_needed() - 0.001:
		stagger(point)
	else:
		_flinch_left = shot_flinch_seconds


## Stops it where it is for Shot Stagger Seconds, as enough hits do. Not while it is
## staggered already.
func stagger(point: Vector3 = Vector3.INF) -> void:
	if not is_physical or state == State.CAUGHT or _stagger_left > 0.0:
		return
	_hit_ages.clear()
	_hit_strengths.clear()
	_flinch_left = 0.0
	_stagger_left = shot_stagger_seconds
	# From the ceiling it falls first; it lies where it lands.
	_ceiling.fall()
	form.stop(self)
	_mover.stop()
	staggered.emit(global_position + Vector3.UP * 0.8 if point == Vector3.INF else point)


func is_staggered() -> bool:
	return _stagger_left > 0.0


## Makes it take form now, out of the player's sight. For story moments and testing.
## `form_name` is the name of a node under Forms; empty lets it pick.
func take_form(form_name: StringName = &"") -> void:
	if state == State.GONE:
		_must_form = true
		_asked_form = form_name
		_asked_spot = Vector3.INF


## The same, but at this place if it can walk from there to the player. Whoever asks has
## made sure that the player does not see the place.
func take_form_at(spot: Vector3, form_name: StringName = &"") -> void:
	if state == State.GONE:
		take_form(form_name)
		_asked_spot = spot


## Makes it copy a piece of furniture near the player as soon as that goes unseen,
## whatever the player's sanity. For story moments and testing.
func copy_furniture() -> void:
	if state == State.GONE and can_haunt:
		_figure.leave(&"Sent")
		_follower.vanish()
		_house.stop()
		_stalker.vanish()
		_presence.copy_furniture()


## Makes the nearest TV come on as soon as the player is not looking at it, whatever
## their sanity, with the scare certain. For story moments and testing.
func scare_with_tv() -> void:
	if state == State.GONE and can_haunt:
		_figure.leave(&"Sent")
		_follower.vanish()
		_house.stop()
		_stalker.vanish()
		_tv.scare_soon()


## Makes the figure appear as soon as there is a place for it that the player does not
## see, whatever their sanity. `stays`: it does not go in the light until the flashlight
## fails. For story moments and testing.
func show_figure(stays: bool = false) -> void:
	if state == State.GONE and can_haunt:
		_follower.vanish()
		_house.stop()
		_stalker.vanish()
		_figure.appear_soon(stays)


## Footsteps follow the player as soon as they walk indoors, whatever their sanity.
## `kills`: turning round certainly kills. For story moments and testing.
func follow_player(kills: bool = false) -> void:
	if state == State.GONE and can_haunt:
		_figure.leave(&"Sent")
		_house.stop()
		_stalker.vanish()
		_follower.follow_soon(kills)


## It switches a light off, or bursts one, as soon as it may. False when it cannot.
func put_light_out() -> bool:
	if _player == null or not can_haunt:
		return false
	_lights_out.ask()
	return true


## A bulb bursts by itself as soon as it may (no hunt on, nothing else of it at work):
## this one, or one it picks. For story moments and testing. False when it cannot.
func burst_bulb(lamp: LightFixture = null) -> bool:
	if _player == null or not can_haunt:
		return false
	_bulbs.ask(lamp)
	return true


## Something in the house acts by itself as soon as it can, whatever the player's sanity.
## `kind` is DoorOpens, DoorFoundOpen, DoorShuts, Fan, Bulb, Fridge, Clock or Lamps;
## empty takes any. For story moments and testing.
func stir_house(kind: StringName = &"") -> void:
	if state == State.GONE and can_haunt:
		_house.stir(kind)


## It watches the player from cover as soon as they are outside, whatever else is due.
## `reaches`: this time it comes all the way, and in the open it kills unless they spot
## it. For story moments and testing.
func stalk_player(reaches: bool = false) -> void:
	if state == State.GONE and can_haunt:
		_figure.leave(&"Sent")
		_follower.vanish()
		_house.stop()
		_stalker.come_soon(reaches)


## A story moment: it climbs out of the well and chases the player to the house. Someone
## who runs for a door, gets in and shuts it is safe: it hits that door, bangs on it and
## goes. Anyone slower is caught. It works whatever Can Hunt and Can Haunt say, and
## everything else of the entity goes at once. `well` is the well (none: the node called
## Well in the level), `door` the only door that counts (none: any outside door).
## False when it cannot begin.
func chase_from_well(well: Node3D = null, door: Door = null) -> bool:
	if _player == null or state == State.WAITING or state == State.CAUGHT or _well.is_chasing():
		return false
	_well.cancel()
	if is_physical:
		fade_away()
	_clear_tricks()
	_slow.vanish()
	return _well.begin(well, door)


## A room the player cannot see into changes as soon as one can, whatever the time and
## their sanity. `stage` 1, 2 or 3 says how far; 0 takes what their sanity gives, at least
## 1. `room_name` is a child of the level's Rooms; empty takes any.
func change_room(stage: int = 0, room_name: StringName = &"") -> void:
	if can_haunt:
		_changed_rooms.ask(stage, room_name)


## How far a room of the level has changed: 0 not at all, up to 3.
func room_stage(room: Node3D) -> int:
	return _changed_rooms.stage_of(room)


## The flashlight lies as soon as it can, whatever the sanity and the time.
func lie(kind: StringName = &"") -> void:
	if state == State.GONE and can_haunt and _player != null:
		_lies.ask(kind)


## The slow one comes as soon as it can start out of sight, whatever the chance and times.
func send_slow_one() -> void:
	if _player != null:
		_slow.ask()


## True while the slow one is on its way.
func is_slow_one_about() -> bool:
	return _slow.is_busy()


## The player dies here and now, the same way as when a hunt catches them.
func kill_player() -> void:
	if state == State.GONE:
		_catch(true)


## It is in the player's face, and they die a moment later: the end of the follower, and
## of what reaches them outside.
func strike_player() -> void:
	if state == State.GONE:
		_follower.strike()


## No roof over the player: not in a building and not on a porch.
func is_player_outdoors() -> bool:
	return _stalker.is_player_outdoors


## A copy of furniture stands somewhere, or a TV is on by its doing, or there is a figure
## or a follower: nothing new now.
func is_other_trick_on() -> bool:
	return _is_trick_on() or _lies.is_on()


func _is_trick_on() -> bool:
	return _presence.place == EntityPresence.Place.FURNITURE or _presence.mimic.copy != null or _presence.gaze > 0.0 \
			or _tv.phase != EntityTv.Phase.OFF or _figure.is_standing() or _follower.is_following() or _house.is_busy() \
			or _stalker.is_out() or _well.is_on() or _hiding.is_waiting_shown()


## The player's flashlight fails for this many seconds.
func cut_flashlight(seconds: float) -> void:
	_player.flashlight.black_out(seconds)


## The hand under the furniture has the player, or is on its way.
func is_player_grabbed() -> bool:
	return _presence.is_grabbing()


func player() -> PlayerController:
	return _player


## Hunting, and nothing holds it: no light, no lamp and no closed door.
func can_rush() -> bool:
	return state == State.CHASE and not is_lit and _fear_left <= 0.0 and not is_held_by_lamp and not is_standing_off \
			and not _mover.is_at_door


func is_player_in_view() -> bool:
	return state == State.CHASE and _unseen_time <= 0.0


func distance_to_player() -> float:
	return _senses.distance_to_player()


func player_position() -> Vector3:
	return _player.global_position


func player_eyes() -> Vector3:
	return _senses.player_eyes()


## Is one of these points in the player's view, with nothing in the way and light on it?
func is_seen_by_player(points: PackedVector3Array) -> bool:
	return _senses.player_sees(points, form.light_reach, light_angle, light_weakest_charge)


## The flashlight, and the lamps that shine on these points, go dark for a moment.
func cut_light_on(points: PackedVector3Array, seconds: float) -> void:
	_player.flashlight.black_out(seconds)
	for point: Vector3 in points:
		for lamp: LightFixture in _senses.lamps_on(point):
			lamp.go_out(seconds)


func lowest_ceiling_near(ahead: float) -> float:
	var lowest: float = _senses.lowest_ceiling_near(ahead)
	for point: Vector3 in _mover.points_ahead(ahead):
		lowest = minf(lowest, _senses.ceiling_at(point) - global_position.y)
	return lowest


## The player lies under a bed this close by, with no wall in between, and it did not
## see them go there.
func can_notice_hidden_player(distance: float) -> bool:
	return not _knows_hiding_place() and not _mover.is_at_door \
			and _senses.is_under_furniture() and _senses.can_grab(distance)


## Lying under a bed or other furniture.
func is_player_hidden() -> bool:
	return _senses.is_under_furniture()


## Moving, or a flashlight that is on.
func player_gives_away() -> bool:
	return Vector2(_player.velocity.x, _player.velocity.z).length() > 0.15 or _player.flashlight.is_on


## It has found the player where they hide.
func find_player() -> void:
	_start_chase()
	_saw_player_hide = true


## A place counts as used for hiding this many times (0 forgets it). `place` is the
## wardrobe or the bed itself. For story moments and testing.
func remember_hiding_place(place: Node3D, times: int) -> void:
	if place != null and _player != null:
		_hiding.remember(place, times)


## How often it remembers this wardrobe or bed being used.
func hiding_times(place: Node3D) -> int:
	return _hiding.times_used(place) if _player != null else 0


## It stands inside this wardrobe until the player opens it or walks away: then the doors
## slam. Never while a hunt is on. False when it cannot. For story moments.
func wait_inside(place: Node3D) -> bool:
	return state == State.GONE and can_haunt and _player != null and _hiding.wait_inside(place)


## Its search goes on round this point.
func search_near(point: Vector3) -> void:
	_last_seen = point


## A second of its search that does not count, while it is busy with one place.
func hold_search_clock(delta: float) -> void:
	_state_time -= delta


## Turns toward a point.
func face(point: Vector3, delta: float) -> void:
	var direction: Vector3 = point - global_position
	if Vector2(direction.x, direction.z).length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-6.0 * delta))


## It is at a bed it remembers, and looks under it.
func is_checking_low() -> bool:
	return _hiding.is_checking_low()


## A place it can walk to that cannot be seen from where it already looked: the next
## room, or round the next corner. Vector3.INF when there is none.
func find_unsearched_spot(searched: PackedVector3Array, farthest: float) -> Vector3:
	var best: Vector3 = Vector3.INF
	var best_length: float = farthest * 2.0
	for _try: int in 24:
		var offset: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(2.0, farthest)
		var spot: Vector3 = _navigation.closest(global_position + offset)
		if spot.distance_to(global_position) < 1.5 or not _is_unsearched(spot, searched):
			continue
		var points: PackedVector3Array = _navigation.path(global_position, spot)
		if points.size() < 2 or points[points.size() - 1].distance_to(spot) > 0.6:
			continue
		var length: float = EntityNavigation.path_length(points)
		if length < best_length:
			best_length = length
			best = spot
	return best


## The closed door it is working on, or null.
func door_in_the_way() -> Door:
	var door: Door = _mover.door_ahead if _mover.is_at_door else null
	return door if door != null and not door.is_open else null


## Takes sanity from the player at once (0 to 1). For frights and story moments.
func lose_sanity(amount: float) -> void:
	_mind.shift(-amount)


## 1 is steady, 0 is gone. For sounds and screen effects that follow the mind.
func get_sanity() -> float:
	return _mind.sanity


## Sends it away at once. For story moments.
func fade_away() -> void:
	if not is_physical or state == State.CAUGHT:
		return
	_leave()


## Makes its hunting body back away into the dark and go, as when the player has won at
## the lamps. For story moments and testing. Nothing happens without a body.
func back_away() -> void:
	if not is_physical or state == State.CAUGHT or state == State.GONE or _well.is_on():
		return
	if state != State.CHASE:
		_start_chase()
	_ceiling.fall()
	_standoff.back_away()
	is_standing_off = true


## It has backed away long enough: gone, as after any hunt the player got away from.
func finish_backing_away() -> void:
	is_standing_off = false
	if not is_physical or state == State.CAUGHT:
		return
	lost.emit()
	fade_away()


func _leave() -> void:
	_well.cancel()
	_hiding.end_hunt()
	_standoff.stop()
	is_physical = false
	is_lit = false
	is_held_by_lamp = false
	is_standing_off = false
	form.stop(self)
	_forget_shots()
	_lamps.let_go()
	_awareness = 0.0
	_was_chasing = false
	_mover.stop()
	_body.come_apart()
	_change_state(State.GONE)
	_state_time = -gone_seconds
	_mind.sanity = maxf(_mind.sanity, sanity_after_hunt)
	faded.emit()


func _on_went_deep(room: Node3D, stage: int) -> void:
	_slow.consider(_changed_rooms.box_of(room), stage)


func _on_slow_one_came(place: Vector3) -> void:
	# It is all there is now: whatever else showed is gone.
	_clear_tricks()
	_presence.vanish()
	slow_one_came.emit(place)


func _on_ready_to_walk() -> void:
	var players: Array[Node] = get_tree().root.find_children("*", "PlayerController", true, false)
	if players.is_empty():
		push_warning("Entity: there is no Player in this level.")
		return
	_player = players[0] as PlayerController
	_senses.setup(self, _player)
	_navigation.attic_visitors = [_player]
	_lamps.setup(self, _senses)
	_presence.setup(self, _senses, _navigation)
	_tv.setup(self, _senses)
	_figure.setup(self, _senses, _navigation)
	_follower.setup(self, _player, _senses)
	_well.setup(self, _player, _senses, _navigation, _mover)
	_false.setup(self, _player, _navigation)
	_standoff.setup(self, _player, _senses, _navigation, _mover, _lamps)
	_shadow.setup(self)
	_house.setup(self, _senses, _navigation)
	_bulbs.setup(self, _senses, _presence)
	_lights_out.setup(self, _bulbs)
	_changed_rooms.setup(self, _senses, _navigation, _player)
	_slow.setup(self, _player, _senses, _navigation)
	_ceiling.setup(self, _player, _senses, _navigation, _mover)
	_lies.setup(self, _player, _senses, _navigation, _house)
	# Keeps which bulbs are blown through a death.
	BulbKeeper.ensure(self)
	_hiding.setup(self, _player, _senses, _navigation, _mover)
	_stalker.setup(self, _player, _senses, _navigation)
	_mover.doors_moved_by_others()
	_change_state(State.GONE)
	_state_time = -first_form_seconds


func _change_state(new_state: State) -> void:
	state = new_state
	_state_time = 0.0
	_look_left = 0.0
	if _player != null:
		if new_state == State.SEARCH and is_physical:
			_hiding.begin_search()
			if _was_chasing:
				_ceiling.lost_player()
		else:
			_hiding.drop_target()


## Without a body: hides here and there, and works on the player's mind.
func _haunt(delta: float) -> void:
	if not can_haunt:
		# A lit lamp still steadies the player; nothing takes sanity away.
		if not _is_hunt_due() and _senses.player_is_in_house_light():
			_mind.update(delta, 0.0, true, true, self)
		return
	_update_follower(delta)
	if state != State.GONE:
		# It just killed the player.
		return
	_update_stalker(delta)
	if not _follower.is_following():
		_update_figure(delta)
	# One trick at a time: while the figure stands or it follows, it is nowhere else.
	if not _figure.is_standing() and not _follower.is_following():
		var was_busy: bool = _house.is_busy()
		_house.update(delta)
		if _house.is_busy() and not was_busy:
			_presence.leave()
		# While the house is at something, it is nowhere else. And while it watches from cover
		# outside it is not also a pair of eyes or in a lamp.
		if _stalker.is_out():
			if _presence.place != EntityPresence.Place.NOWHERE:
				_presence.leave()
		elif not _house.is_busy():
			_presence.update(delta)
		if not _house.is_busy():
			_tv.update(delta)
	_lies.update(delta, not _is_trick_on() and not is_player_grabbed() and not _is_hunt_due() and not _must_form)
	var gaze: float = maxf(_presence.gaze, _figure.gaze)
	var in_tv_light: bool = _tv.shines_on_player()
	if in_tv_light:
		# No light helps against this one.
		lose_sanity(sanity_lost_by_tv * delta)
	if _is_hunt_due():
		# Too late: light does not call off a hunt that only waits to begin.
		return
	if not in_tv_light or gaze > 0.0:
		var by_lamp: bool = _senses.player_is_in_house_light()
		_mind.update(delta, gaze, by_lamp or _senses.player_has_light(light_weakest_charge), by_lamp, self)


func _update_follower(delta: float) -> void:
	if _follower.is_wanted() and not is_player_grabbed() and not _tv.is_scaring():
		_presence.leave()
		_tv.turn_off()
	var followed: bool = _follower.is_following()
	_follower.update(delta)
	if _follower.is_following() and not followed:
		_presence.leave()


func _update_stalker(delta: float) -> void:
	if _follower.is_striking() and not _stalker.is_striking():
		return
	var was_out: bool = _stalker.is_out()
	_stalker.update(delta)
	if _stalker.is_out() and not was_out:
		_presence.leave()


func _update_figure(delta: float) -> void:
	if _figure.is_wanted() and not is_player_grabbed() and not _tv.is_scaring():
		_presence.leave()
		_tv.turn_off()
	var stood: bool = _figure.is_standing()
	_figure.update(delta)
	if _figure.is_standing() and not stood:
		_presence.leave()


## The player's sanity is gone, and nothing but a hand or a TV scare holds the hunt back.
func _is_hunt_due() -> bool:
	return can_hunt and _state_time >= 0.0 and _mind.is_gone()


## The form for the next hunt, or null when all of them are off.
func _pick_form(except: EntityForm = null) -> EntityForm:
	var wanted: StringName = _asked_form if _asked_form != &"" else only_form
	var total: float = 0.0
	var choices: Array[EntityForm] = []
	for child: Node in _forms.get_children():
		var choice: EntityForm = child as EntityForm
		if choice == null:
			continue
		if choice.name == wanted:
			return choice
		if choice != except and choice.enabled and choice.chance > 0.0:
			choices.append(choice)
			total += choice.chance
	if wanted != &"":
		push_warning("Entity: there is no form called %s." % wanted)
	var left: float = randf() * total
	for choice: EntityForm in choices:
		left -= choice.chance
		if left <= 0.0:
			return choice
	return null if choices.is_empty() else choices[choices.size() - 1]


func _use_form(new_form: EntityForm) -> void:
	_ceiling.reset()
	# Never two bodies at once.
	if _body != null:
		_body.rotation = Vector3.ZERO
		_body.reel = 0.0
		_body.jerk = 0.0
	if _body != null and _body != new_form.body:
		_body.come_apart()
	form = new_form
	_body = form.body
	_senses.eye_height = form.eye_height
	form.begin(self)
	_change_left = randf_range(change_shortest, change_longest)


## Turns into another form where the player cannot see it, once it has lost them.
func _change_when_unseen(delta: float) -> void:
	if state == State.CHASE:
		_change_left = maxf(_change_left, change_shortest)
		return
	if not changes_form or only_form != &"" or (state != State.SEARCH and state != State.WANDER):
		return
	_change_left -= delta
	if _change_left > 0.0 or is_lit or _awareness > 0.0 or _mover.is_at_door or not form.can_change() \
			or not _is_out_of_sight():
		return
	var next_form: EntityForm = _pick_form(form)
	if next_form == null:
		_change_left = change_shortest
		return
	var old: EntityForm = form
	old.stop(self)
	if next_form.body != old.body:
		old.body.come_apart()
	if state == State.SEARCH:
		# As far into its search as it was, so changing never makes a hunt endless.
		_state_time *= next_form.search_seconds / maxf(old.search_seconds, 0.1)
	_use_form(next_form)
	_body.position.y = old.body.position.y
	_body.gather()
	changed_form.emit(old.name, form.name)


## No part of it can be seen from where the player is, even if they turn round.
func _is_out_of_sight() -> bool:
	if _senses.player_could_see(global_position):
		return false
	for height: float in [0.3, 1.1, 1.9, 3.3]:
		for side: float in [-0.6, 0.0, 0.6]:
			if _senses.is_clear_to_eyes(global_position + global_basis.x * side + Vector3.UP * height):
				return false
	return true


## Looks for a place to appear: near enough to matter, reachable, out of sight.
func _try_to_form() -> void:
	var outdoors: bool = _navigation.is_on_outdoor_map(_player.global_position)
	for try: int in 6:
		# Asked for at one place: that first, and whoever asked knows it is out of sight.
		var is_asked: bool = try == 0 and _asked_spot != Vector3.INF
		var spot: Vector3 = _navigation.random_point_near(_player.global_position, form_farthest) if outdoors else _navigation.random_point()
		if is_asked:
			spot = _navigation.closest(_asked_spot)
			_asked_spot = Vector3.INF
		var distance: float = spot.distance_to(_player.global_position)
		if not is_asked and (distance < form_nearest or distance > form_farthest):
			continue
		# In the open nothing is ever hidden: there, out of sight is behind the player.
		var is_seen: bool = _stalker.would_be_seen(spot) if outdoors else _senses.player_could_see(spot)
		if (not is_asked and is_seen) or not _can_reach_player_from(spot):
			continue
		var next_form: EntityForm = _pick_form()
		_must_form = false
		_asked_form = &""
		if next_form == null:
			return
		_use_form(next_form)
		global_position = spot
		rotation.y = randf_range(-PI, PI)
		_presence.leave()
		_clear_tricks()
		is_physical = true
		_forget_shots()
		_awareness = 0.0
		_fear_left = 0.0
		_mover.stop()
		_body.gather()
		_lamps.take_form()
		_hiding.begin_hunt()
		_change_state(State.WANDER)
		took_form.emit()
		return


## Everything it does without a body stops, as when a hunt begins.
func _clear_tricks() -> void:
	_tv.turn_off()
	_figure.leave(&"Hunt")
	_follower.vanish()
	_house.vanish()
	_stalker.vanish()
	_hiding.vanish()
	_lies.vanish()


## A body for a story moment that moves it by itself. False when there is no form for it.
func _begin_story_body(form_name: StringName) -> bool:
	_asked_form = form_name
	var next_form: EntityForm = _pick_form()
	_asked_form = &""
	_must_form = false
	if next_form == null:
		return false
	_presence.vanish()
	_clear_tricks()
	_use_form(next_form)
	is_physical = true
	is_lit = false
	is_held_by_lamp = false
	_forget_shots()
	_awareness = 1.0
	_fear_left = 0.0
	_mover.stop()
	_body.gather()
	_change_state(State.CHASE)
	return true


## That body goes where it stands, and the entity is as after a hunt.
func _end_story_body() -> void:
	if not is_physical or state == State.CAUGHT:
		return
	is_physical = false
	form.stop(self)
	_forget_shots()
	_awareness = 0.0
	_was_chasing = false
	_mover.stop()
	_body.come_apart()
	_change_state(State.GONE)
	_state_time = -gone_seconds
	_mind.sanity = maxf(_mind.sanity, sanity_after_hunt)
	faded.emit()


func _can_reach_player_from(spot: Vector3) -> bool:
	var goal: Vector3 = _navigation.closest(_player.global_position)
	var points: PackedVector3Array = _navigation.path(spot, goal)
	return points.size() > 1 and points[points.size() - 1].distance_to(goal) < 0.6


func _listen() -> void:
	for door: Door in _mover.doors_moved_by_others():
		hear(door.to_global(Vector3(door.width * 0.5, 0.0, 0.0)), form.hear_door)
	if not _player.is_on_floor() or (form.misses_hidden_player and _senses.is_under_furniture()):
		return
	var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	if speed < 0.2:
		return
	var carries: float = form.hear_crouch
	if speed > 2.4:
		carries = form.hear_sprint
	elif speed > 1.2:
		carries = form.hear_walk
	hear(_player.global_position, carries)


## Grows sure of what it sees. Returns whether the player is in view right now.
func _look(delta: float) -> bool:
	var sees: bool = not (form.misses_hidden_player and _senses.is_under_furniture()) \
			and _senses.sees_player(form.sight_distance, sight_angle, close_sense)
	if state == State.CHASE:
		return sees
	if sees:
		var nearness: float = 1.0 - _senses.distance_to_player() / form.sight_distance
		var haste: float = 1.0 if state == State.WANDER else 2.0
		_awareness += delta / maxf(notice_seconds, 0.01) * (0.6 + nearness) * haste
		if _awareness >= 1.0:
			_start_chase()
	else:
		_awareness = maxf(_awareness - delta * 0.25, 0.0)
	return sees


func _start_chase() -> void:
	if state == State.WANDER:
		noticed.emit()
	_awareness = 1.0
	_was_chasing = true
	_saw_player_hide = false
	_went_straight = false
	_unseen_time = 0.0
	_last_seen = _player.global_position
	_change_state(State.CHASE)
	_ceiling.saw_player()
	chasing.emit()


func _feel_light(delta: float) -> void:
	is_lit = _senses.is_lit(form.light_reach, light_angle, light_weakest_charge)
	if not is_lit:
		_fear_left -= delta
		return
	if form.light_drives_back:
		if _fear_left <= 0.0:
			driven_back.emit()
			_retreat_left = 0.0
		_fear_left = light_fear_seconds
	var light: Flashlight = _player.flashlight
	light.add_charge(-form.light_extra_drain * delta / (light.battery_minutes * 60.0))
	if form.is_busy():
		return
	if form.misses_hidden_player and _senses.is_under_furniture() and not _knows_hiding_place() and state != State.CHASE:
		# A beam from under a bed: close by it bends down first, from afar it comes to see.
		if state == State.WANDER or state == State.SEARCH:
			_last_seen = _player.global_position
			_change_state(State.INVESTIGATE)
		return
	# Light on it gives the player away.
	if state != State.CHASE:
		_start_chase()


func _disturb_lamps(delta: float) -> void:
	_lamps.flicker_distance = lamp_flicker_distance
	_lamps.out_distance = lamp_out_distance
	_lamps.hold_distance = lamp_hold_distance
	_lamps.hold_seconds = lamp_hold_seconds
	_lamps.pop_chance = lamp_pop_chance
	# A lamp the player stands at is the stand-off's: it draws back from that one and waits.
	_standoff.update(delta, state == State.CHASE and _fear_left <= 0.0 and not _ceiling.is_on())
	is_standing_off = _standoff.is_on()
	_lamps.standing_off = _standoff.lamp
	_lamps.is_calm = _standoff.is_leaving()
	# Backing out of the flashlight beam, it may slip past a lamp.
	_lamps.update(delta, state == State.CHASE or _ceiling.is_up(), _fear_left <= 0.0 and lamp_hold_seconds > 0.0 and not is_standing_off and not _ceiling.is_fleeing())
	var held: bool = _lamps.holding != null
	if held and not is_held_by_lamp:
		held_by_lamp.emit(_lamps.holding)
	is_held_by_lamp = held


func _try_to_catch(sees: bool) -> bool:
	if not form.can_catch() or (is_lit and form.light_drives_back) or is_held_by_lamp or is_standing_off or state != State.CHASE or _mover.is_at_door:
		return false
	if not (sees or _saw_player_hide) or not _senses.can_grab(form.catch_distance if sees else form.catch_distance + 0.9):
		return false
	_catch(false, true)
	return true


func _wander() -> void:
	if _state_time > wander_seconds:
		fade_away()
		return
	if _ceiling.drive_search(get_physics_process_delta_time()) or not _mover.has_arrived():
		return
	var spot: Vector3 = _navigation.random_point()
	if _navigation.is_on_outdoor_map(_player.global_position):
		spot = _navigation.random_point_near(_player.global_position, form_farthest)
	if spot.distance_to(_player.global_position) < form_farthest and _can_reach_player_from(spot):
		_mover.go_to(spot)


func _investigate() -> void:
	_mover.go_to(_navigation.closest(_last_seen))
	if _mover.has_arrived():
		_change_state(State.SEARCH)


func _chase(sees: bool, delta: float) -> void:
	_unseen_time = 0.0 if sees else _unseen_time + delta
	if _unseen_time <= memory_seconds:
		_last_seen = _player.global_position
		_saw_player_hide = true
		_went_straight = false
	elif _last_seen.distance_to(_player.global_position) > 1.5:
		_saw_player_hide = false
	if _unseen_time > memory_seconds and not _went_straight:
		# Lost them: a hiding place used too often is where it goes first.
		_went_straight = true
		var remembered: Vector3 = _hiding.straight_spot()
		if remembered != Vector3.INF:
			_last_seen = remembered
	if _fear_left > 0.0:
		return
	if is_standing_off:
		# It knows where they are: in the light. It keeps to the dark, or is leaving.
		_last_seen = _player.global_position
		_standoff.steer(delta)
		return
	_mover.go_to(_navigation.closest(_last_seen))
	if not sees and _mover.has_arrived():
		_change_state(State.SEARCH)


func _search(delta: float) -> void:
	if _state_time > (form.search_seconds if _was_chasing else form.search_seconds * 0.4):
		if _was_chasing:
			lost.emit()
			fade_away()
		else:
			_change_state(State.WANDER)
		return
	if _hiding.drive_search(delta) or _ceiling.drive_search(delta):
		return
	if not _mover.has_arrived():
		return
	# Stops to look around, then tries another spot close by.
	_look_left -= delta
	rotate_y(sin(_state_time * 2.3) * 1.6 * delta)
	if _look_left > 0.0:
		return
	var own_spot: Vector3 = form.next_search_spot(self)
	if own_spot != Vector3.INF:
		_mover.go_to(own_spot)
		_look_left = randf_range(0.8, 2.0)
		return
	var angle: float = randf() * TAU
	var offset := Vector3(cos(angle), 0.0, sin(angle)) * randf_range(1.5, search_distance)
	var spot: Vector3 = _navigation.closest(_last_seen + offset)
	if EntityNavigation.path_length(_navigation.path(global_position, spot)) < search_distance * 2.5:
		_mover.go_to(spot)
		_look_left = randf_range(0.8, 2.0)


func _move(delta: float) -> void:
	_mover.door_seconds = form.door_seconds
	var speed: float = form.wander_speed
	if state == State.INVESTIGATE or state == State.SEARCH:
		speed = form.investigate_speed
	elif state == State.CHASE:
		speed = form.chase_speed_now()
	if _flinch_left > 0.0:
		speed *= shot_flinch_slowdown
	if _fear_left > 0.0:
		speed = form.retreat_speed if is_lit else form.chase_speed
		_shy_from_light(delta)
	elif is_standing_off:
		speed = _standoff.speed()
	elif is_lit and not form.light_drives_back:
		speed *= form.light_slowdown
	_body.frenzy = 1.0 if state == State.CHASE else (0.5 if state != State.WANDER else 0.0)
	var direction: Vector3 = Vector3.ZERO if is_held_by_lamp else _mover.advance(delta, speed)
	# Paths run a little above the floor; its body rests on the floor itself.
	_body.position.y = lerpf(_body.position.y, _senses.floor_offset(), 1.0 - exp(-20.0 * delta))
	direction.y = 0.0
	if _fear_left > 0.0 or (state == State.CHASE and _unseen_time <= 0.0) or is_standing_off:
		direction = _player.global_position - global_position
		direction.y = 0.0
	if direction.length() > 0.01:
		var wanted: float = atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, wanted, 1.0 - exp(-9.0 * delta))


## The part a bullet can hit is only there with a body, and fits the form it has.
func _update_hit(delta: float) -> void:
	var is_there: bool = is_physical and can_be_shot and state != State.CAUGHT
	if is_there != _hit.is_on():
		_hit.set_on(is_there)
	if not is_there:
		return
	var height: float = form.hit_height
	if _body is EntityTallBody:
		# Folded up under a low ceiling it is no taller than it looks.
		height = minf(height, (_body as EntityTallBody)._height)
	_hit.fit(height, form.hit_radius)
	# Hanging from the ceiling it reaches down from its feet.
	_hit.position = Vector3(0.0, _body.position.y - height * _body.hang, -form.hit_forward)
	_flinch_left -= delta
	if _stagger_left <= 0.0:
		_immune_left -= delta
	for index: int in range(_hit_ages.size() - 1, -1, -1):
		_hit_ages[index] += delta
		if _hit_ages[index] > shot_window_seconds:
			_hit_ages.remove_at(index)
			_hit_strengths.remove_at(index)
	# How that looks is the body's: it doubles over or sinks down, and shakes.
	_bow = move_toward(_bow, 1.0 if _stagger_left > 0.0 else 0.0, delta * (6.0 if _stagger_left > 0.0 else 2.0))
	_body.reel = _bow
	_body.jerk = _bow * 0.12 + (0.25 if _flinch_left > 0.0 else 0.0)


## Staggered: it keeps its place and does nothing, but still sees and hears.
func _stay_staggered(sees: bool, delta: float) -> void:
	_state_time -= delta
	_mover.stop()
	_body.frenzy = 1.0
	if state == State.CHASE:
		_unseen_time = 0.0 if sees else _unseen_time + delta
		if sees:
			_last_seen = _player.global_position
	_stagger_left -= delta
	if _stagger_left <= 0.0:
		_immune_left = shot_immune_seconds
		recovered.emit()


func _hits_so_far() -> float:
	var sum: float = 0.0
	for strength: float in _hit_strengths:
		sum += strength
	return sum


func _hits_needed() -> int:
	return maxi(roundi(shot_hits_needed * form.hits_needed_times), 1)


## What the ceiling (entity_ceiling.gd) needs of the hunt it is part of.
func is_searching() -> bool:
	return is_physical and (state == State.SEARCH or state == State.WANDER)


func is_on_ceiling() -> bool:
	return _ceiling.is_up()


func leave_ceiling() -> void:
	_ceiling.reset()


func body_height() -> float:
	return _body.position.y


func last_seen_place() -> Vector3:
	return _last_seen


func remember_player_place() -> void:
	_last_seen = _player.global_position


## The player got away: as when a search on the floor is over.
func give_up_hunt() -> void:
	lost.emit()
	fade_away()


## Found by the beam and down again: it goes to where the beam came from.
func go_where_it_saw_them() -> void:
	if state != State.CHASE:
		_change_state(State.INVESTIGATE)


func begin_chase() -> void:
	if state != State.CHASE:
		_start_chase()
	_unseen_time = 0.0
	_last_seen = _player.global_position


func flinch_factor() -> float:
	return shot_flinch_slowdown if _flinch_left > 0.0 else 1.0


func turn_to(direction: Vector3, delta: float) -> void:
	if Vector2(direction.x, direction.z).length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-9.0 * delta))


func face_player(delta: float) -> void:
	turn_to(_player.global_position - global_position, delta)


func _forget_shots() -> void:
	_hit_ages.clear()
	_hit_strengths.clear()
	_stagger_left = 0.0
	_immune_left = 0.0
	_flinch_left = 0.0
	_bow = 0.0
	if _body != null:
		_body.rotation = Vector3.ZERO
		_body.reel = 0.0
		_body.jerk = 0.0


## Keeps its place and turns to the player, while its form does something of its own.
func _stand_still(delta: float) -> void:
	_mover.stop()
	var direction: Vector3 = _player.global_position - global_position
	rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-4.0 * delta))


## It is chasing the player and saw where they went.
func _knows_hiding_place() -> bool:
	return state == State.CHASE and (_saw_player_hide or _unseen_time <= memory_seconds)


func _is_unsearched(spot: Vector3, searched: PackedVector3Array) -> bool:
	for place: Vector3 in searched:
		if _senses.is_open_between(place, spot):
			return false
	return true


## Backs out of the beam and looks for a way round to the unlit side.
func _shy_from_light(delta: float) -> void:
	_retreat_left -= delta
	if _retreat_left <= 0.0:
		_retreat_left = 0.7
		_retreat_point = _find_retreat()
	_mover.go_to(_retreat_point)


func _find_retreat() -> Vector3:
	var away: Vector3 = _player.global_position.direction_to(global_position)
	away.y = 0.0
	away = away.normalized()
	var best: Vector3 = _navigation.closest(global_position + away * 4.0)
	var best_score: float = INF
	var now: float = _senses.distance_to_player()
	for i: int in 12:
		var direction: Vector3 = away.rotated(Vector3.UP, TAU * float(i) / 12.0)
		var spot: Vector3 = _navigation.closest(_player.global_position + direction * light_circle_distance)
		if spot.distance_to(_player.global_position) < 2.5:
			continue
		var in_beam: bool = _senses.angle_from_view(spot) < light_angle + 15.0 and _senses.player_could_see(spot)
		if in_beam:
			continue
		var points: PackedVector3Array = _navigation.path(global_position, spot)
		if points.size() < 2 or points[points.size() - 1].distance_to(spot) > 0.6:
			continue
		if _nearest_to_player(points) < minf(2.2, now - 0.3):
			continue
		var length: float = EntityNavigation.path_length(points)
		if length < best_score:
			best_score = length
			best = spot
	return best


func _nearest_to_player(points: PackedVector3Array) -> float:
	var nearest: float = INF
	for i: int in range(1, points.size()):
		var near: Vector3 = Geometry3D.get_closest_point_to_segment(_player.global_position, points[i - 1], points[i])
		nearest = minf(nearest, near.distance_to(_player.global_position))
	return nearest


## `at_once`: the screen is black immediately, instead of fading.
## `by_hunt`: its hunting body got them, the one catch that can be a false one.
func _catch(at_once: bool = false, by_hunt: bool = false) -> void:
	_change_state(State.CAUGHT)
	_mover.stop()
	_ceiling.reset()
	_stalker.vanish()
	_hiding.end_hunt()
	_hiding.vanish()
	# Decided now, and the same for the whole catch: whoever shows the death asks later.
	_catch_is_false = by_hunt and _false.decide()
	_false.count_catch()
	caught.emit()
	if not restart_when_caught:
		return
	_player.set_physics_process(false)
	_player.set_process_unhandled_input(false)
	if at_once:
		_black.color.a = 1.0
	var tween: Tween = create_tween()
	tween.tween_property(_black, "color:a", 1.0, 0.5)
	tween.tween_interval(1.5)
	if _catch_is_false:
		tween.tween_callback(_wake_by_itself)
	else:
		tween.tween_callback(get_tree().reload_current_scene)


## Without a death scene on the player: its own black, and its own way back.
func _wake_by_itself() -> void:
	await wake_elsewhere()
	_player.set_physics_process(true)
	_player.set_process_unhandled_input(true)
	create_tween().tween_property(_black, "color:a", 0.0, 1.0)


## Is the catch that is going on not a real death? The same answer from the catch until
## `wake_elsewhere()` is done. The death scene on the player asks this.
func is_catch_false() -> bool:
	return state == State.CAUGHT and _catch_is_false


## Call it in the dark after a false catch, and wait for it: the dark lasts a little
## longer, the hunt is over, and the player stands where they wake. Does nothing after a
## real catch.
func wake_elsewhere() -> void:
	if not is_catch_false():
		return
	# Gone by the time the dark lifts, should the player wake within sight of the place.
	_body.come_apart()
	if false_catch_extra_seconds > 0.0:
		await get_tree().create_timer(false_catch_extra_seconds, false).timeout
	if not is_catch_false():
		return
	_catch_is_false = false
	if is_physical:
		_leave()
	else:
		_change_state(State.GONE)
	_clear_tricks()
	_presence.vanish()
	show()
	_false.wake()
