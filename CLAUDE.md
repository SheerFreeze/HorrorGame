# Horror game (working title: horror-game)

A small, single-location horror game in Godot 4.7 (GDScript only). Much smaller than Hollow Crown.

First-person 3D, realistic look. The player rented a remote farmhouse-style house for the weekend
(a generic vacation rental, never a real brand) and becomes trapped there. It has a detached garage,
a field of very tall grass you cannot see through, and the woods behind. Not a working farm.
They must escape an ethereal entity that is mostly a presence but at times takes physical form.
Slow dread, some chases. The rental starts clean and staged, then rots; gore escalates by act.

Where it goes: the player may go outside on the property, but the game ends up in the cellar and
continues deep under it, through the hidden tunnel, into an abstract, surreal realm of fear and dread.

Current focus: the house and property gray-boxes are built (blueprints in `docs/blueprints/`). Next is
the environment pass (lighting, fog, sky, ground and nature detail), leading up to modelling the house
in Blender. The entity, chases and story wait until milestone M4.

## Read first

Every session reads the build doc before working, and updates it before ending:
https://claude.ai/artifact/WS7MTeh4175KsdzY9fwfa1

It holds the session rules, scope limits, design pillars, systems, Godot standards,
milestones, decision log, open questions and session log.

## Kept apart from Hollow Crown

- This project lives at `C:\horror-game`. Hollow Crown lives at `C:\Hollow Crown\Hoardguard` — never read from,
  write to, or commit into that folder from here.
- Own git repo. Own project name ("Horror Game (working title)"). Own `user://` folder
  (`config/custom_user_dir_name="horror-game"`), so saves never mix with Hollow Crown's.
- Code reused from Hollow Crown is copied into `res://`, never loaded from a path outside this project.
- Exported builds go to `builds/` here (git-ignored).
- Before any file write, check the working directory is `C:\horror-game` (or a worktree of it).

## How the house is built

- The house is normal, editable scenes: `scenes/levels/house/house.tscn` instances `cellar.tscn`,
  `ground_floor.tscn` and `upper_floor.tscn`. In each: `Floors` and `Walls` (CSGCombiner3D, one named
  CSGBox3D per wall, slab and opening), `Doors` (instances of `scenes/props/door.tscn`), `Stairs`
  (`Stair` nodes from `scripts/props/stair.gd`, with a "Rebuild steps" button) and `RoomLabels`.
- Edit those scenes in the editor. They are the source of truth.
- `scripts/tools/build_house_scenes.gd` made them once from the plan in the build doc. Running it again
  with `-- --force` OVERWRITES all four floor scenes and loses hand edits: only do that on purpose.
- `scripts/tools/export_house_glb.gd` writes `assets/models/house_graybox.glb` as a reference for
  modelling the real house in Blender.

## Quick standards

- GDScript with static typing everywhere. snake_case files, PascalCase nodes and classes.
- Signals up, method calls down. Shared state only in autoloads. Tunables are `@export`.
- All input through InputMap actions.
- Keep the game runnable after every session; commit after each working step.

## How the property is built

- `scenes/levels/property/property.tscn` (instanced in `scenes/main.tscn`) holds the ground (with the
  house's footprint cut out), gravel roads (`Path3D` curves: drag the points to reshape), the outbuildings,
  the woods, the orchard, the tall grass and the invisible boundary. Edit it in the editor.
- The woods and orchard are `TreeScatter` nodes, the field a `GrassField` node: change their settings in the
  Inspector and they regenerate. Their trees and grass are never saved into the scene.
- `scripts/tools/build_property_scene.gd` made it once from the site plan; `-- --force` overwrites it.
  `scripts/tools/site_svg.ps1` draws the site plan from the same numbers.
