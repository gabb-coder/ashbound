class_name BiteGeometry
extends RefCounted
## Where a bite meets its victim. The bite is a sphere; the victim is a
## capsule standing upright on its feet, as tall as its collider, its core
## the segment from `radius` above the feet to `radius` below the top. Pure:
## positions in, positions out, all in the same space (the judge's is
## canonical), metres.


## The point of the capsule's core nearest `centre`. A capsule shorter than
## twice its radius is a sphere at half its height.
static func core_point(centre: Vector3, feet: Vector3, height: float, radius: float) -> Vector3:
	var low: float = minf(radius, height * 0.5)
	var high: float = maxf(height - radius, low)
	return Geometry3D.get_closest_point_to_segment(
		centre, feet + Vector3.UP * low, feet + Vector3.UP * high
	)


## How far `centre` is from the capsule's core, m: the smaller, the squarer
## the bite. A bite reaches the capsule when this is at most its radius plus
## the capsule's.
static func reach(centre: Vector3, feet: Vector3, height: float, radius: float) -> float:
	return centre.distance_to(core_point(centre, feet, height, radius))


## Whether a bite of `bite_radius` round `centre` reaches the capsule of
## `radius` and `height` standing on `feet`.
static func reaches(
	centre: Vector3, bite_radius: float, feet: Vector3, height: float, radius: float
) -> bool:
	return reach(centre, feet, height, radius) <= bite_radius + radius


## The point of the capsule nearest `centre`: on its surface, or `centre`
## itself when that is inside it. The bite's line of sight is checked to
## here.
static func surface_point(centre: Vector3, feet: Vector3, height: float, radius: float) -> Vector3:
	var core: Vector3 = core_point(centre, feet, height, radius)
	var out: Vector3 = centre - core
	if out.length() <= radius:
		return centre
	return core + out.normalized() * radius
