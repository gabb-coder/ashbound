class_name SceneryArrangement
extends Resource
## Things put down by hand that belong together: a works yard, the fields
## round a farm. Read by whoever makes them solid, draws them or plans round
## them.

@export var entries: Array[SceneryEntry] = []
## Ropeways and tramways that belong to it.
@export var lines: Array[SceneryLineEntry] = []


## All of it, in the arrangement's own frame. `ground` takes x and z there and
## returns how high the ground is (m); an empty Callable means level at 0.
## Each entry stands level on the ground under its middle.
func pieces(ground: Callable = Callable()) -> Array[SceneryPiece]:
	var all: Array[SceneryPiece] = []
	for entry: SceneryEntry in entries:
		var height: float = 0.0
		if ground.is_valid():
			height = ground.call(entry.at.x, entry.at.z)
		all.append_array(entry.pieces(height))
	for line: SceneryLine in laid_lines(ground):
		for piece: SceneryPiece in line.all_pieces():
			if ground.is_valid():
				piece.ground = ground.call(piece.at.origin.x, piece.at.origin.z)
			all.append(piece)
	return all


## The ropes of its ropeways, in its own frame; `ground` as for pieces().
func ropes(ground: Callable = Callable()) -> Array[HangingRope]:
	var all: Array[HangingRope] = []
	for line: SceneryLine in laid_lines(ground):
		all.append_array(line.ropes)
	return all


func laid_lines(ground: Callable = Callable()) -> Array[SceneryLine]:
	var laid: Array[SceneryLine] = []
	for entry: SceneryLineEntry in lines:
		var line: SceneryLine = entry.line(LineLand.new(ground), SceneryLineEntry.USUAL)
		line.finish()
		laid.append(line)
	return laid
