class_name ChunkJob
extends RefCounted
## Works out one chunk of the land a small piece at a time: its heights, then
## what stands on it, then that as bodies. A chunk is there only when all are,
## so nobody ever meets one whose walls are still to come.

## Boxes made solid in one step: under half a millisecond on a desktop.
const BOXES_PER_STEP: int = 50

var coord: Vector2i

var _heights: HeightJob
## Null where the land is bare.
var _scenery: SceneryJob
## Null until it is known what stands there.
var _bodies: SceneryBodies


## `scenery` may be null, for bare land.
func _init(generator: TerrainGenerator, scenery: SceneryPlan, at: Vector2i) -> void:
	coord = at
	_heights = TerrainChunk.plan(generator, at)
	if scenery != null:
		_scenery = scenery.plan_cell(at)


## Works out up to `rows` more rows of heights, or a small piece of the
## scenery or of its bodies. Returns whether that was the last.
func step(rows: int) -> bool:
	if not _heights.is_done():
		_heights.step(rows)
	elif _scenery != null and not _scenery.is_done():
		_scenery.step()
	elif not is_done():
		_step_bodies()
	return is_done()


## Works out all that is left.
func finish() -> void:
	_heights.finish()
	if _scenery != null:
		_scenery.finish()
	while not is_done():
		_step_bodies()


func is_done() -> bool:
	return _heights.is_done() and (_scenery == null or _bodies != null and _bodies.is_done())


## The chunk, solid all at once. Only once is_done(), and only once.
func make_chunk(generator: TerrainGenerator) -> TerrainChunk:
	var chunk: TerrainChunk = TerrainChunk.new(generator, coord, _heights.get_heights())
	if _bodies != null:
		chunk.stand(_bodies.take())
	return chunk


func _step_bodies() -> void:
	if _bodies == null:
		_bodies = _scenery.get_cell().plan_bodies(TerrainChunk.middle_of(coord))
	else:
		_bodies.step(BOXES_PER_STEP)
