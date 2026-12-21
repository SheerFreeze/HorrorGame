# Handoff between computers

What is done, what is waiting, and how to carry on with this game on another computer.
Written 21 December 2026, moving from the PC to the laptop. Story decisions are not repeated here: they are in the
[build doc](https://claude.ai/artifact/WS7MTeh4175KsdzY9fwfa1).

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
```

| Session | Works on | Owns |
|---|---|---|
| Overseer | `main`, merging only | Merges, checks, problems that cross areas, this file, pushing |
| Editor and models | `main`, in the project folder | Props and furniture, help in Godot, the room nodes, blueprints |
| Entity | `claude/entity-049148` | The entity, its forms, its scares, sanity |
| Progression | `claude/progression-690869` | Story path, locks, keys, notes, checkpoints, shooting |
| UI and settings | `claude/ui-settings-776d3c` | Menus, bag, chest, note page, key bindings |
| Sound | `claude/sound-clock` | All sounds and their mix |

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
| `res://tests/doors_check.tscn`, `footsteps_check`, `rain_check`, `tv_sounds_check`, `clicks_check` | They end without errors |
| `--quit-after 300` (main scene) and `res://scenes/ui/main_menu.tscn` | They start without errors |
| `res://tests/door_hand_check.tscn` | On the entity branch only, until it is merged |
| `--path . -s res://tests/ui/bag_check.gd` and the others in `tests/ui/` | On the UI branch until it is merged. They draw and press real keys: one at a time, without `--headless`, hands off the mouse |
| `res://tests/route_check.tscn` | On the progression branch only, until it is merged |

Run the whole entity check in one go as well as in parts: some faults only show that way.

## In the main game

- The house and property, the night look and rain, and the first furnished rooms (see Rooms and props).
- The entity with three hunting forms (Crawler, Tall One, Still One), copies of furniture, the hand from below, and the TV scare.
- Doors, footsteps, rain, TV static, and flashlight, switch and lamp clicks.
- Main menu, pause menu, settings with brightness and key bindings, bag, storage chest, pistol and clips as items.
- The note page and the keys to shoot, aim and reload. They get used once the progression branch is merged.
- Story props in `scenes/props/clutter`, `closet`, `items` and `blood`. Placed in the route on the progression branch, not in `main.tscn`. Their look is not approved yet.

## On branches, not merged

Each waits for the user to try it and say it is ready.

| Branch | Holds | Before merging |
|---|---|---|
| `claude/progression-690869` | The path from waking up to the end of the phone call, with the real props, the note page and the entity's door hand; the pistol that shoots, checkpoints, and the opening's sounds. Play it in `res://scenes/test/route_test.tscn` | Merges cleanly. The user plays it first |
| `claude/entity-049148` | The figure in the hall, the footsteps that follow you, the hand that closes the bedroom door, `can_haunt` (switches off everything without a body), a cheaper furniture copy, and `docs/entity_plan.md`: what is decided, suggested and open for the entity | Fits `main`. The user looks at the figure, the follower's face and the door hand first |
| `claude/ui-settings-776d3c` | Nine checks for the menus, settings, bag and notes, in `tests/ui/` | Merges cleanly |
| `claude/sound-clock` | The scripts that cut the sounds, in `scripts/tools/audio/` (they need Node.js). The clock's sounds are next | Merges cleanly |
| `claude/sound-4b679d` | The opening's sounds. The progression branch already contains them | Do not merge it by itself |
| `claude/sound-tv`, `claude/sound-clicks` | Already in `main` | - |

**Shared pieces.** The progression branch carries exact copies of the entity's door hand (`scenes/enemies/door_hand.tscn` and its script).
Change them on both branches, or merge one branch first.

**The first enemy** is a stand-in on the progression branch (`scenes/progression/hall_thing.tscn`, `scripts/progression/hall_thing.gd`), with 5 body hits
or 2 head hits. The entity session builds the real one. It must keep:
- `start()`, `take_shot(point, direction)`, `died`, `caught_player` and `state`, on physics layer 4 (value 8).
- On dying: `Progress.remember_place(&"hall_thing_dead", global_transform)` and `Progress.add(&"hall_thing_dead")`. If `Progress` already has that
  name, it lies there dead from the start.

**The progression branch, after it is merged:**
- Place in `main.tscn`, asking before saving: `route.tscn` at the root, the child's bed and pillow, and a nightstand in Bedroom 1.
  `route_test.tscn` shows where, under `FurnitureToPlace`.
- Bedroom 2's door hinges must be flipped in the real house as in `route_test.tscn`. That is a floor scene, so ask the user first.
- Still without sound: the gun, hanger, tape, phones and first enemy. Texts in brackets show where the tape, dead tone and growl belong.
- `can_haunt` does nothing until the entity branch is merged too, so the entity may show small things too early.
- Checkpoints are kept in memory only.
- `docs/progression/path_plan.html` is out of date. The build doc's decision log is right.

A new entity session reads `docs/entity_plan.md` on its branch first.

## Next

1. The user plays the route test. Then progression and entity are merged, one at a time.
2. After the phone call: finding the way out of the house. Where the door key is and what guards it.
3. Entity: the first enemy in the upstairs left hall, the remaining scares, what a shot does to it, then the stalker outside.
4. Sounds: the clock, then the gun, the hanger, the tape and the TV scare's hit.
5. Saving to disk, so Continue in the main menu can work.

## Rooms and props

- **Furnished:** Bedroom 2, great room, kitchen.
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
- **Pistol and clip** are items without a model, and are not placed.
- **Silent so far:** the bag, chest, notes, menus, fridge and clock.
- **Not tried on the laptop:** graphics levels, brightness and menu loading time.

## Sounds to make

In this order:
1. The grandfather clock: ticks, hour strike and stopping dead.
2. House creaks, wind and woods.
3. One sound for picking things up, with the pistol and its clips (suggested, not agreed).

Files the user still has to download for the clock (all CC0):
- Bell, one of the two: [deep](https://freesound.org/people/TRP/sounds/577091/) or [off-key](https://freesound.org/people/Fission9/sounds/459811/)
- [Ticks](https://freesound.org/people/3bagbrew/sounds/73351/)
- [Stopping](https://freesound.org/people/Vrymaa/sounds/797574/)

The TV scare's hit is made by the user: 48 kHz, 24-bit, mono WAV, peak -3 dBFS, attack under 5 ms, about 0.5 s plus its tail. It goes in
`Scare` on the top node of `scenes/audio/tv_sounds.tscn`. The user also makes the scare hits, drones and chase music; the sound session helps.

For the path up to the phone call, suggested and not agreed. Nothing is made until the user has played it and agreed on each one:

| Sound | Who makes it |
|---|---|
| Pistol: shot, dry click, reload, hit | Sound session, from CC0 recordings |
| Picking the closet latch: three scrapes, then pulling away | Sound session |
| Moving clothes, the blanket and the lid; picking up the gun | Sound session |
| Phones: dead tone, a ring that cuts off, handset put down | Sound session |
| Growling on the phone, about 9 s | The user |
| The tape: the family, the screams, the slowdown | Both. Agree first whether the slowdown is in the file or done by the game, so it does not happen twice |
| The hand on the door and the first enemy | Waits for their final versions |

Nobody has listened to the footsteps in the hidden passage, or the rain in the broom, linen, Bedroom 3 and Bedroom 4 closets.

## Questions still open for the user

Check the build doc first: some may have been answered since.
- Is the door key in a box with a three-number lock, or in a locked study?
- Does the first enemy walk slowly and then rush (suggested), or charge at once? Does it take 5 body hits or 2 head hits?
- What does a hit do to the entity while it hunts? Suggested: it buys a few seconds.
- Which events happen outside?
- Do the figure, the follower's face and the door hand look right?
- Does the stretch from waking up to the phone call play right?
- What happened to the family on the tape, and how is that recording made?
- May Bedroom 2's door hinges be flipped?
- The gun reloads only when it is empty, so no rounds are lost. Is that right?
- What happens if the stalker outside reaches the player unnoticed? Suggested: a chase with a second's head start.
- Does the player see the rounds left only in the bag, or on the screen? Suggested: only in the bag.
- Which bell for the clock, deep or off-key?
- Does the user make the TV scare's hit, or is a stand-in wanted for now?
- Is the look of the story props and the note page right?
- Which rooms get a storage chest?
- Who builds saving to disk, and is it next? Suggested: progression.
- Not asked yet: door handles and keyholes, the dark lining in the wall hole, a battery meter on screen, a reduced-gore option, and whether the finished game starts fullscreen.
- Offered, not chosen: breaker box, music box, rocking chair, readable binder and guest book, a working mirror, rotted versions of props.
