class_name ZoneOrder
extends RefCounted
## Pure: whether a round went into a target's claimed zone before any
## weaker zone of it, which is how RewindCheck tells a weak-point hit from a
## body hit claimed as one.
##
## Across a target the round flies straight (its drop over a few metres is a
## few micrometres), so each hitbox is a sphere the line goes into at one
## distance along it, or misses. The host's rewound pose can stand a little
## off the one the shooter saw, so the claimed zone also counts as first if
## shifting the whole pose across the line, by at most a tolerance plus up
## to the target's own motion either way, would have put it first. Shifts
## are tried from none outwards, so an honest claim usually passes at once.

## Rings of shifts tried within the tolerance, and shifts round each ring.
const RINGS: int = 3
const SPOKES: int = 12
## Shifts along the target's motion are tried this far apart, as a share
## of the tolerance, but never closer than MIN_MOTION_SPACING (m) and at
## most MAX_MOTION_STEPS either side of none, which bounds the host's work
## for one claim however fast the target moved.
const MOTION_SPACING: float = 1.0
const MIN_MOTION_SPACING: float = 0.01
const MAX_MOTION_STEPS: int = 16
## Below this a tolerance or a motion is taken as none, m.
const NEGLIGIBLE: float = 0.000001


## Whether a claim of sphere `claimed` stands against the spheres listed in
## `weaker`. The round runs along the line through `from` in unit
## `direction`, and left the muzzle `back` m before `from`; a sphere wholly
## behind the muzzle does not count. `centres` and `radii` (m) are the
## spheres in one space. The claim stands when the round goes into none of
## the weaker spheres, or when, with every centre shifted across the line by
## at most `tolerance` (m) plus up to `motion` (m) either way, the round goes
## into the claimed sphere before it goes into any weaker one.
static func stands(
	from: Vector3, direction: Vector3, back: float, centres: PackedVector3Array,
	radii: PackedFloat32Array, claimed: int, weaker: PackedInt32Array, tolerance: float,
	motion: Vector3,
) -> bool:
	var along: PackedFloat64Array = PackedFloat64Array()
	var across: PackedVector3Array = PackedVector3Array()
	for centre: Vector3 in centres:
		var offset: Vector3 = centre - from
		var distance: float = offset.dot(direction)
		along.append(distance)
		across.append(offset - direction * distance)
	var line: Line = Line.new(along, across, radii, back)
	if not line.goes_into_any(weaker, Vector3.ZERO):
		return true
	var drift: Vector3 = motion - direction * motion.dot(direction)
	var steps: int = motion_steps(drift.length(), tolerance)
	var side: Vector3 = _across(direction)
	var up: Vector3 = direction.cross(side)
	for index: int in 2 * steps + 1:
		# 0, then +1, −1, +2, −2 … steps out along the motion.
		var out: int = ((index + 1) >> 1) * (1 if index % 2 == 1 else -1)
		var base: Vector3 = drift * (float(out) / steps) if steps > 0 else Vector3.ZERO
		if line.claimed_first(claimed, weaker, base):
			return true
		if tolerance <= NEGLIGIBLE:
			continue
		for ring: int in range(1, RINGS + 1):
			for spoke: int in SPOKES:
				var angle: float = TAU * spoke / SPOKES
				var shift: Vector3 = (side * cos(angle) + up * sin(angle)) * tolerance * ring / RINGS
				if line.claimed_first(claimed, weaker, base + shift):
					return true
	return false


## How many shifts either side of none are tried along a motion of `drift`
## m across the line, for a tolerance of `tolerance` m.
static func motion_steps(drift: float, tolerance: float) -> int:
	if drift <= NEGLIGIBLE:
		return 0
	var spacing: float = maxf(tolerance * MOTION_SPACING, MIN_MOTION_SPACING)
	return clampi(ceili(drift / spacing), 1, MAX_MOTION_STEPS)


## A unit vector square to unit `direction`.
static func _across(direction: Vector3) -> Vector3:
	var helper: Vector3 = Vector3.UP if absf(direction.y) < 0.9 else Vector3.RIGHT
	return direction.cross(helper).normalized()


## The spheres as the line sees them: how far along it each centre lies and
## how far off it, across.
class Line:
	extends RefCounted
	var along: PackedFloat64Array
	var across: PackedVector3Array
	var radii: PackedFloat32Array
	var back: float

	func _init(
		p_along: PackedFloat64Array, p_across: PackedVector3Array, p_radii: PackedFloat32Array,
		p_back: float,
	) -> void:
		along = p_along
		across = p_across
		radii = p_radii
		back = p_back

	## How far along the line the round goes into sphere `index` with every
	## centre shifted by `shift` (across the line), m; INF if it misses it.
	func entry(index: int, shift: Vector3) -> float:
		var radius: float = radii[index]
		var off: float = (across[index] + shift).length_squared()
		if off > radius * radius:
			return INF
		var half: float = sqrt(radius * radius - off)
		if along[index] + half < -back:
			return INF
		return maxf(along[index] - half, -back)

	func goes_into_any(indices: PackedInt32Array, shift: Vector3) -> bool:
		for index: int in indices:
			if is_finite(entry(index, shift)):
				return true
		return false

	## Whether, shifted by `shift`, the round goes into `claimed` and into
	## none of `weaker` before it.
	func claimed_first(claimed: int, weaker: PackedInt32Array, shift: Vector3) -> bool:
		var first: float = entry(claimed, shift)
		if not is_finite(first):
			return false
		for index: int in weaker:
			if entry(index, shift) < first:
				return false
		return true
