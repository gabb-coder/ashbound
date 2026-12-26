class_name LinesCase
extends SceneryCase
## Shared by the tests of the ropeways and tramways.

const FREE: Array[int] = [77, 4242]
## Round the yard, x and z, m.
const ROUND: Rect2 = Rect2(-900.0, -900.0, 1800.0, 1800.0)


func lines_of(of_seed: int, area: Rect2 = ROUND) -> Array[SceneryLine]:
	var plan: SceneryPlan = plan_of(of_seed)
	plan.lines.finish(area)
	return plan.lines.lines_in(area)


func ropeways(of_seed: int) -> Array[SceneryRopeway]:
	var found: Array[SceneryRopeway] = []
	for line: SceneryLine in lines_of(of_seed):
		if line is SceneryRopeway:
			found.append(line)
	return found


func tramways(of_seed: int) -> Array[SceneryTramway]:
	var found: Array[SceneryTramway] = []
	for line: SceneryLine in lines_of(of_seed):
		if line is SceneryTramway:
			found.append(line)
	return found


## Everything there is of a line, as one number.
static func told(line: SceneryLine) -> int:
	var all: Array = []
	for coord: Vector2i in line.pieces:
		for piece: SceneryPiece in line.pieces[coord]:
			all.append([
				coord, piece.module, Vector3i((piece.at.origin * 1000.0).round()),
				Vector3i((piece.at.basis.x * 1000.0).round()), piece.size, piece.variety,
			])
	for rope: HangingRope in line.ropes:
		all.append([Vector3i((rope.from * 1000.0).round()), Vector3i((rope.to * 1000.0).round())])
	return hash(all)
