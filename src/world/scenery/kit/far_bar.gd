class_name FarBar
extends FarForm
## A post, a rail or a limb from very far off: three faces along it, wider at one
## end if what it is made up of was. The lengths of a dead tree's trunk become
## one of them, and so do the rails of a fence.

const SIDES: int = 3
## How wide a square bar and one of three sides are as seen from any side on the
## mean: the one by its thickness, the other by how far its corners are out.
const SQUARE_WIDE: float = 4.0 / PI
const THREE_WIDE: float = 3.0 * sqrt(3.0) / PI

var from: Vector3 = Vector3.ZERO
var to: Vector3 = Vector3.ZERO
## Where the middle of what it covers lies along it, as a share.
var middle: float = 0.5


## `solid` as a bar; null if it is none.
static func of(solid: ScenerySolid, settings: FarOutlineSettings) -> FarBar:
	var half: Vector3 = solid.half
	var axis: int = half.max_axis_index()
	var length: float = half[axis]
	half[axis] = 0.0
	var thick: float = half[half.max_axis_index()]
	if solid.narrows > 0.0 or thick * 2.0 > settings.bar_thick:
		return null
	if length < thick * settings.bar_long:
		return null
	var bar: FarBar = FarBar.new()
	var out: Vector3 = solid.at.basis[axis] * length
	bar.from = solid.at.origin - out
	bar.to = solid.at.origin + out
	bar.covers = length * 2.0 * SQUARE_WIDE * (half.x + half.y + half.z)
	bar._bound()
	return bar


func triangles() -> int:
	return SIDES * 2


## Nothing if `other` goes on where this ends, or lies beside it.
func cost_of(other: FarForm, settings: FarOutlineSettings) -> float:
	var bar: FarBar = other as FarBar
	if bar == null or surface != bar.surface:
		return INF
	var length: float = from.distance_to(to)
	var way: Vector3 = (to - from) / length
	var begins: float = (bar.from - from).dot(way)
	var ends_at: float = (bar.to - from).dot(way)
	if minf(begins, ends_at) > length + settings.bar_gap:
		return INF
	if maxf(begins, ends_at) < -settings.bar_gap:
		return INF
	var leans: float = absf(ends_at - begins) / bar.from.distance_to(bar.to)
	if leans < cos(deg_to_rad(settings.bar_leans)):
		return INF
	var shared: float = minf(maxf(begins, ends_at), length) - maxf(minf(begins, ends_at), 0.0)
	var off: float = settings.bar_gap if shared < settings.bar_gap else settings.bar_beside
	if (
		bar.from.distance_to(from + way * begins) > off
		or bar.to.distance_to(from + way * ends_at) > off
	):
		return INF
	return 0.0


func take(other: FarForm) -> void:
	var bar: FarBar = other as FarBar
	var length: float = from.distance_to(to)
	var way: Vector3 = (to - from) / length
	var begins: float = (bar.from - from).dot(way)
	var ends_at: float = (bar.to - from).dot(way)
	var weighs: float = (
		middle * length * covers + lerpf(begins, ends_at, bar.middle) * bar.covers
	)
	_reach(bar.from if begins < ends_at else bar.to, minf(begins, ends_at), true, length)
	_reach(bar.to if begins < ends_at else bar.from, maxf(begins, ends_at), false, length)
	take_look_of(bar)
	var first: float = minf(minf(begins, ends_at), 0.0)
	var last: float = maxf(maxf(begins, ends_at), length)
	middle = (weighs / covers - first) / (last - first)
	_bound()


func draw(mesh: KitMesh) -> void:
	var way: Vector3 = (to - from).normalized()
	var side: Vector3 = way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	var over: Vector3 = way.cross(side)
	var wide: float = covers / maxf(from.distance_to(to), 0.001) * 2.0 / THREE_WIDE
	var at_end: float = clampf(middle * 3.0 - 1.0, 0.0, 1.0)
	ends = [PackedVector3Array(), PackedVector3Array()]
	is_closed = [false, false]
	for index: int in SIDES:
		var angle: float = -TAU * index / SIDES
		var out: Vector3 = side * cos(angle) + over * sin(angle)
		ends[0].append(to + out * wide * at_end)
		ends[1].append(from + out * wide * (1.0 - at_end))
	super.draw(mesh)


func _reach(end: Vector3, at: float, is_first: bool, length: float) -> void:
	if is_first and at < 0.0:
		from = end
	elif not is_first and at > length:
		to = end


func _bound() -> void:
	bounds = AABB(from, Vector3.ZERO).expand(to)
