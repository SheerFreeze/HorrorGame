# Horror game (working title: horror-game)

A small, single-location horror game in Godot 4.7 (GDScript only). Much smaller than Hollow Crown.

First-person 3D, realistic look. The player rented a remote farmhouse-style house for the weekend
(a generic vacation rental, never a real brand) and becomes trapped there. It has a detached garage,
a field of very tall grass you cannot see through, and the woods behind. Not a working farm.
They must escape an ethereal entity that is mostly a presence but at times takes physical form.
Slow dread, some chases. The rental starts clean and staged, then rots; gore escalates by act.

Where it goes: the player may go outside on the property, but the game ends up in the cellar and
continues deep under it, through the hidden tunnel, into an abstract, surreal realm of fear and dread.

Current focus: the house and property gray-boxes and the night look are done. Next, in this order: placeholder furniture,
walk it in the dark, a small playable route (bedroom, hall, great room, cellar), a stand-in for the entity, and only then
modelling the house in Blender. Blueprints are in `docs/blueprints/`.

## Read first

Every session reads the build doc before working, and updates it before ending:
https://claude.ai/artifact/WS7MTeh4175KsdzY9fwfa1

It holds the session rules, scope limits, design pillars, systems, Godot standards,
milestones, decision log, open questions and session log.

`docs/HANDOFF.md` says what is merged, what waits on which branch, and how to carry on with this game on another computer.
The overseer keeps it current and updates it before the user switches computers.

## Kept apart from Hollow Crown

- This project lives at `C:\horror-game`. Hollow Crown lives at `C:\Hollow Crown\Hoardguard` — never read from,
  write to, or commit into that folder from here.
- Own git repo. Own project name ("Horror Game (working title)"). Own `user://` folder
  (`config/custom_user_dir_name="horror-game"`), so saves never mix with Hollow Crown's.
- Code reused from Hollow Crown is copied into `res://`, never loaded from a path outside this project.
- Exported builds go to `builds/` here (git-ignored).
- Before any file write, check the working directory is `C:\horror-game` (or a worktree of it).

## How the world is built: scenes, not code

Everything in the world is plain nodes saved in scenes. Edit it in the editor; no script builds or
rebuilds any of it. Only gameplay needs code: `scripts/player/player_controller.gd`,
`scripts/player/flashlight.gd`, `scripts/props/door.gd`, `scripts/props/battery.gd`, `scripts/props/light_fixture.gd`, `scripts/props/ceiling_fan.gd`, `scripts/props/hanging_bulb.gd`, `scripts/props/television.gd`, `scripts/props/wall_switch.gd`, `scripts/props/grandfather_clock.gd`, `scripts/props/fridge.gd` and the entity in `scripts/enemies/`. Keep it that way: add parts as nodes and scene instances, not generator scripts.

- `scenes/main.tscn` (the main scene) holds `Night`, `Property`, `House` and `Player`.
- `scenes/levels/property/night.tscn` is the night look: `WorldEnvironment` (sky, dim light, fog), `Moon`
  (turn it to move the moon in the sky too) and `Mist` (one `FogVolume` per area; move or resize them).
  Its two shaders are in `resources/environment/`; their settings show in the Inspector.
  It is overcast and raining: cloud settings are on the sky material (Sky > Cloud Cover and Cloud Thickness),
  `Rain` is `scenes/effects/rain.tscn` (`Drops` near the player, `FarDrops` out to 85 m), and `RainShelter` is what stops drops at roofs and trees.
  `Player/RainFollow` in `main.tscn` keeps the rain around the player.
  `IndoorDark` holds one `ReflectionProbe` per building that makes it darker inside; resize them if walls move.
  No building has light of its own at night (`ambient_color_energy` 0, the user's choice): the flashlight must stay necessary.
  Evening (`scripts/levels/night_look.gd` on the root, group `night_look`): `Evening` 0 is the night exactly as it is set, 1 is dusk under the same clouds and rain, with some light indoors. `set_evening(amount)` sets it and `fade_to(amount, seconds)` lets it change over time;
  what dusk looks like is in its groups Evening sky and Evening light. It only blends from the night values, so tuning the night stays as before. Check: `tests/night_look_check.tscn` (headless).
  `Night` has Editable Children on in `main.tscn`: values changed there win over the ones in `night.tscn`.
- `scenes/player/flashlight.tscn` is the player's flashlight (F). Battery time, dimming and hand lag are on its root;
  brightness, reach and beam width are on `Beam`.
- `scenes/levels/house/porch.tscn` is the placeholder wrap-around porch (front, left, right), one `scenes/props/porch/` post or rail
  per piece: move, copy or delete them. Its floor is in `ground_floor.tscn`. The railing opens at the front door and the mudroom door.
- `scenes/levels/house/roof.tscn` is the roof: a gable along the house with a smaller gable over the front door, hollow underneath (`Shell` is `Outer` minus `Inner`: change both together), the three gable walls and a chimney.
  The attic is the empty layer between it and the upstairs ceiling (floor at Y 8.55, 6.5 m to the ridge); the way up is the hatch in the right upstairs hall.
- `scenes/props/attic_hatch.tscn` (`scripts/props/attic_hatch.gd`): a ceiling hatch with a ladder that folds down (origin on the underside of the ceiling in the middle of the hole, ladder toward +Z). E on the cord pulls it down, then it is walked like stairs (the invisible `Ramp`).
  It is in `upper_floor.tscn` as `AtticHatch`, with its hole `Hole_AtticHatch` in `Floors`: move both together. `Key Id` locks it; `Open Id` keeps it open after dying. `open()` and `close()` work it from outside;
  signals `swing_started`, `ladder_dropped`, `opened`, `closed` and `rattled` are for sounds. Check: `tests/attic_hatch_check.tscn` (headless, `--fixed-fps 60`).
- `scenes/levels/house/attic_maze.tscn` (in `house.tscn` as `AtticMaze`): the maze in the attic, one solid box per piece under `Walls` (move, resize or delete them; tops stay under the roof slope). The hatch comes up inside it.
  One of the cellar door's keys (`KeyPlace/Key`, a `key_item.tscn` giving `cellar_key_house_1`) lies beside the hatch, shut off by `Shortcut/Blocker`: `scripts/props/one_side_movable.gd`, a `Movable` that E moves only from its front (+Z, the key side) and that says so from the other side (signal `refused`). Once moved it is not solid and stays moved (`attic_shortcut_open`). `Opens A Way` on it makes the entity work out again where it can walk once it has moved. The way to the key is about 140 m.
  `Spots` holds one marker per wrong way, named for what belongs there (`Monster`, `Battery`, `Ammo`, `Scare`, `Empty`). `IndoorDark/Attic` in `night.tscn` keeps the attic without light.
  `scenes/enemies/attic_thing.tscn` (`scripts/enemies/attic_thing.gd`, origin on the floor where its feet lie, front -Z: the way it crawls out, so point that at open floor): a stand-in creature that lies hidden under a dust sheet (`Cover`), out of reach of bullets.
  It crawls out when the player walks up to it (`Wake Distance`; 0: never by itself) or when `come_out()` is called, then comes after the player round the walls, finding its own way, at 1.6 m/s: half a sprint and under a walk, the user's rule, because there are many and it is easy to get cornered (`Sneak Speed`, and `Rush Speed` once it is lit, near or shot). The flashlight on it makes it stand and stare first (`Stare Seconds`).
  It is on layer 4: 10 shots drop it and hardly slow it (`Hit Stops Seconds`); `take_blow(point, strength)` is for a weapon swung by hand: six blows of the bat (strength 0.5) drop it (`Blow Worth`), and each stops it for a second and knocks it back (`Blow Stops Seconds`, `Blow Pushes To`: how far from the player it ends up). It stays down for good when it has a `Dead Id`. With the player gone down the hatch it goes back under its sheet. Its numbers are on its root; signals `stirred`, `came_out`, `rushed`, `was_hit`, `died`, `caught_player`, `gave_up`, `hid_again` are for sounds.
  `scenes/enemies/attic_ambush.tscn` (`scripts/enemies/attic_ambush.gd`): a spot the player walks through that calls out the things picked in its `Things`, so they come up behind (origin on the floor; resize `Shape`). In the maze nine lie under `Monsters`, one per dead end marked for one: `AtticThing02` to `05` come out only when the player crosses `Ambushes/Ambush01` to `04` on the right way (the last as they reach the key), the other five when walked up to. `Pickups` holds three batteries and three `scenes/props/items/ammo_box.tscn` (12 rounds each here) on small crates at their marked dead ends; the two `Scare` spots are still empty.
  `scenes/test/attic_test.tscn` (F6) starts the player in the attic with the pistol and rounds, to try it without playing up to it. Check: `tests/attic_thing_check.tscn` (headless, `--fixed-fps 60`; `-- --part=hidden`, `ambush`, `sprint` and `shots` can run side by side).
  Check: `tests/attic_maze_check.tscn` (headless, `--fixed-fps 60`) compares the walls with the plan in `tests/attic_maze.json`: change both together, or drop a moved wall's passage from the plan.
- `scenes/levels/house/house.tscn` instances `cellar.tscn`, `ground_floor.tscn`, `upper_floor.tscn`, `roof.tscn` and `porch.tscn`.
  In each floor: `Floors` and `Walls` (CSGCombiner3D, one named CSGBox3D per wall, slab and opening),
  `Doors` (instances of `scenes/props/door.tscn`), `Windows` (glass panes: a StaticBody3D with
  `Collision` and `Glass`), and `Stairs` (step meshes plus an invisible `Ramp` you walk on). Room names are not shown in the house; the blueprints have them.
- `scenes/levels/house/inside.tscn` (`Inside` in `house.tscn`) holds the finished insides of rooms, one Blender model per room (so far `Bedroom2`, the room he wakes in): wallpaper, ceiling, floor and painted wood as a thin skin on the gray-box, look only.
  The gray-box walls stay for walking into. If a wall, door or window of such a room moves, its model must be built again (`assets/models/src/house/build_bedroom2.py`).
- `scenes/levels/house/house_occluders.tscn` (`Occluders` in `house.tscn`) is what lets the game skip drawing furniture and rooms behind walls and floors
  (occlusion culling, on in the project settings). It is made from the walls, floors and roof by `scripts/tools/bake_house_occluders.gd`:
  run that again whenever a wall, floor or the roof moves, or things vanish behind walls that are gone. Doors and windows hide nothing.
- `scenes/levels/moon_shadow_skip.tscn` (`scripts/levels/moon_shadow_skip.gd`), placed once in a level after `Rooms`: at the start it moves the furniture meshes to render layer 11
  and the moon leaves that layer out of its shadow (flashlight and lamp shadows stay; curtains keep their moon shadow). Any camera or light with a cull mask keeps layer 11 on.
  The same pieces are not drawn further than `Hide Beyond` from the camera (85 m, just past the house's longest sightline, so never while inside or on the porch); curtains and the house lights are drawn at any distance. 0 turns that off.
  Check: `tests/moon_shadow_skip_check.tscn` (headless).
- `tests/perf/perf_probe.tscn` measures frame time, draw calls and triangles at fixed spots (a drawing test; its options are at the top of its script).
  `--toggles` switches single things off and on in the same run, the only fair comparison while other programs run; `--same-picture` checks that occlusion culling changes no picture.
- `scenes/levels/property/property.tscn` holds `Ground` (the house's footprint cut out), `Roads`
  (`Path3D` curves: drag the points to reshape), `Buildings`, `Nature` and `Boundary`.
  - `Nature/Woods`: one `scenes/props/nature/pine_tree.tscn` per tree you can reach. Move, copy or delete them.
  - `Nature/WoodsBackdrop`: the woods past the boundary, as two MultiMeshes (look only, no collision).
  - `Nature/Orchard`: one `apple_tree.tscn` per tree.
  - `Nature/TallGrass`: 25 m tiles of grass clumps (MultiMeshInstance3D, data in `resources/nature/tall_grass/`).
    Move or delete whole tiles; for new grass, use the editor's MultiMesh "Populate Surface" with
    `resources/nature/tall_grass_clump.res`.
  - `Boundary`: invisible walls 45 m into the woods.
- `scenes/levels/descent/descent.tscn` (`scripts/levels/descent.gd`): the stairs down from the end of the cellar's hidden passage (origin on the floor there, first going +X): three flights, two bends. It is in `main.tscn` as `Descent` (`Realm Parts` and `Unload` are set there); the passage's end wall is open for it (`Opening_HiddenPassage_to_Stairs` in `cellar.tscn`, as wide and high as the passage: 2.04 by 1 m). Its origin goes on the outer face of that wall (world X 80.5422, Y -2.7, Z 22.31136); the mouth is closed above 1 m, so the player crawls in.
  The areas under `Points` say where things happen while the player walks: at `LoadPoint` the scenes in `Realm Parts` start loading in the background and are put under `Realm` one at a time;
  at `NoReturn` the wall `Seal` closes the stairs behind, out of sight, and the nodes in `Unload` go a few pieces per frame; `AttackPoint` only gives the signal `attack_point_reached` (for the creature); `Arrival` is the bottom.
  Its node `Ambush` (`scripts/levels/stair_ambush.gd`) is what happens on the way: from `FlickerPoint` the flashlight flickers worse and worse, at `NoReturn` it fails for good and `Glow` (kept very faint) comes up from below,
  and at `AttackPoint` `Creature` (a stand-in shape, front -Z) walks slowly up the path `Climb`: drag its points. The pistol is the way through (numbers under `Pistol fight` and `Struggle` on `Ambush`): each hit knocks it back down the path (`Creature/HitBody`, layer 4, is what bullets find), and `Hits To Drive Off` hits send it away; the flashlight then comes back.
  At `Catch Distance` it takes hold (`reached_player`): the keys in `Asked Actions` show one by one on `Ambush/Screen` with a time bar. The right keys tear free and throw it back; a wrong key or too slow kills (`killed_player`; the player's `Death` node then shows it and starts the level again, unless `Restart When Killed` is off). `end()` stops it all and puts the flashlight back.
  While it is on the flat at the bottom, the stairs' ceiling hides all but its legs from a player on the last flight. Pictures of the fight: `tests/descent_pictures.tscn` (a drawing test, stops itself).
  `Checkpoint` (the progression session's `checkpoint.tscn`, id `descent_mouth`) is in the mouth: dying on the stairs brings the player back there. Move or turn the whole node; its -Z is where the player looks.
  `RainCover` (`scripts/levels/rain_cover.gd`) stops the rain being drawn while the player's feet are below `Below Height` (world Y -1.2: halfway down the cellar stairs), so in the cellar, the passage, on these stairs and in the realm; it hides whatever `Player/RainFollow` carries and leaves the sound alone.
  `RainZones` are the sound session's `RainZone` boxes for under the house: `FirstFlight` (the mouth and the first flight: faint, -34 dB under a 200 Hz low-pass) and `Stairs`, `StairsFoot` and `Realm`, all silent (the cellar's own zone, in `rain_sound.tscn`, keeps the rain muffled there). Check: `tests/rain_cover_check.tscn` (headless, in the real level).
  `EndWall` closes the bottom until the realm is in. The realm is `scenes/levels/realm/` (below). Play it in `scenes/test/descent_test.tscn`; check: `tests/descent_check.tscn` (headless). The whole way in the real level, from the passage to the cell: `tests/underworld_walk_check.tscn` (headless).
- `scenes/levels/realm/`: the realm, a first stand-in for its look (the user's picture: a lava floor like the earth's mantle, seen from 30,000 ft, under the crust). It is the two parts the stairs load (`Realm Parts` on `Descent`); both have their origin on the floor where the stairs come out, and the path leads -X.
  `realm_entry.tscn` is what is near: `Path` (the stone walkway: one horseshoe, 150 m, out 42 m, round to the left and back, sloping 30 m down; `Slab_01` to `Slab_26` in walking order with `Shard_` pieces for the broken edges, CSG, solid; a later slab is never higher than the one before, so nothing trips the player), `ExitDoor` (the frame and light of the door at its end, facing the start across the gap; the door itself is the cell's, below), `Pillars` (rock that thins to a point 1.5 to 3 km down, in the smoke), `BrokenPath`, `StairRock` (the lump of rock that hides the stairs from outside), the lights `LavaGlow` and `CrustGlow`,
  and `Fall` (`scripts/levels/fall_zone.gd`): a player who drops into that area falls all the way, head down, with wind streaks (`Fall/Wind`), into the lava, then the dark. `Fall Seconds` is how long it lasts (12); signals `player_fell`, `terminal_velocity_reached`, `hit_lava`.
  Each `Slab_` is a body of its own (`Top` plus its shards), so it can fall. `Escape` (`scripts/levels/realm_escape.gd`) is the run: at `Escape/StopPoint` the player is held, the view shakes and is turned back, the rock round the stairs breaks off (`stairs_fell`; the descent then drops its own stairs),
  and the path falls behind them slab by slab until `Escape/DoorReach`. Its numbers are on `Escape` (Crumble Speed 2.5 m/s against a sprint of 3.2; Start Gap). After the first time, also after dying, there is no stop: the path goes once the player has moved 3 m.
  `Hazards` holds what must be dodged, one node each (move, copy or delete; origin on the path, -Z the way the player walks): `falling_rock.tscn` (trembles, then drops; step aside), `roof_slab.tscn` (lands across the path; crawl under) and `fireball.tscn` (crosses at a steady beat from `From` to `To`; wait and run). A hit kills, no scene.
  They only work once the run has begun (`start()`), and each has signals for sounds. `Escape/FarFalls` are pieces of the roof that drop far off. `Checkpoint` (id `realm_path_start`) is at the foot of the stairs: dying brings the player back there,
  and the descent then puts the realm in at once (`Realm Checkpoints` on `Descent`). Check: `tests/realm_escape_check.tscn` (headless); pictures: `tests/realm_escape_pictures.tscn` (a drawing test, stops itself).
  `Cell` (`realm_cell.tscn`, `scripts/levels/realm_cell.gd`; origin on the floor in the doorway it is entered by, the room toward -Z) is the asylum-like cell behind that door, a stand-in: 3.7 by 5.2 m, a light on the ceiling, a toilet, a sink and one locked door (`Room/DoorOut`, the usual `door.tscn`).
  It is a portal: nothing under `Room` is drawn while the player is in the realm. Within `Approach` the door (`DoorIn/Hinge`) swings out toward the path and shows only black (`DoorIn/Void`). The moment the player's eyes pass that black the room is there and the realm is not (`entered`: the descent's `leave_realm()` hides every other part of the realm at once and takes it away a few pieces per frame; the view gets `resources/environment/cell_environment.tres`).
  Once they stand in `Inside` and no part of the doorway (`DoorIn/Marks`) is within `Away Angle` of the middle of their view, it is wall (`sealed`); until then it stays black and cannot be walked out of. `Checkpoint` (id `realm_cell`) is inside: a game that starts again there starts shut in (`realm_cell_sealed` in `Progress`; `Realm Checkpoints` on `Descent` names it).
  `open_entry()`, `enter()` and `seal()` work it from outside; signals `entry_opened`, `entered`, `sealed` are for sounds. Check: `tests/realm_cell_check.tscn` (headless); pictures: `tests/realm_cell_pictures.tscn` (a drawing test, stops itself).
  `realm_far.tscn` is what is far: `LavaFloor` (9,144 m down), `CrustCeiling` and three layers of smoke (`HazeWisps`, `HazeHigh`, `HazeLow`) are huge flat sheets; their looks are `resources/environment/realm_lava.gdshader` (plate size, raft size, how much crust, rivers, brightness)
  and `realm_haze.gdshader`, set in the Inspector. `Thorns`, `Giants`, `Columns`, `Mesas` and `Stalactites` are plain cones, one node each: move, copy or delete them. `Spouts` are lava that rises from the floor far off, turns and sinks back (`scripts/levels/lava_spout.gd`, times on each). Rock is `resources/materials/realm_rock.tres`.
  What makes it read as high: small plates, smoke banks with gaps, thin pillars, specks of spires on the floor. Bigger plates or thicker pillars bring the floor nearer to the eye.
  The lights only light things on visual layer 10, so they leave the stairs dark: give realm rock layers 1 and 10.
  The realm's air is `resources/environment/realm_environment.tres` (haze as fog, glow). At `NoReturn` the descent gives it to the player's camera and lets it see 200 km (`Realm Environment` and `Realm View Distance` on `Descent`); it lasts until the level starts again.
  Pictures: `tests/realm_pictures.tscn` (a drawing test, stops itself).
- `scenes/props/furniture/<room>/`: placeholder furniture as plain boxes (origin on the floor, front facing +Z).
  Sizes are built in and a bit over real size to suit the big rooms: place them at scale 1, and change the piece itself if a size is wrong.
  The user places furniture, batteries and other props in `main.tscn`, not in the floor scenes.
  They go under `Rooms`, in the node of the room they stand in (add a room when needed). `Rooms` and the room nodes stay at 0,0,0, outside `House`,
  because the Blender model will replace the house later.
  Beds can be crawled under; `wardrobe.tscn` opens with E and the player fits inside.
  Drawers and small doors open with E: `scripts/props/drawer.gd` (a node that slides along its own +Z) and `scripts/props/cabinet_door.gd` (origin on the hinge). They are in the dresser, the bedroom desk, the vanity, the executive desk (on the chair side), the filing cabinet, the console table, the sideboard, the china cabinet, the kitchen counter, sink counter, island and wall cabinet, the bathroom sink and the bath cabinet, which are hollow for it (the nightstand is not, because the entity copies it). Their fronts are solid as well as usable (layers 1 and 2), so nothing walks into a shut piece.
  Put a thing under a drawer node in the scene tree and it rides with it and can only be taken once it is open; things behind a door go on the shelf. `Key Id` locks one until that name is in `Progress`.
  `open(seconds)` and `close(seconds)` work them from outside (a small number throws them open); all are in the group `openables`; `slide_started`, `slide_ended`, `swing_started`, `swing_ended` and `rattled` are for sounds. Check: `tests/openers_check.tscn` (headless).
- `scenes/props/lights/`: house lights with their light built in (so far `table_lamp.tscn`; `floor_lamp.tscn` is in `furniture/living/`). All use `scripts/props/light_fixture.gd`:
  E switches them, and brightness, reach, color and Starts On are on the root. They are in the group `light_fixtures`; anything that
  disturbs them calls `flicker()`, `go_out()`, `come_back()`, `pop()` or `repair()`. Make new lights with the same script.
  `ceiling_fan.tscn` hangs from its origin (Y 4.5 downstairs, 8.4 upstairs; Rod Length 1.25 or 0.35). Its script
  `scripts/props/ceiling_fan.gd` builds on the light one and adds `disturb_fan()` and `calm_fan()`.
  `hanging_bulb.tscn` also hangs from its origin (Y -0.3 in the cellar); `scripts/props/hanging_bulb.gd` swings it, harder with `push()`.
  The TV (`furniture/living/tv_stand.tscn`, `scripts/props/television.gd`) is one of these lights too; its static is `resources/props/tv_static.gdshader`.
  `ceiling_light.tscn` (origin on the ceiling) has no switch of its own. `wall_switch.tscn` (`scripts/props/wall_switch.gd`) works every
  ceiling light and fan under the same room node, or the ones picked in its `Lights`. It also works the lamps there that have `On Wall Switch` ticked (a lamp on a switched outlet; its own switch still works). `is_room_on()` says whether what it works is switched on (blown bulbs count), `is_room_lit()` whether any of it gives light. `outlet.tscn` is the plate with a plug for the wall by such a lamp (look only, origin at its middle, back on the wall, front +Z, Y 0.35 above the floor). Check: `tests/wall_switch_check.tscn` (headless). Switch height: Y 1.2 downstairs, 6.0 upstairs, -1.5 cellar.
- `scenes/props/clutter/`: small rental things (books, mug, towels, pictures, suitcase, curtains). No scripts, and only the suitcase is solid.
  Table things have their origin at the bottom; wall things at their middle, back on the wall, front +Z.
  Curtains: origin on the floor under the middle of the window, `downstairs` for 2.6 m windows and `upstairs` for 2.0 m ones, each `open` or `closed`.
- Things for the story path, look only (no scripts, no collision, not placed yet): `clutter/phone_table.tscn`, `phone_wall.tscn` (`Handset` lifts off), `tape_player.tscn` (`PlayButton`, `Cassette/ReelLeft`, `ReelRight`) and `travel_bag.tscn` (open and hollow);
  `items/door_key.tscn` (origin at the door face, bow toward +Z), `wire_hanger.tscn` and `wire_hanger_bent.tscn`; `closet/` (rails, clothes, shoebox with `Lid`, blanket, toys, `broken_wall_edge.tscn`).
  Clothes: origin on the rail, which runs along X. Rails: origin on the floor, back against the wall. Their meshes are in `resources/props/meshes/`.
- `scenes/props/blood/`: blood as `Decal`s, so it never flickers. Floor ones lie flat with their origin on the floor; `blood_smear_wall.tscn` has its origin at the bottom, back on the wall, front +Z.
  To put `blood_spatter.tscn` on a wall, turn it 90 degrees around X. Change the size on the `Decal`, or scale the root.
- `furniture/kitchen/fridge.tscn` (`scripts/props/fridge.gd`) opens with E and is one of the lights: its light shines while the door is open. It is hollow, so things can stand on the shelves.
  `open_door()` and `close_door()` work it from outside; `swing_started` and `swing_ended` are for sounds.
- `storage/key_box.tscn` (`scripts/props/key_box.gd`): a key box for the wall (origin at its middle, back on the wall, front +Z) with three number wheels. E turns a wheel one number on;
  when they show `Code` the door opens and the node `Key` inside can be taken (it gives `outside_key`; swap it for anything else). `Open Id` keeps it open after dying: give each box its own.
  Its signals `dial_turned`, `opened` and `rattled` are for sounds. Check it with `tests/key_box_check.tscn` (headless).
- `furniture/living/grandfather_clock.tscn` keeps time, strikes the hours and stops dead while the entity is near (it listens to the entity itself).
  Other things can call `stop_dead()`, `start_again()`, `chime(strokes)` and `set_time(hour, minute)`; its signals `ticked`, `struck`, `stopped` and `started` are for sounds.
  Those sounds are `scenes/audio/clock_sounds.tscn`, inside the clock; an empty slot is silent. Check: `tests/clock_sounds_check.tscn` (headless).
- `scenes/props/items/ammo_box.tscn` (a box of loose rounds; `Count` on it, 8) and `light_bulb.tscn` (a spare bulb) are taken with E like the batteries: place them anywhere, or under a drawer node so they ride with it.
  A blown house light within reach takes a spare bulb with E and works again (`Spare bulbs` on the light: Takes Bulb, off on the TV; signal `bulb_put_in`). Ceiling lights and fans are out of reach, so theirs stay blown. Check: `tests/light_bulb_check.tscn` (headless).
- `scripts/enemies/bulb_keeper.gd` (made by the entity, one per level) keeps which bulbs are blown in `Progress` (`burst_bulbs`): a blown bulb stays blown after dying and on Continue, a mended one (`repair()`, a spare bulb put in) stays mended, a new game clears it. The spare bulb and putting it in belong to the light itself.
- `scenes/props/items/battery.tscn`: flashlight batteries, taken with E. Things to pick up sit on physics layer 2,
  so the player can use them but not trip over them.
- `scenes/enemies/entity.tscn`: the entity, for now a tester: it hides in lamps and in the dark, wears down the player's sanity, then hunts. Drop it anywhere in a level that has a Player.
  The dark takes sanity; the flashlight only stops that and gives nothing back (the user's rule); standing in the light of a lit house light (any of the `light_fixtures`, within its Reach, nothing in between) gives it back.
  Its behaviour numbers are on its root, in groups. Each hunt it takes one of its forms, the nodes under `Forms` (`Crawler`, `TallOne` and `StillOne`; it may change form where the player cannot see it once it has lost them):
  what differs per form (speed, sight, hearing, doors, light, lunges) is set on that node, with Enabled and Chance. `Only Form` on the root always takes
  one form, and `take_form("Crawler")` or ticking Take Form Now in the running game makes it come at once. `Body` holds the look of the placeholder; the Crawler shows its real model instead (`Body/Model`, the Blender session's `scenes/enemies/crawler_body.tscn`: change that only there), and `Use Model` on `Forms/Crawler` switches back to the placeholder. `Show State` prints what it is doing.
  Its eyes in the dark show 14 to 28 m off (`Eyes Least Distance`, `Eyes Most Distance` under `Hiding without a body`), in the open from where the player stands, and only in real dark: any light on them (the flashlight's beam, a lit house light that reaches them) and they are gone that instant (`eyes_lit`). Where the house has no such place they do not show.
  Every 2 to 3 minutes a lit light within 10 m turns red (`Red Lamp Shortest`, `Longest`, `Distance`), the player's own first: it hides in it. Switching it off and on again saves it; else the bulb blows for good after 30 s left alone, 18 s with the player in its light, 9 s looked at, 6 s of both. It gives no sanity back meanwhile: looking takes it, standing in its light half as fast (`Lamp Stand Share`), and the two add up.
  It puts lights out by itself (`Putting lights out` on its root, `scripts/enemies/entity_lights_out.gd`): every 180 s with one room lit, sooner with more rooms lit, the longer the player stays in the light of one room and the lower their sanity, never within 30 s. It switches the light off (the player can switch it on again) or 1 time in 5 bursts the bulb, never the last working one on a floor.
  Rooms that count for a `SwitchSafe` that is still shut are left alone, also by the lamps that go out one by one. `put_light_out()` asks for one; signal `light_switched_off(lamp, near)`. `uses_lights_out` off: none. Check: `-- --part=lights`.
  It works out where it can walk when the level starts, so moved furniture needs nothing; if the house grows, change `Walk Area` on `Navigation`.
  The land round the house (`Outdoor Walk Area`, up to the woods) is worked out more roughly right after, so hunts work outside too; no size there keeps it in the house.
  The attic is no safe place: in a level with an attic hatch it also works out the ladder and the attic (`Attic Height` on `Navigation`, in the background, so the level starts no later; whatever stands up there is walked round).
  It knows them only while the hatch is down or the player is up there. A shut hatch in its way holds it as long as a door, then it pulls it down (`hatch_reached`); the Tall One bends under the roof.
  It remembers where the player hides in a hunt (`Hiding memory` on its root, `scripts/enemies/entity_hiding.gd`, kept in `Progress` through a death): a wardrobe or bed is searched harder each time it is used
  (2nd time it searches there first, 3rd it stops and checks, from the 4th it goes straight there and opens a wardrobe; under a bed lying still without a light always saves the player). Hiding somewhere else makes it forget one time.
  A wardrobe used 3 times has scratch marks inside (`entity_scratches.tscn`), and without a hunt it stands inside 1 time in 5 (`entity_waiting.tscn`): the doors slam, 20% sanity, never a kill.
  `remember_hiding_place(place, times)` and `wait_inside(place)` are for story moments; its signals are `hiding_place_searched`, `waited_inside` and `hiding_door_slammed`. `uses_hiding_memory` off means none of it.
  Every 6 to 10 minutes a working bulb bursts somewhere in the house by itself, at any sanity (`Bulbs burst` on its root, `scripts/enemies/entity_bulbs.gd`): 1 time in 4 one whose light the player stands in, else out of sight.
  Never while it has a body, never the lamp it hides in, a TV, a fridge, what the house leaves alone, or the last working bulb on a floor (`Bulb Floor Tops`). `burst_bulb(lamp)` asks for one; signal `bulb_burst(lamp, seen)`. `uses_bulb_bursts` off means none.
  The flashlight lies (group of that name on its root, `scripts/enemies/entity_lies.gd`, node `Lies`): below 60% sanity, every 3 to 5 minutes, one pass of the beam shows something the next does not: a figure in a corner, a door open that is shut (or shut that is open), a piece of furniture, a wall across a hall.
  Only a look: nothing solid, the real door never moves, never nearer than 3 m, never before anything that can be taken or used. It comes and goes outside the beam; held still on it, the light fails for a blink and it is gone. Looking back at nothing costs 5% sanity, once.
  `lie("Door")` or Lie Now asks for one (Corner, Door, Furniture, Wall); signals `flashlight_lied(kind, place)`, `flashlight_lie_missed(kind, place)`. `uses_flashlight_lies` off: never. Check: `-- --part=lies`.
  The Crawler on the ceiling (group `Ceiling` on `Forms/Crawler`, `scripts/enemies/entity_ceiling.gd`): 1 time in 4 that it loses the player it goes up a wall out of their sight and searches from the ceiling (2.2 to 5 m high, indoors, not the attic, not over stairs, through no shut door; at a doorway it comes down to the lintel and up again).
  Who walks beneath without the flashlight on it has it land 2 m behind them; after 1 s it comes. The beam sends it off across the ceiling, to come down out of sight. Three hits drop it, staggered. It cannot catch from up there. The entity's own place stays on the floor beneath; only `Body` hangs (`hang` on `entity_body.gd`), the model upside down as a stand-in.
  Signals `climbed_ceiling`, `ceiling_scratched`, `dropped_from_ceiling`. `climbs_ceiling` off: never. Testing: Ceiling Now while it wanders or searches. Check: `-- --part=ceiling`.
  Changed rooms (`Changed rooms` on its root, `scripts/enemies/entity_rooms.gd`): every 4 to 7 minutes something crashes in a room the player is not in, and what stands there stands differently, unseen: below 85% sanity one thing off, below 60% arranged, below 35% arranged for the player.
  It stays so through a death (`Progress`) and only gets worse. It moves only the scenes named in `Room Chairs`, `Room Movables` and `Room Pictures`, and opens what is in `openables`; a change that would shut a way is taken back. Signals `room_crashed`, `room_changed`, `room_entered_changed`. Check: `-- --part=rooms`.
  The slow one (`The slow one` on its root, `scripts/enemies/entity_slow.gd`; its body is `scenes/enemies/slow_one.tscn`, a stand-in): 3 m into a changed room something may start toward the player from outside it, out of sight, 1 time in 25, 10 or 6 by how far the room has changed.
  Never in the first 10 minutes of play, never twice in 20 (both kept through a death). It walks at 0.6 m/s, opens doors in 3 s, no light holds it, it never gives up, and it kills (always a real death). 12 bullets kill it, each stops it 0.3 s; `take_blow(point, strength)` is for a weapon in the hand (0.5 a blow: 24, each holds it 2 s).
  While it is about nothing else of the entity happens and sanity stands still. `send_slow_one()` asks for one; signals `slow_one_came`, `slow_one_stepped`, `slow_one_hit`, `slow_one_died`, `slow_one_caught`. `uses_slow_one` off: never. Check: `-- --part=slow`.
  Other things can call `hear(point, metres)`, `take_form()`, `fade_away()` and `lose_sanity(0 to 1)` on it, and read `get_sanity()`. `can_hunt` off means presence only; `can_haunt` off means nothing without a body (lamps, eyes, furniture, TV, figure, follower, house, the watcher outside, sanity lost in the dark), and whatever shows goes at once.
  Below 80% sanity it now and then stands as a copy of a small piece of furniture (`Copying furniture` on its root): it turns to face the player,
  a hand grabs from underneath (`entity_hand.tscn`, can be reused) and roaches crawl out. It copies only the scenes named in `Copied Pieces`.
  A copy never comes or goes where any strip of it shows, down to half a pixel through the crack round a shut door (how it looks is in `docs/entity_plan.md`).
  It also switches on a TV by itself (`tv_stand.tscn` must be placed): now and then an image jumps out when the player comes to turn it off. Images are under its `Tv` node.
  Now and then a figure (`entity_figure.tscn`, `Figure` on its root) stands down a hall, in a doorway, up the stairs or outside a window. It works out
  the places itself, so nothing has to be placed; the flashlight makes it go, and 1 time in 8 it stays and the flashlight fails.
  Now and then footsteps follow the player indoors (`entity_follower.tscn`, `Follower` on its root) and stop a step after theirs. Standing still is always safe;
  turning round 120 degrees kills 1 time in 8. Nothing in the game may say or hint so: no text, no sound when it goes. `follow_player()` starts it; its steps are the signal `follower_stepped`.
  Below 85% sanity the house joins in every 2 to 5 minutes (`The house` on its root, `scripts/enemies/entity_house.gd`): a closed door opens a crack, a door the player shut
  stands open again, a door shuts out of sight, a turning fan stops over the player and turns back, the cellar bulb swings, the fridge opens; below 50% the clock strikes
  thirteen and lit lamps go out one by one for 12 s. Whatever lights the entity puts out stay off afterwards until the player switches them on. It uses only what is placed. It never touches a locked door, a door a story node names in `door_name`,
  anything in the group `house_leaves_alone` (or named in House Leaves Alone), or a door near or in sight of the player, and nothing happens in a hunt.
  `stir_house("Clock")` asks for one; its signals start with `house_`. Turn `uses_house` off for a story moment that must not be disturbed.
  Outside it watches the player from cover (`entity_stalker.tscn`, `Outside` on its root, `uses_stalker`): behind trunks, low in the tall grass, round the corners of buildings.
  It finds that cover in the level by itself (every `*_tree.tscn`, the tiles under `TallGrass`, every solid CSG shape that stands on the ground), so nothing is placed for it.
  It only moves where the player cannot see it, now and then lets itself be seen, and looked at it slips back and starts again further off on another side. Each time it is
  not spotted it comes nearer (22, 15, 8 m), and the fourth time it reaches a player in the open and kills them: `caught`, as in a hunt. In the grass or within 10 m of a
  building it begins a hunt from cover instead. 1 time in 5 it is only a post. `stalk_player()` starts it, `stalk_player(true)` makes it come all the way; its signals start with `stalker_`.
  Bullets (`Shot` on its root): its hunting body can be hit through the node `Hit` (layer 4, sized by the form: Hit Height and Hit Radius). 3 hits within 6 s stagger it for 5 s:
  it stays where it is and cannot catch, lunge or work on doors, then hunts on. For 8 s after that hits do not count. It is never hurt for good, and without a body nothing is hit.
  A hit on one that has not found the player brings it. `take_shot(point)`, `take_blow(point, strength)` (a weapon in the hand; strength 1 is a bullet's worth) and `stagger()` do the same from outside; signals `entity_shot(point, hits_so_far)`, `staggered(point)`, `recovered`.
  The chase from the well (`Well chase` on its root, `scripts/enemies/entity_well_chase.gd`): `chase_from_well()` makes it climb out of the node `Well` and chase the player to the house,
  whatever Can Hunt and Can Haunt say. It keeps 7 to 5 m behind a sprint and catches a walk. Through an outside door and the door shut within 2.2 s: it hits that door, bangs for 8 s and goes.
  It never opens a door then. Only the entity's part: the trigger, the storm and the sounds are others'. Signals: `well_chase_started`, `came_out_of_well`, `well_chase_reached_door`, `door_hit`, `door_banged(door, strength)`, `well_chase_over`.
  The false catch (`False catch` on its root, `scripts/enemies/entity_false_catch.gd`): about 1 catch in 6 by a hunt (never the first, at most once an hour) is not a death. It looks like one
  up to the black; then the player wakes alone somewhere else in the house where they have been, 12 m or more away and never past a locked door, flashlight off, doors near them open, sanity 40%.
  `Death` on the player asks `is_catch_false()` and waits for `wake_elsewhere()`; without it the entity does the same with its own black. Kills by the follower, the watcher outside and the well chase are always real.
  `uses_false_catch` off, or a node in the group `no_false_catch_here`, means never. Signals: `false_catch_began(place)`, `woke_elsewhere(place)`. Check: `-- --part=false`.
  When a way opens or shuts for good (a door unlocked, the attic maze's blocker moved) `rebuild()` on its `Navigation` works the walking area out again, about 1 s, in the background; it keeps the old one until then,
  and a hunt under way takes the new way at once (signal `rebuilt` on `Navigation`).
  The stand-off at a lamp (`Lamp stand-off` on its root, `scripts/enemies/entity_standoff.gd`): a hunt does not come at a player who stands in the light of a lit house lamp (not the TV). It draws back into the dark where it can see them and waits (still the state CHASE; it cannot catch or lunge).
  The lamp flickers faster and faster and its bulb goes after `Standoff Lamp Seconds` (12; a worn bulb sooner), then it comes. While it waits sanity comes back at `Standoff Regain` (2% a second), unless the player looks at it, which costs as looking always does; anywhere else in a hunt sanity stands still.
  At `Standoff Threshold` (40%) it backs away for `Standoff Leave Seconds` (4) and is gone, the hunt over as if the player got away. One fresh lamp gives 24%, so it takes two (the user's rule: one alone is never enough); 8 seconds or 0.014 a second would make it three.
  Switching the lamp off or stepping out of its light ends it at once. Bullets count while it waits. Never in the chase from the well. `back_away()` sends any hunting body off the same way; signals `lamp_standoff_began(lamp)`, `lamp_standoff_broke(lamp)`, `backed_away(place)`. `uses_lamp_standoff` off: a lamp only holds it 4 s, as before. Check: `-- --part=standoff`.
  Dark smoke (`Shadow smoke` on its root, `scripts/enemies/entity_shadow.gd`): its hunting body has the effects session's swirl round it and wisps behind it (the node `Shadow`: one `shadow_swirl.tscn` and one `shadow_wisps.tscn` for all forms; change those scenes only in `scenes/effects/`).
  They gather with the body and come apart with it. Sizes and switches are on each form (`Shadow smoke`: Shadow, Shadow Radius, Shadow Height, Shadow Wisps, Wisps Width, Wisps Height); the wisps are thickest at the form's Chase Speed. The figure has a swirl of its own (`Swirl` in `entity_figure.tscn`). `uses_shadow` off: none of it.
  Check it with `tests/entity_check.tscn` (headless) after any change to it, the player, the doors or the house. `tests/entity_trick_pictures.tscn` draws the eyes, the changed rooms, the slow one, the Crawler on the ceiling and the lies (a drawing test, stops itself; `--only=lies` for one).
- `scenes/effects/shadow_swirl.tscn` (`scripts/effects/shadow_swirl.gd`): dark smoke that swirls around a body. Put it under any monster node with its origin on the floor at the feet;
  it needs nothing from that node's script. It gives off no light: unseen in the dark, a darker torn shape in the flashlight. Strength, Radius, Height, Puff Size, Swirl Speed, Rise and Colour are on its root
  (read when the game runs). `Puffs` is how many there are for a body up to 1.6 m; a taller one gets more by itself, up to `Most Puffs`. `gather(seconds)` and `come_apart(seconds)` bring it and send it away, with the signals `gathered` and `came_apart`.
  Its shaders are in `resources/effects/`. Check: `tests/shadow_swirl_check.tscn` (headless); with a window and `-- --out=<folder>` it draws pictures.
- `scenes/effects/shadow_wisps.tscn` (`scripts/effects/shadow_wisps.gd`): dark wisps left behind a monster as it moves, made of the same smoke as the swirl. Put it under any monster node, origin on the floor at the feet;
  it watches how fast that node moves by itself. Still leaves nothing, faster leaves more (Still Speed, Full Speed), and a jump to another place leaves none. Strength, Width, Height, Puff Size, Growth, Rise, Drift and Colour are on its root;
  how long a wisp lasts is `Lifetime` on `Smoke`. `stop_trailing()` and `start_trailing()` turn it off and on. Check: `tests/shadow_wisps_check.tscn` (headless); with a window and `-- --out=<folder>` it draws pictures.
- `scenes/effects/lightning.tscn` (`scripts/effects/lightning.gd`): the look of lightning; it goes in the level once, anywhere. It listens by itself to the sound session's node in the group `thunder` (signal `lightning_struck`), which decides when and where.
  `Flash` is a steep light from the strike's side for outdoors; indoors the rooms light up softly from their windows, by the lights under `WindowLights`, which go to the windows nearest the player for each flash (a window is a node named `Window...` with a `Glass`, or anything in the group `lightning_windows`; add or delete lights there); `SkyGlow` lights the clouds over the strike; `Bolt` is drawn down to the place when it hits the ground (a new shape each time, `resources/effects/lightning_bolt.gdshader`).
  Nearer is brighter and more sudden; far is fainter, slower and mostly the glow in the clouds. Brightness, angles, flickers, cloud height and the bolt are on its root. Where the rain is silent altogether (a `RainZone` with all three loudnesses silent: the stairs under the cellar and the realm) the thunder's strikes are not shown. `flash(place, metres, hits_ground)` makes one by hand, anywhere; signals `flashed` and `flash_ended`.
  Check: `tests/lightning_check.tscn` (headless); with a window and `-- --out=<folder>` it draws pictures.
- `scenes/enemies/door_hand.tscn` (`scripts/enemies/door_hand.gd`): a hand that takes hold of the edge of an open door. Only the look: put it under the door's `Hinge` (how it stands is at the top of its script)
  and swing the door yourself. `reach_in(seconds)`, `grip()`, `pull_back(seconds)`, with the signals `reached_in`, `gripped` and `pulled_back`; `vanish()`. Check: `tests/door_hand_check.tscn`.
  Placed furniture is left out of it except in its part `placed`; `-- --scene=res://...` runs it in another copy of the main scene.
- `scenes/enemies/hall_enemy_body.tscn` (`scripts/enemies/hall_enemy_body.gd`): the look of the first enemy (upstairs left hall), origin on the floor, front -Z. Only the look: move its parent and call
  `walk()`, `run()` (it screams as it runs), `fall()`, `lie_down()`, `flinch()` and `foot_down()` at each footstep sound. Its behaviour is `scenes/progression/hall_thing.tscn`. Check: `tests/hall_enemy_body_check.tscn`; with a window and `-- --out=<folder>` it draws pictures.
- `scenes/progression/`: the story pieces, all inside `route.tscn`, which goes in the level once. So far it plays from waking up to the end of the phone call.
  Placeable pieces: `key_item.tscn`, `note.tscn` (opens the note page), `movable.tscn` (pushed aside once), `checkpoint.tscn` (move `ReturnPoint`), `story_trigger.tscn` (something happens once, can move a door),
  `phone_table.tscn`, `phone_wall.tscn`, `tape_player.tscn`, `latch_pick.tscn` (the hanger is worked by hand in its `Game`, `latch_game.tscn`: through the gap, under the latch, how hard it is, is set there under Feel; on the last try a hand, `scripts/progression/latch_hand.gd`, comes out of the dark, takes the wire and tears it away: times under Hand, signals `hand_came`, `hand_gripped`, `pulled_away`; `tests/latch_hand_pictures.tscn` draws it), `opening.tscn` and `missing_body.tscn` (what follows the first kill). `hall_thing.tscn` is the first enemy (its look is `scenes/enemies/hall_enemy_body.tscn`, made on the entity branch: change it on both): out of sight until `start()`, then footsteps to the corner (`LeftHall/Corner`) and a screaming charge without a pause; its numbers are on its root. Where it does not fit (the hole between the closets) it waits outside, leaves, and comes again when the player is back in the hall.
  The way out (mechanics only, places are stand-ins): three `note_piece.tscn` lie around the house (by the phone upstairs, in the study, and under a magnet on the freezer door: `OnTheFridge` goes to wherever the fridge stands); `torn_note.tscn` is the table where they are dragged and snap together, and it gives `scenes/props/storage/key_box.tscn` (the PC session's) its number; the box holds the key `outside_key`.
  The box's number is rolled once a game (`TornNoteScreen.code_for`, kept with `Progress.remember_value`) and stays the same after dying. Check: `-- --part=wayout`.
  After the key box (stand-ins, lines marked [test] are not story text): `tried_thing.tscn` answers with a line (the key rack by the front door, the locked car); `MudTrail` is `scenes/props/mud/` decals shown once the door key is taken;
  `multi_lock.tscn` puts several locks on one door, one key each, any order (the cellar door: three); `well_draw.tscn` on the well needs `well_bucket` (in the barn) and `well_rope`, gives `cellar_key_well` and saves the game there. The rope: the bucket hangs on a cut end, a list on the barn wall (`WorkList`) says it hangs at the windmill, that hook is empty (`EmptyHook`, id `rope_hook_empty`), and `hanging_shape.tscn` in the orchard (origin at the foot of the trunk, hangs toward +X) is tied up with it: hold E on the knot, it falls, take the rope; out of sight it is gone. Its numbers are on its root, its signals are for sounds; `tests/orchard_pictures.tscn` draws it;
  `storm_run.tscn` is the run back: the entity climbs out of the well (`chase_from_well()`) and it ends when it hits the door shut behind the player, who must be inside its `Inside` box; then every outside door shuts and stays shut. Without an entity a stand-in `Chaser` comes, and it ends with every outside door shut. Its signals (`started`, `chase_began`, `caught_player`, `door_hit`, `ended`) are for the real thing, the storm and the sounds. Check: `-- --part=outside`.
  The lanes outside (`Outside/Lanes`, stand-ins; so far the barn road and the gate to the windmill): `lane_gate.tscn` is a double gate he opens with E and that stays open; until its `Needs` has happened he says `Shut Message` instead, a hint at what comes first.
  A lane is a node with `scripts/progression/lane_lights.gd` and the children `Lever` (`light_lever.tscn`), `Poles` (one `pole_light.tscn` each, in the order they come on; move, copy or delete them) and `Lane` (an Area3D whose shapes cover the lane, never the lever). The lever turns the lights on one after another and they stay on until the well key comes up, when the power goes out.
  In the dark lane he says he should turn back, and after `Warning Seconds` the entity is sent (`start_sure_hunt()` and `call_off_sure_hunt()` on it once it has them, else `take_form()`). In the lit lane no hunt begins (`keep_hunts_off()` on the entity once it has it, else `can_hunt` is off meanwhile). The poles are in the groups `house_leaves_alone` and `gives_no_sanity`: outside, light gives no sanity back (the user's choice). The rails beside the gates go once the property has its fences. Checked in `-- --part=outside`; `tests/lane_pictures.tscn` draws it.
  `Scares` under a lane (`scripts/progression/lane_scares.gd`) keeps it unsafe once lit: every 30 to 60 s one of a pole ahead that goes dark with a figure under it, footsteps behind, or (once the entity has `stand_at_light_edge()`) something past the edge of the light. They only take sanity, by what the player does; standing about costs a little too. Nothing here kills. All costs are on the node; `begin("Pole")` asks for one. Check: `-- --part=lane`.
  Beer (`scenes/props/items/beer.tscn`, four under `Beers`; those under `InFridge` go to wherever the fridge stands) is drunk from the bag: `scripts/player/drink.gd` (`player.drink`), 3 s with the hands full, 25% sanity back (`Sanity` on the item). A second one within two minutes makes the view sway and blur. Signals `opened`, `swallowed`, `finished`, `got_drunk`, `sobered` are for sounds.
  The beginning (stand-ins, no hands): `arrival.tscn` is the cutscene before the night, through his eyes: one node under `Scenes` per short scene (move `From` and `To`; times, fades and what he puts down are on the node; lights under it shine only in that scene). `CarInside` is its stand-in for the car. The evening is the night look's (`evening` on the node in the group `night_look`, driven from Evening At Start to Evening At End, then 0); without one its own light `Dusk` shines.
  `opening.tscn` plays it first, then he wakes in the dark looking at `Clock`, sits up (`SitPoint`), takes the flashlight from the bag, and the player looks round with it until it finds the door: nothing is there, then a hand comes round its edge in the light and pulls it shut (signal `hand_reached_in`) (`scenes/props/clutter/bedside_clock.tscn`) and every clock (anything with `set_time`) says 2:30. It never plays in a check (a run of a scene in `tests/`), after dying or on Continue; E skips it. Its signals are for sounds. While the hand is at the door the view is held on it (`Staring` on the opening).
  Check: `-- --part=arrival` (headless); `tests/arrival_pictures.tscn` draws it.
  The second house key (stand-ins, `ClockPuzzle` in the route): `drain_watch.tscn` goes where the upstairs sink stands, turned the same way (`Drain` to look down, `Pipe` in the cupboard, which needs `wrench`); `wrench.tscn` lies in the garage on a stand-in bench;
  the pipe gives the watch (`watch_screen.tscn`, time rolled once a game by `WatchScreen.time_for`, never written out). `clock_setter.tscn` puts itself on the grandfather clock: E shows its face (`scripts/progression/dial_face.gd`), a hand is dragged, stepping back sets the clock.
  Every setting takes Sanity Cost and stirs the house, right or wrong; the right time adds `clock_time_set`, and `strongbox.tscn` (main bedroom) then stands open with `cellar_key_house_2`. Signals for sounds: `hands_set`, `opened`, `rattled`, `key_taken`, the pipe's `tried` and `opened`.
  The switch safe (stand-ins, `SwitchSafe` in the route, in the study): `safe_picture.tscn` is a picture that is moved aside; behind it `switch_safe.tscn` opens once the rooms in its Room Names are switched on or off as its pattern says
  (rolled once a game by `SwitchSafe.pattern_for`; only where the wall switches stand counts, `SwitchSafe.is_room_on`: a blown bulb or no power changes nothing). Open, E takes what is in it: `attic_hatch_key`, rounds and a battery.
  `photo_box.tscn` holds the hint: `photos_screen.tscn` shows the four sides of the house (`scripts/progression/house_photo.gd` draws the level's real windows, `Window_<room>`, lit where that room must be on). `Locks/AtticHatch` (`hatch_lock.gd`) locks the attic hatch until that key. Check: `-- --part=safe`.
  The keys come in a fixed order (the user's choice): attic, well, clock. The barn is locked (`Outside/BarnFront`, a stand-in front with `Door_Barn`; `barn_key` lies beside the attic's cellar key) and so is the garage's side door (`garage_key` comes up from the well with the cellar key: Also Gives on `WellDraw`).
  `StormTrip` under `Outside` (`scripts/progression/storm_trip.gd`): after the run from the well, once the pipe was tried and the wrench is not his, the outside doors take their key again; outside he is hunted (`take_form()` on the entity, again every Hunt Every); inside with the wrench and the doors shut they lock for good. Its signals are for the storm and the sounds. Check: `-- --part=clock`; `tests/clock_pictures.tscn` draws it.
  `cellphone.tscn` (`Cellphone` in the route): a moment after the first kill he takes out his own phone by himself (a stand-in drawn on the screen: no signal) and says a line; it adds `cellphone_tried`, where the journal's next thought begins. Signals `taken_out`, `no_signal_seen`, `put_away`. After the call upstairs `WayOut/PaperByThePhone` (a `story_trigger` with `Unless`) points at the torn piece that lies by that phone. Checked in `-- --part=fight` and `downstairs`.
  `journal.tscn` (J) keeps every note read (`Journal.keep_note`, which `note.tscn` calls) to read again, and things that are looked at (`Journal.keep_thing`: the torn note's table, the watch), and his thoughts: one `JournalLine` node under its `Lines` per step (Begins, Ends, the vague text, a clearer text and after how many seconds of play it is added). All of it lives in `Progress`. The lines in it were approved on 2026-12-22 and change as the game is played. Its screen is a stand-in; its signal `written` is for a sound. Check: `-- --part=journal`.
  The nodes under `Locks` lock doors of the house by name, so locks never go in the floor scenes. With `Says Nothing Untried` (every door to the outside, the garage's and the barn's) a door says "Open" until it was tried once, so nothing puts the player off trying.
  The autoload `Progress` (`scripts/autoload/progress.gd`) is one list of names of what has been taken, read or happened, plus the last
  checkpoint (in memory only so far). Steps are never numbered, so new ones can go in between.
  Dying gives back what was carried at the checkpoint, ammo too, but what was done stays done (the user's rule). The level starts again and `Route` puts things back.
  It is in `main.tscn`, so F5 plays it; `scenes/test/route_test.tscn` is only a copy of the main scene for the checks. Check it with `tests/route_check.tscn` (headless) after any change to it, the player or the doors: `-- --part=room`, `fight`, `door` and `downstairs`
  can run side by side, `--tape-first` tries the other order. `tests/route_pictures.tscn` draws it.
- `scenes/player/pistol.tscn` (`scripts/player/pistol.gd`): the pistol in the player's hand. It shoots on layers 1 and 4; anything with `take_shot(point, direction)` can be hit.
  Enemies that can be shot go on layer 4. Rounds are in `Inventory.rounds`; R takes the clip out and loads loose rounds from the box of ammo (`ammo.tres`) one by one; the trigger breaks it off. Times are on its root. Bullets leave holes, also on the far side of a door.
- `scenes/player/bat.tscn` (`scripts/player/bat.gd`, `player.bat`): the bat in the player's hand while the Inventory's weapon is `bat`. The blow lands 1 s after the click, reaches 1.5 m, and for 1 s after it the player can neither swing nor sprint (`can_sprint` on the player). Its numbers are on its root.
  What it meets gets `take_blow(point, strength)`, where 1 is one bullet's worth (the bat gives 0.5); something that only has `take_shot` gets one for every two blows. Signals `swing_started`, `swung`, `landed`, `missed`, `recovered` are for sounds. It is a stand-in shape.
  It is found by looking (`scenes/props/items/bat.tscn`, `Bat` in the route: the mudroom corner behind the coat rack); nothing in the game mentions it (the user's choice). Changing between bat and pistol goes through the bag. Check: `-- --part=bat`; `tests/bat_pictures.tscn` draws it.
- `scenes/ui/` holds the menus (`main_menu.tscn`, `pause_menu.tscn`, `settings_menu.tscn`); their shared look is `resources/ui/menu_theme.tres`.
  The main menu shows the real house: move its `Camera` to change the view; the drift is on its root. F5 still starts in `main.tscn`; F6 plays the menu.
  The autoload `Settings` (`scripts/autoload/settings.gd`) keeps the player's settings per PC. Menus are quiet and dark, no boxes.
  The autoload `SaveGame` (`scripts/autoload/save_game.gd`) is the one saved game: written by itself at every checkpoint and whenever something is done (`user://save.dat`), no slots, no saving by hand. Quitting is like dying: what was done stays done.
  Continue on the main menu reads it into `Progress` and loads the level, which then puts everything back as it does after dying. Start asks first when a save exists. Only a game begun from the main menu is saved (`is_on`), so a level run by itself or a check never touches it. Check: `tests/ui/save_check.gd`.
- Being hurt: the node `Health` on the player (`scripts/player/health.gd`): 100 in all, kept on its root. What wounds calls `hurt(amount, by)` (false: nothing happened, the last hit was under 1.5 s ago); a TV creature takes 20, an attic thing 35. At 0 it calls `Death` itself. What kills in one catch goes straight to `Death`.
  It never comes back by itself, only after dying. No health bar (the user's choice): `Health/Screen/Edges` (`scripts/ui/hurt_edges.gd`, look in `resources/ui/hurt_edges.gdshader`) makes the edges of the view red and veined, always see-through, reaching further in the less is left, with a red flash at each hit. Signal `was_hurt(amount, by, left)`. Check: `tests/ui/health_check.gd` (headless).
- Dying: the node `Death` on the player (`scripts/player/death.gd`) plays one of its `Scenes` through the player's own eyes, keeps the screen black for a moment and starts the level again.
  Anything that kills calls `kill(killer, kind)`; it also takes over by itself from any enemy that has `restart_when_caught` on and a signal `caught` or `caught_player`. Something without a body gives no scene, only the dark. An enemy whose `is_catch_false()` returns true gets the same up to the black, then no new level: its `wake_elsewhere()` is called in the dark and the player is given back; the black then fades like eyes opening and the view starts out of focus (`Waking` on `Death`, shader `resources/ui/wake_blur.gdshader`; signal `woke` when it is sharp).
  A death scene (`scenes/deaths/`, `scripts/deaths/death_scene.gd`) has its origin at the player's feet with -Z toward the killer. Its animation `kill` moves `Killer`, `Victim` and `Victim/Eyes`, which the camera follows; `Killers` on its root says who kills this way (empty: anyone). A scene that names the killer is taken before one for anyone: `death_by_crawler.tscn` is the Crawler's own, its model playing its `kill` (the Blender session's) while the player stays standing.
  All of it is stand-in: `scenes/deaths/stand_in_killer.tscn` and `scenes/player/player_body.tscn` (origin at the feet, front -Z) are boxes, to be replaced by the models. The signal `beat` (lunge, grab, lift, slam, stab, end) is for sounds. Check: `tests/ui/death_check.gd` (`-- film` saves pictures).
- Carried things: the autoload `Inventory` (`scripts/autoload/inventory.gd`) holds the bag (8 slots), the chest (16, shared by every
  `scenes/props/storage/storage_chest.tscn`) and the weapon in the hand. Ammo is the item `ammo`, counted in loose rounds; the gun's own rounds are `Inventory.rounds`. A new kind of item is an `Item` file in `resources/items/`; put it in the
  level with an `ItemPickup`. The bag screen is part of the player, and the game keeps running behind it (the user's choice).
- Notes to read: `NotePage` on the player (`scenes/ui/note_page.tscn`); `open(title, text)` shows one, about 15 lines at most. The game keeps running behind it too.
  A screen that does not pause the game joins the group `open_screen` and has `close()`, so Esc closes it before pausing.
- Checks for the menus, settings, bag, chest and notes are in `tests/ui/`, each with its run line at the top. They draw, press real keys, and put the player's settings back at the end.
- `scenes/dev/dev_panel.tscn` is the F1 panel for tuning while playing, plus FPS, draw calls and triangles. It is for development
  only and removes itself from exported releases. Add a slider as one line in `SLIDERS` in `scripts/dev/dev_panel.gd`.
- New windows: instance `scenes/props/window.tscn` and turn on Editable Children to resize it.
- `scripts/tools/export_house_glb.gd` writes `assets/models/house_graybox.glb`, the reference for
  modelling the real house in Blender.
- Blueprints in `docs/blueprints/` are drawn by `scripts/tools/blueprint_svg.ps1` and `site_svg.ps1`.
  They are drawings only: if you move something in a scene, update the drawing's numbers too.
  `placement.html` holds copies of the floor plans with a grid in Godot metres (point to read X and Z): redo it when the plans change.

## Link between Claude and the Godot editor

- This project has its own link, apart from Hollow Crown's: `.mcp.json` runs the godot-ai helper on ports 8020 and 9520,
  and `[editor_overrides]` in `project.godot` puts the editor add-on on the same ports.
- The helper version in `.mcp.json` must match `addons/godot_ai/plugin.cfg` (now 4.6.2). Update both together.
- Before using the godot-ai tools, list the sessions and check that the project path is this folder.
- Taking turns: before changing anything through the user's open editor, or merging into `main` in `C:\horror-game`, make the
  folder `C:/horror-game/.godot/editor-turn` with a `who.txt` (session name, time), and remove it when done. If it already
  exists, wait. Just looking needs no turn.
- Merging: only the overseer session ("Horror game repository setup") merges branches into `main`, one at a time, and only while
  the user's game is stopped. When a step is finished and the user says it is ready: merge `main` into your branch, test it there,
  commit, then message the overseer with your branch, what changed, what you checked, and what must be placed in `main.tscn`.
  The main PC session ("Horror game (PC)") works directly in `C:\horror-game` and still commits its own work on `main`.
- Problems with the game that cross areas, or that nobody owns, go to the overseer. It fixes them or sends them to the owner.
- After the merge, the session that made a piece places it in `main.tscn` through the open editor. Add only your own nodes, and
  ask the user before saving the scene.
- Drawing tests: only one at a time across all sessions. A drawing test is any Godot run a session starts without `--headless`.
  First make the folder `C:/horror-game/.godot/draw-test` with a `who.txt` (session name, time), always in the main folder. If it
  already exists, wait. Give the run a time limit (300 seconds or less unless it truly needs more) and remove the folder when it
  ends. Ask the owner before removing one older than 15 minutes.

## Quick standards

- GDScript with static typing everywhere. snake_case files, PascalCase nodes and classes.
- Signals up, method calls down. Shared state only in autoloads. Tunables are `@export`.
- All input through InputMap actions.
- Keep the game runnable after every session; commit after each working step.
