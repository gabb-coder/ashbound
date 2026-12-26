class_name GroundPatches
extends RefCounted
## Where the ground shows stones, worked out as its shader does
## (ash_surface.gdshaderinc, world_lattice.gdshaderinc): what is scattered over
## it can so lie where it looks stony. The same everywhere, whatever the seed.
##
## Only whole numbers, + - * / and floor: the same on every platform.

## Lattice size, m, and the number that sets its noise apart: the first of
## macro_cells_m and of the shader's noises.
const CELL: float = 23.0
const NOISE: int = 1
## From which value of the noise there are some stones, and from which there
## are all: stony_range of the shader.
const STONY: Vector2 = Vector2(0.44, 0.60)

const _MASK: int = 0xFFFFFFFF
const _FACTOR: int = 1664525
const _STEP: int = 1013904223
const _RANGE: float = 4294967296.0


## Share of stones showing at canonical (x, z), 0 to 1. Patches of 20 to 60 m
## over somewhat less than half of the ground; nothing of slopes, ways or
## levelled places.
static func stony(x: float, z: float) -> float:
	var tens: Vector2 = noise(x, z, CELL, NOISE)
	return smoothstep(STONY.x, STONY.y, 0.5 + 0.5 * (tens.x - tens.y))


## lattice_noise2 of the shader at canonical (x, z): two independent noises,
## each 0 to 1. `cell` is in whole m.
static func noise(x: float, z: float, cell: float, number: int) -> Vector2:
	var column: float = floorf(x / cell)
	var row: float = floorf(z / cell)
	var u: float = x / cell - column
	var v: float = z / cell - row
	u = u * u * (3.0 - 2.0 * u)
	v = v * v * (3.0 - 2.0 * v)
	var at_x: int = int(column) + number * 7919
	var at_z: int = int(row) + number * 104729
	var north: Vector2 = _hash(at_x, at_z).lerp(_hash(at_x + 1, at_z), u)
	var south: Vector2 = _hash(at_x, at_z + 1).lerp(_hash(at_x + 1, at_z + 1), u)
	return north.lerp(south, v)


## hash22 of the shader.
static func _hash(column: int, row: int) -> Vector2:
	var x: int = ((column & _MASK) * _FACTOR + _STEP) & _MASK
	var y: int = ((row & _MASK) * _FACTOR + _STEP) & _MASK
	for round_: int in 2:
		x = (x + y * _FACTOR) & _MASK
		y = (y + x * _FACTOR) & _MASK
		x ^= x >> 16
		y ^= y >> 16
	return Vector2(x / _RANGE, y / _RANGE)
