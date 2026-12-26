class_name FlappingCloth
extends AirMover
## Torn cloth or a line with rags: held where it is tied, blown out where it
## hangs free, waves running down it. Its points are moved here and handed to
## the graphics card as they are, so that it needs no shader of its own, which
## a browser would stop for.

## Points of one surface: where they are at rest, and how far each may go
## (AirParts.Hung).
class Surface:
	var mesh: ArrayMesh
	var rest: PackedVector3Array
	var free: PackedFloat32Array

## How much of the way a wave throws it.
const THROW: float = 0.34
## Two waves that never meet at the same time look like none returns.
const SECOND: float = 1.73

var _surfaces: Array[Surface] = []


## Takes `parts` as its own; `free` says how far each point may go, m.
func hang(parts: Dictionary[StringName, Array], free: Callable) -> void:
	show_parts(parts, Transform3D.IDENTITY, self)
	for figure: MeshInstance3D in get_children():
		var surface: Surface = Surface.new()
		surface.mesh = figure.mesh
		surface.rest = parts[parts.keys()[figure.get_index()]][Mesh.ARRAY_VERTEX]
		surface.free.resize(surface.rest.size())
		var most: float = 0.0
		for index: int in surface.rest.size():
			surface.free[index] = free.call(surface.rest[index])
			most = maxf(most, surface.free[index])
		figure.custom_aabb = surface.mesh.get_aabb().grow(most)
		_surfaces.append(surface)


func pose_at(now: float) -> void:
	var strength: float = Gusts.strength_at(now, place, gusts)
	var out: Vector3 = (_ground_basis() * _rest).inverse() * Vector3(
		gusts.toward.x, 0.0, gusts.toward.y
	).normalized()
	var turn: float = TAU * (now / tune.period + phase)
	for surface: Surface in _surfaces:
		var points: PackedVector3Array = blown(
			surface.rest, surface.free, out, strength, turn, tune.waves
		)
		surface.mesh.surface_update_vertex_region(0, 0, points.to_byte_array())


## It claps each time a wave has run down it.
func beats_at(now: float) -> int:
	return floori(now / tune.period + phase)


func loudness_at(now: float) -> float:
	var strength: float = Gusts.strength_at(now, place, gusts)
	return strength if strength >= tune.sounds_from else 0.0


## `rest` blown along `out` by wind of `strength`, the waves `turn` (radians)
## on and `waves` of them to a metre. No point goes further than it is free to. Pure.
static func blown(
	rest: PackedVector3Array, free: PackedFloat32Array, out: Vector3, strength: float,
	turn: float, waves: float
) -> PackedVector3Array:
	var made: PackedVector3Array = rest.duplicate()
	var held: float = strength * strength
	for index: int in rest.size():
		var way: float = free[index]
		if way <= 0.0:
			continue
		var at: Vector3 = rest[index]
		var down: float = (way + at.x * 0.31) * waves * TAU
		var wave: float = sin(down - turn) + 0.5 * sin(down * SECOND - turn * SECOND + at.x * 2.0)
		var gone: float = way * (held * (1.0 - THROW) + strength * THROW * wave * 0.667) * 0.8
		# What goes out comes up: it is no longer than it was.
		made[index] = at + out * gone + Vector3.UP * (way - sqrt(maxf(way * way - gone * gone, 0.0)))
	return made
