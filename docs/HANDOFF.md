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
| `res://tests/route_check.tscn` | On the progression branch only, until it is merged |

Run the whole entity check in one go as well as in parts: some faults only show that way.

## In the main game

- The house and property, the night look and rain, and furniture in Bedroom 2, the great room, the kitchen, the laundry and more.
- The entity with three hunting forms (Crawler, Tall One, Still One), copies of furniture, the hand from below, and the TV scare.
- Doors, footsteps, rain, TV static, and flashlight, switch and lamp clicks.
- Main menu, pause menu, settings with brightness and key bindings, bag, storage chest, pistol and clips as items.
- The note page and the keys to shoot, aim and reload. Nothing uses them yet: that comes with the progression branch.
- Story props in `scenes/props/clutter`, `closet`, `items` and `blood`. Built, not placed, and their look is not approved yet.

## On branches, not merged

Each waits for the user to try it and say it is ready.

| Branch | Holds | Before merging |
|---|---|---|
| `claude/progression-690869` | The path from waking up to the end of the phone call, the pistol that shoots, checkpoints, and the opening's sounds. Play it in `res://scenes/test/route_test.tscn` | Conflicts with `main` in `scenes/player/player.tscn`: both add nodes, keep both. Notes still have to use the note page. Start in the main menu must also clear `Progress` |
| `claude/entity-049148` | The figure in the hall, the footsteps that follow you, the hand that closes the bedroom door, `can_haunt` (switches off everything without a body), and a cheaper furniture copy | Merges cleanly |
| `claude/sound-clock` | Nothing yet: the clock's sounds are next | - |
| `claude/sound-4b679d` | The opening's sounds. The progression branch already contains them | Do not merge it by itself |
| `claude/sound-tv`, `claude/sound-clicks` | Already in `main` | - |

## Next

1. The user plays the route test. Then progression and entity are merged, one at a time.
2. After the phone call: finding the way out of the house. Where the door key is and what guards it.
3. The rest of the ten scares, then what a bullet does to the entity.
4. Sounds: the clock, then the gun, the hanger, the tape and the TV scare's hit.
5. Saving to disk, so Continue in the main menu can work.

Known gaps: doors have no handle or keyhole, the hole in the closet wall looks clean inside, the mirror does not reflect,
the welcome binder and guest book cannot be read, and the TV scare has no loud sound.

## Questions still open for the user

Check the build doc first: some may have been answered since.
- Is the door key in a box with a three-number lock, or in a locked study?
- What happens if the stalker outside reaches the player unnoticed? Suggested: a chase with a second's head start.
- Does the player see the rounds left only in the bag, or on the screen? Suggested: only in the bag.
- Which recordings should the clock use for its bell, ticks and pendulum?
- Is the look of the story props right?
