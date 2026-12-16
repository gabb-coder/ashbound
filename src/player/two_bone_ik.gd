class_name TwoBoneIk
extends RefCounted
## Bends a two-part limb (thigh and shin, upper arm and forearm) so its end
## reaches a target. Pure geometry; holds no reference to the scene.

## Keeps the limb a hair short of fully straight or fully folded, where the
## bend direction would be undefined.
const MARGIN: float = 0.001


## Where the limb's end lands: `target` itself when within reach, otherwise
## the nearest point the limb can reach on the line towards it.
static func reach(root: Vector3, target: Vector3, upper: float, lower: float) -> Vector3:
	var to_target: Vector3 = target - root
	var distance: float = clampf(
		to_target.length(), absf(upper - lower) + MARGIN, upper + lower - MARGIN
	)
	var direction: Vector3 = Vector3.DOWN if to_target.is_zero_approx() else to_target.normalized()
	return root + direction * distance


## Where the middle joint (knee, elbow) sits for a limb from `root` to
## `target`. `upper` and `lower` are the two lengths in metres; the joint
## bends towards `pole`, a direction.
static func solve(
	root: Vector3, target: Vector3, upper: float, lower: float, pole: Vector3
) -> Vector3:
	var end: Vector3 = reach(root, target, upper, lower)
	var distance: float = root.distance_to(end)
	var direction: Vector3 = (end - root) / distance
	var along: float = (upper * upper - lower * lower + distance * distance) / (2.0 * distance)
	var out: float = sqrt(maxf(upper * upper - along * along, 0.0))
	var side: Vector3 = pole - direction * pole.dot(direction)
	if side.is_zero_approx():
		side = direction.cross(Vector3.RIGHT)
		if side.is_zero_approx():
			side = direction.cross(Vector3.UP)
	return root + direction * along + side.normalized() * out


## The transform of a limb part that hangs down its own -Y axis, placed at
## `from` and pointing at `to`, with its front (-Z) turned towards `front`
## as far as the limb's direction allows.
static func segment(from: Vector3, to: Vector3, front: Vector3) -> Transform3D:
	var y: Vector3 = (from - to).normalized()
	var z: Vector3 = -front + y * front.dot(y)
	if z.is_zero_approx():
		z = y.cross(Vector3.RIGHT)
	z = z.normalized()
	return Transform3D(Basis(y.cross(z), y, z), from)
