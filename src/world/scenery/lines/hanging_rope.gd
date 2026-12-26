class_name HangingRope
extends RefCounted
## One rope between two points, as it hangs of its own weight. A rope hangs in
## a catenary; one that sags as little beside its length as a ropeway's does
## is a parabola to within a few centimetres (tests/test_lines.gd holds it to
## that), and a parabola between any two points is one and the same curve,
## stretched: so all ropes there are can be drawn as one mesh.
##
## Pure: whoever draws it, or hangs something from it, asks the same one.

var from: Vector3
var to: Vector3
## How far it hangs under the straight line in the middle, m.
var sag: float
## Half as thick as it is, m.
var thick: float


static func make(a: Vector3, b: Vector3, hangs: float, radius: float) -> HangingRope:
	var rope: HangingRope = HangingRope.new()
	rope.from = a
	rope.to = b
	rope.sag = hangs
	rope.thick = radius
	return rope


## How far a rope sags between two heads `across` m apart: the square of the
## way, for a line is strung with one pull from end to end. `usual` is the sag
## of a way of 100 m.
static func sag_over(across: float, usual: float) -> float:
	return usual * across * across / 10000.0


## The rope that comes down from `high` and touches the ground at `low`, along
## which it goes on: level where it touches, if the ground is.
static func fallen(high: Vector3, low: Vector3, radius: float) -> HangingRope:
	return make(high, low, (high.y - low.y) * 0.25, radius)


## Where it is `share` of the way along (0 to 1).
func at(share: float) -> Vector3:
	return from.lerp(to, share) + Vector3.DOWN * 4.0 * sag * share * (1.0 - share)


func moved(by: Transform3D) -> HangingRope:
	return make(by * from, by * to, sag, thick)


## The frame that makes of the usual curve (LineRopes) this one: its x is the
## straight line, its y as much as it sags.
func frame() -> Transform3D:
	var way: Vector3 = to - from
	var side: Vector3 = Vector3(-way.z, 0.0, way.x).normalized()
	return Transform3D(Basis(way, Vector3.UP * maxf(sag, 0.001), side), from)
