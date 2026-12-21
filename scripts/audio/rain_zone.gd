class_name RainZone
extends Area3D
## A place where the rain sounds different, for example the cellar or a closet.
## Move or resize its box in the editor. It only sets the rain sound: it does not
## block or touch anything. Where two zones overlap, the higher Zone Priority wins.

## Below this the recording counts as silent.
const SILENT_DB: float = -60.0

## Loudness of the full outdoor rain here. -60 is silent.
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var outside_db: float = SILENT_DB
## Loudness of the muffled indoor rain here. -60 is silent.
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var inside_db: float = SILENT_DB
## Loudness of the rain drumming on the roof here. -60 is silent.
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var roof_db: float = SILENT_DB
## Everything above this pitch is cut away. Lower sounds more muffled: 20000 is clear, 400 very dull.
@export_range(100.0, 20000.0, 10.0, "exp", "suffix:Hz") var muffle_hz: float = 20000.0
## Where zones overlap, the highest wins (closets are above the floor they are on).
@export var zone_priority: int = 0
