# Horror game (working title: horror-game)

A small, single-location horror game in Godot 4.7 (GDScript only). Much smaller than Hollow Crown.

First-person 3D, realistic look. The player rented a remote farmhouse-style house for the weekend
(a generic vacation rental, never a real brand) and becomes trapped there. It has a detached garage,
a field of very tall grass you cannot see through, and the woods behind. Not a working farm.
They must escape an ethereal entity that is mostly a presence but at times takes physical form.
Slow dread, some chases. The rental starts clean and staged, then rots; gore escalates by act.

Current focus: build the house (layout Option B in the build doc), the property around it, and the
atmosphere first. The entity, chases and story wait until milestone M4.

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

## Quick standards

- GDScript with static typing everywhere. snake_case files, PascalCase nodes and classes.
- Signals up, method calls down. Shared state only in autoloads. Tunables are `@export`.
- All input through InputMap actions.
- Keep the game runnable after every session; commit after each working step.
