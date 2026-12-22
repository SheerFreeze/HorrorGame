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
  strikes thirteen; up to 5 lit lamps within 25 m go out 0.9 s apart, the farthest first, and come back after 12 s.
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

## Not built yet

### The false catch
- **Decided:** black screen as in a real death, then the player wakes up alone somewhere else in the house, in a place
  they have already been.
- About 1 catch in 6, at most once an hour, never the first catch. Black for 2 seconds longer than a real death.
- The hunt is over, the flashlight is off, doors nearby stand open, sanity is 40%.
- Never past a locked door or ahead of the route.

### It remembers where the player hides
- **Decided:** it searches a place harder each time it is used. Rarely it already waits inside a place used too often:
  the door slams, and when opened again it is empty. That costs sanity but does not kill.
- 1st time: as now. 2nd: searches near there first. 3rd: checks inside unless the player holds still. 4th and later:
  goes straight there and opens it. One step is forgotten for every hunt the player hides somewhere else.
- All forms share the memory, and it is kept after dying. Scratch marks inside a wardrobe used too often.
- Waiting inside: from the 4th time, only when no hunt is going on, 20% sanity.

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

### Outside
- **Decided:** which form depends on where the player is: one among the trees, something in the tall grass, one behind
  the corners of the windmill, barn and other buildings. In the open it stalks from a distance, lowers sanity, stays
  out of sight and works its way closer. Shortly after being spotted it disappears and starts again further back at a
  different spot. In the grass or at the barn it uses the shorter distance to start hunting. The player should always
  question whether they saw it.
- Starts at 40 to 60 m, moves only while unseen, stays about 1 second after being spotted. Now and then what they spot
  is only a tree or a post.
- The walkable area now covers the house and its surroundings only (`Walk Area` on `Navigation`).
- Ideas for events: a light and someone in the bedroom window, the car's headlights, the windmill turning the wrong way,
  knocking in the well, barn doors open, one tree too many in the orchard, three seconds without rain sound.

### What a shot does to the entity
- **Decided:** the gun is very limited and hardly helps. The rest is open.
- Idea: it cannot be killed. Crawler: knocked out of a lunge, 3 seconds. Tall One: only a head shot stops it, 4 seconds.
  Still One: nothing, and the muzzle flash lets it come closer. Furniture copy: comes apart, the bullet is wasted.
  It hears a shot anywhere in the house.

### Later
- The Crawler climbs walls and ceilings, once the lunges have been tried in play.
- The entity uses `open_wide()` on doors that are ajar, once the route branch is in main.
- Other enemies that come when sanity drops too far.

## Open questions for the user
1. The first enemy: are 5 body hits or 2 head hits right?
2. Outside: if it reaches the player unnoticed in the open, does a chase start (suggested), or does it kill?
3. A hit on the entity while it hunts: buys a few seconds (suggested), or do several hits end the hunt?
4. Which events happen outside?
