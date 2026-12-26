class_name SceneryClearing
extends RefCounted
## All that has to stay free of scenery in one world, from whichever resource
## says so: SceneryLayout's own list, the places its chapters put players and
## Standing Men, the levelled places, the edge of the pad. Asked for one thing
## that is to stand somewhere, wherever chance might put it.
##
## Nothing here is written down twice: a wake spot that moves in its chapter's
## places takes its clearing along.

## What a thing is, for allows(): as many of these as hold.
const SOLID: int = 1
## Tall and narrow: could be taken for somebody standing there.
const UPRIGHT: int = 2
## One of the places of the open land.
const PLACE: int = 4
## Put there by chance and not by hand.
const SEEDED: int = 8

## Nothing reaches higher than so far under a line that is to be seen along, m.
const UNDER_SIGHT: float = 0.3
## Where a player is put down, or walks, what is only drawn is this low, m.
const FLAT_FOR_FEET: float = 0.05
const FLAT_ON_WAY: float = 0.3
## Heights over the ground: of a player's eyes, and of what is looked for of
## the next Standing Man, m.
const EYE: float = 1.62
const NEXT_MAN: float = 0.7
const SIGHT_HALF: float = 3.0
## Half the diagonal of a chunk and the furthest anything reaches, m: a zone
## further than this from a chunk's middle does not matter to it.
const INDEX_REACH: float = 62.0

var _ground: TerrainGenerator
var _zones: Array[SceneryKeepClear] = []
## For each zone, the heights at both ends of a SIGHT (canonical).
var _ends: PackedVector2Array = PackedVector2Array()
var _by_chunk: Dictionary[Vector2i, PackedInt32Array] = {}


func _init(
	ground: TerrainGenerator, rules: SceneryRules, layout: SceneryLayout, worn: WornGround
) -> void:
	_ground = ground
	var pad: Rect2 = ground.settings.pad
	_add(SceneryKeepClear.Shape.BOX, SceneryKeepClear.Rule.NO_SOLIDS, [
		Vector3(pad.position.x, 0.0, pad.position.y), Vector3(pad.end.x, 0.0, pad.end.y),
	], rules.clear_of_pad, INF)
	for zone: SceneryKeepClear in rules.yard_clear:
		_take(zone)
	for piece: Vector4 in worn.pieces:
		_add(SceneryKeepClear.Shape.WAY, SceneryKeepClear.Rule.NO_SEEDED, [
			Vector3(piece.x, 0.0, piece.y), Vector3(piece.z, 0.0, piece.w),
		], rules.clear_of_worn, 0.0)
	if layout == null:
		return
	for zone: SceneryKeepClear in layout.keep_clear:
		_take(zone)
	for chapter: ChapterPlaces in layout.chapters:
		_take_chapter(chapter, layout)
	if layout.sites != null and layout.takes_stamps:
		for stamp: SiteStamp in layout.sites.stamps:
			_take_stamp(stamp, layout.grown_in.get(stamp.id, 0.0))


## Whether something may stand at `at` (canonical x and z) that reaches
## `radius` m to every side and `top` m over the ground, which is `ground` m
## high there. `what` is made of SOLID, UPRIGHT, PLACE and SEEDED.
func allows(at: Vector2, radius: float, ground: float, top: float, what: int) -> bool:
	var near: PackedInt32Array = _by_chunk.get(TerrainSettings.chunk_at(at.x, at.y), [])
	for index: int in near:
		var zone: SceneryKeepClear = _zones[index]
		if not _concerns(zone, top, what) or not zone.touches(at, radius):
			continue
		if zone.shape != SceneryKeepClear.Shape.SIGHT:
			return false
		if ground + top > _line_height(index, at) - UNDER_SIGHT:
			return false
	return true


## Whether `at` lies on something people walk along, `half` m to either side.
func is_on_way(at: Vector2, half: float) -> bool:
	for index: int in _by_chunk.get(TerrainSettings.chunk_at(at.x, at.y), []):
		var zone: SceneryKeepClear = _zones[index]
		if (
			zone.shape == SceneryKeepClear.Shape.WAY
			and (zone.rule == SceneryKeepClear.Rule.NO_SOLIDS
				or zone.rule == SceneryKeepClear.Rule.NO_SEEDED)
			and zone.touches(at, half - zone.half)
		):
			return true
	return false


## Whether nothing within `reach` m of `at` has to stay free of anything.
func is_open(at: Vector2, reach: float) -> bool:
	for index: int in _by_chunk.get(TerrainSettings.chunk_at(at.x, at.y), []):
		if _zones[index].touches(at, reach):
			return false
	return true


## Whether anything at all has to stay free in chunk `coord`.
func concerns_chunk(coord: Vector2i) -> bool:
	return _by_chunk.has(coord)


func zones() -> Array[SceneryKeepClear]:
	return _zones


static func _concerns(zone: SceneryKeepClear, top: float, what: int) -> bool:
	if zone.shape == SceneryKeepClear.Shape.SIGHT:
		return true
	match zone.rule:
		SceneryKeepClear.Rule.NO_SOLIDS:
			return what & SOLID != 0 or top > zone.flat
		SceneryKeepClear.Rule.NO_SEEDED:
			return what & SOLID != 0 and what & SEEDED != 0
		SceneryKeepClear.Rule.NO_UPRIGHT:
			return what & UPRIGHT != 0 and what & SEEDED != 0
		SceneryKeepClear.Rule.NO_PLACE:
			return what & PLACE != 0 and what & SEEDED != 0
		SceneryKeepClear.Rule.NO_SOUND:
			return false
	return true


## How high the line of sight `index` passes over the point of it that is
## nearest to `at`.
func _line_height(index: int, at: Vector2) -> float:
	var points: PackedVector3Array = _zones[index].points
	var from: Vector2 = Vector2(points[0].x, points[0].z)
	var way: Vector2 = Vector2(points[1].x, points[1].z) - from
	var share: float = clampf((at - from).dot(way) / maxf(way.length_squared(), 0.0001), 0.0, 1.0)
	return lerpf(_ends[index].x, _ends[index].y, share)


## The level middle of a place is laid out by hand. Round it, where its shelf
## goes over into the hill, the plants of the hill come down to it, and `grown`
## m further in; nothing solid does.
func _take_stamp(stamp: SiteStamp, grown: float) -> void:
	var from: Vector3 = Vector3(stamp.centre.x, 0.0, stamp.centre.y)
	var to: Vector3 = from + Vector3(stamp.run.x, 0.0, stamp.run.y)
	if stamp.run != Vector2.ZERO:
		_add(SceneryKeepClear.Shape.WAY, SceneryKeepClear.Rule.NOTHING, [from, to],
			stamp.outer_radius(), 0.0)
		return
	_add(SceneryKeepClear.Shape.DISC, SceneryKeepClear.Rule.NOTHING, [from],
		stamp.inner_radius - grown, 0.0)
	_add(SceneryKeepClear.Shape.DISC, SceneryKeepClear.Rule.NO_SOLIDS, [from],
		stamp.outer_radius(), INF)


func _take_chapter(chapter: ChapterPlaces, layout: SceneryLayout) -> void:
	var disc: SceneryKeepClear.Shape = SceneryKeepClear.Shape.DISC
	var no_solids: SceneryKeepClear.Rule = SceneryKeepClear.Rule.NO_SOLIDS
	if layout.takes_starts:
		_add(disc, no_solids, chapter.start, layout.clear_of_start, FLAT_FOR_FEET)
	if layout.takes_wakes:
		for wake: StoryWakePlace in chapter.wakes:
			_add(disc, no_solids, wake.spots, layout.clear_of_wake, FLAT_FOR_FEET)
	if not layout.takes_men or chapter.men.is_empty():
		return
	var men: PackedVector3Array = PackedVector3Array()
	for man: StringName in chapter.men:
		men.append(chapter.at[man])
	_add(disc, no_solids, men, layout.clear_of_man, FLAT_ON_WAY)
	var legs: PackedVector3Array = men.duplicate()
	if not chapter.start.is_empty():
		legs.insert(0, chapter.start[0])
	var way: SceneryKeepClear.Shape = SceneryKeepClear.Shape.WAY
	_add(way, no_solids, legs, layout.clear_of_leg, FLAT_ON_WAY)
	_add(way, SceneryKeepClear.Rule.NO_UPRIGHT, legs, layout.alone_round_man, 0.0)
	_add(way, SceneryKeepClear.Rule.NO_PLACE, legs, layout.clear_of_legs, 0.0)
	for index: int in men.size() - 1:
		_add(SceneryKeepClear.Shape.SIGHT, no_solids, [
			Vector3(men[index].x, EYE, men[index].z),
			Vector3(men[index + 1].x, NEXT_MAN, men[index + 1].z),
		], SIGHT_HALF, 0.0)


func _add(
	shape: SceneryKeepClear.Shape, rule: SceneryKeepClear.Rule, points: PackedVector3Array,
	half: float, flat: float
) -> void:
	var zone: SceneryKeepClear = SceneryKeepClear.new()
	zone.shape = shape
	zone.rule = rule
	zone.points = points
	zone.half = half
	zone.flat = flat
	_take(zone)


func _take(zone: SceneryKeepClear) -> void:
	var index: int = _zones.size()
	_zones.append(zone)
	var ends: Vector2 = Vector2.ZERO
	if zone.shape == SceneryKeepClear.Shape.SIGHT:
		ends.x = _ground.ground_height(zone.points[0].x, zone.points[0].z) + zone.points[0].y
		ends.y = _ground.ground_height(zone.points[1].x, zone.points[1].z) + zone.points[1].y
	_ends.append(ends)
	for from: int in maxi(zone.points.size() - 1, 1):
		_note_chunks(zone, index, from)


## Writes the zone down for every chunk near the piece of it that begins at
## its point `from`.
func _note_chunks(zone: SceneryKeepClear, index: int, from: int) -> void:
	var reach: float = zone.half + INDEX_REACH
	var area: Rect2 = Rect2(zone.points[from].x, zone.points[from].z, 0.0, 0.0)
	if from + 1 < zone.points.size():
		area = area.expand(Vector2(zone.points[from + 1].x, zone.points[from + 1].z))
	area = area.grow(reach)
	var low: Vector2i = TerrainSettings.chunk_at(area.position.x, area.position.y)
	var high: Vector2i = TerrainSettings.chunk_at(area.end.x, area.end.y)
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			var coord: Vector2i = Vector2i(x, z)
			var middle: Vector2 = (Vector2(coord) + Vector2.ONE * 0.5) * TerrainSettings.CHUNK_SIZE
			if not zone.touches(middle, INDEX_REACH):
				continue
			var here: PackedInt32Array = _by_chunk.get(coord, PackedInt32Array())
			if not here.has(index):
				here.append(index)
				_by_chunk[coord] = here
