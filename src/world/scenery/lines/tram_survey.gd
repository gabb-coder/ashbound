class_name TramSurvey
extends RefCounted
## Looks for the way a tramway takes from one place to another, north or south:
## tries a few columns for the long straight part and keeps the one with the
## finest hollow for a viaduct and the gentlest slopes elsewhere.

## The straight part of a tramway may lie this far to either side of its works,
## m, and so many places are tried.
const ASIDE: float = 80.0
const COLUMNS: int = 11
## It turns from there within this share of its whole way.
const TURNS: float = 0.17
## No track lies nearer to the border of a chunk along which it runs, m.
const OFF_BORDER: float = 5.0

var _land: LineLand
var _rules: SceneryLineRules
var _from: Vector2
var _to: Vector2
var _tried: int = 0
var _best: float = -INF
var _column: float = 0.0


func _init(land: LineLand, rules: SceneryLineRules, from: Vector2, to: Vector2) -> void:
	_land = land
	_rules = rules
	_from = from
	_to = to


## Tries one more column. Returns whether that was the last.
func step() -> bool:
	var turn: float = (_to.y - _from.y) * TURNS
	var aside: float = (_tried / (COLUMNS - 1.0) * 2.0 - 1.0) * ASIDE
	var x: float = _off_border((_from.x + _to.x) * 0.5 + aside)
	var worth: float = _worth(x, _from.y + turn, _to.y - turn)
	if worth > _best:
		_best = worth
		_column = x
	_tried += 1
	return _tried >= COLUMNS


## The corners of the way it has found.
func points() -> PackedVector2Array:
	var turn: float = (_to.y - _from.y) * TURNS
	return [
		_from, Vector2(_from.x, _from.y + turn * 0.4), Vector2(_column, _from.y + turn),
		Vector2(_column, _to.y - turn), Vector2(_to.x, _to.y - turn * 0.4), _to,
	]


static func _off_border(x: float) -> float:
	var low: float = floorf(x / TerrainSettings.CHUNK_SIZE) * TerrainSettings.CHUNK_SIZE
	return snappedf(
		clampf(x, low + OFF_BORDER, low + TerrainSettings.CHUNK_SIZE - OFF_BORDER), 0.5
	)


## How good a way the column is: deep in one hollow, gentle elsewhere.
func _worth(x: float, from: float, to: float) -> float:
	var along: Vector2 = Vector2(0.0, signf(to - from))
	var bay: float = SceneryViaduct.BAY
	var heights: PackedFloat32Array = PackedFloat32Array()
	for index: int in floori(absf(to - from) / bay) + 1:
		heights.append(_land.height(Vector2(x, from) + along * bay * index))
	var steep: float = 0.0
	for index: int in heights.size() - 1:
		steep += maxf(absf(heights[index + 1] - heights[index]) / bay - 0.2, 0.0)
	var found: SceneryViaduct = SceneryViaduct.find(
		Vector2(x, from), along, heights, _rules.viaduct_least, _rules.viaduct_most,
		_rules.viaduct_bays
	)
	var worth: float = 0.0
	if found != null:
		worth = minf(found.deepest, 12.0) * 2.0 + found.count
	return worth - steep * 4.0
