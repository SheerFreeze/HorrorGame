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
@export_group("Blend")
## Another zone whose rain is heard here too, for example the floor above.
@export var blend_with: RainZone
## How much of this zone's sound is the other zone's: 0 is none, 0.3 is 70% own and 30% other.
@export_range(0.0, 1.0, 0.01) var blend: float = 0.0


## How loud each recording is here, as energy: outside, inside, roof. Rain is noise, so
## blending the energy keeps the loudness even all the way from 0 to 1.
func energies() -> Vector3:
	var own := Vector3(_energy(outside_db), _energy(inside_db), _energy(roof_db))
	if blend_with == null or blend <= 0.0:
		return own
	var other := Vector3(_energy(blend_with.outside_db), _energy(blend_with.inside_db), _energy(blend_with.roof_db))
	return own.lerp(other, blend)


## Pitch is heard in steps of doubling, so blend it that way.
func blended_muffle_hz() -> float:
	if blend_with == null:
		return muffle_hz
	return exp(lerpf(log(muffle_hz), log(blend_with.muffle_hz), blend))


func _energy(decibels: float) -> float:
	return 0.0 if decibels <= SILENT_DB else pow(db_to_linear(decibels), 2.0)
