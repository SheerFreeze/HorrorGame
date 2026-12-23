# Handoff between computers

What is done, what is waiting, and how to carry on with this game on another computer.
Last written 23 December 2026 on the PC. How each thing works is in `CLAUDE.md`; story decisions are in the
[build doc](https://claude.ai/artifact/WS7MTeh4175KsdzY9fwfa1).

**Since the last handoff:** everything finished on the PC is in `main` and pushed. The sessions' unfinished branches are only on the PC
(see On branches). Sessions on the laptop are older than this file: start them fresh from it.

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

The overseer makes a folder and a branch from `main` for each session that is needed: `git worktree add .claude/worktrees/<name> -b <branch> main`.
The laptop's own copies of the branches below are old and all inside `main`; bring one up to date with `git merge --ff-only main` in its folder.
Ask first whether the PC still has unfinished work in that area.

| Session | Branch on the PC | Owns |
|---|---|---|
| Overseer | `main`, merging only | Merges, checks, problems that cross areas, this file, pushing |
| Editor and models | `main`, in the project folder | Props and furniture, help in Godot, the room nodes, the attic, blueprints |
| Entity | `claude/entity-049148` | The entity, its forms, its scares, sanity |
| Progression | `claude/progression-690869` | Story path, locks, keys, notes, saving, the lanes outside |
| UI and settings | `claude/ui-settings-776d3c` | Menus, bag, chest, health, key bindings, the death scene |
| Sound | `claude/sound-tv-spell` | All sounds and their mix |
| Blender models | `claude/blender-models-c89bc0` | Models made in Blender, each with a build script |
| Underworld | `claude/underworld-73384f` | The way down, the realm and the way back |
| Monster effects | `claude/monster-effects-8d5d0e` | Shadow and smoke effects on the monsters |
| Performance | `claude/performance-a842c2` | Measuring and speeding up |

They do not all have to run. Start the ones that are needed.

How they work together is in `CLAUDE.md` under "Link between Claude and the Godot editor": taking turns in the editor, one
drawing test at a time, and only the overseer merges. In short:
- Each session merges `main` into its branch before each step, tests there, commits, and hands over when the user says it is ready.
- The overseer merges one branch at a time, only while the game is stopped, after running the checks below.
- If a merge changes `project.godot`, the user saves first and picks Project > Reload Current Project afterwards.
- A session says what was seen or heard, and what was only checked.

On the PC, tests start through a hidden launcher that is not part of this project. Elsewhere, run Godot with `--headless`.

## Checks before a merge

All run with `godot --headless --path <folder> <test>`. Import first in a new folder, twice if it prints `f.is_null()`:
`godot --headless --path <folder> --import`. Run several side by side, but no more than the computer can take.

| Test | Good result |
|---|---|
| `--fixed-fps 60 res://tests/entity_check.tscn` | `RESULT: PASS (0 failed)`, 5 to 6 minutes. Run it whole and in parts (`-- --part=rooms`): some faults only show one way |
| `--fixed-fps 60 res://tests/route_check.tscn` | The same. Also `-- --tape-first`, and the parts named at the top of the script |
| `res://tests/*_check.tscn` | `RESULT: PASS` or an end without errors. The first lines of each script say how to run it; those that listen to real sound run without `--fixed-fps` |
| `-s res://tests/ui/<name>_check.gd` | `fails: 0`. Some draw and press real keys: one at a time, hands off the mouse |
| `--quit-after 300` for the main scene, `res://scenes/ui/main_menu.tscn` and `res://scenes/test/route_test.tscn` | They start without errors |

Known to fail with `--headless` and pass with a window, because the bag cannot open: 15 lines of `bag_check`, "it moves clear of the open bag" in
`message_line_check`, and "Start: the game, empty bag, mouse caught" in `main_menu_check`.

Only one check that draws at a time. Merge to `main` only while the game is stopped.

## In the main game

F5 starts at the main menu, and the game plays from waking up. In `main` since the last handoff:

- **The house:** furnished rooms with several versions of most pieces, lamps and wall switches, doors, drawers and cupboards that open, slate blue
  outside, the finished bedroom he wakes in, and the attic with its maze and creatures.
- **Story:** the way out with the torn note and key box, the study safe, the three cellar door keys, the well and its rope, the orchard, the barn road
  with its gates, light lever and pole lights, beer, the journal, and saving.
- **The entity:** more forms and lies, the changing rooms, the slow one, the Crawler on the ceiling, the red lamp standoff.
- **Below:** the way down, the realm's cell and the escape from it. The stairs fight is being rebuilt.
- **Player:** the bat, the pistol with loose rounds, 100 health with red edges on the screen, the death scene.
- **Sounds:** drawers and doors, the attic creatures, the bat, the far-off crash, the slow one, the ceiling Crawler, phones muffled between floors.

## On branches, not merged

On the PC only, none of it pushed. Do not start the same work on another computer.

| Branch | Holds | Waits for |
|---|---|---|
| `claude/ui-settings-776d3c` | Bandages (approved) | Joining with the beer in `item.gd` and `bag_screen.gd` |
| `claude/entity-tv` | The rebuilt TV with its creatures, the hunt at the door, the shape in the glass, the false wall's fix | Joining with player health, now in `main` |
| `claude/entity-outside` | The hunt in dark lanes, creatures outside, pole lights that give no sanity | Being built |
| `claude/entity-049148` | The creature in the tall grass | Being built |
| `claude/underworld-73384f` | The way down with the crawl chase | The user plays it; then the stairs fight. Goes in with or after the second cellar bat |
| `claude/sound-tv-spell` | Sounds for the rebuilt TV | Being built |
| `claude/performance-a842c2` | No flashlight shadows from furniture over 20 m away | Measuring |

## Known gaps

- Nobody has walked the barn road or the orchard by hand, or heard the newest sounds in the game. There are no fences yet, so the gates can be walked around.
- In a dark lane the hunt is a stand-in, and pole lights still give a little sanity back, until `claude/entity-outside` is in.
- Continue starts with full health: health is not saved. It should be before creatures use it. So far no creature hurts the player.
- No bandages are placed in the house, and two attic scare spots are empty.
- The mirrors do not reflect.
- The player loses the gun on the stairs and has no weapon for the final battle yet.
- The big source files of the Meshy models are only on the PC. `.blend` files are not committed, because Blender writes the computer's user folder into them.

## Next

1. The user plays the barn road and orchard. How it feels decides how the windmill and orchard lanes are built.
2. Place the house-to-barn fence (waits for the user's yes).
3. Hand over and merge the branches above, each after the user's word.
4. The final battle in the pasture, in a shape of the entity's own. Left for later.
