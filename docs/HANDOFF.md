# Handoff between computers

What is done, what is waiting, and how to carry on with this game on another computer.
Last written 22 December 2026, moving from the laptop back to the PC. Story decisions are not repeated here: they are in the
[build doc](https://claude.ai/artifact/WS7MTeh4175KsdzY9fwfa1).

**Since the PC:** the laptop merged the grandfather clock's sounds, the story route (waking up to the end of the phone call), and
wind, house creaks, woods and a far-off fox. `main` and all four branches are pushed and match GitHub. Every folder was clean.
On the PC, pull first: its own copy is behind. Its old sessions knew nothing of this, so start them fresh from this file.

## Switching computers

Work on one computer at a time. `scenes/main.tscn` cannot be merged by hand, so never place furniture on both.

**Before leaving a computer**
1. Stop the game, save every scene, close Godot.
2. Every session commits its work to its own branch.
3. The overseer updates this file and pushes `main` and all the branches, once the user says so.
- The F1 panel's values and the game settings stay on each computer. To keep tuned F1 values, press Copy changes and have a session put them in the scenes.

**On the other computer**
1. In the project folder, run `git status`. If it lists changes, commit or ask about them first. Never throw them away.
2. Run `git fetch origin`, then `git switch main` and `git pull --ff-only`. If git refuses, stop and look at why. Never force it.
3. Open the project in Godot 4.7.2 (standard, not .NET) and let it finish importing before pressing F5.

No copy there yet: `git clone https://github.com/SheerFreeze/HorrorGame.git C:\horror-game`

For Claude to work in the open editor, `uv` must be installed (`.mcp.json` starts the helper with `uvx`), and the
Godot AI plugin must be on in Project Settings > Plugins.

## Setting up the sessions

Sessions do not move between computers, only their branches do. Start one session in the project folder and say:

> You are the overseer of this game. Read CLAUDE.md, docs/HANDOFF.md and the build doc, then set up the sessions listed in the handoff.

The overseer makes a folder for each branch and starts a session in it. Keep the branch names, so the work can go back:

```
git worktree add .claude/worktrees/entity claude/entity-049148
git worktree add .claude/worktrees/progression claude/progression-690869
git worktree add .claude/worktrees/ui claude/ui-settings-776d3c
git worktree add .claude/worktrees/sound claude/sound-clock
git worktree add .claude/worktrees/blender claude/blender-models-c89bc0
```

| Session | Works on | Owns |
|---|---|---|
| Overseer | `main`, merging only | Merges, checks, problems that cross areas, this file, pushing |
| Editor and models | `main`, in the project folder | Props and furniture, help in Godot, the room nodes, blueprints |
| Entity | `claude/entity-049148` | The entity, its forms, its scares, sanity |
| Progression | `claude/progression-690869` | Story path, locks, keys, notes, checkpoints, shooting |
| UI and settings | `claude/ui-settings-776d3c` | Menus, bag, chest, note page, key bindings |
| Sound | `claude/sound-clock` | All sounds and their mix |
| Blender models | `claude/blender-models-c89bc0` | Models made in Blender, one piece at a time, each with a build script |

They do not all have to run. Start the ones that are needed.

How they work together is in `CLAUDE.md` under "Link between Claude and the Godot editor": taking turns in the editor, one
drawing test at a time, and only the overseer merges. In short:
- Each session merges `main` into its branch before each step, tests there, commits, and hands over when the user says it is ready.
- The overseer merges one branch at a time, only while the game is stopped, after running the checks below.
- If a merge changes `project.godot`, the user saves first and picks Project > Reload Current Project afterwards.
- A session says what was seen or heard, and what was only checked.

On the PC, tests start through a hidden launcher that is not part of this project. Elsewhere, run Godot with `--headless`.

## Checks before a merge

All run with `godot --headless --path <folder> <test>`. Import first in a new folder: `godot --headless --path <folder> --import`.

| Test | Good result |
|---|---|
| `--fixed-fps 60 res://tests/entity_check.tscn` | `RESULT: PASS (0 failed)`, about a minute. Parts can run side by side: `-- --part=hide` |
| the same with `-- --scene=res://scenes/<copy>.tscn` | The same, in a copy of the main scene with unsaved furniture |
| `res://tests/doors_check.tscn`, `footsteps_check`, `rain_check`, `tv_sounds_check`, `clicks_check`, `clock_sounds_check`, `ambience_check`, `opening_sounds_check` | They end without errors; the footsteps, clock and ambience ones print `RESULT: PASS (0 failed)`. Footsteps and ambience listen to real sound: run them alone, never with `--fixed-fps` |
| `--quit-after 300` (main scene), `res://scenes/ui/main_menu.tscn` and `res://scenes/test/route_test.tscn` | They start without errors |
| `--fixed-fps 60 res://tests/route_check.tscn` | `RESULT: PASS (0 failed)`, about 4 minutes. Also `-- --tape-first`, and `-- --part=door`, which only runs in parts. Parts: `room`, `fight`, `door`, `downstairs`, `wayout` |
| `res://tests/key_box_check.tscn` and `res://tests/gun_phone_check.tscn` | `RESULT: PASS` |
| `--fixed-fps 60 res://tests/door_hand_check.tscn` and `hall_enemy_body_check` | `RESULT: PASS (0 failed)`. Without `--fixed-fps 60` their timing fails |
| `--path . -s res://tests/ui/bag_check.gd` and the others in `tests/ui/` | On the UI branch until it is merged. They draw and press real keys: one at a time, without `--headless`, hands off the mouse |

Read a test's first lines before running it: they say how. Run the whole entity check in one go as well as in parts: some faults only show that way.

## In the main game

- The house and property, the night look and rain, and the first furnished rooms (see Rooms and props).
- The entity with three hunting forms (Crawler, Tall One, Still One), copies of furniture, the hand from below, and the TV scare.
- A figure that stands down a hall, in a doorway, up the stairs or outside a window, and footsteps that follow the player indoors (turning round kills
  1 time in 8; nothing may hint at that). Both start by themselves below about 70% sanity. `can_haunt` off switches off everything without a body;
  the route uses it for the opening. Nobody has played either scare. Their looks are stand-ins.
- Doors, footsteps, rain, TV static, the grandfather clock, and flashlight, switch and lamp clicks. The clock itself is not placed yet.
- Wind, house creaks, creaking trees, snapping branches and a far-off fox (`scenes/audio/ambience.tscn`, the user approved them). Not placed in
  `main.tscn` yet: one instance at the root, next to `RainSound`, at 0,0,0. It follows the rain's zones. Listen in `scenes/test/ambience_sound_test.tscn`.
- Main menu, pause menu, settings with brightness and key bindings, bag, storage chest, and the pistol with a box of ammo as items.
- The pistol loads loose rounds one by one (clip out 0.9 s, 0.6 s a round, clip in; the trigger breaks it off), has a Blender model
  (`assets/models/weapons/pistol.glb`, built by `assets/models/src/pistol/build_pistol.py`) and sounds: shot, dry click, clip, rounds, a hit on a body.
  Bullets in walls and doors are still silent.
- The phones ring, pick up, hang up and give a dead line. The growl is an empty slot for the user's own file.
- Short message lines on the screen in the menu's look; a new line replaces the old one.
- The way out after the phone call, mechanics only: a note with the key box number torn in three pieces (Bedroom 1 nightstand, the fridge, a desk in
  the study; a stand-in study key hangs by the entrance hall phone), a table screen where the pieces are dragged together, and the key box
  (`scenes/props/storage/key_box.tscn`) with a number rolled new each game. Its key opens all three outside doors. Checked headless only:
  nobody has dragged the pieces or turned the wheels by hand. Places and hint wording are stand-ins the user may change.
- The story path from waking up to the end of the phone call (`scenes/progression/route.tscn`): the hand at the bedroom door, the hanger and the closet latch,
  the tape, the first enemy (heavy footsteps around the corner, then a screaming charge; 5 body hits or 2 head hits), the pistol that shoots,
  checkpoints, the phones and the opening's sounds. The user played it and said it was ready. It is not placed in `main.tscn` yet:
  F5 starts the house without the story. Play it in `res://scenes/test/route_test.tscn`.
- The child's closet has a regular 2.3 m door, so everything can follow the player in (the user's choice). Bedroom 2's door hinges are flipped,
  so the gap and the hand show from the bed (the user's yes).
- Story props in `scenes/props/clutter`, `closet`, `items` and `blood`, used by the route. Their look is not approved yet.

## On branches, not merged

Each waits for the user's word on how it plays. Stand-in looks need no approval for now (the user, 21 Dec): this pass is a rough draft of the mechanics.

| Branch | Holds | Before merging |
|---|---|---|
| `claude/progression-690869` | Already in `main` (the way out, merged at f828de2). The next stretch of the story goes on here | - |
| `claude/entity-049148` | Already in `main` (the figure, the follower, `can_haunt`, merged at 303cdf5). Being built: the house joining in (doors, the fan, the cellar bulb, the fridge, the clock striking thirteen, lamps going out along a hall) | The user's word on how it plays |
| `claude/ui-settings-776d3c` | Already in `main`: the box of ammo, the message lines and the checks in `tests/ui/` (merged at 86c979c). Being built: the death scene, seen through the player's eyes | The user's word on its pictures. The first enemy's `restart_when_caught` switch for it is in `main` already |
| `claude/sound-clock` | Already in `main`: the clock, wind, creaks, woods and fox, the pistol and phone sounds (merged at 3743ac6), and the sound cutting scripts. The next sounds go on here | - |
| `claude/blender-models-c89bc0` | Already in `main`: the pistol's model (merged at 15e7915). The next models go on here | `.blend` files are not committed, because Blender writes the computer's user folder into them; each model is rebuilt from its build script |
| `claude/sound-4b679d` | The opening's sounds. The progression branch already contains them | Do not merge it by itself |
| `claude/sound-tv`, `claude/sound-clicks` | Already in `main` | - |

**Shared pieces.** `main` now has the door hand (`scenes/enemies/door_hand.tscn` and its script) and the first enemy's body
(`scenes/enemies/hall_enemy_body.tscn` and its script and check), copied from the entity branch. The entity branch holds the same files: change them there
and merge `main` into it first, so the two never drift.

**The first enemy's behaviour** is in `scenes/progression/hall_thing.tscn` and `scripts/progression/hall_thing.gd`, with the entity session's body.
If the entity session takes it over, it must keep:
- `start()`, `take_shot(point, direction)`, `died`, `caught_player` and `state`, on physics layer 4 (value 8).
- On dying: `Progress.remember_place(&"hall_thing_dead", global_transform)` and `Progress.add(&"hall_thing_dead")`. If `Progress` already has that
  name, it lies there dead from the start.

**The route, now that it is merged:**
- Still to place in `main.tscn` by the progression session, asking before saving: `route.tscn` at the root, the child's bed and pillow, and a nightstand
  in Bedroom 1, and a desk in the study at about (5.12, 0, 0.75). `route_test.tscn` shows where, under `FurnitureToPlace`.
- The first enemy's footsteps and scream are stand-ins. Still without sound: the hanger and the tape. A text in brackets shows where the growl belongs.
- Checkpoints are kept in memory only.
- `docs/progression/path_plan.html` is out of date. The build doc's decision log is right.

A new entity session reads `docs/entity_plan.md` on its branch first.

## Next

1. Place in `main.tscn`, asking before saving: the route with its bed, pillow, nightstand and study desk (progression), and `ambience.tscn` (sound).
   On the PC this waits for Project > Reload Current Project in the open editor.
2. The user plays the way out by hand, then decides what taking the key does (suggested: every light goes out and a hunt starts; a checkpoint at the box).
3. Entity: the house joining in (being built), what a shot does to it, then the stalker outside. UI: the death scene.
4. Sounds: bullets hitting walls and doors (sources picked, the user downloads them), a pickup sound (suggested, not agreed), then the hanger, the tape and the TV scare's hit.
   Cutting new sounds needs Node.js: installed on the laptop, check the PC.
5. Saving to disk, so Continue in the main menu can work.

## Rooms and props

- **Furnished:** Bedroom 2, great room, kitchen. **The whole house is furnished in a copy,** `scenes/test/main_furnished.tscn` (43 new plain pieces under `Rooms`), for the user to change and try with F6. `main.tscn` is not changed: until the copy replaces it, place furniture only in the copy. Ceiling lights and wall switches are still missing; doors and the entity's paths were checked, the look in the dark and the speed were not.
- **Started:** Bedroom 3 (a bed), laundry (water heater and washer), entrance hall (coat rack).
- **Empty, room node ready:** left hall, right hall, dining room, study, cellar.
- **Empty, no room node yet:** every other room, including the child's room, bathrooms, closets, pantry, mudroom and garage.
- **No ceiling lights or wall switches** are placed anywhere yet. Place them with the furniture, then clutter and curtains.
- **Built, not placed** (all under `scenes/props/`): the story props, `lights/` except the table lamp, all of `clutter/`, `storage/storage_chest.tscn`, and
  from `furniture/` the grandfather clock, bookshelf, dining table, chairs, sideboard, single bed, toy chest, bathroom pieces, dryer, chest freezer,
  workbench, metal shelf, crate, barrel and cardboard box.

## Known gaps

- **Doors** have no handle or keyhole, so the key has nowhere to go.
- **The hole in the closet wall** looks clean and white inside. Idea: a dark lining about 5 mm thick.
- **Props:** the mirror does not reflect, the binder and guest book cannot be read, a phone's cord does not follow its handset, curtains do not move in play.
- **Kitchen fridge:** it stood about 27 cm from the counter it faces when last measured, so it may not open fully.
- **Great room TV stand:** it stands 8 cm into the floor (Y -0.08).
- **Main menu:** Continue is greyed out until the game can save to disk. Leaving to the main menu loses the run without asking.
- **Starting scene:** F5 starts in the house. A finished build should start in `scenes/ui/main_menu.tscn`; the user has not decided when.
- **The pistol and its box of ammo** are not placed in the house; the route hands them out.
- **Silent so far:** the bag, chest, notes, menus and fridge.
- **Graphics levels and loading times** were measured on the laptop with the UI branch's speed check; brightness was not judged by eye.

## Sounds to make

1. One sound for picking things up, with the pistol and its clips (suggested, not agreed).

The TV scare's hit is made by the user: 48 kHz, 24-bit, mono WAV, peak -3 dBFS, attack under 5 ms, about 0.5 s plus its tail. It goes in
`Scare` on the top node of `scenes/audio/tv_sounds.tscn`. The user also makes the scare hits, drones and chase music; the sound session helps.

For the path up to the phone call, suggested and not agreed. Nothing is made until the user has played it and agreed on each one:

| Sound | Who makes it |
|---|---|
| Pistol: shot, dry click, reload, hit | Done and in `main`. Bullets in walls and doors still to make |
| Picking the closet latch: three scrapes, then pulling away | Sound session |
| Moving clothes, the blanket and the lid; picking up the gun | Sound session |
| Phones: dead tone, a ring that cuts off, handset put down | Done and in `main` |
| Growling on the phone, about 9 s | The user |
| The tape: the family, the screams, the slowdown | Both. Agree first whether the slowdown is in the file or done by the game, so it does not happen twice |
| The hand on the door and the first enemy | Waits for their final versions |

Nobody has listened to the footsteps in the hidden passage, or the rain in the broom, linen, Bedroom 3 and Bedroom 4 closets.

## Questions still open for the user

Check the build doc first: some may have been answered since.
- What does taking the key from the key box do? Suggested: every light goes out and a hunt starts.
- Is the first death scene (through the player's eyes) the right direction? The UI session has pictures.
- Does the first enemy walk slowly and then rush (suggested), or charge at once? Does it take 5 body hits or 2 head hits?
- What does a hit do to the entity while it hunts? Suggested: it buys a few seconds.
- Which events happen outside?
- Does the stretch from waking up to the phone call play right?
- What happened to the family on the tape, and how is that recording made?
- The gun now loads loose rounds one by one from a box of ammo (the owner's direction). Still to ask: seconds per round (now 0.6), and whether pulling the trigger should break it off (it does now).
- What happens if the stalker outside reaches the player unnoticed? Suggested: a chase with a second's head start.
- Does the player see the rounds left only in the bag, or on the screen? Suggested: only in the bag.
- Does the user make the TV scare's hit, or is a stand-in wanted for now?
- Is the look of the story props and the note page right?
- Which rooms get a storage chest?
- Who builds saving to disk, and is it next? Suggested: progression.
- Not asked yet: door handles and keyholes, the dark lining in the wall hole, a battery meter on screen, a reduced-gore option, and whether the finished game starts fullscreen.
- Offered, not chosen: breaker box, music box, rocking chair, readable binder and guest book, a working mirror, rotted versions of props.
