class_name SceneryLines
extends RefCounted
## The net of ropeways and tramways the quarries laid over the land, for a
## world whose layout asks for one, and the lines somebody has put into that
## layout by hand.
##
## Works stand near the corners of a wide grid, the yard in the middle of it.
## Along every other row of them runs a ropeway, from either side towards the
## yard; from the works between, a tramway to the row before and to most of the
## rows behind. In the yard's own column a last ropeway comes in from the north
## and a tramway from the south.
##
## Whoever asks about a chunk makes the lines whose area it touches, and no
## others: each depends on the seed, its number and the ground alone, never on
## another line.
##
## The plan keeps these, so none of them keeps the plan. Lines nobody has asked
## for since so many others were made are let go of, and made again as they
## were if somebody comes back.

enum Kind { ROPEWAY, TRAMWAY, BRANCH }

const SALT: int = 9001
## Of SceneryLayout.line_gates.
const NORTH: int = 2
const SOUTH: int = 3
const NORTHERN: Vector3i = Vector3i(0, -1, Kind.TRAMWAY)
## No line goes nearer to the edge of the world than this, m.
const RIM: float = 300.0
## A tramway passes the works beside it at this distance, m.
const BESIDE: float = 15.0
## So many numbers of lines are remembered at least, and never more than twice
## as many. An eye that sees them as far as they are drawn asks for some 180.
const REMEMBERED: int = 256

var rules: SceneryLineRules

var _seeded: LineLand
var _by_hand: LineLand
var _seed: int
var _is_on: bool
var _gates: PackedVector2Array
## By Vector3i: kind and number of the works it comes from.
var _lines: Dictionary[Vector3i, SceneryLine] = {}
## Those remembered longer, let go of all at once when there are enough new.
var _older: Dictionary[Vector3i, SceneryLine] = {}
## REMEMBERED, or as many as are asked for at once if that is more.
var _room: int = REMEMBERED
var _surveys: Dictionary[Vector3i, TramSurvey] = {}
var _laid: Array[SceneryLine] = []
var _limit: float


func _init(
	ground: TerrainGenerator, clearing: SceneryClearing, layout: SceneryLayout,
	of_rules: SceneryLineRules
) -> void:
	rules = of_rules
	_seed = ground.ground_seed
	_limit = ground.settings.rim_start - RIM
	_seeded = LineLand.new(ground.ground_height, clearing, true)
	_by_hand = LineLand.new(ground.ground_height, clearing)
	if layout == null:
		return
	_is_on = layout.has_seeded_lines
	_gates = layout.line_gates
	for entry: SceneryLineEntry in layout.lines:
		_laid.append(entry.line(_by_hand, rules))


## Does a small piece of the work there still is before lines_in(area) knows
## all. Returns whether that was the last.
func step(area: Rect2) -> bool:
	for line: SceneryLine in _laid:
		if line.area.intersects(area) and not _is_whole(line):
			return false
	var numbers: Array[Vector3i] = _numbers(area)
	_room = maxi(REMEMBERED, numbers.size())
	for number: Vector3i in numbers:
		if not _has(number):
			_begin(number)
			return false
		var line: SceneryLine = _lines[number]
		if line != null and line.area.intersects(area) and not _is_whole(line):
			return false
	return true


func finish(area: Rect2) -> void:
	while not step(area):
		pass


## The lines that may have something in `area`. If step() is done with it that
## takes no work.
func lines_in(area: Rect2) -> Array[SceneryLine]:
	var found: Array[SceneryLine] = []
	for line: SceneryLine in _laid:
		if line.area.intersects(area):
			found.append(line)
	for number: Vector3i in _numbers(area):
		var line: SceneryLine = _lines.get(number)
		if line != null and line.area.intersects(area):
			found.append(line)
		elif line == null and not _lines.has(number):
			finish(area)
			return lines_in(area)
	for line: SceneryLine in found:
		if not line.is_whole:
			finish(area)
			return lines_in(area)
	return found


## Whether a disc lies on one of them, as lines_in() has them.
func touches(at: Vector2, radius: float) -> bool:
	for line: SceneryLine in lines_in(Rect2(at, Vector2.ZERO).grow(radius)):
		if line.touches(at, radius):
			return true
	return false


## Where the works of that number are, x and z.
func works_at(number: Vector2i) -> Vector2:
	var luck: RandomNumberGenerator = _luck(number, 0)
	var stray: float = rules.stray * rules.works_every
	return Vector2(number) * rules.works_every + Vector2(
		luck.randf_range(-stray, stray), luck.randf_range(-stray, stray)
	)


## Whether a ropeway passes the works of that number: every other row, the
## yard's among them.
static func is_on_ropeway(number: Vector2i) -> bool:
	return posmod(number.y, 2) == 0


## How many numbers of lines are remembered now.
func count() -> int:
	return _lines.size() + _older.size()


## Does a small piece of the work on `line` if it is not whole yet.
func _is_whole(line: SceneryLine) -> bool:
	if not line.is_whole:
		line.is_whole = line.step()
	return line.is_whole


## Whether it is known what line has that number; from then on it is in _lines.
func _has(number: Vector3i) -> bool:
	if _lines.has(number):
		return true
	if not _older.has(number):
		return false
	var line: SceneryLine = _older[number]
	_older.erase(number)
	_remember(number, line)
	return true


## `line` is null where there is none of that number.
func _remember(number: Vector3i, line: SceneryLine) -> void:
	if _lines.size() >= _room:
		_older = _lines
		_lines = {}
		# Begun by somebody who has gone, or begun anew by whoever has not.
		_surveys.clear()
	_lines[number] = line


## Every line that could touch `area`, always in the same order.
func _numbers(area: Rect2) -> Array[Vector3i]:
	var found: Array[Vector3i] = []
	if not _is_on:
		return found
	var wide: float = rules.works_every
	var low: Vector2i = Vector2i((area.position / wide).floor()) - Vector2i.ONE
	var high: Vector2i = Vector2i((area.end / wide).ceil()) + Vector2i.ONE
	for x: int in range(low.x, high.x + 1):
		for y: int in range(low.y, high.y + 1):
			var number: Vector2i = Vector2i(x, y)
			if number == Vector2i.ZERO:
				continue
			if is_on_ropeway(number):
				found.append(Vector3i(x, y, Kind.ROPEWAY))
			else:
				found.append(Vector3i(x, y, Kind.TRAMWAY))
				found.append(Vector3i(x, y, Kind.BRANCH))
	return found


func _luck(number: Vector2i, kind: int) -> RandomNumberGenerator:
	var luck: RandomNumberGenerator = RandomNumberGenerator.new()
	luck.seed = hash([_seed, number, kind, SALT])
	return luck


## Makes the line of that number, or finds that there is none; a tramway looks
## for its best way first, one column in each step.
func _begin(number: Vector3i) -> void:
	var from: Vector2i = Vector2i(number.x, number.y)
	var luck: RandomNumberGenerator = _luck(from, number.z + 1)
	if _is_outside(from):
		_remember(number, null)
	elif number.z == Kind.ROPEWAY:
		_remember(number, _ropeway(from, luck))
	elif number == NORTHERN:
		_remember(number, _northern(from, luck))
	elif number.z == Kind.BRANCH and luck.randf() >= rules.branch_share:
		_remember(number, null)
	else:
		_survey(number, luck)


func _is_outside(number: Vector2i) -> bool:
	return works_at(number).length() > _limit - rules.works_every * 0.5


## From the works to the next towards the yard's column; in the yard's own row
## the last one goes to the gate. In the other rows the lines from both sides
## meet at the middle column.
func _ropeway(from: Vector2i, luck: RandomNumberGenerator) -> SceneryLine:
	if from.x == 0:
		return null
	var to: Vector2i = from - Vector2i(signi(from.x), 0)
	var points: PackedVector2Array = [works_at(from), works_at(to)]
	var seeds: PackedInt32Array = [hash([_seed, from]), hash([_seed, to])]
	var ends_here: bool = to.x == 0 and (to.y == 0 or from.x > 0)
	var last_along: Vector2 = works_at(to - Vector2i(signi(from.x), 0)) - works_at(to)
	var side: int = 0 if from.x > 0 else 1
	if from.y == 0 and side >= _gates.size():
		return null
	if to == Vector2i.ZERO:
		points[1] = _gates[side]
	elif from.y == 0 and absi(to.x) == 1:
		last_along = _gates[side] - works_at(to)
	elif to.x == 0:
		last_along = works_at(Vector2i(1, to.y)) - works_at(to)
	return SceneryRopeway.new(
		_seeded, rules, points, luck.randi(), seeds, ends_here, last_along.normalized()
	)


## From the works north of the yard to its gate.
func _northern(from: Vector2i, luck: RandomNumberGenerator) -> SceneryLine:
	if _gates.size() <= NORTH:
		return null
	var points: PackedVector2Array = [works_at(from), _gates[NORTH]]
	var seeds: PackedInt32Array = [hash([_seed, from]), hash([_seed, NORTH])]
	return SceneryRopeway.new(_seeded, rules, points, luck.randi(), seeds, true)


## Looks at one more way a tramway could take; with the last it makes the line.
func _survey(number: Vector3i, luck: RandomNumberGenerator) -> void:
	if not _surveys.has(number):
		var ends: PackedVector2Array = _tram_ends(number)
		if ends.is_empty():
			_remember(number, null)
			return
		_surveys[number] = TramSurvey.new(_seeded, rules, ends[0], ends[1])
	if not _surveys[number].step():
		return
	var points: PackedVector2Array = _surveys[number].points()
	_surveys.erase(number)
	# In the yard's own column it goes on into the yard.
	_remember(number, SceneryTramway.new(
		_seeded, rules, points, luck.randi(), Vector2i(1, 1 if number.x != 0 else 0)
	))


## From where to where: a tramway goes from its works towards the yard's row, a
## branch the other way; empty where there is none.
func _tram_ends(number: Vector3i) -> PackedVector2Array:
	var from: Vector2i = Vector2i(number.x, number.y)
	var towards: int = signi(number.y) * (1 if number.z == Kind.BRANCH else -1)
	var to: Vector2i = from + Vector2i(0, towards)
	if _is_outside(to):
		return PackedVector2Array()
	var aside: Vector2 = Vector2(BESIDE, 0.0)
	var a: Vector2 = works_at(from) + aside
	var b: Vector2 = works_at(to) + aside
	if to == Vector2i.ZERO:
		if _gates.size() <= SOUTH:
			return PackedVector2Array()
		b = _gates[SOUTH]
	return [a + Vector2(0.0, 20.0 * signf(b.y - a.y)), b - Vector2(0.0, 20.0 * signf(b.y - a.y))]
