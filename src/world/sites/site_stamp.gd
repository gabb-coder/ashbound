class_name SiteStamp
extends Resource
## One place in the land that is levelled for something to stand on: a shelf
## in a hillside, a shallow bowl, or a cutting that runs from one point to
## another. TerrainGenerator works it into the height of the ground itself,
## so that collision, drawing, rays and the host's check of movement all have
## it with no work of their own.
##
## The ground inside `inner_radius` has the stamp's height, from there to
## `blend` further out it goes over into the natural ground, and beyond that
## it is the natural ground to the last bit. Places are canonical, x and z.
##
## Every peer works this out for itself, bit for bit: like height_at it may
## use nothing but + - * /, sqrt, floor, maxf, minf and smoothstep.

## How many times as long as that difference in height `blend` has to be.
const BLEND_PER_HEIGHT: float = 4.0

## What the place is called, such as &"farm".
@export var id: StringName = &""
## Its middle; of a cutting, the middle of its first end. Whole m.
@export var centre: Vector2 = Vector2.ZERO
## Of a cutting, the way from its first end to its other; zero for a round
## place. m.
@export var run: Vector2 = Vector2.ZERO
## Height of its floor, m; of a cutting, at its first end.
@export var level: float = 0.0
## How much higher the floor of a cutting is at its other end, m.
@export var rise: float = 0.0
## How much higher the floor is at `inner_radius` than in the middle, m: a
## bowl. Negative for a mound.
@export var dish: float = 0.0
## How far from its middle, or its middle line, the ground is levelled, m.
@export var inner_radius: float = 30.0
## How far from there it takes to go over into the natural ground, m. At least
## BLEND_PER_HEIGHT times as long as the natural ground inside `inner_radius`
## is above or below the floor, so that the edge can be walked.
@export var blend: float = 60.0
## How much of the natural relief goes inside `inner_radius`: 1 for all of it.
@export_range(0.0, 1.0) var evenness: float = 1.0


## How far from the middle, or the middle line, it changes the ground, m.
func outer_radius() -> float:
	return inner_radius + blend


## Everything it changes lies in this, x and z. A little bigger than it need
## be, for a Rect2 holds rounded numbers.
func bounds() -> Rect2:
	return Rect2(centre, Vector2.ZERO).expand(centre + run).grow(outer_radius() + 1.0)


## How far (x, z) is from its middle, or its middle line, m.
func distance_to(x: float, z: float) -> float:
	var off_x: float = x - centre.x
	var off_z: float = z - centre.y
	var along: float = _share_of_run(off_x, off_z)
	off_x -= along * run.x
	off_z -= along * run.y
	return sqrt(off_x * off_x + off_z * off_z)


## The ground at (x, z) with this place in it, where it would be `height` m
## high without. Asked thousands of times for a block of ground: what
## distance_to() does is written out here, as calls would cost as much again.
func shape(x: float, z: float, height: float) -> float:
	var off_x: float = x - centre.x
	var off_z: float = z - centre.y
	var along: float = 0.0
	if run != Vector2.ZERO:
		along = _share_of_run(off_x, off_z)
		off_x -= along * run.x
		off_z -= along * run.y
	var off: float = sqrt(off_x * off_x + off_z * off_z)
	var outer: float = inner_radius + blend
	if off >= outer:
		return height
	var share: float = evenness * (1.0 - smoothstep(inner_radius, outer, off))
	var out: float = minf(off / inner_radius, 1.0)
	return height * (1.0 - share) + (level + rise * along + dish * out * out) * share


## How far along its run the point is that is nearest to one so far from
## `centre`, 0 to 1.
func _share_of_run(off_x: float, off_z: float) -> float:
	var length_squared: float = run.x * run.x + run.y * run.y
	if length_squared == 0.0:
		return 0.0
	return minf(maxf((off_x * run.x + off_z * run.y) / length_squared, 0.0), 1.0)
