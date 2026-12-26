class_name SolidJoin
extends RefCounted
## Makes few boxes of many: the lengths, sills and lintels a wall is put
## together of become the fewest long boxes that fill the same space. Nothing
## is solid that was not, or the other way round, to within SLACK; there is
## less for the physics to look through, and less for the ground the monsters
## walk on to be baked round.
##
## Only upright boxes of one surface that stand in one line and are equally
## thick are joined, and what lies wholly in a wall is lost in it. All others
## go through as they are.

## Ends that are this near to each other meet, and tops, m.
const SLACK: float = 0.045
## How far apart the middle lines and the sides of boxes in one wall may be, m.
const IN_LINE: float = 0.02
## Two walls within this of each other's direction, as the length of a vector,
## are in one line.
const PARALLEL: float = 0.002
const UPRIGHT: float = 0.99999
## A box that ends lower than this stays apart from a taller one beside it: it
## is a gap somebody climbs through, not a part of the wall, m.
const GAP: float = 1.2

## Boxes that stand in one line: each a piece of the wall's face, x along it
## and y up.
class Wall:
	var surface: SurfaceMaterial
	## Along it and out of it, across the ground.
	var along: Vector3
	var out: Vector3
	## How far out its middle line is, m, and half its thickness.
	var off: float
	var half: float
	var is_low: bool
	var parts: Array[Rect2] = []


## `solids` with those joined that can be. The same for the same solids in the
## same order.
static func joined(solids: Array[ScenerySolid]) -> Array[ScenerySolid]:
	var walls: Array[Wall] = []
	var all: Array[ScenerySolid] = []
	for solid: ScenerySolid in solids:
		if solid.at.basis.y.y < UPRIGHT:
			all.append(solid)
		else:
			_stand_in_line(walls, solid)
	for wall: Wall in walls:
		for part: Rect2 in _fewest(wall.parts):
			var middle: Vector2 = part.get_center()
			all.append(
				ScenerySolid.make(
					Transform3D(
						Basis(wall.along, Vector3.UP, wall.along.cross(Vector3.UP)),
						wall.along * middle.x + Vector3.UP * middle.y + wall.out * wall.off
					),
					Vector3(part.size.x * 0.5, part.size.y * 0.5, wall.half), wall.surface
				)
			)
	return all


static func _stand_in_line(walls: Array[Wall], solid: ScenerySolid) -> void:
	var is_turned: bool = solid.half.z > solid.half.x
	var along: Vector3 = solid.at.basis.z if is_turned else solid.at.basis.x
	# One direction for both ways along it.
	if along.x < -0.5 or (along.x < 0.5 and along.z < 0.0):
		along = -along
	var out: Vector3 = Vector3(-along.z, 0.0, along.x)
	var measure: Vector2 = Vector2(solid.half.x, solid.half.z)
	if is_turned:
		measure = Vector2(solid.half.z, solid.half.x)
	var part: Rect2 = Rect2(
		solid.at.origin.dot(along) - measure.x, solid.at.origin.y - solid.half.y,
		measure.x * 2.0, solid.half.y * 2.0
	)
	var off: float = solid.at.origin.dot(out)
	var is_low: bool = part.end.y < GAP
	for wall: Wall in walls:
		if (
			wall.surface == solid.surface and wall.is_low == is_low
			and absf(wall.off - off) < IN_LINE and absf(wall.half - measure.y) < IN_LINE
			and wall.along.distance_to(along) < PARALLEL
		):
			wall.parts.append(part)
			return
	var made: Wall = Wall.new()
	made.surface = solid.surface
	made.along = along
	made.out = out
	made.off = off
	made.half = measure.y
	made.is_low = is_low
	made.parts.append(part)
	walls.append(made)


## The same face in few pieces: cut into layers wherever something begins or
## ends, each layer into its unbroken lengths, and those that are alike in one
## layer and the next put together again.
static func _fewest(parts: Array[Rect2]) -> Array[Rect2]:
	if parts.size() == 1:
		return parts
	var levels: Array[float] = []
	for part: Rect2 in parts:
		levels.append_array([part.position.y, part.end.y])
	levels.sort()
	var made: Array[Rect2] = []
	var under: Array[Rect2] = []
	var low: float = levels[0]
	for high: float in levels:
		if high - low < SLACK:
			continue
		var layer: Array[Rect2] = _lengths(parts, low, high)
		for index: int in layer.size():
			for below: Rect2 in under:
				var is_alike: bool = (
					absf(below.position.x - layer[index].position.x) < SLACK
					and absf(below.end.x - layer[index].end.x) < SLACK
				)
				if is_alike:
					made.erase(below)
					layer[index] = Rect2(below.position, Vector2(below.size.x, high - below.position.y))
		made.append_array(layer)
		under = layer
		low = high
	return made


## The unbroken lengths of the face between two heights.
static func _lengths(parts: Array[Rect2], low: float, high: float) -> Array[Rect2]:
	var spans: Array[Vector2] = []
	for part: Rect2 in parts:
		if part.position.y < low + SLACK and part.end.y > high - SLACK:
			spans.append(Vector2(part.position.x, part.end.x))
	spans.sort()
	var lengths: Array[Rect2] = []
	for span: Vector2 in spans:
		if not lengths.is_empty() and span.x < lengths[-1].end.x + SLACK:
			lengths[-1].end.x = maxf(lengths[-1].end.x, span.y)
		else:
			lengths.append(Rect2(span.x, low, span.y - span.x, high - low))
	return lengths
