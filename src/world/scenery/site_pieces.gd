class_name SitePieces
extends RefCounted
## Works out the pieces of one place, as ScenerySite.pieces() has them, a
## little at a time: what takes long is the shape of each module nobody has
## asked for yet, and there may be a dozen.

const SHAPES_PER_STEP: int = 2

## Whose they are.
var site: ScenerySite
## Whole once step() has said so.
var pieces: Array[SceneryPiece] = []

var _place: KitPlace
var _laid: Array[SceneryPiece] = []
var _footing: SceneryFooting
var _next: int = 0
var _is_done: bool = false


func _init(of_site: ScenerySite) -> void:
	site = of_site


## Does one small piece of the work. Returns whether that was the last.
func step() -> bool:
	if _is_done:
		return true
	if _place == null:
		_place = SceneryRecipes.begin(site.kind, site.from_seed, site.is_old)
		return false
	if _place.build_more():
		return false
	var laid: Array[SceneryPiece] = _place.laid_out()
	if _next < laid.size():
		for piece: SceneryPiece in laid.slice(_next, _next + SHAPES_PER_STEP):
			SceneryKit.solids(piece)
		_next += SHAPES_PER_STEP
		return false
	if _footing == null:
		_laid = SceneryRecipes.finish(_place)
		if site.ground != null:
			_footing = SceneryFooting.new(_laid, site.at, site.ground)
			return false
	if _footing != null and not _footing.step():
		return false
	pieces = _laid
	_is_done = true
	return true


func is_done() -> bool:
	return _is_done
