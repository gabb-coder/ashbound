class_name BentPlants
extends RefCounted
## Tells the plants' shader how hard it blows round the eye, so that a gust
## one hears is seen to run through the grass, the same one that swings a gate.
## Plants are drawn by the thousand and bend on the graphics card, which knows
## nothing of Gusts: it gets how hard it blows at a few distances along the
## wind and takes the rest from between them.

## The global shader uniforms: how hard it blows at STATIONS places that lie
## SPACING m apart along the wind, the first half of them before the eye.
const BEFORE_EYE: StringName = &"gusts_before_eye"
const BEHIND_EYE: StringName = &"gusts_behind_eye"
const STATIONS: int = 8
## Beyond the outermost plants need not bend: nobody sees it (m). The same as
## in scenery_plants.gdshader.
const SPACING: float = 16.0


## For an eye at `eye` (canonical x and z), `now` on the session clock.
static func show_gusts(eye: Vector2, now: float, by: GustSettings) -> void:
	var there: PackedFloat32Array = along_wind(eye, now, by)
	RenderingServer.global_shader_parameter_set(
		BEFORE_EYE, Vector4(there[0], there[1], there[2], there[3]))
	RenderingServer.global_shader_parameter_set(
		BEHIND_EYE, Vector4(there[4], there[5], there[6], there[7]))


## How hard it blows at each of the places, from where it comes to where it
## goes, 0 to 1.
static func along_wind(eye: Vector2, now: float, by: GustSettings) -> PackedFloat32Array:
	var way: Vector2 = by.toward.normalized()
	var found: PackedFloat32Array = PackedFloat32Array()
	for station: int in STATIONS:
		var place: Vector2 = eye + way * (station - (STATIONS - 1) * 0.5) * SPACING
		found.append(Gusts.strength_at(now, place, by))
	return found
