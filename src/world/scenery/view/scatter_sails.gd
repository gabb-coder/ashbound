class_name ScatterSails
extends RefCounted
## Which of the sheets of a ScatterRing something belongs in: four oblongs that
## turn about a square round the eye like the sails of a mill, and that square.

const COUNT: int = 4
## The square in the middle comes after them.
const HUB: int = COUNT
const NONE: int = -1


## The one for what stands `off` from the eye, m; `hub` is half the side of the
## square.
static func of(off: Vector2, hub: float) -> int:
	if off.y <= -hub and off.x < hub:
		return 0
	if off.x >= hub and off.y < hub:
		return 1
	if off.y >= hub and off.x > -hub:
		return 2
	return 3 if off.x <= -hub else HUB


## The one for all parts of `area` round the eye, which are of `size`, or NONE.
static func of_all(area: Rect2, size: Vector2, hub: float) -> int:
	var inner: Rect2 = Rect2(area.position + size * 0.5, area.size - size)
	var found: int = of(inner.position, hub)
	for corner: Vector2 in [
		inner.end, Vector2(inner.end.x, inner.position.y), Vector2(inner.position.x, inner.end.y),
	]:
		if of(corner, hub) != found:
			return NONE
	return found
