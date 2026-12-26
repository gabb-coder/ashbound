class_name SceneryFooting
extends RefCounted
## Lets the pieces of a place down onto ground that is not level. A recipe
## knows only a level one; on a slope a trough at the edge of it would hang in
## the air.
##
## Each piece that stands on the ground goes up or down to where the ground is
## under it, and as much deeper as that slopes; what is only drawn lies as the
## ground does (SceneryFoot). What lies on others (a beam, the upper boulder of
## a pile) holds those together that bear it, and the walls that stand round it:
## all of them go to the lowest ground under any, so that no roof is torn from
## its walls and no foot shows from below. So does what lies on that in its
## turn, up to the last bed of a tor; but no tree that only stands near. So does
## the bedrock, which is one however many beds of it come out. A house stands on
## one level too, but nearer the middle of the ground under it: its walls go on
## a good way down, and its doorways have to stay high enough uphill.
##
## An object of this does it for one place, a few pieces at a time.

## A piece whose foot is higher than this over its recipe's ground lies on
## others, m.
const LIES_ON_OTHERS: float = 0.12
## One that ends further than this under what lies on it bears nothing, m.
const BEARS_FROM: float = 0.5
## What stands close by a thing that lies on others, and under no part of it,
## goes with it as long as it ends no further than this over the foot of that,
## m: a wall of the same house does, a tree or a tower does not.
const STANDS_BY: float = 1.5
## Rock that its recipe lets into the ground at least this deep comes out of
## the bedrock, m.
const BEDDED: float = 0.5
## How far up from the lowest ground under a building to the highest it
## stands, as a share.
const BUILDING_LEVEL: float = 0.4

## So many pieces are measured, or bound to what they lie on, in one step.
const PIECES_PER_STEP: int = 3

var _pieces: Array[SceneryPiece]
var _frame: Transform3D
var _ground: TerrainGenerator
var _measured: int = 0
var _bound: int = 0
## For each piece how far it reaches, how far it would go up by itself where
## the ground were level under it, and how far at the most on ground that is
## not, m.
var _reaches: PackedFloat32Array = PackedFloat32Array()
var _drops: PackedFloat32Array = PackedFloat32Array()
var _highest: PackedFloat32Array = PackedFloat32Array()
## The ground each covers, as SceneryFoot.footprint() has it.
var _prints: Array[Transform2D] = []
## Each piece's group is named by the number of one of them.
var _groups: PackedInt32Array = PackedInt32Array()
var _standing: PackedInt32Array = PackedInt32Array()
## Where those go that lie as the ground does, and the beds of the bedrock.
var _lying: Dictionary[int, Transform3D] = {}
var _beds: PackedInt32Array = PackedInt32Array()
## The lowest and the highest ground under each building, m.
var _levels: Dictionary[int, Vector2] = {}


## `pieces` in the frame `frame` (canonical, upright). Changes them, all in
## the last step.
func _init(pieces: Array[SceneryPiece], frame: Transform3D, ground: TerrainGenerator) -> void:
	_pieces = pieces
	_frame = frame
	_ground = ground


## The same, at once.
static func settle(
	pieces: Array[SceneryPiece], frame: Transform3D, ground: TerrainGenerator
) -> Array[SceneryPiece]:
	var footing: SceneryFooting = SceneryFooting.new(pieces, frame, ground)
	while not footing.step():
		pass
	return pieces


## Does one small piece of the work. Returns whether that was the last.
func step() -> bool:
	var count: int = _pieces.size()
	if _measured < count:
		for index: int in range(_measured, mini(_measured + PIECES_PER_STEP, count)):
			_measure(index)
		_measured += PIECES_PER_STEP
		return false
	if _bound < count:
		for index: int in range(_bound, mini(_bound + PIECES_PER_STEP, count)):
			if _pieces[index].at.origin.y > LIES_ON_OTHERS and _pieces[index].building < 0:
				_bind(index)
		_bound += PIECES_PER_STEP
		return false
	_let_down()
	for index: int in count:
		_pieces[index].ground = _drops[index]
	return true


func _measure(index: int) -> void:
	var piece: SceneryPiece = _pieces[index]
	var foot: Vector3 = _frame * piece.at.origin
	_reaches.append(SceneryKit.radius(piece))
	_prints.append(SceneryFoot.footprint(piece))
	_drops.append(_ground.ground_height(foot.x, foot.z) - _frame.origin.y)
	_highest.append(_drops[index])
	_groups.append(index)
	if piece.at.origin.y > LIES_ON_OTHERS:
		return
	if piece.building >= 0:
		var span: Vector2 = _levels.get(piece.building, Vector2(INF, -INF))
		_levels[piece.building] = Vector2(minf(span.x, _drops[index]), maxf(span.y, _drops[index]))
		return
	_standing.append(index)
	if SceneryFoot.is_lying(piece):
		_lying[index] = SceneryFoot.lying(piece, _frame, _ground)
		return
	_highest[index] = SceneryFoot.highest(piece, _frame, _ground) - _frame.origin.y
	if piece.module == SceneryFoot.ROCK and piece.at.origin.y <= -BEDDED:
		_beds.append(index)


func _let_down() -> void:
	var levels: Dictionary[int, float] = {}
	for index: int in _standing:
		var group: int = _group_of(index)
		levels[group] = minf(levels.get(group, INF), minf(_drops[index], _highest[index]))
	if _beds.size() > 1:
		_level_beds(levels)
	for index: int in _pieces.size():
		if _levels.has(_pieces[index].building):
			var span: Vector2 = _levels[_pieces[index].building]
			_pieces[index].at.origin.y += lerpf(span.x, span.y, BUILDING_LEVEL)
		elif _lying.has(index):
			_pieces[index].at = _lying[index]
		else:
			_pieces[index].at.origin.y += levels.get(_group_of(index), _drops[index])


## Bedrock stands as high as the ground in the middle of it, or as much lower
## as it takes for none of it to show its lower side.
func _level_beds(levels: Dictionary[int, float]) -> void:
	var middle: float = 0.0
	var most: float = INF
	for index: int in _beds:
		middle += _drops[index] / _beds.size()
		most = minf(most, _highest[index])
	for index: int in _beds:
		levels[_group_of(index)] = minf(middle, most)


## Puts piece `index` in one group with all that bears it, whether that stands
## on the ground or lies on others itself, and with what stands close by. What
## nothing bears goes by the ground under it.
func _bind(index: int) -> void:
	var at: Vector3 = _pieces[index].at.origin
	for other: int in _pieces.size():
		var foot: Vector3 = _pieces[other].at.origin
		if _pieces[other].building >= 0 or foot.y >= at.y:
			continue
		var over: float = foot.y + SceneryFoot.measure(_pieces[other]).y - at.y
		if over < -BEARS_FROM or (
			Vector2(at.x - foot.x, at.z - foot.z).length() > _reaches[index] + _reaches[other]
		):
			continue
		var stands_by: bool = foot.y <= LIES_ON_OTHERS and over <= STANDS_BY
		if stands_by or SceneryFoot.overlap(_prints[index], _prints[other]):
			_groups[_group_of(other)] = _group_of(index)


func _group_of(index: int) -> int:
	var at: int = index
	while _groups[at] != at:
		at = _groups[at]
	return at
