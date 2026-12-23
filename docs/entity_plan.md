# The entity: what is settled and what comes next

Decisions are in the build doc's Decision log; they win over this file. Numbers here are suggested starting values
unless marked **decided**. Every number should be an `@export`.

## Built as stand-ins

The user accepted these as stand-ins on 22 December 2026: at this stage the looks are placeholders everywhere, and the
mechanics are what counts. Final looks are approved later, with the real models.

On `claude/entity-049148`, not in `main`: the figure, the follower and `can_haunt`. The hand at the bedroom door
(`scenes/enemies/door_hand.tscn`) and the first enemy's body (`scenes/enemies/hall_enemy_body.tscn`) are in `main` too,
through the route; their look is not approved either. How each works is in the comments of its script and on the entity
root in the Inspector, where the Testing group makes each scare come at once.

How the user sees them (open this branch's folder in Godot, not the main one):
- Figure and follower: open `scenes/main.tscn`, F5, wait until the "Entity:" text shows "figure:". F1 frees the mouse.
  Scene dock > Remote > Main > Entity > Inspector, group Testing. Staying Figure Now: stand in a long hall and look
  around, then put the flashlight on it. Follow And Kill Now: walk about 8 m along a hall without stopping, then turn
  right round. Tick again to repeat (after a restart, select Entity again).
- Door hand: `scenes/test/route_test.tscn`, F6. About 6 s after waking, look at the bedroom door.
- First enemy: the same scene; go out of the child's room into the left hall.
- The house joins in: F5 in `scenes/main.tscn`, Entity > Testing: type a kind in House Kind Now (DoorOpens, DoorFoundOpen,
  DoorShuts, Fan, Bulb, Fridge, Clock or Lamps; empty takes any), then tick House Now. The "Entity:" text shows "house: ...".
  Each needs its thing in the level: a fan that is turning, a bulb in the cellar while the player is down there, a fridge,
  the clock, two lamps or more that are on.

Notes:
- The follower kills even with `can_hunt` off; `can_haunt` stops it. Nothing in the game may explain or hint at its rule.
- The door hand: put it under the door’s `Hinge` at (width - 0.01, about 1.05, 0). `reach_in(seconds)`, `grip()`,
  `pull_back(seconds)`, `vanish()`. Pull back before the door is less than about 12 degrees open.
- Shining the flashlight on a window hides the figure outside. Not seen on screen: the figure upstairs, and the last small
  change to the follower’s face (closer, dimmer near walls).

### The house joins in (built)
- **Decided:** the house never shuts a door during a chase. When the player is not being chased, they may hear a door
  shut somewhere in the background.
- `scripts/enemies/entity_house.gd`, the node `House` under the entity; numbers on the entity root in the group The house.
  Only while the entity has no body, with `can_haunt` on, and never while a copy, the TV, the figure or the follower is at work.
- Sanity below 85%, every 2 to 5 minutes; the wait runs up to 2.5 times faster as sanity drops (House Fastest). 2% sanity if
  the player sees it happen in light, nothing if they only find it afterwards. Never the same kind twice in a row, unless
  the level has had nothing else to offer for the shortest wait; then the same kind with another door.
- A closed door 6 to 22 m away on the player's floor opens 35 degrees at 12 degrees a second. A door the player shut by
  hand stands open at 75 degrees once they are 6 m away and cannot see it, without a sound. An open door out of sight
  shuts fast and is heard (the door's own `creaking` and `swing_ended`).
- A turning fan stops when the player walks under it (2 m), then turns backwards for 20 s. The cellar bulb is pushed
  25 degrees while the player is in the cellar. A fridge out of sight opens and stays open. Below 50% only: the clock
  strikes thirteen; up to 5 lit lamps within 25 m go out 0.9 s apart, the farthest first, and their switches do
  nothing for 12 s. **Decided:** "the lights should stay off when it's over until you turn them back on yourself": so too for
  the lamps that go out as it passes or takes form. Only the Still One's blink gives the light back by itself.
- It never touches: a locked door, a door with a key or a free side, a door about to lock, any door a part of the story
  names in a `door_name` (DoorLock, StoryTrigger and the like), anything in the group `house_leaves_alone` or named in
  House Leaves Alone, a door within 3 m of the player (6 by default), a door in the player's line of sight for the silent
  and the shutting ones. No door shuts while the player hides under furniture. It never changes a lock. A hunt, or
  `can_haunt` off, brings the lamps back and lets the fan go at once. A lamp that was off, blown or switched off
  meanwhile stays so.
- Signals on the entity for sound: `house_door_opened(door)`, `house_door_found_open(door)`, `house_door_shut(door)`,
  `house_fan_stopped(fan)`, `house_fan_turned_back(fan)`, `house_bulb_swung(bulb)`, `house_fridge_opened(fridge)`,
  `house_clock_struck_thirteen(clock)`, `house_lamp_went_out(lamp)`, `house_lamps_came_back()`, `house_seen(kind, place)`.
  `stir_house(kind)` makes one come for the story.
- Open: a door that opens by itself is not kept from being one the player must pass; it is never locked, so the way is
  never shut. A story moment that must not be disturbed turns `uses_house` or `can_haunt` off for its length.
- Seen on screen (pictures from `tests/entity_pictures.tscn -- --house`): the study door ajar in the flashlight, the placed
  fridge open and lit in the dark kitchen, lamps in the great room going out toward the player and coming back. Not seen on
  screen: the door while it moves, the door found open, the fan, the bulb and the clock (those only in the headless check).

### Outside: what watches from cover (built)
- **Decided:** which form depends on where the player is: one among the trees, something in the tall grass, one behind
  the corners of the windmill, barn and other buildings. In the open it stalks from a distance, lowers sanity, stays
  out of sight and works its way closer. Shortly after being spotted it disappears and starts again further back at a
  different spot. In the grass or at the barn it uses the shorter distance to start hunting. The player should always
  question whether they saw it. **Decided:** if it reaches the player unnoticed in the open, it kills.
- `scripts/enemies/entity_stalker.gd`, `scenes/enemies/entity_stalker.tscn`, the node `Stalker` under the entity; numbers
  on the entity root in the group Outside. Only while the player has no roof overhead (not in the house, cellar, garage
  or barn, not on a porch), only while the entity has no body, with `can_haunt` on, and not while a copy, the TV, the
  figure, the follower or the house is at something. When the player goes in, it goes as soon as they do not see it.
- Cover comes from the level as it is: every tree (pine and apple), the tiles of tall grass, and every solid CSG shape
  that stands on the ground and is at least 1.2 m wide (house, garage, barn, silo, windmill, well, car). A low thing
  such as the well or the car makes it crouch. Nothing is placed for it.
- It comes after 20 to 50 s outside, and that long after each time. It starts 40 to 60 m away behind something that
  hides it, or with nothing there, further off than it can be made out (55 m). It goes from cover to cover at 3 m/s,
  2 to 6 s in each, and takes no step while the place it stands on or the next one is on the player's screen (with 12
  degrees to spare) with nothing in between. In the tall grass it goes low, unseen, and the grass parts. With no
  cover on the way it crosses the open while the player looks elsewhere, and stands still the moment they turn.
- In 4 covers out of 10 it shows itself for 6 s: beside the trunk, leaning out past the corner, at the edge of the
  grass. While it is somewhere the player could see it, they lose 0.4% sanity a second, and 3% while they look at it.
- Spotted is: within 35 degrees of the middle of the screen for 0.4 s. It stays 1 s, slides back behind its cover (or
  the next thing within 8 m, or sinks into the ground in 0.5 s where there is nothing), and 8 to 20 s later starts
  again at 52 to 60 m on another side.
- Each time it is not spotted it comes nearer: 22 m, then 15, then 8, and the fourth time to the player. Spotted, it
  keeps one step further off again. Within 2 m, beside or behind them, it is in their face as the follower is and
  they are dead 0.6 s later (`caught`, `is_physical` false, so the death screen goes dark without a scene). Coming all
  the way from its start takes about 25 to 55 s at these numbers. Seeing it in time always saves the player.
- In the tall grass, or within 10 m of a building, the player is not in the open: there it never kills by reaching
  them. It comes to cover within 14 m unseen and then takes form there and hunts, the same hunt as indoors. With
  `can_hunt` off it only watches there.
- One time in 5 what comes is only a decoy: a post 18 to 40 m away that does nothing, costs nothing, and is gone when
  the player has looked at it and away again.
- So that hunts work outside, the entity can now walk on the land round the house up to the woods (`Outdoor Walk
  Area` on `Navigation`), worked out roughly in a fraction of a second after the house is ready.
- Signals on the entity for sound: `stalker_appeared(place, cover)` (cover is Trees, Grass, Corner, Open or Decoy),
  `stalker_moved(place, cover)`, `stalker_spotted(place)`, `stalker_slipped_back(place)`,
  `stalker_grass_parted(place)`, `stalker_struck(place)`, `stalker_gone(place)`. `stalk_player()` makes it come for
  the story, `stalk_player(true)` all the way.
- Stand-in looks: a thin black shape with a pale head, a post for the decoy, clumps of grass that sway where it is.
- Open: someone who spins fast without ever stopping on it does not spot it (0.4 s on it is needed). It does not use
  the porch posts or the gate as cover, and it does not go round a building it would have to pass through.

### Getting the player into the dark (built)
- **Decided:** "make them turn red once every couple minutes, one close by will turn red, and you have to turn it off and
  on or it will burst even if you aren't looking at it. trying to get you into the darkness". Every 120 to 180 s, a lit
  light within 10 m on the player's floor that can be switched, one whose light they stand in first; none lit: it looks
  again every 20 s. Left alone the bulb blows after 30 s. The 12% sanity for that only counts when the player looked at
  it or stood in its light. Between red lights it only shows as eyes. A red light may be the last bulb on a floor.
- **Decided:** "the more rooms you light, the longer you stay in one, the sooner it acts. lower sanity makes it quicker.
  and never bursts the last working bulb on a floor except when it's a red light". `entity_lights_out.gd`: 180 s with one
  room lit; 35% faster for each further room; up to 100% more after 2 minutes in the light of one room; up to twice as
  fast at no sanity; never under 30 s. 4 in 5 the light is switched off, 1 in 5 its bulb bursts. At first always
  another room's light, after 2 minutes in one the player's own 6 times in 10. No time goes by with every light off.
- The rooms of the switch safe are left alone until it is open (only its wall switches count); a red light may still
  come there.
- Open: what happens only in the dark.

### Sanity and light (built)
- **Decided:** "the flashlight should not give you sanity back"; a lit house lamp does ("Yes, lamps do").
- Without any light the player loses 0.3% a second. With only the flashlight on (charge above Light Weakest Charge) nothing
  changes at all. In the light of a lit house light they regain 0.4% a second (`sanity_regained_in_light`), flashlight or not.
- A house light is any light fixture that is lit: table and floor lamps, ceiling lights and fans, a TV, the open fridge,
  the cellar bulb. It counts when its light is within its own Reach of the player's head with no wall in between: the same
  test as before, only the flashlight no longer passes it. A lamp that is out, blown or switched off gives nothing.
- Looking at the entity costs as before, whatever the light. The entity's own TV still takes sanity in its light.
- With `can_haunt` off nothing takes sanity; a lit lamp still gives it back, the flashlight does nothing.
- **Decided:** "staying near a lamp when it has the entity should make it burst just like looking at it. if in range to
  use it to gain sanity it should make you lose it and burst". So the lamp it hides in gives nothing back.
  Later: "standing should cost half in red light but stacks with looking". Standing where that lamp would steady the
  player (within its Reach, nothing in between) costs `Lamp Stand Share` (0.5) of looking straight at it, on top of
  any looking: standing 2.25% a second and the bulb blows for good after 18 s, looking 4.5% and 9 s, both 6.75% and
  6 s. The flicker speeds up with it. Each way takes 40.5% by the time it blows, and the 12% for the bulb blowing on
  top: 52.5% in all. Another lit lamp in reach does not save the player. Out of its reach and not
  looking: as before. `seen(place)` now also comes when the player steps into its light.
- What follows: sanity now only comes back at lamps and after a hunt (60% once it is escaped); the 40% after a false catch
  stays 40% until the player finds a lit lamp. Blown bulbs and the house putting lamps out matter more than before.

### The Crawler's real model (built)
- `Forms/Crawler` shows the Blender session's model (`scenes/enemies/crawler_body.tscn`, placed as `Body/Model`) in place of
  the placeholder shapes. `Use Model` on the Crawler form (group Look) switches back to the placeholder; on by default.
- The model has only a crawl, a scuttle and standing still. Our side (`scripts/enemies/entity_body.gd`) feeds it the speed
  the body really moves at every frame (so its hands and knees keep pace with the floor), changes to the scuttle from
  1.6 m/s, and stops it mid-step below 0.08 m/s.
- What it has no pose for is done by moving the whole model, as stand-ins: forming and fading (the meshes fade over 1.2 s),
  shaking before a lunge and in the light, low and drawn out in the rush, the front rearing up for each scratch at a door,
  worked up while a lamp or a door holds it, jerking at each bullet, and sunk down and shaking while staggered. The climb
  out of the well is the crawl moved up the shaft. It never tips forward as the placeholder did when staggered: its head
  would go into the floor.
- **Decided:** the Crawler chases at 3.0 m/s ("Raise it to 3.0"), just under the player's sprint of 3.2: the speed the
  model's scuttle was made for. A sprinting player gains 0.2 m/s on it in a straight line (0.25 with its lunges counted:
  it averages 2.95 m/s); a walking one (1.8) loses 1.2 m/s. The lunge (4.2 m/s for 0.8 s) and the well chase's own
  speeds are unchanged.
- Wanted from the model later: a fade value of its own, a flinch, a stagger, a lunge, a clawing pose and a climb.

### What a shot does to the entity (built)
- **Decided:** the gun is very limited and hardly helps. "Several hits should just buy about 5 seconds": a shot never
  ends a hunt and never hurts it for good.
- Its hunting body can be hit: the node `Hit` under the entity, one upright shape on layer 4, as high and wide as the
  form says (Crawler 0.9 m high, 0.75 m round and 0.3 m ahead of its middle, to fit the model, Tall One up to 3.5 m and no taller than it stands under a low ceiling,
  Still One 1.9 m). Walls and doors stop a bullet first. The player still walks through it as before.
- 3 hits within 6 seconds stagger it for 5 seconds: it stays where it is, bowed over and shaking, and cannot catch,
  lunge, look under a bed or work on a door. It still sees and hears, and hunts on from there.
- A hit that does not stagger it slows it to 30% for a quarter of a second, so the hit shows.
- While staggered, and for 8 seconds after it comes on again, hits do not count. So three rounds buy 5 seconds at
  most once every 13 seconds: about 14 rounds a minute is all that can be put to use, and even then it is free to
  come for 8 seconds out of every 13.
- A hit on one that is wandering or searching makes it come for the player.
- Without a body nothing is hit: lamps, eyes, the furniture copy, the figure, the follower and the watcher outside let
  a bullet pass. (Earlier idea, not built: the furniture copy comes apart.)
- Numbers: group `Shot` on the entity root (Can Be Shot, Shot Hits Needed, Shot Window Seconds, Shot Stagger Seconds,
  Shot Immune Seconds, Shot Flinch Seconds, Shot Flinch Slowdown, Shot Starts Chase); per form Hit Height, Hit Radius
  and Hits Needed Times. Testing: Stagger Now.
- For sound and looks: `entity_shot(point, hits_so_far)` (0 when the hit did not count), `staggered(point)`,
  `recovered`. `take_shot(point)`, `take_blow(point, strength)` (a weapon in the hand: strength 1 counts as a bullet,
  0.5 as half of one) and `stagger()` do the same from outside; `is_staggered()`.
- Open: the pistol does not tell the entity about the shot's noise, so it does not hear a shot that misses. The
  pistol has the signal `fired`; one line on either side would do it. Earlier ideas not built: a different effect
  per form (head shots only for the Tall One, nothing for the Still One).

### The chase from the well (the entity's part is built)
- **Decided:** the well is the last thing needed from outside. It comes out of the well and chases the player to the
  house while the storm gets really bad (wind, trees, debris, the windmill breaking: not the entity's, not built here).
  "We should make it to the house before it gets us." At the end "you should turn around and see it about to be at the
  door as you close it and it hits the door and starts banging".
- One call for the story: `chase_from_well(well, door)` on the entity. Both can be left out: the well is the node
  called `Well` in the level, and any outside door counts (the doors on the ground with Outside in their name, or the
  ones named in Well Chase Doors). It works whatever Can Hunt and Can Haunt say, since the story keeps those off until
  its own moment. Everything else of the entity goes at once, and a hunt that is on ends.
- The Crawler climbs out in 2.5 seconds (a stand-in: up the shaft, over the rim on the player's side, never through a
  post). That is the head start. Measured from the rim: back door 18 m (5.8 s at a sprint, 10.2 s at a walk), mudroom
  door 69 m (21.4 s, 38.1 s), front door 93 m (29.1 s, 51.7 s). The player has no stamina, so a sprint never runs out.
- The run: it keeps 7 m behind someone who sprints, closing to 5 m as they near the door, by going faster or slower
  (never under 2.7 m/s, never over 4.6). So a sprint is always enough and a walk (1.8 m/s) never is: a walker is caught
  about 7 m short of the back door. Starting 1.5 s late still works; waiting until it is out does not. No lunges, and
  light does not stop it. Bullets do what they always do (3 hits stop it 5 s).
- The door: once the player is through an outside door they have 2.2 seconds before it is at the door. When the door
  begins to shut it is about 3 m off (2 m at the mudroom door, where it comes along the wall) and in plain view; it gets
  there as the door meets its frame, hits it 0.15 s later, then bangs about every 0.9 s for 8 seconds, each bang weaker
  (1.0 down to 0.4), and goes where it stands. Nothing of the entity shows for 60 seconds after that.
- It never opens a door in this chase. Any shut door between it and the player ends it the same way, whichever door.
- Caught, the usual way: a player who walks, stops in the doorway, leaves the door open (2 s after stepping in), opens
  the door again while it bangs, or runs off somewhere else. After 45 seconds outside it closes in whatever they do.
- Numbers: group `Well chase` on the entity root. Testing: Chase From Well Now. `fade_away()` calls it off.
- For the storm and for sound: `well_chase_started(well_place)`, `came_out_of_well(place)`,
  `well_chase_reached_door(door)` (the door begins to shut in its face), `door_hit(door)`,
  `door_banged(door, strength)`, `well_chase_over`; also `chasing` when it is out, `faded` when it goes, `caught`.
- To know: the door has no way of its own to be struck, so the chase sets the door's angle itself for the blow (6
  degrees, 3.5 for a bang). A real `shake()` on the door would be cleaner; that file is not the entity's.
- Not built: what is needed at the well and the trigger, the storm, the trees and debris, the windmill, the sounds.


### The false catch (built)
- **Decided:** black screen as in a real death, then the player wakes up alone somewhere else in the house, in a place
  they have already been. The places they have been are remembered after a real death too ("Yes, remember them").
- Only a catch by a hunting body can be false. A kill by the follower or by the watcher outside, `kill_player()` and a
  catch in the chase from the well are always real.
- About 1 catch in 6, at most once an hour, never the first catch of a game. It is decided at the moment of the catch
  and stays the same until the player is awake; `caught` comes as ever, so nothing can tell it from a death before
  the black lifts. Black for 2 seconds longer than a real death.
- With the death scene on the player (`Death`, the UI session's): the whole kill and the dark play as for a death.
  Then `Death` asks `is_catch_false()` and, in the dark, waits for `wake_elsewhere()` instead of starting the level
  again. Without one, the entity uses its own black the same way.
- Where they wake: a place they have stood in before (one is kept for every 2 m of floor, up to 400, kept in
  `Progress` so it lasts the whole game and through a death), indoors, at least 12 m of walking from where they were
  caught, on another floor when there is one, never with a locked door on the way there, never inside a wardrobe or
  against furniture. They face the longest clear way into the room. With no such place the catch is real.
- After waking: the hunt is over and the entity gone, the flashlight is off (the player can switch it on), the doors
  within 6 m stand open (never locked ones, the story's, or ones the house leaves alone), sanity is 40% unless it was
  lower, and nothing of the entity shows for 45 seconds. Nothing carried or done changes; the level is not started
  again and the checkpoint is not touched.
- Numbers: group `False catch` on the entity root. `Uses False Catch` off, or any node in the group
  `no_false_catch_here`, means never. Testing: False Catch Next makes the next catch by a hunt a false one.
- For sound: `false_catch_began(place)` with the catch, `woke_elsewhere(place)` when they stand there, still in the dark.

### The attic (built)
- **Decided:** it follows the player up into the attic. The attic is not a safe place.
- The walkable area is worked out twice: the house as before, and right after, in the background, the same house with
  the hatch's ladder down and the attic on top (`Attic Height` on `Navigation`, 7.5 m above the hatch; 0 switches it
  off). The level starts no later. Whatever stands in the attic is walked round, like furniture. The outside of the
  roof is taken out.
- It uses the second one only while the hatch is down, or while the player (or its own body) is up there. So with the
  hatch shut and nobody up there it never goes up, never picks a place up there, and never pulls the hatch down by
  itself before the player has.
- A hunt follows up and down the ladder in every form. The Tall One bends in the hole and under the low parts of the
  roof, the way it does under doorways.
- The hatch cannot be shut by the player (only `close()` from a story moment can). If it is shut while the player is
  up there, it is treated like a door: it holds a form for that form's door time, then the form pulls it down
  (`hatch_reached(hatch)`, and the hatch's own signals for the sound) and comes up once the ladder is out, about 2 s
  more. A locked hatch does not stop it either. So the attic is never a place of perfect safety.
- What else happens up there: eyes in the dark, the footsteps that follow, lamps, copied furniture and the house's
  tricks go by walls, roofs and what is placed, so they work in the attic as anywhere, as far as lamps and furniture
  stand there (not tried one by one up there). The figure does not stand up
  there (it looks for halls, doorways, stairs and windows, and the attic has none; the ladder is not one of its
  stairs). A false catch can wake the player in the attic only if they have been there and the way is open.
  Under the roof counts as indoors, so nothing watches from cover there.
- The maze's shortcut: 1.6 s after the player pulls the blocker aside, the walking area is worked out again
  (`rebuild()`, about 1 s in the background, one frame of 60 to 70 ms at its start). Until the new one is in, the old
  one stays in use, attic and all, so a body up there keeps its floor. A hunt under way takes the gap as soon as it is
  in: with the player beside the key, 20 m instead of 131 m. The same holds for a door that is unlocked.
- Check: `-- --part=attic`.

### The stand-off at a lamp (built)
- **Decided:** reaching a lit lamp helps for a moment. The lamp starts to flicker, it waits in the dark, and the bulb
  can break as it does when it is in a lamp. If sanity gets high enough (40%) it backs away and disappears. One fresh
  lamp alone is never enough.
- **Not decided:** whether it takes two lamps or three. Built so it follows from two numbers: a fresh bulb lasts
  `Standoff Lamp Seconds` (12) and sanity comes back at `Standoff Regain` (2% a second), so one lamp gives 24% and the
  second reaches 40% after 8 s more. For three lamps: 8 seconds (16% each), or 0.014 a second (17% each).
- A hunt whose player stands within a lit house lamp's reach, with the light falling on them, does not come in. It
  goes to a place in the dark from which it sees the player, 1.5 m or more outside the lamp's reach (or nearer, behind
  a wall the light does not pass), and stays there facing them. It is still hunting (state CHASE, so its drone plays
  on), but it cannot catch or lunge.
- The lamp flickers, slowly at first and fast at the end. Its bulb wears at the stand-off's own rate; wear from an
  earlier hunt counts, so a worn bulb goes sooner. When it goes, the hunt comes on at once. The fuse trick
  (`Lamp Pop Chance`, 3 in 10) never takes the lamp of the stand-off, but other lit lamps within 9 m of where it waits
  still flicker and can blow as in any hunt, so a second lamp close by may be gone before the player gets to it.
- Sanity: in a hunt it stands still everywhere, as before. Only while it waits at a lamp does it come back. Looking at
  it while it waits costs what looking at it always costs (4.5% a second straight on), so staring undoes it.
  What came back is kept between lamps and after the hunt.
- With 40% reached, and not before it has waited 20 s in all in this hunt (so a story hunt begun with sanity left is
  not sent off by one lamp either; this second rule is the entity session's choice), it backs away from the player,
  out of sight if a way leads there, never nearer, and is gone after 4 s. The hunt is over as an escape: sanity is the
  higher of what it is and `Sanity After Hunt` (60%), so in practice 60%.
- What ends it at once: the lamp switched off, popped or cut by anything else, or the player out of its light. Then
  it hunts on, and the bulb is whole if it had not gone.
- Per form: all three wait. The Still One keeps its own rules on top: watched it does not move at all, not even back
  into the dark, and after 8 s watched it cuts the lights as it always does, which ends the stand-off. The Crawler and
  the Tall One do not lunge or reach while they wait.
- Bullets count while it waits; staggered it stays where it is and the bulb burns on. The lamp it hid in before the
  hunt is a lamp like any other once it hunts. TVs and the fridge's light do not count; ceiling lights, fans with
  light and the cellar bulb do. The house's own tricks do not happen in a hunt. The chase from the well never stands
  off. A catch after the bulb goes can be a false catch like any other. Outdoors and in the attic there are no lamps,
  so nothing changes there unless one is placed.
- With `Can Haunt` off it is the same (this is its hunting body). With `Can Hunt` off there is no hunt, so none.
  `Uses Lamp Standoff` off gives the old rule: a lamp holds it 4 s within 4 m, pops, and nothing comes back.
- `back_away()` sends any hunting body off the same way, for story moments. Signals: `lamp_standoff_began(lamp)`,
  `lamp_standoff_broke(lamp)`, `backed_away(place)`. Testing has the tick Back Away Now.
- Seen on screen: from the lit spot nothing of it shows in the dark beyond the lamp; the flashlight finds it at the
  wall with its smoke. Sounds for the wait are not made.
- Check: `-- --part=standoff`.

### Dark smoke on its bodies (built, look not approved)
- The effects session's swirl and wisps, on the hunting body in all three forms (one of each under `Shadow`, sized by
  the form it has) and the swirl on the figure. They gather with the body and come apart with it; hidden there is
  nothing, and nothing is worked out.
- Sizes: Crawler 1.0 m round, 0.9 m high, wisps 0.6 by 0.7; Tall One 0.6 round, up to 3.3 high (less when it is bent
  under a ceiling), wisps 0.3 by 3.0; Still One 0.55 round, 1.9 high, wisps 0.3 by 1.7. Wisps are thickest at the
  form's chase speed.
- The Still One only moves unseen, so its wisps are seen as what still hangs in the air (2.5 s) where it just was when
  the player looks back: kept on for that. Its swirl turns while it stands frozen.
- Not on the furniture copy, the watcher outside, the follower, the hand or the one waiting in the wardrobe.
- Cost: 2 draw calls and at most 88 puffs for the hunting body, 1 and 40 for the figure. On screen the frame time was
  the same with and without (6.0 ms).
- Seen on screen: the Crawler's smoke and trail read well in the flashlight and in a lit room. On the Tall One the
  same 40 puffs are spread over 3.3 m and are thin above the knees.
- Check: in `-- --part=form` and `-- --part=figure`; pictures: `tests/entity_pictures.tscn -- --smoke` and `--standoff`.

### It remembers where the player hides (built)
- **Decided:** it searches a place harder each time it is used. Rarely it already waits inside a place used too often:
  the door slams, and when opened again it is empty. That costs sanity but does not kill.
- A place is a wardrobe the player stood in, or a bed (any furniture) they lay under, while a hunt was on and it was
  looking for them or within 10 m. A place counts once a hunt, when the hunt ends (also when it ends in a catch).
- 1st time: as before. 2nd: when it has lost the player it goes to that place first and searches round it. 3rd: it
  stops there for 3 s and checks: moving, or a light switched on, gives the player away; holding still saves them.
  4th and later: as soon as it has lost them it goes straight there. A wardrobe it opens, and takes whoever is inside,
  still or not.
- **The bed rule stays** ("it shouldn't look under the bed unless you move when it's close"): a bed is never opened or
  reached under. From the 4th time it goes straight to the bed and stays beside it for 10 s (the Tall One bent down);
  lying still without a light still saves the player, anything else gives them away. To be decided by the user:
  whether the 4th time under a bed should find them whatever they do.
- It only goes to a place it can walk to within 16 m, the most used first, each place once a hunt.
- One time is forgotten for every hunt in which the player hides somewhere else. Never more than 5 times are counted.
- All forms share the memory. It is kept in `Progress` (`entity_hiding`): through a death, gone with a new game.
- Scratch marks inside a wardrobe used 3 times or more (`entity_scratches.tscn`, a stand-in; they come while the
  player is not in it).
- Waiting inside: only without a hunt, only a wardrobe used 3 times or more, 1 time in 5 of walking up to it (within
  3.5 m, after having been well away), at most once in 5 minutes. When the player opens it, it stands inside
  (`entity_waiting.tscn`, a stand-in) for 0.6 s, the doors slam, and it is gone: 20% sanity, never a kill. If they
  walk away without opening it, nothing happened. Off with `can_haunt`.
- Numbers: group `Hiding memory` on the entity root; `Uses Hiding Memory` off means it remembers and does none of
  this. Testing: Remember Place Now (with Remember Place Times) and Wait Inside Next. From outside:
  `remember_hiding_place(place, times)`, `hiding_times(place)`, `wait_inside(place)`.
- For sound: `hiding_place_searched(place, step)` when it reaches the place (step 2, 3 or 4), `waited_inside(place)`,
  `hiding_door_slammed(place)`; the doors' own signals come as ever.
- Check: `-- --part=memory`.

### Bulbs burst by themselves, and new bulbs (built)

The user's idea (2026-12-22): "every now and then a bulb bursts somewhere in the house whether you did anything or
not. and we can put replacement bulbs around the house too", every 6 to 10 minutes.

- `Bulbs burst` on the entity's root (`scripts/enemies/entity_bulbs.gd`, node `Bulbs`): every 360 to 600 s one working
  bulb is blown for good. Any light that takes a bulb, lit or not: lamps, ceiling lights, the lights of fans, cellar
  bulbs. Never a TV or a fridge. Whatever the player's sanity.
- 1 time in 4 it is one whose light the player stands in (within its Reach, nothing in between), when there is one;
  the others burst where the player neither stands in their light nor has them on screen, so they are only heard.
- Never while it has a body (the time waits through a hunt, the stand-off and the chase from the well), not in the
  quiet after a false catch, never the lamp it hides in, never what the house leaves alone (the group
  `house_leaves_alone`, or a name in `House Leaves Alone`), and never the last working bulb on a floor.
  A floor is told by the height of the light itself (`Bulb Floor Tops`: below -0.05 m the cellar, up to 4.65 m the
  ground floor, above that upstairs), so lights in the outbuildings count with the ground floor.
- With `Uses House` off (a story moment) the time goes by but the bulb waits; with `Can Haunt` off nothing counts.
- `burst_bulb(lamp)` asks for one (any when none is given); the signal is `bulb_burst(lamp, seen)`.
- New bulbs are not the entity's: the spare bulb and putting one in belong to the light itself (the PC session's
  `light_fixture.gd`). A mended light is fresh: the wear from holding the entity in earlier hunts is gone.
  The entity only remembers which are blown: `scripts/enemies/bulb_keeper.gd`.
- Which bulbs are blown is kept in `Progress` (`burst_bulbs`, the lights' paths in the level): every blown bulb,
  whoever blew it, stays blown after dying and on Continue, and a fitted one stays fitted. A new game clears it.
  What the player carries goes back to the checkpoint as always, so a bulb fitted after the checkpoint is back in the
  bag after dying while the lamp stays fitted.
- In the main scene as placed there are 55 lights that take a bulb (cellar 10, ground floor 20, upstairs 25). At one
  every 8 minutes that is about 7 an hour; nothing more can burst once each floor is down to one, after about 7 hours.

### The eyes in the dark (rebuilt 2026-12-22)

The user: "the eyes should only work in the dark and should be a lot further off in the distance. and immediately
disappear in light."

- Where: 14 to 28 m from the player (`Eyes Least Distance`, `Eyes Most Distance`), level with them in any direction,
  over ground it could stand on, with nothing in between but perhaps a window: down a hall, across a big room, through
  an open doorway, out on the porch or in the yard. They come where the player is not looking and are found by turning.
  Where there is no such place they do not show; it looks again every half second. In the house as placed, standing in
  80 places taken at random, about half had a place at the first look and two in three within 5 s; small shut rooms
  have none.
- Only in real dark: not where a lit house light reaches (within its Reach, nothing in between; a TV and an open fridge
  count in front of them), and not in the flashlight's beam. Whether the flashlight is on does not matter otherwise.
- Light on them and they are gone the same step: the flashlight's beam (the forms' test: within 20 degrees of where it
  points, nothing in between but perhaps a window, up to `Eyes Beam Reach` 45 m, a dying flashlight does not count) or
  a house light that reaches them. No fade, no darting, no sound, and that step costs no sanity. Signal `eyes_lit(place)`.
  They are back somewhere else after the usual 4 to 12 s.
- Watched in the dark they cost what they always did, and after 2.5 s they dart off. What changed: they used to dart
  off when the player came within 3 m, now within half the least distance (7 m), and the dart goes further the further
  off they are, so it can be seen.
- Size: they grow with distance, so on screen they are always as big as real eyes from 4 m: 8 pixels wide each and
  21 apart at 1080p. Fog no longer dims them (`disable_fog` on their material), or they would fade out at that range.

### The furniture copy is never seen coming or going (how it looks)

- Before a copy comes, and before one that was left behind goes, the entity looks from the player's eyes at the
  piece: its corners, and a point every 5 cm on each side that faces the player. One clear line and it waits.
- Where two of those lines side by side end on different things (a wall and a door, a wall and a sofa, two faces of
  one wall) there may be a gap between those things, so it looks again halfway, and halfway again, until the lines
  are closer together than about one pixel of a 1080 screen at that distance (1.3 mm for each metre, never under
  2 mm). So a strip of the piece half a pixel wide through the crack round a shut door, or past the edge of a
  doorway, is found. Two lines that end on one flat face are left alone: nothing shows between them.
- Why: once in a few thousand copies the check caught a cardboard box going, seen from 13.8 m through the 1 cm crack
  beside the shut coat closet door. What showed was a line 1 to 5 mm wide, under a third of a pixel, so nobody could
  have seen it; but the same hole let a strip 2 to 3 pixels wide through from 1.5 to 2.5 m in front of such a crack
  (about 1 look in 300 where something showed). Both are closed now.
- Cost: in the worst place found (a box among boxes behind that door) up to 210 more lines on top of the 440 of
  before, 1 to 2 ms more for one look in the editor build; one look every 4th frame, and only while a copy that
  was left behind is in front of the player and hidden. With more than 400 extra lines it counts as seen.
- The check counts a part as seen when it shows in a strip at least one pixel wide (of a screen 1080 high), and its
  failure line now names the point, the piece's turn, how far and how many pixels wide.

### The Crawler on the ceiling (built, look is a stand-in)

- **Decided:** 1 time in 4 ("it shouldn't be too rare an experience").
- Each time it loses the player and begins to search it is rolled for, once. Then it looks for a wall out of the
  player's sight, 3 m or more from them, and goes up it in 0.8 s. Finding none within 12 s it searches on the floor, so
  in a room the player can see all of it goes up less often than 1 in 4.
- Up there it searches as on the floor, for 30 s (`Ceiling Seconds`), and then comes down where it is not seen. Only
  under ceilings of 2.2 to 5 m; not in the attic, not outside, not over stairs. The house's own ceilings are 4.5 m
  downstairs and lower upstairs.
- Doorways, the simplest honest rule: it never leaves the walls and ceiling. Before a doorway it comes down the wall to
  the lintel, passes beneath that and goes up again. A shut door it does not pass, and it opens none from up there.
- Beneath it (1.2 m) with nothing in between and the beam not on it: it lets go, lands 2 m behind the player in 0.5 s,
  gathers itself for 1 s and then chases. With no floor behind them to land on it waits.
- The beam on it: no drop. It makes off at its chase speed, out of the beam, for 3 s or more, and comes down out of
  sight; then it comes to where the beam came from.
- When it sees the player some other way it comes along the ceiling for up to 4 s (over them, it drops), or comes down
  as soon as it is out of their sight. After 4 s it comes down also in sight.
- A lit lamp holds it up there as on the floor (not while it flees the beam). The stand-off begins only on the floor.
- Bullets find it up there; the third within 6 s brings it down, staggered.
- Tells: `ceiling_scratched(place)` every 1.5 to 4 s as it moves, for a sound, and a little dust from that place.
- The look is a stand-in: the model turned upside down, sliding straight up the wall. Its own animations are asked for.

### The slow one (built, look is a stand-in)

- **Decided:** its own thing, not one of the attic's; so rare that a game may go by without it; 12 bullets.
- When the player is well inside a changed room (3 m past where they came in, or at the middle of a smaller one) it is
  rolled for: 1 in 25, 1 in 10 or 1 in 6 by how far that room has changed. Never in the first 10 minutes of play and never
  within 20 minutes of the last one. The time played and the last coming are kept in `Progress`
  (`entity_play_seconds`, `entity_slow_one_last`), so neither a death nor Continue starts them again.
- It starts outside the room, out of sight, 8 to 15 m off by the way it has to walk, and comes at 0.6 m/s (the player
  walks 1.8). It never rushes, never gives up and never goes back. A shut door holds it 3 s. No lamp or flashlight does.
- Reaching the player it kills: always a real death, never a false catch.
- `Slow One Health` 12: a bullet takes 1, a blow what the weapon says (`take_blow(point, strength)`; the bat's 0.5
  makes 24 blows). A bullet stops it 0.3 s, a blow holds it 2 s (`Slow One Blow Stops Seconds`): the bat swings once in
  2 s at best, and held for only 1 s it would come 0.6 m nearer with every swing and catch a player who stands still. Dead it lies there until the player is 10 m off and cannot see it. The 20 minutes count from when it came.
- While it is about nothing else of the entity happens: no hunt, no haunting, no bulb, no room; every clock waits.
  Sanity stands still, in the dark and in light, and looking at it costs nothing: it is a body to run from or shoot.
- Off with Can Hunt. Testing: Slow One Now.

### The flashlight lies (built, looks are stand-ins)

- **Decided:** below 60% sanity, every 3 to 5 minutes, more often as sanity drops. One pass of the beam shows something
  that is not so, the next does not. The time from one to the next runs from 300 s just below 60% to 180 s with none left.
- Four kinds, one at random: a figure in a corner, its face to the wall; a door that looks open when it is shut, or shut
  when it is open; a piece of furniture on clear floor; a blank wall across a hall, at least 2 m before its real end.
- It is put where the beam is not (10 degrees or more outside it), indoors, in the dark, on the player's floor, in reach of
  the eyes and at least 4 m off, and is taken away once the beam has passed. Not swept over within 25 s it goes again.
- A beam that slows down on it (under 25 degrees a second for 0.15 s) or stays on it 1.2 s fails for 0.14 s, and in that
  blink it goes. The same when the player comes within 3 m, the real door moves, or a hunt begins.
- When the beam comes back within 30 s and it is gone: 5% sanity, once. Never looked back: nothing lost.
- Only a look. No collision, the real door is where it was, and it is never put before anything that can be taken, used or
  shot. Doors named by a story node and what the house leaves alone are never lied about.
- Never in a hunt, never with another trick on, and none begins while one stands there. Off with Can Haunt.
  Nothing of it is kept through a death. Testing: Lie Now, with Lie Kind Now for which.

## Not built yet

### The first enemy (upstairs left hall)
- **Decided:** humanoid; its hand is the one that closed the bedroom door and is clearly wrong. It must be shot or it
  kills. The body stays, and is found gone later. Sanity does not drop before that.
- **Decided:** it never stands waiting in the hall. Big footsteps come around the corner, and it charges at once without
  stopping, screaming as it runs, much faster than they can sprint. They have to shoot it fast. (This replaces an
  earlier idea in which it walked slowly and then rushed.)
- Its behaviour and sounds are built by the progression session, on `claude/progression-690869`:
  `scenes/progression/hall_thing.tscn` and `scripts/progression/hall_thing.gd`. Do not build a second one here.
- Its body is built here, waiting for the user to approve the look: `scenes/enemies/hall_enemy_body.tscn`. Too thin, its
  fingers below its knees, the hands of `entity_hand.tscn`, hair over its face, a jaw that opens too far. It walks,
  runs screaming and falls by itself; the progression session puts it under `Body` of its scene.
- Suggested numbers, in use there: 5 hits in the body or 2 in the head, runs at 7 m/s, a hit halves its speed.

### Things that happen outside
- What watches from cover is built (above). These are separate.
- Ideas for events: a light and someone in the bedroom window, the car's headlights, the windmill turning the wrong way,
  knocking in the well, barn doors open, one tree too many in the orchard, three seconds without rain sound.

### Later
- The entity uses `open_wide()` on doors that are ajar, once the route branch is in main.
- Other enemies that come when sanity drops too far.

## Open questions for the user
1. The first enemy: are 5 body hits or 2 head hits right?
2. Answered: outside, if it reaches the player unnoticed in the open, it kills.
3. Answered: several hits on the entity buy about 5 seconds; a hunt never ends by it.
4. Which events happen outside?
