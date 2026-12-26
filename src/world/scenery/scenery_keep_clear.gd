class_name SceneryKeepClear
extends Resource
## A piece of the world that has to stay free of scenery, and of which: a way
## people walk, a place somebody is put down, a line somebody has to see
## along.

enum Shape {
	DISC,  ## `half` round each of the points.
	BOX,  ## Between the first point and the second, grown by `half`.
	WAY,  ## Along the points, `half` to either side.
	SIGHT,  ## Along the straight line from the first point to the second.
}
enum Rule {
	NO_SOLIDS,  ## Nothing solid; what is only drawn, up to `flat`.
	NO_SEEDED,  ## Nothing solid that chance puts there; by hand it may be.
	NOTHING,  ## Nothing at all.
	NO_UPRIGHT,  ## Nothing that could be taken for somebody standing there.
	NO_SOUND,  ## Nothing that moves or makes a sound.
	NO_PLACE,  ## None of the places that chance puts in the open land.
}

## What it is for, for whoever reads the data.
@export var purpose: String = ""
@export var shape: Shape = Shape.DISC
@export var rule: Rule = Rule.NO_SOLIDS
## Canonical, m. The heights matter for a SIGHT alone: over the ground at that
## end.
@export var points: PackedVector3Array = PackedVector3Array()
## How far it reaches to every side of those, m. For a SIGHT: how wide the
## line is to either side.
@export var half: float = 3.0
## How high something that is only drawn may be there, m.
@export var flat: float = 0.3


## Whether anything of a disc of `radius` m round `at` (canonical x and z)
## lies in it, seen from above.
func touches(at: Vector2, radius: float) -> bool:
	var reach: float = half + radius
	match shape:
		Shape.DISC:
			for point: Vector3 in points:
				if at.distance_to(Vector2(point.x, point.z)) < reach:
					return true
			return false
		Shape.BOX:
			var low: Vector2 = Vector2(points[0].x, points[0].z)
			var high: Vector2 = Vector2(points[1].x, points[1].z)
			return at.distance_to(at.clamp(low.min(high), low.max(high))) < reach
	for index: int in points.size() - 1:
		var from: Vector2 = Vector2(points[index].x, points[index].z)
		var to: Vector2 = Vector2(points[index + 1].x, points[index + 1].z)
		if at.distance_to(Geometry2D.get_closest_point_to_segment(at, from, to)) < reach:
			return true
	return false
