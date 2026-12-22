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

Notes:
- The follower kills even with `can_hunt` off; `can_haunt` stops it. Nothing in the game may explain or hint at its rule.
- The door hand: put it under the door’s `Hinge` at (width - 0.01, about 1.05, 0). `reach_in(seconds)`, `grip()`,
  `pull_back(seconds)`, `vanish()`. Pull back before the door is less than about 12 degrees open.
- Shining the flashlight on a window hides the figure outside. Not seen on screen: the figure upstairs, and the last small
  change to the follower’s face (closer, dimmer near walls).

## Not built yet

### The house joins in
- **Decided:** the house never shuts a door during a chase. When the player is not being chased, they may hear a door
  shut somewhere in the background.
- Sanity below 85%, every 2 to 5 minutes, more often as sanity drops. 2% sanity if the player sees it happen, nothing
  if they only find it afterwards.
- A closed door opens slowly, a few rooms away. A door they shut is open when they come back, without a sound.
  A door heard shutting is a real door: one they left open is now shut.
- The ceiling fan slows to a stop as they walk under it, then turns the other way. The cellar bulb swings.
  The fridge stands open in the dark. Below 50% only: the clock strikes thirteen, and lamps along a hall go out one
  at a time toward the player.
- Never locks the player in, never blocks the way on, never the same thing twice in a row.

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
