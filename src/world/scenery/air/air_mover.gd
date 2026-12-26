class_name AirMover
extends Node3D
## One thing the wind moves. How it stands is a pure function of the session
## clock and its place, so it is the same on every peer, and it can be left
## alone for any time and taken up again. What it sounds like comes from the
## same motion: each way of moving counts its own beats, and a beat may be
## heard. Drawn only: what is solid stays where it stood.
##
## This one hangs from its origin, or turns about the upright through it.

var tune: AirMoverTune
var gusts: GustSettings
## Where it is, canonical x and z.
var place: Vector2
## Its own share of a turn: no two of a kind keep step.
var phase: float = 0.0

## How it stands without wind.
var _rest: Basis
var _beat: int = 0
var _heard_at: float = -INF
var _seen_at: float = -INF


## Stands at `at` in its parent, moved by the wind of `by`. `number` tells
## things of a kind apart.
func set_up(with_tune: AirMoverTune, by: GustSettings, at: Transform3D, number: int) -> void:
	tune = with_tune
	gusts = by
	transform = at
	_rest = at.basis
	phase = Gusts.chance(number, 0)


## Takes the pose it has at `now`, s on the session clock.
func pose_at(now: float) -> void:
	var push: float = Gusts.mean_over(now, tune.follows_for, place, gusts)
	var sway: Vector3 = sway_at(now, push, phase, tune)
	var about: Vector3 = Vector3(gusts.toward.y, 0.0, -gusts.toward.x).normalized()
	about = (_ground_basis() * _rest).inverse() * about
	basis = _rest * Basis(about.normalized(), sway.x) * Basis(Vector3.UP, sway.y)


## How often it has passed the point it is heard at.
func beats_at(now: float) -> int:
	if tune.degrees > 0.0:
		return floori(2.0 * now / tune.period + phase)
	return floori(2.0 * now / tune.twist_period + phase)


## How loud its beat is at `now`, 0 to 1; 0 for silence.
func loudness_at(now: float) -> float:
	var push: float = Gusts.mean_over(now, tune.follows_for, place, gusts)
	return push if push >= tune.sounds_from else 0.0


## Where it is heard, canonical.
func sound_position() -> Vector3:
	return WorldOrigin.to_world(global_position)


## Whether it is to be heard at `now`: a beat has gone by since it was last
## asked, not longer ago than `longest`, s.
func is_heard(now: float, longest: float) -> bool:
	var beat: int = beats_at(now)
	var is_new: bool = beat != _beat and now - _seen_at <= longest
	_beat = beat
	_seen_at = now
	return is_new and now - _heard_at >= tune.least_gap and loudness_at(now) > 0.0


func make_sound(now: float) -> void:
	_heard_at = now
	Sounds.make(tune.sound, sound_position(), loudness_at(now), 0, name)


## How far it swings (x, along the wind) and is turned about the upright (y),
## radians, when the wind has blown with `push` (0 to 1). Pure.
static func sway_at(now: float, push: float, at_phase: float, by: AirMoverTune) -> Vector3:
	var swing: float = sin(PI * (2.0 * now / by.period + at_phase))
	var twist: float = sin(PI * (2.0 * now / by.twist_period + at_phase))
	return Vector3(
		deg_to_rad(push * (by.lean_degrees + by.degrees * swing)),
		deg_to_rad(push * by.twist_degrees * twist), 0.0
	)


## Draws `parts` (material id -> surface arrays), given in a frame that lies
## at `from` in its own.
func show_parts(parts: Dictionary[StringName, Array], from: Transform3D, under: Node3D) -> void:
	for id: StringName in parts:
		var figure: MeshInstance3D = MeshInstance3D.new()
		figure.mesh = AirParts.mesh(parts[id], id)
		figure.transform = from
		figure.layers = SceneryViewSettings.RENDER_LAYER
		figure.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON if id == tune.casts
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		under.add_child(figure)


## Is not drawn from further off than `reach` m: from there the place's plain
## mesh has it.
func end_at(reach: float) -> void:
	for figure: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		figure.visibility_range_end = reach


func _ground_basis() -> Basis:
	return get_parent_node_3d().global_basis
