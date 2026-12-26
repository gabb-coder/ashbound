class_name SceneryVerges
extends RefCounted
## Both sides of the worn ways of the open land: where the wheels have thrown
## what lay in the ruts, and where nobody has mown.

## How far from the middle of the way its verge is, and from one spot along it
## to the next, m.
const OUT: float = 2.7
const APART: float = 3.0


## Spots along the verges of `worn` in `area` (canonical, x and z).
static func in_area(worn: WornGround, area: Rect2) -> PackedVector2Array:
	var found: PackedVector2Array = PackedVector2Array()
	for piece: Vector4 in worn.touching(area).pieces:
		var from: Vector2 = Vector2(piece.x, piece.y)
		var run: Vector2 = Vector2(piece.z, piece.w) - from
		var length: float = run.length()
		var side: Vector2 = Vector2(-run.y, run.x) * (OUT / length)
		for step: int in floori(length / APART):
			var middle: Vector2 = from + run * ((step + 0.5) * APART / length)
			for at: Vector2 in [middle + side, middle - side]:
				if area.has_point(at):
					found.append(at)
	return found
