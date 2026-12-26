class_name ScenerySolid
extends RefCounted
## One box of scenery that bodies, rounds and sight meet. Boxes only: every
## peer works each one out for itself, and a ray at a box answers the same
## whether the physics engine or anyone else is asked.
##
## Often shared by many things at once: nobody changes one they were given.

## Where its middle stands, and how it is turned. Never scaled: the engine
## does not scale a box evenly, so its size is in `half` alone. In the frame
## of whatever gave it.
var at: Transform3D = Transform3D.IDENTITY
## Half its size each way along its own axes, m.
var half: Vector3 = Vector3.ONE * 0.5
## What it is made of: never null once it is in the world.
var surface: SurfaceMaterial
## How much narrower its top is than its foot when it is drawn from far off:
## 0 for a box, 1 for what comes to a point. Heaps and rocks. What meets it
## meets a box all the same.
var narrows: float = 0.0


static func make(
	middle: Transform3D, half_size: Vector3, made_of: SurfaceMaterial
) -> ScenerySolid:
	var solid: ScenerySolid = ScenerySolid.new()
	solid.at = middle
	solid.half = half_size
	solid.surface = made_of
	return solid


## The same box seen from the frame that `frame` stands in.
func moved(frame: Transform3D) -> ScenerySolid:
	var there: ScenerySolid = make(frame * at, half, surface)
	there.narrows = narrows
	return there


## How high it reaches in the frame it is in, m.
func top() -> float:
	return at.origin.y + _half_height()


func bottom() -> float:
	return at.origin.y - _half_height()


## How high all of `some` are together, from `ground` or the lowest of them, m.
static func height_of(some: Array[ScenerySolid], ground: float) -> float:
	var low: float = ground
	var high: float = ground
	for solid: ScenerySolid in some:
		low = minf(low, solid.bottom())
		high = maxf(high, solid.top())
	return high - low


func _half_height() -> float:
	return absf(at.basis.x.y) * half.x + absf(at.basis.y.y) * half.y + absf(at.basis.z.y) * half.z
