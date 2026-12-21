# Sound cutting scripts

They made the files in `assets/audio/`. The game does not need them. They need Node.js and nothing else.
The first lines of each script say what it does and how to run it.

- Put the original recordings in one folder outside the project, with the names Freesound gives them
  (`<number>__<author>__<title>.wav`). The links are in `assets/audio/SOURCES.md`.
- Write to a temporary folder first, listen, then copy the WAVs into `assets/audio/`.
- A new sound: run `find_takes.js` to see where the hits are, add a line to the list in `cut_takes.js`, and run that.
- The floorboard (119837) is an AIFF: turn it into `119837_floor.wav` with `aiff_to_wav.js` first.
