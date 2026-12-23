class_name HaulRoute
extends RefCounted
## The way the fetcher hauls somebody: from where it took hold to the
## Standing Man, bending round hot ground, as a smooth line on the level.
## Asked by distance along it, m.
##
## Pure: holds no scene references.

## How finely the bends are worked out, m.
const BAKE_INTERVAL: float = 0.1
## How far either side of a point its direction is taken from, m.
const DIRECTION_REACH: float = 0.4

var _curve: Curve3D = Curve3D.new()


## From `from`, setting off along `heading`, to `to`. `hot` is a place to
## keep `clearance` m from; INF for none. Points are on the ground.
func _init(from: Vector3, heading: Vector3, to: Vector3, hot: Vector3, clearance: float) -> void:
	_curve.bake_interval = BAKE_INTERVAL
	var way: Vector3 = to - from
	var length: float = way.length()
	if length < 0.01:
		_curve.add_point(from)
		_curve.add_point(from + Vector3.FORWARD * 0.01)
		return
	var ahead: Vector3 = way / length
	var set_off: Vector3 = heading.normalized() if not heading.is_zero_approx() else ahead
	_curve.add_point(from, Vector3.ZERO, set_off * length * 0.12)
	var side: float = side_of(from, to, hot)
	if side != 0.0 and hot.is_finite():
		var along: float = clampf((hot - from).dot(ahead), 0.0, length)
		var across: Vector3 = ahead.cross(Vector3.UP)
		var off: float = (hot - from).dot(across)
		var near: bool = along > clearance * 0.5 and along < length - clearance * 0.5
		if near and absf(off) < clearance:
			var past: Vector3 = hot - across * side * clearance
			_curve.add_point(past, -ahead * length * 0.2, ahead * length * 0.2)
	_curve.add_point(to, -ahead * length * 0.12, Vector3.ZERO)


## Which side of the way from `from` to `to` the hot ground is on: 1 on the
## right, -1 on the left. The fetcher keeps itself on that side.
static func side_of(from: Vector3, to: Vector3, hot: Vector3) -> float:
	if not hot.is_finite():
		return 1.0
	var across: Vector3 = (to - from).cross(Vector3.UP)
	return 1.0 if (hot - from).dot(across) >= 0.0 else -1.0


func length() -> float:
	return _curve.get_baked_length()


func point_at(distance: float) -> Vector3:
	return _curve.sample_baked(clampf(distance, 0.0, length()), true)


## A unit vector.
func direction_at(distance: float) -> Vector3:
	var middle: float = clampf(distance, DIRECTION_REACH, maxf(length() - DIRECTION_REACH, 0.0))
	var step: Vector3 = point_at(middle + DIRECTION_REACH) - point_at(middle - DIRECTION_REACH)
	return step.normalized() if not step.is_zero_approx() else Vector3.FORWARD
